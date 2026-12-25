#include "dictionary.h"

using DictionaryPtr = Rcpp::XPtr<Dictionary>;

static SEXP dictionary_tag() {
  static SEXP tag = Rf_install("recollections.Dictionary");
  return tag;
}

static Dictionary& checked_dictionary(SEXP ptr) {
  if (TYPEOF(ptr) != EXTPTRSXP || R_ExternalPtrTag(ptr) != dictionary_tag() ||
      !R_ExternalPtrAddr(ptr))
    Rcpp::stop("Invalid or expired dictionary pointer");
  return *DictionaryPtr(ptr);
}

// [[Rcpp::export(rng = false)]]
SEXP dictionary_create(Rcpp::CharacterVector keys, Rcpp::List values) {
  DictionaryPtr ptr(new Dictionary(), true, dictionary_tag());
  ptr.attr("class") = "Dictionary";
  ptr->assign(ptr, keys, values);
  return ptr;
}

// [[Rcpp::export(rng = false)]]
void dictionary_insert(SEXP ptr, Rcpp::CharacterVector key, SEXP value) {
  if (key.size() != 1) Rcpp::stop("Expected one key");
  checked_dictionary(ptr).insert(ptr, STRING_ELT(key, 0), value);
}

// [[Rcpp::export(rng = false)]]
void dictionary_assign(SEXP ptr, Rcpp::CharacterVector keys, Rcpp::List values) {
  checked_dictionary(ptr).assign(ptr, keys, values);
}

// [[Rcpp::export(rng = false)]]
Rcpp::LogicalVector dictionary_has(SEXP ptr, Rcpp::CharacterVector keys) {
  const auto& dict = checked_dictionary(ptr);
  Rcpp::LogicalVector found(keys.size());
  for (R_xlen_t i = 0; i < keys.size(); ++i) {
    found[i] = dict.contains(STRING_ELT(keys, i));
  }
  return found;
}

// [[Rcpp::export(rng = false)]]
void dictionary_delete(SEXP ptr, Rcpp::CharacterVector keys) {
  checked_dictionary(ptr).erase(ptr, keys);
}

// [[Rcpp::export(rng = false)]]
SEXP dictionary_get(SEXP ptr, Rcpp::CharacterVector keys, SEXP fallback) {
  const auto& dict = checked_dictionary(ptr);
  SEXP values = R_ExternalPtrProtected(ptr);
  const auto n = keys.size();
  if (!n) return R_NilValue;
  if (n == 1) return dict.lookup(values, STRING_ELT(keys, 0), fallback);
  Rcpp::List result(n);
  for (R_xlen_t i = 0; i < n; ++i) {
    SET_VECTOR_ELT(result, i, dict.lookup(values, STRING_ELT(keys, i), fallback));
  }
  return result;
}

// [[Rcpp::export(rng = false)]]
SEXP dictionary_size(SEXP ptr) {
  const auto n = checked_dictionary(ptr).size();
  return n <= INT_MAX ? Rf_ScalarInteger(static_cast<int>(n)) : Rf_ScalarReal(n);
}

// [[Rcpp::export(rng = false)]]
void dictionary_clear(SEXP ptr) {
  checked_dictionary(ptr).clear(ptr);
}

// [[Rcpp::export(rng = false)]]
Rcpp::CharacterVector dictionary_keys(SEXP ptr) {
  const auto n = checked_dictionary(ptr).size();
  Rcpp::CharacterVector result(n);
  if (n) {
    SEXP names = Rf_getAttrib(R_ExternalPtrProtected(ptr), R_NamesSymbol);
    for (R_xlen_t i = 0; i < n; ++i) SET_STRING_ELT(result, i, STRING_ELT(names, i));
  }
  return result;
}

// [[Rcpp::export(rng = false)]]
Rcpp::List dictionary_list(SEXP ptr) {
  const auto n = checked_dictionary(ptr).size();
  Rcpp::List result(n);
  SEXP values = R_ExternalPtrProtected(ptr);
  for (R_xlen_t i = 0; i < n; ++i) SET_VECTOR_ELT(result, i, VECTOR_ELT(values, i));
  if (n) result.attr("names") = dictionary_keys(ptr);
  return result;
}
