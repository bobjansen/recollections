#include "store.hpp"
#include <Rcpp.h>
#include <climits>

class NativeCounter {
  Store counts;
public:
  void update(Rcpp::CharacterVector items) {
    Store pending;
#if CACHE
    struct Entry { SEXP item; Store::Value index; };
    Entry cache[1024] = {};
#endif
    SEXP input = items;
    const auto data = static_cast<const SEXP*>(DATAPTR_OR_NULL(input));
    const R_xlen_t n = items.size();
    for (R_xlen_t i = 0; i < n; ++i) {
      if (i % 65536 == 0) Rcpp::checkUserInterrupt();
      SEXP item = data ? data[i] : STRING_ELT(input, i);
      if (item == NA_STRING) continue;
#if CACHE
      auto& slot = cache[(reinterpret_cast<std::uintptr_t>(item) >> 4) % 1024];
      if (!data || slot.item != item)
        slot = {item, pending.find_or_add(CHAR(item), &counts)};
      int& value = pending.count(slot.index);
#else
      int& value = pending.count(pending.find_or_add(CHAR(item), &counts));
#endif
      if (value == INT_MAX) Rcpp::stop("Counter overflow");
      ++value;
    }
    if (empty()) {
      counts = std::move(pending);
    } else {
      for (const auto& kv : pending.map) counts.set(kv.first, pending.get(kv.second));
    }
  }

  void insert(std::string key, int value) {
    if (value == NA_INTEGER) Rcpp::stop("Missing count");
    counts.set(key, value);
  }

  Rcpp::IntegerVector at(const std::vector<std::string>& keys) const {
    Rcpp::IntegerVector result(keys.size());
    for (size_t i = 0; i < keys.size(); ++i) result[i] = counts.lookup(keys[i]);
    return result;
  }

  Rcpp::CharacterVector keys() const {
    Rcpp::CharacterVector result(size());
    R_xlen_t i = 0;
    for (const auto& kv : counts.map) result[i++] = kv.first;
    return result;
  }

  Rcpp::List list() const {
    Rcpp::List result(size());
    R_xlen_t i = 0;
    for (const auto& kv : counts.map) result[i++] = counts.get(kv.second);
    if (!empty()) result.attr("names") = keys();
    return result;
  }

  template <typename Visitor>
  void forEach(Visitor visit) const {
    for (const auto& kv : counts.map) visit(kv.first, counts.get(kv.second));
  }

  double total() const {
    double sum = 0;
#if INDEXED
    for (int n : counts.values) sum += n;
#else
    for (const auto& kv : counts.map) sum += kv.second;
#endif
    return sum;
  }
  void clear() { counts = Store{}; }
  bool empty() const { return counts.map.empty(); }
  size_t size() const { return counts.map.size(); }
};
