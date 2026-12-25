#pragma once

#include <climits>
#include <string>
#include <unordered_map>
#include <Rcpp.h>

class NativeCounter {
  std::unordered_map<std::string, int> counts;

public:
  void update(Rcpp::CharacterVector items) {
    // Check the whole batch before mutating, including repeated keys.
    std::unordered_map<std::string, int> pending;
    for (R_xlen_t i = 0; i < items.size(); ++i) {
      if (i % 65536 == 0) Rcpp::checkUserInterrupt();
      SEXP item = STRING_ELT(items, i);
      if (item == NA_STRING) continue;
      std::string key(CHAR(item));
      auto it = pending.find(key);
      if (it == pending.end()) {
        auto current = counts.find(key);
        it = pending.emplace(key, current == counts.end() ? 0 : current->second).first;
      }
      if (it->second == INT_MAX) Rcpp::stop("Counter overflow");
      ++it->second;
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
