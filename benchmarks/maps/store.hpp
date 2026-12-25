#pragma once
#include <cstdint>
#include <limits>
#include <stdexcept>
#include <string>
#include <vector>

// MAP and INDEXED are supplied by the isolated benchmark build.
struct Store {
#if INDEXED
  using Value = std::uint32_t;
  std::vector<int> values;
#else
  using Value = int;
#endif
  MAP<std::string, Value> map;

  int get(Value value) const {
#if INDEXED
    return values[value];
#else
    return value;
#endif
  }

  int lookup(const std::string& key) const {
    auto it = map.find(key);
    return it == map.end() ? 0 : get(it->second);
  }

  // Only keep the reference for the current operation, never across inserts.
  Value& find_or_add(const std::string& key, const Store* initial = nullptr) {
    auto it = map.find(key);
    if (it == map.end()) {
      int n = initial ? initial->lookup(key) : 0;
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

  int& count(Value& value) {
#if INDEXED
    return values[value];
#else
    return value;
#endif
  }

  void set(const std::string& key, int n) { count(find_or_add(key)) = n; }
};
