#include <string>
#include <unordered_map>
#include <vector>
#include <RcppCommon.h>
using namespace Rcpp;

//' Encapsulates a C++ std::unordered_map.
class Dictionary {
private:
  std::unordered_map<std::string, RObject> innerMap;

public:
  Dictionary() = default;
  Dictionary(std::unordered_map<std::string, RObject> map) : innerMap(map) {};
  Dictionary(std::vector<std::string> keys, GenericVector values) {
    if (keys.size() != static_cast<size_t>(values.size()))
      stop("keys and values must have equal lengths");
    for (size_t i = 0; i < keys.size(); i++) {
      std::string key(keys[i]);
      RObject value = values[i];
      innerMap[key] = value;
    }
  };

  RObject at(const std::vector<std::string>& keys) const {
    auto lookup = [this](const std::string& key) -> RObject {
      const auto it = innerMap.find(key);
      if (it == innerMap.end()) return R_NilValue;
      return it->second;
    };
    R_xlen_t n = keys.size();
    if (n > 1) {
      List list(n);
      for (R_xlen_t i = 0; i < n; ++i) list[i] = lookup(keys[i]);
      return list;
    } else if (n == 1) {
      return lookup(keys[0]);
    }
    return R_NilValue;
  }

  void clear() {
    innerMap.clear();
  }

  bool empty() const {
    return innerMap.empty();
  }

  Dictionary* map(Function fun) {
    std::unordered_map<std::string, RObject> filtered;
    const auto snapshot = innerMap;
    for (auto const& kv : snapshot) {
      filtered.insert({kv.first, fun(kv.second)});
    }
    return new Dictionary(filtered);
  }

  Dictionary* filter(Function fun) {
    std::unordered_map<std::string, RObject>filtered;
    const auto snapshot = innerMap;
    for (auto const& kv : snapshot) {
      auto check = as<bool>(fun(kv.second));
      if (check) {
        filtered.insert({kv.first, kv.second});
      }
    }
    return new Dictionary(filtered);
  }

  void insert(std::string key, RObject value) {
    const auto it = innerMap.find(key);
    if (it == innerMap.end()) {
      innerMap[key] = value;
    } else {
      it->second = value;
    }
  }

  std::vector<std::string> keys() const {
    std::vector<std::string> keysVector;
    for (auto const& kv : innerMap) {
      keysVector.push_back(kv.first);
    }
    return keysVector;
  }

  List list() const {
    List list(size());
    CharacterVector names(size());
    int i = 0;
    for (const auto& kv : innerMap) {
      names[i] = kv.first;
      list[i++] = kv.second;
    }
    if (!empty()) list.attr("names") = names;
    return list;
  }

  int size() const {
    return innerMap.size();
  }
};
