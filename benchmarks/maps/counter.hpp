#include "store.hpp"
#include <Rcpp.h>
#include <climits>

template<class Count>
class NativeCounter {
  using Backend = CountStore<Count>;
  Backend counts;
public:
  void update(Rcpp::CharacterVector items, Weights<Count> weights) {
    Backend pending;
#if CACHE
    struct Entry { SEXP item; typename Backend::Value index; };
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
      Count& value = pending.count(slot.index);
#else
      Count& value = pending.count(pending.find_or_add(CHAR(item), &counts));
#endif
      value = add_count(value, weights[i]);
    }
    if (empty()) {
      counts = std::move(pending);
    } else {
      for (const auto& kv : pending.map) counts.set(kv.first, pending.get(kv.second));
    }
  }

  void insert(std::string key, Count value) {
    counts.set(key, value);
  }

  auto at(const std::vector<std::string>& keys) const {
    auto result = count_vector<Count>(keys.size());
    for (size_t i = 0; i < keys.size(); ++i) write_count(result, i, counts.lookup(keys[i]));
    return result;
  }

  Rcpp::CharacterVector keys() const {
    Rcpp::CharacterVector result(size());
    R_xlen_t i = 0;
    for (const auto& kv : counts.map) result[i++] = kv.first;
    return result;
  }

  template <typename Visitor>
  void forEach(Visitor visit) const {
    for (const auto& kv : counts.map) visit(kv.first, counts.get(kv.second));
  }

  void clear() { counts = Backend{}; }
  bool empty() const { return counts.map.empty(); }
  size_t size() const { return counts.map.size(); }
};
