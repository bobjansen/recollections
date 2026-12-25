#pragma once

#include <climits>
#include <cstdint>
#include <string>
#include <unordered_map>
#include <Rcpp.h>

class NativeCounter {
  std::unordered_map<std::string, int> counts;

public:
  void update(Rcpp::CharacterVector items) {
    // Check the whole batch before mutating, including repeated keys.
    std::unordered_map<std::string, int> pending;
    // R interns strings. Cache recent lookups only while this vector owns
    // the strings. A collision just falls back to the full string lookup.
    struct Entry { SEXP item; int* count; };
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
        std::string key(CHAR(item));
        auto it = pending.find(key);
        if (it == pending.end()) {
          auto current = counts.find(key);
          it = pending.emplace(key, current == counts.end() ? 0 : current->second).first;
        }
        // unordered_map rehashing preserves pointers to elements.
        slot = {item, &it->second};
      }
      if (*slot.count == INT_MAX) Rcpp::stop("Counter overflow");
      ++*slot.count;
    }
    if (counts.empty()) {
      counts.swap(pending);
      return;
    }
    for (const auto& kv : pending) counts[kv.first] = kv.second;
  }

  void insert(std::string key, int value) {
    if (value == NA_INTEGER) Rcpp::stop("Missing count");
    counts[key] = value;
  }

  Rcpp::IntegerVector at(const std::vector<std::string>& keys) const {
    Rcpp::IntegerVector result(keys.size());
    for (size_t i = 0; i < keys.size(); ++i) {
      auto it = counts.find(keys[i]);
      if (it != counts.end()) result[i] = it->second;
    }
    return result;
  }

  Rcpp::CharacterVector keys() const {
    Rcpp::CharacterVector result(counts.size());
    R_xlen_t i = 0;
    for (const auto& kv : counts) result[i++] = kv.first;
    return result;
  }

  Rcpp::List list() const {
    Rcpp::List result(counts.size());
    R_xlen_t i = 0;
    for (const auto& kv : counts) result[i++] = kv.second;
    if (!empty()) result.attr("names") = keys();
    return result;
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
