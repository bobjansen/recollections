#include "dictionary.h"
#include "numeric_label.h"

using Dictionaries = std::variant<Dictionary<std::string_view>, Dictionary<int>, Dictionary<double>>;
using DictionaryPtr = Rcpp::XPtr<Dictionaries>;

static SEXP dictionary_tag() {
  static SEXP tag = Rf_install("recollections.TypedDictionary");
  return tag;
}

template<class F>
static auto with_dictionary(SEXP ptr, F action) {
  if (TYPEOF(ptr) != EXTPTRSXP || R_ExternalPtrTag(ptr) != dictionary_tag() ||
      !R_ExternalPtrAddr(ptr))
    Rcpp::stop("Invalid or expired dictionary pointer");
  return std::visit(action, *DictionaryPtr(ptr));
}

// [[Rcpp::export(rng = false)]]
SEXP dictionary_create(SEXP keys, SEXP values) {
  const int type = TYPEOF(values);
  if (type != LGLSXP && type != INTSXP && type != REALSXP && type != STRSXP && type != VECSXP)
    Rcpp::stop("Unsupported dictionary value type");
  DictionaryPtr ptr(new Dictionaries(std::in_place_index<0>, type), true, dictionary_tag());
  if (TYPEOF(keys) == INTSXP) ptr->emplace<1>(type);
  if (TYPEOF(keys) == REALSXP) ptr->emplace<2>(type);
  ptr.attr("class") = "Dictionary";
  ptr.attr("key_type") = Rf_type2char(TYPEOF(keys));
  ptr.attr("value_type") = Rf_type2char(type);
  R_SetExternalPtrProtected(ptr, Rcpp::List(2));
  std::visit([&](auto& d) { d.assign(ptr, keys, values); }, *ptr);
  return ptr;
}

// [[Rcpp::export(rng = false)]]
void dictionary_assign(SEXP ptr, SEXP keys, SEXP values) {
  with_dictionary(ptr, [&](auto& d) { d.assign(ptr, keys, values); });
}

// [[Rcpp::export(rng = false)]]
SEXP dictionary_has(SEXP ptr, SEXP keys) {
  return with_dictionary(ptr, [&](const auto& d) { return d.lookup(ptr, keys, R_NilValue, true); });
}

// [[Rcpp::export(rng = false)]]
void dictionary_delete(SEXP ptr, SEXP keys) {
  with_dictionary(ptr, [&](auto& d) { d.erase(ptr, keys); });
}

// [[Rcpp::export(rng = false)]]
SEXP dictionary_get(SEXP ptr, SEXP keys, SEXP fallback) {
  return with_dictionary(ptr, [&](const auto& d) { return d.lookup(ptr, keys, fallback, false); });
}

// [[Rcpp::export(rng = false)]]
SEXP dictionary_size(SEXP ptr) {
  const auto n = with_dictionary(ptr, [](const auto& d) { return d.size(); });
  return n <= INT_MAX ? Rf_ScalarInteger(static_cast<int>(n)) : Rf_ScalarReal(n);
}

// [[Rcpp::export(rng = false)]]
void dictionary_clear(SEXP ptr) {
  with_dictionary(ptr, [&](auto& d) { d.clear(ptr); });
}

// [[Rcpp::export(rng = false)]]
SEXP dictionary_keys(SEXP ptr, bool labels = false, int limit = -1) {
  Rcpp::Shield<SEXP> keys(with_dictionary(ptr, [&](const auto& d) { return d.snapshot(ptr, true, limit); }));
  if (!labels || TYPEOF(keys) == STRSXP) return keys;
  Rcpp::CharacterVector result(XLENGTH(keys));
  for (R_xlen_t i = 0; i < XLENGTH(keys); ++i) {
    SET_STRING_ELT(result, i, TYPEOF(keys) == INTSXP ?
      label(INTEGER_ELT(keys, i)) : label(REAL_ELT(keys, i)));
  }
  return result;
}

// [[Rcpp::export(rng = false)]]
SEXP dictionary_values(SEXP ptr, int limit = -1) {
  return with_dictionary(ptr, [&](const auto& d) { return d.snapshot(ptr, false, limit); });
}
