#pragma once

#include <climits>
#include <cmath>
#include <type_traits>
#include <Rcpp.h>
#include "vendor/ankerl/unordered_dense.h"

// Store counts directly in the map. Numeric lookups need no string cache.
template <typename Key>
class NumericCounter {
  using Map = ankerl::unordered_dense::map<Key, int>;
  Map counts;

  int lookup(Key key) const {
    auto it = counts.find(key);
    return it == counts.end() ? 0 : it->second;
  }

  template <typename Input, typename Visitor>
  static void scan(const Input* data, R_xlen_t n, bool skipMissing, Visitor visit) {
    for (R_xlen_t i = 0; i < n; ++i) {
      if (i % 65536 == 0) Rcpp::checkUserInterrupt();
      const auto x = data[i];
      if (std::is_integral_v<Input> ? x == NA_INTEGER : std::isnan(x)) {
        if (skipMissing) continue;
        Rcpp::stop("Missing counter key");
      }
      if constexpr (std::is_same_v<Key, int> && std::is_same_v<Input, double>) {
        if (x < -INT_MAX || x > INT_MAX || x != std::trunc(x))
          Rcpp::stop("Expected integer keys in R's integer range");
      }
      // Canonicalize signed zero for hashing and output labels.
      visit(static_cast<Key>(x == 0 ? 0 : x), i);
    }
  }

  template <typename Visitor>
  static void each(SEXP input, bool skipMissing, Visitor visit) {
    if (!Rf_isObject(input)) {
      if (TYPEOF(input) == INTSXP)
        return scan(static_cast<const int*>(DATAPTR_RO(input)), XLENGTH(input), skipMissing, visit);
      if (TYPEOF(input) == REALSXP)
        return scan(static_cast<const double*>(DATAPTR_RO(input)), XLENGTH(input), skipMissing, visit);
    }
    Rcpp::stop("Expected plain integer or double keys");
  }

public:
  using RankKey = Key;

  void update(SEXP items) {
    // Stage results so a fractional key or overflow cannot partially update a batch.
    Map pending;
    each(items, true, [&](Key key, R_xlen_t) {
      auto entry = pending.try_emplace(key, 0);
      int& count = entry.first->second;
      if (entry.second && !counts.empty()) count = lookup(key);
      if (count == INT_MAX) Rcpp::stop("Counter overflow");
      ++count;
    });
    if (counts.empty()) {
      counts.swap(pending);
    } else {
      for (const auto& kv : pending) counts[kv.first] = kv.second;
    }
  }

  Rcpp::IntegerVector at(SEXP input) const {
    Rcpp::IntegerVector result(XLENGTH(input));
    each(input, false, [&](Key key, R_xlen_t i) { result[i] = lookup(key); });
    return result;
  }

  void insert(SEXP input, int value) {
    if (XLENGTH(input) != 1 || value == NA_INTEGER) Rcpp::stop("Invalid key or count");
    each(input, false, [&](Key key, R_xlen_t) { counts[key] = value; });
  }

  auto keys() const {
    Rcpp::Vector<std::is_same_v<Key, int> ? INTSXP : REALSXP> result(size());
    R_xlen_t i = 0;
    for (const auto& kv : counts) result[i++] = kv.first;
    return result;
  }

  template <typename Visitor>
  void forEach(Visitor visit) const {
    for (const auto& kv : counts) visit(kv.first, kv.second);
  }

  double total() const {
    double sum = 0;
    for (const auto& kv : counts) sum += kv.second;
    return sum;
  }

  void clear() { counts.clear(); }
  bool empty() const { return counts.empty(); }
  size_t size() const { return counts.size(); }
};
