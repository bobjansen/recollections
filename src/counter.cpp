#include <Rcpp.h>
#include "counter.h"

using CounterPtr = Rcpp::XPtr<NativeCounter>;

static SEXP counter_tag() {
  static SEXP tag = Rf_install("recollections.NativeCounter");
  return tag;
}

static NativeCounter& checked_counter(SEXP ptr) {
  if (TYPEOF(ptr) != EXTPTRSXP || R_ExternalPtrTag(ptr) != counter_tag() ||
      !R_ExternalPtrAddr(ptr))
    Rcpp::stop("Invalid or expired counter pointer");
  return *CounterPtr(ptr);
}

// [[Rcpp::export(rng = false)]]
SEXP counter_create() {
  CounterPtr ptr(new NativeCounter(), true, counter_tag());
  ptr.attr("class") = "Counter";
  return ptr;
}

// [[Rcpp::export(rng = false)]]
void counter_update(SEXP ptr, Rcpp::CharacterVector items) {
  checked_counter(ptr).update(items);
}

// [[Rcpp::export(rng = false)]]
std::size_t counter_size(SEXP ptr) {
  return checked_counter(ptr).size();
}

// [[Rcpp::export(rng = false)]]
Rcpp::IntegerVector counter_get(SEXP ptr, const std::vector<std::string>& keys) {
  return checked_counter(ptr).at(keys);
}

// [[Rcpp::export(rng = false)]]
void counter_insert(SEXP ptr, std::string key, int value) {
  checked_counter(ptr).insert(key, value);
}

// [[Rcpp::export(rng = false)]]
void counter_clear(SEXP ptr) {
  checked_counter(ptr).clear();
}

// [[Rcpp::export(rng = false)]]
bool counter_empty(SEXP ptr) {
  return checked_counter(ptr).empty();
}

// [[Rcpp::export(rng = false)]]
Rcpp::CharacterVector counter_keys(SEXP ptr) {
  return checked_counter(ptr).keys();
}

// [[Rcpp::export(rng = false)]]
Rcpp::List counter_list(SEXP ptr) {
  return checked_counter(ptr).list();
}

// [[Rcpp::export(rng = false)]]
double counter_total(SEXP ptr) {
  return checked_counter(ptr).total();
}
