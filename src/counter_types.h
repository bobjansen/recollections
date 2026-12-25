#pragma once

#include <Rcpp.h>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <limits>
#include <type_traits>

// bit64 stores the signed integer's bits in a REALSXP. Never convert these
// slots through floating-point arithmetic (even a NaN payload may be data).
using Int64 = std::int64_t;
static_assert(sizeof(Int64) == sizeof(double));

inline Int64 read_int64(const double* slot) {
  Int64 value;
  std::memcpy(&value, slot, sizeof(value));
  return value;
}

template<class T>
using CountVector = Rcpp::Vector<std::is_same_v<T, int> ? INTSXP : REALSXP>;

template<class T>
CountVector<T> count_vector(R_xlen_t n) {
  CountVector<T> out(n);
  if constexpr (std::is_same_v<T, Int64>) out.attr("class") = "integer64";
  return out;
}

template<class T>
void write_count(CountVector<T>& out, R_xlen_t i, T value) {
  if constexpr (std::is_same_v<T, Int64>)
    std::memcpy(REAL(out) + i, &value, sizeof(value));
  else out[i] = value;
}

template<class T>
auto count_scalar(T value) {
  auto out = count_vector<T>(1);
  write_count(out, 0, value);
  return out;
}

// R integers and bit64 both reserve the most negative integer for NA.
template<class T>
T add_count(T a, T b) {
  if constexpr (std::is_integral_v<T>) {
    constexpr T max = std::numeric_limits<T>::max();
    if ((b > 0 && a > max - b) || (b < 0 && a < -max - b))
      Rcpp::stop("Counter overflow");
  } else if (!std::isfinite(a + b)) {
    Rcpp::stop("Counter overflow");
  }
  return a + b;
}

template<class T>
class Weights {
  using Slot = std::conditional_t<std::is_same_v<T, int>, int, double>;
  const Slot* data = nullptr;

public:
  Weights(SEXP x, R_xlen_t n) {
    if (Rf_isNull(x)) return;
    if (TYPEOF(x) != (std::is_same_v<T, int> ? INTSXP : REALSXP) ||
        Rf_inherits(x, "integer64") != std::is_same_v<T, Int64>)
      Rcpp::stop("Invalid weight type");
    if (XLENGTH(x) != n) Rcpp::stop("Items and weights must have equal lengths");
    data = static_cast<const Slot*>(DATAPTR_RO(x));
  }

  T operator[](R_xlen_t i) const {
    if (!data) return 1;
    if constexpr (std::is_same_v<T, Int64>) return read_int64(data + i);
    else return data[i];
  }
};
