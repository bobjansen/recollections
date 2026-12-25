#include <algorithm>
#include <charconv>
#include <string_view>
#include <variant>
#include <Rcpp.h>
#include "counter.h"
#include "numeric_counter.h"

struct CharacterCounter : NativeCounter {
  using RankKey = std::string_view;

  void update(SEXP items) { NativeCounter::update(Rcpp::CharacterVector(items)); }
  Rcpp::IntegerVector at(SEXP keys) const {
    return NativeCounter::at(Rcpp::as<std::vector<std::string>>(keys));
  }
  void insert(SEXP key, int value) { NativeCounter::insert(Rcpp::as<std::string>(key), value); }
};

using Counter = std::variant<CharacterCounter, NumericCounter<int>, NumericCounter<double>>;
using CounterPtr = Rcpp::XPtr<Counter>;

static SEXP counter_tag() {
  static SEXP tag = Rf_install("recollections.TypedCounter");
  return tag;
}

template <typename F>
static auto with_counter(SEXP ptr, F action) {
  if (TYPEOF(ptr) != EXTPTRSXP || R_ExternalPtrTag(ptr) != counter_tag() ||
      !R_ExternalPtrAddr(ptr))
    Rcpp::stop("Invalid or expired counter pointer");
  return std::visit(action, *CounterPtr(ptr));
}

// [[Rcpp::export(rng = false)]]
SEXP counter_create(std::string type) {
  CounterPtr ptr(new Counter(), true, counter_tag());
  if (type == "integer") ptr->emplace<NumericCounter<int>>();
  else if (type == "double") ptr->emplace<NumericCounter<double>>();
  else if (type != "character") Rcpp::stop("Unknown counter type");
  ptr.attr("key_type") = type;
  ptr.attr("class") = "Counter";
  return ptr;
}

// [[Rcpp::export(rng = false)]]
void counter_update(SEXP ptr, SEXP items) {
  with_counter(ptr, [&](auto& x) { x.update(items); });
}

// [[Rcpp::export(rng = false)]]
std::size_t counter_size(SEXP ptr) {
  return with_counter(ptr, [](const auto& x) { return x.size(); });
}

// [[Rcpp::export(rng = false)]]
Rcpp::IntegerVector counter_get(SEXP ptr, SEXP keys) {
  return with_counter(ptr, [&](const auto& x) { return x.at(keys); });
}

// [[Rcpp::export(rng = false)]]
void counter_insert(SEXP ptr, SEXP key, int value) {
  with_counter(ptr, [&](auto& x) { x.insert(key, value); });
}

// [[Rcpp::export(rng = false)]]
void counter_clear(SEXP ptr) {
  with_counter(ptr, [](auto& x) { x.clear(); });
}

// [[Rcpp::export(rng = false)]]
bool counter_empty(SEXP ptr) {
  return with_counter(ptr, [](const auto& x) { return x.empty(); });
}

// [[Rcpp::export(rng = false)]]
SEXP counter_keys(SEXP ptr) {
  return with_counter(ptr, [](const auto& x) -> SEXP { return x.keys(); });
}

static SEXP label(std::string_view key) {
  return Rf_mkCharLenCE(key.data(), key.size(), CE_UTF8);
}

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

// [[Rcpp::export(rng = false)]]
Rcpp::List counter_list(SEXP ptr) {
  return with_counter(ptr, [](const auto& x) {
    Rcpp::List result(x.size());
    Rcpp::CharacterVector names(x.size());
    R_xlen_t i = 0;
    x.forEach([&](const auto& key, int count) {
      SET_STRING_ELT(names, i, label(key));
      result[i++] = count;
    });
    if (!x.empty()) result.attr("names") = names;
    return result;
  });
}

// [[Rcpp::export(rng = false)]]
double counter_total(SEXP ptr) {
  return with_counter(ptr, [](const auto& x) { return x.total(); });
}

template <typename C>
static Rcpp::IntegerVector most_common(const C& counter, int k) {
  using Key = typename C::RankKey;
  if (k < 0) Rcpp::stop("k must be non-negative");
  const auto limit = std::min(counter.size(), static_cast<std::size_t>(k));
  struct Entry {
    Key key;
    int count;
  };
  auto better = [](const Entry& a, const Entry& b) {
    return a.count == b.count ? a.key < b.key : a.count > b.count;
  };

  // Keep the weakest finalist at the root, including the tie-break on key.
  std::vector<Entry> best;
  best.reserve(limit);
  if (limit) {
    counter.forEach([&](Key key, int count) {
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
    SET_STRING_ELT(names, i, label(best[i].key));
    result[i] = best[i].count;
  }
  result.attr("names") = names;
  return result;
}

// [[Rcpp::export(rng = false)]]
Rcpp::IntegerVector counter_most_common(SEXP ptr, int k) {
  return with_counter(ptr, [k](const auto& x) { return most_common(x, k); });
}
