#include <climits>
#include <RcppCommon.h>
using namespace Rcpp;

template <class T>
class Sequence {
public:
  RObject nextItem() {
    if (index == INT_MAX) stop("Sequence index overflow");
    RObject result = peek();
    next_item = R_NilValue;
    ++index;
    return result;
  }

  int getIndex() const {
    return index;
  }

  RObject peek() {
    if (next_item.isNULL()) {
      next_item = static_cast<T*>(this)->nextImpl();
    }
    return next_item;
  }

  RObject take(int n) {
    if (n < 0) stop("Invalid take size");
    List output(n);
    for (int i = 0; i < n; i++) {
      output[i] = nextItem();
    }
    return output;
  }

private:
  int index = 0;
  RObject next_item = R_NilValue;
};

class IntSequence : public Sequence<IntSequence> {
private:
  int lastVal;

public:
  IntSequence() : lastVal(0) {}
  IntSequence(int lastVal) : lastVal(lastVal) {}

  RObject nextImpl() {
    if (lastVal == INT_MAX) stop("Integer overflow");
    lastVal++;
    return wrap(lastVal);
  }
};

class StepSequence : public Sequence<StepSequence> {
private:
  long long lastVal;
  const int step;

public:
  StepSequence(int initVal, int step) : lastVal(initVal), step(step) {}

  RObject nextImpl() {
    if (lastVal > INT_MAX || lastVal <= INT_MIN) stop("Integer overflow");
    int retVal = lastVal;
    lastVal += step;
    return wrap(retVal);
  }
};

class CycleSequence : public Sequence<CycleSequence> {
private:
  int lastVal;
  const int start;
  const int maxVal;
  const int step;

public:
  CycleSequence(int initVal, int maxVal, int step) :
  lastVal(initVal), start(lastVal), maxVal(maxVal), step(step) {
    if (maxVal <= start || step == 0) stop("Invalid cycle");
  }

  RObject nextImpl() {
    int retVal = lastVal;
    const long long width = static_cast<long long>(maxVal) - start;
    const long long offset = static_cast<long long>(lastVal) - start + step;
    lastVal = start + ((offset % width) + width) % width;
    return wrap(retVal);
  }
};

class PrimeSequence : public Sequence<PrimeSequence> {
private:
  long long candidate = 2;
  std::vector<int> primes;

public:
  RObject nextImpl() {
    while (candidate <= INT_MAX) {
      const int value = candidate;
      candidate += value == 2 ? 1 : 2;
      bool isPrime = true;
      for (int prime : primes) {
        if (prime > value / prime) break;
        if (value % prime == 0) {
          isPrime = false;
          break;
        }
      }
      if (isPrime) {
        primes.push_back(value);
        return wrap(value);
      }
    }
    stop("Prime exceeds integer range");
  }
};
