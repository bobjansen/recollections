#pragma once

#include <charconv>
#include <Rcpp.h>

// Round-trip numeric keys when R requires character names.
template <typename Number>
static SEXP numeric_label(Number key) {
  char buffer[64];
  auto result = std::to_chars(buffer, buffer + sizeof(buffer), key);
  if (result.ec != std::errc{}) Rcpp::stop("Cannot format numeric key");
  return Rf_mkCharLen(buffer, result.ptr - buffer);
}

static SEXP label(int key) { return numeric_label(key); }
static SEXP label(double key) {
  if (std::isinf(key)) return Rf_mkChar(key > 0 ? "Inf" : "-Inf");
  return numeric_label(key);
}
