#pragma once

#include <Rcpp.h>
#include <string_view>
#include <vector>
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

  void assign(SEXP ptr, Rcpp::CharacterVector keys, Rcpp::List input) {
    const R_xlen_t n = keys.size();
    if (n != input.size()) Rcpp::stop("keys and values must have equal lengths");
    if (!n) return;
    if (!positions.empty()) {
      // Grow only on new keys, even when a large batch overwrites existing ones.
      for (R_xlen_t i = 0; i < n; ++i) {
        if (i % 65536 == 0) Rcpp::checkUserInterrupt();
        insert(ptr, STRING_ELT(keys, i), VECTOR_ELT(input, i));
      }
      return;
    }
    positions.reserve(n);
    resize(ptr, n, 0);
    SEXP values = R_ExternalPtrProtected(ptr);
    SEXP names = Rf_getAttrib(values, R_NamesSymbol);
    for (R_xlen_t i = 0; i < n; ++i) {
      if (i % 65536 == 0) Rcpp::checkUserInterrupt();
      put(values, names, STRING_ELT(keys, i), VECTOR_ELT(input, i));
    }
  }

  void insert(SEXP ptr, SEXP key, SEXP value) {
    SEXP values = R_ExternalPtrProtected(ptr);
    const auto n = size();
    if (!n || n == XLENGTH(values)) {
      if (n) {
        const auto it = positions.find(view(key));
        if (it != positions.end()) {
          SET_VECTOR_ELT(values, it->second, value);
          return;
        }
      }
      resize(ptr, n ? n * 2 : 8, n);
      values = R_ExternalPtrProtected(ptr);
    }
    put(values, Rf_getAttrib(values, R_NamesSymbol), key, value);
  }

  bool contains(SEXP key) const {
    return positions.find(view(key)) != positions.end();
  }

  void erase(SEXP ptr, Rcpp::CharacterVector keys) {
    const auto n = size();
    if (!n || !keys.size()) return;
    // Resolve duplicates before changing the index. Compact survivors once,
    // preserving their order and keeping each key rooted until it is erased.
    std::vector<bool> removed(n);
    R_xlen_t first = n;
    for (R_xlen_t i = 0; i < keys.size(); ++i) {
      const auto it = positions.find(view(STRING_ELT(keys, i)));
      if (it != positions.end()) {
        removed[it->second] = true;
        first = std::min(first, it->second);
      }
    }
    if (first == n) return;
    SEXP values = R_ExternalPtrProtected(ptr);
    SEXP names = Rf_getAttrib(values, R_NamesSymbol);
    R_xlen_t out = first;
    for (R_xlen_t i = first; i < n; ++i) {
      SEXP key = STRING_ELT(names, i);
      if (removed[i]) {
        positions.erase(view(key));
      } else {
        positions.at(view(key)) = out;
        SET_STRING_ELT(names, out, key);
        SET_VECTOR_ELT(values, out, VECTOR_ELT(values, i));
        ++out;
      }
    }
    for (R_xlen_t i = out; i < n; ++i) {
      SET_STRING_ELT(names, i, R_BlankString);
      SET_VECTOR_ELT(values, i, R_NilValue);
    }
    if (!out) clear(ptr);
  }

  SEXP lookup(SEXP values, SEXP key, SEXP fallback) const {
    const auto it = positions.find(view(key));
    return it == positions.end() ? fallback : VECTOR_ELT(values, it->second);
  }

  void clear(SEXP ptr) {
    positions.clear();
    R_SetExternalPtrProtected(ptr, R_NilValue);
  }
};
