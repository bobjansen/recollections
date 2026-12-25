#pragma once
#include <cstdint>
#include <limits>
#include <stdexcept>
#include <string>
#include <vector>

// MAP and INDEXED are supplied by the isolated benchmark build.
template<class Count>
struct CountStore {
#if INDEXED
  using Value = std::uint32_t;
  std::vector<Count> values;
#else
  using Value = Count;
#endif
  MAP<std::string, Value> map;

  Count get(Value value) const {
#if INDEXED
    return values[value];
#else
    return value;
#endif
  }

  Count lookup(const std::string& key) const {
    auto it = map.find(key);
    return it == map.end() ? 0 : get(it->second);
  }

  // Only keep the reference for the current operation, never across inserts.
  Value& find_or_add(const std::string& key, const CountStore* initial = nullptr) {
    auto it = map.find(key);
    if (it == map.end()) {
      Count n = initial ? initial->lookup(key) : 0;
#if INDEXED
      if (values.size() > std::numeric_limits<Value>::max())
        throw std::overflow_error("Index overflow");
      it = map.emplace(key, static_cast<Value>(values.size())).first;
      values.push_back(n);
#else
      it = map.emplace(key, n).first;
#endif
    }
#ifdef TESSIL
    return it.value();
#else
    return it->second;
#endif
  }

  Count& count(Value& value) {
#if INDEXED
    return values[value];
#else
    return value;
#endif
  }

  void set(const std::string& key, Count n) { count(find_or_add(key)) = n; }
};

using Store = CountStore<int>;
