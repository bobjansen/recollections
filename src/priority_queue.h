#ifndef priority_queue_h
#define priority_queue_h

#include <queue>
#include <stdexcept>
#include <RcppCommon.h>
using namespace Rcpp;

//' Priority Queue class
//' @export
class PriorityQueue {
public:
  bool empty() const {
    return innerHeap.empty();
  }

  void clear() {
    while (!innerHeap.empty()) {
      innerHeap.pop();
    }
  }

  List toList() const {
    auto copy = innerHeap;
    List list(size());
    for (int i = 0; !copy.empty(); ++i) {
      list[i] = copy.top();
      copy.pop();
    }
    return list;
  };

  int size() const {
    return innerHeap.size();
  }

  void push(int value) {
    innerHeap.push(value);
  }

  void pop() {
    if (!empty()) {
      innerHeap.pop();
    } else {
      throw std::length_error("Priority Queue empty, can't pop()");
    }
  }

  int top() const {
    if (empty()) {
      throw std::length_error("Priority Queue empty, can't top()");
    }
    return innerHeap.top();
  }

  int topAndPop() {
    int topValue = top();
    innerHeap.pop();
    return topValue;
  }

private:
  std::priority_queue<int> innerHeap;
};

#endif
