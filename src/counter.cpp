#include <algorithm>
#include <string_view>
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

// [[Rcpp::export(rng = false)]]
Rcpp::IntegerVector counter_most_common(SEXP ptr, int k) {
  const auto& counter = checked_counter(ptr);
  if (k < 0) Rcpp::stop("k must be non-negative");
  const auto limit = std::min(counter.size(), static_cast<std::size_t>(k));
  struct Entry {
    std::string_view key;
    int count;
  };
  auto better = [](const Entry& a, const Entry& b) {
    return a.count == b.count ? a.key < b.key : a.count > b.count;
  };

  // Keep the weakest finalist at the root, including the tie-break on key.
  std::vector<Entry> best;
  best.reserve(limit);
  if (limit) {
    counter.forEach([&](const std::string& key, int count) {
      Entry candidate{key, count};
      if (best.size() == limit) {
        if (!better(candidate, best.front())) return;
        std::pop_heap(best.begin(), best.end(), better);
        best.pop_back();
      }
      best.push_back(candidate);
      std::push_heap(best.begin(), best.end(), better);
    });
    std::sort_heap(best.begin(), best.end(), better);
  }

  Rcpp::IntegerVector result(limit);
  Rcpp::CharacterVector names(limit);
  for (std::size_t i = 0; i < limit; ++i) {
    const auto key = best[i].key;
    SET_STRING_ELT(names, i, Rf_mkCharLenCE(key.data(), key.size(), CE_UTF8));
    result[i] = best[i].count;
  }
  result.attr("names") = names;
  return result;
}
