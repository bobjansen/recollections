#include <map>
#include <string>
#include "RcppCommon.h"
using namespace Rcpp;

//' Bounded Priority map class
//' @export
class BoundedPriorityQueue {
public:
  BoundedPriorityQueue(int capacity) : maxSize(capacity) {
    if (capacity <= 0) stop("Capacity must be positive");
  }

  void clear() {
    innerMap.clear();
  }

  bool empty() const {
    return innerMap.empty();
  }

  void pop() {
    if (empty()) {
      throw std::length_error("Bounded Priority Queue empty, can't pop()");
    }
    innerMap.erase(std::prev(innerMap.cend()));
  }

  List toList() const {
    List list(size());
    CharacterVector names(size());
    size_t i = 0;
    for (auto const& kv : innerMap) {
      names[i] = std::to_string(kv.first);
      list[i++] = kv.second;
    }
    if (!empty()) list.attr("names") = names;
    return list;
  }

  size_t size() const {
    return innerMap.size();
  }

  void insert(int count, RObject value) {
    if (size() == maxSize && count <= innerMap.begin()->first) return;
    // New ties come first so the oldest is popped first and evicted last.
    innerMap.emplace_hint(innerMap.lower_bound(count), count, value);
    if (size() > maxSize) innerMap.erase(innerMap.begin());
  }

  RObject top() const {
    if (empty()) {
      throw std::length_error("Bounded Priority Queue empty, can't pop()");
    }
    return std::prev(innerMap.cend())->second;
  }

  RObject topAndPop() {
    if (empty()) {
      throw std::length_error(
          "Bounded Priority Queue empty, can't topAndPop()"
      );
    }
    const auto it = std::prev(innerMap.cend());
    const RObject val = it->second;
    innerMap.erase(it);
    return val;
  }

private:
  const size_t maxSize;
  std::multimap<int, RObject> innerMap;
};
