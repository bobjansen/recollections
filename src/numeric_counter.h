#pragma once

#include "counter_types.h"
#include <climits>
#include <cmath>
#include <type_traits>
#include <Rcpp.h>
#include "vendor/ankerl/unordered_dense.h"

// Store counts directly in the map. Numeric lookups need no string cache.
template <typename Key, typename Count>
class NumericCounter {
  using Map = ankerl::unordered_dense::map<Key, Count>;
  Map counts;

  Count lookup(Key key) const {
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
    if constexpr (std::is_same_v<Key, Int64>) {
      if (!Rf_inherits(input, "integer64") || TYPEOF(input) != REALSXP)
        Rcpp::stop("Expected integer64 keys");
      const auto* data = static_cast<const double*>(DATAPTR_RO(input));
      const auto n = XLENGTH(input);
      for (R_xlen_t i = 0; i < n; ++i) {
        if (i % 65536 == 0) Rcpp::checkUserInterrupt();
        Int64 key = read_int64(data + i);
        if (key == INT64_MIN) {
          if (skipMissing) continue;
          Rcpp::stop("Missing counter key");
        }
        visit(key, i);
      }
      return;
    } else if (!Rf_isObject(input)) {
      if (TYPEOF(input) == INTSXP)
        return scan(static_cast<const int*>(DATAPTR_RO(input)), XLENGTH(input), skipMissing, visit);
      if (TYPEOF(input) == REALSXP)
        return scan(static_cast<const double*>(DATAPTR_RO(input)), XLENGTH(input), skipMissing, visit);
    }
    Rcpp::stop("Expected plain integer or double keys");
  }

public:
  using RankKey = Key;
  using Value = Count;

  void update(SEXP items, Weights<Count> weights) {
    // Stage results so a fractional key or overflow cannot partially update a batch.
    Map pending;
    each(items, true, [&](Key key, R_xlen_t i) {
      auto entry = pending.try_emplace(key, 0);
      Count& count = entry.first->second;
      if (entry.second && !counts.empty()) count = lookup(key);
      count = add_count(count, weights[i]);
    });
    if (counts.empty()) {
      counts.swap(pending);
    } else {
      for (const auto& kv : pending) counts[kv.first] = kv.second;
    }
  }

  auto at(SEXP input) const {
    auto result = count_vector<Count>(XLENGTH(input));
    each(input, false, [&](Key key, R_xlen_t i) { write_count(result, i, lookup(key)); });
    return result;
  }

  void insert(SEXP input, Count value) {
    if (XLENGTH(input) != 1) Rcpp::stop("Invalid key or count");
    each(input, false, [&](Key key, R_xlen_t) { counts[key] = value; });
  }

  auto keys() const {
    auto result = count_vector<Key>(size());
    R_xlen_t i = 0;
    for (const auto& kv : counts) write_count(result, i++, kv.first);
    return result;
  }

  template <typename Visitor>
  void forEach(Visitor visit) const {
    for (const auto& kv : counts) visit(kv.first, kv.second);
  }

  void clear() { counts.clear(); }
  bool empty() const { return counts.empty(); }
  size_t size() const { return counts.size(); }
};
