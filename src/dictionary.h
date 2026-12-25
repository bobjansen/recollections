#pragma once

#include <Rcpp.h>
#include <string_view>
#include "vendor/ankerl/unordered_dense.h"

class Dictionary {
  // The external pointer protects a private named R list. Its names retain
  // the immutable CHARSXPs backing the views, including across list growth.
  ankerl::unordered_dense::map<std::string_view, R_xlen_t> positions;

  static std::string_view view(SEXP key) {
    return {CHAR(key), static_cast<size_t>(LENGTH(key))};
  }

  static void resize(SEXP ptr, R_xlen_t capacity, R_xlen_t n) {
    Rcpp::List values(capacity);
    Rcpp::CharacterVector names(capacity);
    if (n) {
      SEXP old = R_ExternalPtrProtected(ptr);
      SEXP oldNames = Rf_getAttrib(old, R_NamesSymbol);
      for (R_xlen_t i = 0; i < n; ++i) {
        SET_STRING_ELT(names, i, STRING_ELT(oldNames, i));
        SET_VECTOR_ELT(values, i, VECTOR_ELT(old, i));
      }
    }
    values.attr("names") = names;
    R_SetExternalPtrProtected(ptr, values);
  }

  void put(SEXP values, SEXP names, SEXP key, SEXP value) {
    const auto entry = positions.try_emplace(view(key), size());
    const auto i = entry.first->second;
    if (entry.second) SET_STRING_ELT(names, i, key);
    SET_VECTOR_ELT(values, i, value);
  }

public:
  R_xlen_t size() const { return positions.size(); }

  void initialize(SEXP ptr, Rcpp::CharacterVector keys, Rcpp::List input) {
    const R_xlen_t n = keys.size();
    if (n != input.size()) Rcpp::stop("keys and values must have equal lengths");
    if (!n) return;
    positions.reserve(n);
    resize(ptr, n, 0);
    SEXP values = R_ExternalPtrProtected(ptr);
    SEXP names = Rf_getAttrib(values, R_NamesSymbol);
    for (R_xlen_t i = 0; i < n; ++i) {
      if (i % 65536 == 0) Rcpp::checkUserInterrupt();
      put(values, names, STRING_ELT(keys, i), VECTOR_ELT(input, i));
    }
  }

  void insert(SEXP ptr, SEXP keys, SEXP value) {
    SEXP values = R_ExternalPtrProtected(ptr);
    const auto n = size();
    if (!n || n == XLENGTH(values)) {
      if (n) {
        const auto it = positions.find(view(STRING_ELT(keys, 0)));
        if (it != positions.end()) {
          SET_VECTOR_ELT(values, it->second, value);
          return;
        }
      }
      resize(ptr, n ? n * 2 : 8, n);
      values = R_ExternalPtrProtected(ptr);
    }
    put(values, Rf_getAttrib(values, R_NamesSymbol), STRING_ELT(keys, 0), value);
  }

  SEXP lookup(SEXP values, SEXP key) const {
    const auto it = positions.find(view(key));
    return it == positions.end() ? R_NilValue : VECTOR_ELT(values, it->second);
  }

  void clear(SEXP ptr) {
    positions.clear();
    R_SetExternalPtrProtected(ptr, R_NilValue);
  }
};
