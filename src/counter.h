#pragma once

#include <climits>
#include <cstdint>
#include <string>
#include <vector>
#include <Rcpp.h>
#include "vendor/ankerl/unordered_dense.h"

class NativeCounter {
  using Index = std::uint32_t;
  ankerl::unordered_dense::map<std::string, Index> positions;
  std::vector<int> counts;

  int lookup(const std::string& key) const {
    auto it = positions.find(key);
    return it == positions.end() ? 0 : counts[it->second];
  }

  // Positions survive growth of either container. Only clear() removes keys.
  Index position(const std::string& key, const NativeCounter* initial = nullptr) {
    auto it = positions.find(key);
    if (it != positions.end()) return it->second;
    if (counts.size() >= UINT32_MAX) Rcpp::stop("Too many distinct counter keys");
    const auto index = static_cast<Index>(counts.size());
    counts.push_back(initial ? initial->lookup(key) : 0);
    try {
      positions.emplace(key, index);
    } catch (...) {
      counts.pop_back();
      throw;
    }
    return index;
  }

public:
  void update(Rcpp::CharacterVector items) {
    // Validate the entire batch for overflow before changing existing counts.
    NativeCounter pending;
    // R interns strings. Cache indices only while the input owns the strings.
    struct Entry { SEXP item; Index index; };
    Entry cache[1024] = {};
    SEXP input = items;
    const auto data = static_cast<const SEXP*>(DATAPTR_OR_NULL(input));
    const R_xlen_t n = items.size();
    for (R_xlen_t i = 0; i < n; ++i) {
      if (i % 65536 == 0) Rcpp::checkUserInterrupt();
      SEXP item = data ? data[i] : STRING_ELT(input, i);
      if (item == NA_STRING) continue;
      auto& slot = cache[(reinterpret_cast<std::uintptr_t>(item) >> 4) % 1024];
      if (!data || slot.item != item) {
        slot = {item, pending.position(CHAR(item), this)};
      }
      int& count = pending.counts[slot.index];
      if (count == INT_MAX) Rcpp::stop("Counter overflow");
      ++count;
    }
    if (empty()) {
      positions.swap(pending.positions);
      counts.swap(pending.counts);
      return;
    }
    for (const auto& kv : pending.positions) {
      insert(kv.first, pending.counts[kv.second]);
    }
  }

  void insert(const std::string& key, int value) {
    if (value == NA_INTEGER) Rcpp::stop("Missing count");
    const auto index = position(key);
    counts[index] = value;
  }

  Rcpp::IntegerVector at(const std::vector<std::string>& keys) const {
    Rcpp::IntegerVector result(keys.size());
    for (size_t i = 0; i < keys.size(); ++i) result[i] = lookup(keys[i]);
    return result;
  }

  Rcpp::CharacterVector keys() const {
    Rcpp::CharacterVector result(size());
    for (const auto& kv : positions) result[kv.second] = kv.first;
    return result;
  }

  Rcpp::List list() const {
    Rcpp::List result(size());
    for (size_t i = 0; i < size(); ++i) result[i] = counts[i];
    if (!empty()) result.attr("names") = keys();
    return result;
  }

  template <typename Visitor>
  void forEach(Visitor visit) const {
    for (const auto& kv : positions) visit(kv.first, counts[kv.second]);
  }

  double total() const {
    double sum = 0;
    for (int count : counts) sum += count;
    return sum;
  }

  void clear() {
    positions.clear();
    counts.clear();
  }
  bool empty() const { return counts.empty(); }
  size_t size() const { return counts.size(); }
};
