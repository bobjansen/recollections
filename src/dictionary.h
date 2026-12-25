#pragma once

#include <Rcpp.h>
#include <string_view>
#include <variant>
#include <vector>
#include "vendor/ankerl/unordered_dense.h"

// Keep insertion order in two parallel R vectors rooted by the external
// pointer. Character keys in the index borrow the immutable CHARSXP bytes.
template<class Key>
class Dictionary {
  ankerl::unordered_dense::map<Key, R_xlen_t> positions;
  int valueType;
  static constexpr int keyType = std::is_same_v<Key, int> ? INTSXP :
                                 std::is_same_v<Key, double> ? REALSXP : STRSXP;

  static Key keyAt(SEXP x, R_xlen_t i) {
    if constexpr (keyType == STRSXP) {
      SEXP s = STRING_ELT(x, i);
      return {CHAR(s), static_cast<size_t>(LENGTH(s))};
    } else if constexpr (keyType == INTSXP) {
      return INTEGER_ELT(x, i);
    } else {
      double key = REAL_ELT(x, i);
      return key == 0 ? 0 : key;
    }
  }

  static void copy(SEXP dst, R_xlen_t i, SEXP src, R_xlen_t j) {
    switch (TYPEOF(dst)) {
    case INTSXP: SET_INTEGER_ELT(dst, i, INTEGER_ELT(src, j)); break;
    case REALSXP: SET_REAL_ELT(dst, i, REAL_ELT(src, j)); break;
    case LGLSXP: SET_LOGICAL_ELT(dst, i, LOGICAL_ELT(src, j)); break;
    case STRSXP: SET_STRING_ELT(dst, i, STRING_ELT(src, j)); break;
    case VECSXP: SET_VECTOR_ELT(dst, i, VECTOR_ELT(src, j)); break;
    }
  }

  static SEXP prefix(SEXP src, int type, R_xlen_t n, R_xlen_t capacity) {
    Rcpp::Shield<SEXP> out(Rf_allocVector(type, capacity));
    for (R_xlen_t i = 0; i < n; ++i) copy(out, i, src, i);
    return out;
  }

  void resize(SEXP ptr, R_xlen_t capacity) {
    Rcpp::List data(2);
    SET_VECTOR_ELT(data, 0, prefix(keys(ptr), keyType, size(), capacity));
    SET_VECTOR_ELT(data, 1, prefix(values(ptr), valueType, size(), capacity));
    R_SetExternalPtrProtected(ptr, data);
  }

  static SEXP keys(SEXP ptr) { return VECTOR_ELT(R_ExternalPtrProtected(ptr), 0); }
  static SEXP values(SEXP ptr) { return VECTOR_ELT(R_ExternalPtrProtected(ptr), 1); }

  static void checkKeys(SEXP input) {
    if (TYPEOF(input) != keyType) Rcpp::stop("Incorrect dictionary key type");
  }

public:
  explicit Dictionary(int type) : valueType(type) {}
  R_xlen_t size() const { return positions.size(); }

  SEXP snapshot(SEXP ptr, bool getKeys, int limit) const {
    const auto n = limit < 0 ? size() : std::min<R_xlen_t>(size(), limit);
    return getKeys ? prefix(keys(ptr), keyType, n, n) :
                     prefix(values(ptr), valueType, n, n);
  }

  void assign(SEXP ptr, SEXP input, SEXP items) {
    checkKeys(input);
    if (TYPEOF(items) != valueType) Rcpp::stop("Incorrect dictionary value type");
    const auto n = XLENGTH(input);
    if (n != XLENGTH(items)) Rcpp::stop("keys and values must have equal lengths");
    if (!size() && n) {
      positions.reserve(n);
      resize(ptr, std::max<R_xlen_t>(8, n));
    }
    SEXP k = keys(ptr), v = values(ptr);
    for (R_xlen_t i = 0; i < n; ++i) {
      if (i % 65536 == 0) Rcpp::checkUserInterrupt();
      const auto key = keyAt(input, i);
      if (size() == XLENGTH(k)) {
        const auto it = positions.find(key);
        if (it != positions.end()) {
          copy(v, it->second, items, i);
          continue;
        }
        resize(ptr, size() * 2);
        k = keys(ptr);
        v = values(ptr);
      }
      const auto entry = positions.try_emplace(key, size());
      const auto j = entry.first->second;
      if (entry.second) copy(k, j, input, i);
      copy(v, j, items, i);
    }
  }

  SEXP lookup(SEXP ptr, SEXP input, SEXP fallback, bool membership) const {
    checkKeys(input);
    if (!membership && (TYPEOF(fallback) != valueType || XLENGTH(fallback) != 1))
      Rcpp::stop("Expected one default of the dictionary value type");
    const auto n = XLENGTH(input);
    Rcpp::Shield<SEXP> out(Rf_allocVector(membership ? LGLSXP : valueType, n));
    SEXP v = values(ptr);
    for (R_xlen_t i = 0; i < n; ++i) {
      const auto it = positions.find(keyAt(input, i));
      if (membership) SET_LOGICAL_ELT(out, i, it != positions.end());
      else if (it == positions.end()) copy(out, i, fallback, 0);
      else copy(out, i, v, it->second);
    }
    return out;
  }

  void erase(SEXP ptr, SEXP input) {
    checkKeys(input);
    const auto n = size();
    if (!n || !XLENGTH(input)) return;
    std::vector<bool> removed(n);
    R_xlen_t first = n;
    for (R_xlen_t i = 0; i < XLENGTH(input); ++i) {
      const auto it = positions.find(keyAt(input, i));
      if (it != positions.end()) {
        removed[it->second] = true;
        first = std::min(first, it->second);
      }
    }
    if (first == n) return;
    SEXP k = keys(ptr), v = values(ptr);
    R_xlen_t out = first;
    for (R_xlen_t i = first; i < n; ++i) {
      const auto key = keyAt(k, i);
      if (removed[i]) positions.erase(key);
      else {
        positions.at(key) = out;
        copy(k, out, k, i);
        copy(v, out, v, i);
        ++out;
      }
    }
    for (R_xlen_t i = out; i < n; ++i) {
      if constexpr (keyType == STRSXP) SET_STRING_ELT(k, i, R_BlankString);
      if (valueType == VECSXP) SET_VECTOR_ELT(v, i, R_NilValue);
      if (valueType == STRSXP) SET_STRING_ELT(v, i, R_BlankString);
    }
    if (!out) clear(ptr);
  }

  void clear(SEXP ptr) {
    positions.clear();
    resize(ptr, 0);
  }
};
