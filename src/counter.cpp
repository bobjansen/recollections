#include <algorithm>
#include "numeric_label.h"
#include <string_view>
#include <variant>
#include <Rcpp.h>
#include "counter_types.h"
#include "counter.h"
#include "numeric_counter.h"

template<class Count>
struct CharacterCounter : NativeCounter<Count> {
  using RankKey = std::string_view;
  using Value = Count;
  using Base = NativeCounter<Count>;

  void update(SEXP items, Weights<Count> weights) {
    Base::update(Rcpp::CharacterVector(items), weights);
  }
  auto at(SEXP keys) const {
    return Base::at(Rcpp::as<std::vector<std::string>>(keys));
  }
  void insert(SEXP key, Count value) { Base::insert(Rcpp::as<std::string>(key), value); }
};

using Counter = std::variant<
    CharacterCounter<int>, CharacterCounter<double>, CharacterCounter<Int64>,
    NumericCounter<int, int>, NumericCounter<int, double>, NumericCounter<int, Int64>,
    NumericCounter<double, int>, NumericCounter<double, double>, NumericCounter<double, Int64>,
    NumericCounter<Int64, int>, NumericCounter<Int64, double>, NumericCounter<Int64, Int64>>;

template<class Count>
static void configure(Counter& counter, const std::string& type) {
  if (type == "character") counter.emplace<CharacterCounter<Count>>();
  else if (type == "integer") counter.emplace<NumericCounter<int, Count>>();
  else if (type == "double") counter.emplace<NumericCounter<double, Count>>();
  else if (type == "integer64") counter.emplace<NumericCounter<Int64, Count>>();
  else Rcpp::stop("Unknown counter key type");
}

using CounterPtr = Rcpp::XPtr<Counter>;

static SEXP counter_tag() {
  static SEXP tag = Rf_install("recollections.WeightedCounter");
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
SEXP counter_create(std::string type, std::string count) {
  CounterPtr ptr(new Counter(), true, counter_tag());
  if (count == "integer") configure<int>(*ptr, type);
  else if (count == "double") configure<double>(*ptr, type);
  else if (count == "integer64") configure<Int64>(*ptr, type);
  else Rcpp::stop("Unknown counter count type");
  ptr.attr("count_type") = count;
  ptr.attr("key_type") = type;
  ptr.attr("class") = "Counter";
  return ptr;
}

// [[Rcpp::export(rng = false)]]
void counter_update(SEXP ptr, SEXP items, SEXP weights) {
  with_counter(ptr, [&](auto& x) {
    using Count = typename std::decay_t<decltype(x)>::Value;
    x.update(items, Weights<Count>(weights, XLENGTH(items)));
  });
}

// [[Rcpp::export(rng = false)]]
std::size_t counter_size(SEXP ptr) {
  return with_counter(ptr, [](const auto& x) { return x.size(); });
}

// [[Rcpp::export(rng = false)]]
SEXP counter_get(SEXP ptr, SEXP keys) {
  return with_counter(ptr, [&](const auto& x) -> SEXP { return x.at(keys); });
}

// [[Rcpp::export(rng = false)]]
void counter_insert(SEXP ptr, SEXP key, SEXP value) {
  with_counter(ptr, [&](auto& x) {
    using Count = typename std::decay_t<decltype(x)>::Value;
    x.insert(key, Weights<Count>(value, 1)[0]);
  });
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

// [[Rcpp::export(rng = false)]]
SEXP counter_values(SEXP ptr) {
  return with_counter(ptr, [](const auto& x) -> SEXP {
    using Count = typename std::decay_t<decltype(x)>::Value;
    auto out = count_vector<Count>(x.size());
    R_xlen_t i = 0;
    x.forEach([&](const auto&, Count count) { write_count(out, i++, count); });
    return out;
  });
}

static SEXP label(Int64 key) { return numeric_label(key); }

static SEXP label(std::string_view key) {
  return Rf_mkCharLenCE(key.data(), key.size(), CE_UTF8);
}

// [[Rcpp::export(rng = false)]]
Rcpp::List counter_list(SEXP ptr) {
  return with_counter(ptr, [](const auto& x) {
    Rcpp::List result(x.size());
    Rcpp::CharacterVector names(x.size());
    R_xlen_t i = 0;
    x.forEach([&](const auto& key, auto count) {
      SET_STRING_ELT(names, i, label(key));
      if constexpr (std::is_same_v<decltype(count), Int64>)
        result[i++] = count_scalar(count);
      else result[i++] = count;
    });
    if (!x.empty()) result.attr("names") = names;
    return result;
  });
}

// [[Rcpp::export(rng = false)]]
SEXP counter_total(SEXP ptr) {
  return with_counter(ptr, [](const auto& x) -> SEXP {
    using Count = typename std::decay_t<decltype(x)>::Value;
    using Total = std::conditional_t<std::is_same_v<Count, Int64>, Int64, double>;
    Total sum = 0;
    x.forEach([&](const auto&, Count n) { sum = add_count<Total>(sum, n); });
    return count_scalar(sum);
  });
}

// [[Rcpp::export(rng = false)]]
SEXP counter_sum64(Rcpp::List terms, bool remove_na) {
  Int64 sum = 0;
  for (SEXP term : terms) {
    const auto n = XLENGTH(term);
    Weights<Int64> data(term, n);
    for (R_xlen_t i = 0; i < n; ++i) {
      const auto x = data[i];
      if (x != INT64_MIN) sum = add_count(sum, x);
      else if (!remove_na) return count_scalar<Int64>(INT64_MIN);
    }
  }
  return count_scalar(sum);
}

template <typename C>
static auto most_common(const C& counter, int k) {
  using Key = typename C::RankKey;
  using Count = typename C::Value;
  if (k < 0) Rcpp::stop("k must be non-negative");
  const auto limit = std::min(counter.size(), static_cast<std::size_t>(k));
  struct Entry {
    Key key;
    Count count;
  };
  auto better = [](const Entry& a, const Entry& b) {
    return a.count == b.count ? a.key < b.key : a.count > b.count;
  };

  // Keep the weakest finalist at the root, including the tie-break on key.
  std::vector<Entry> best;
  best.reserve(limit);
  if (limit) {
    counter.forEach([&](Key key, Count count) {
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

  auto result = count_vector<Count>(limit);
  Rcpp::CharacterVector names(limit);
  for (std::size_t i = 0; i < limit; ++i) {
    SET_STRING_ELT(names, i, label(best[i].key));
    write_count(result, i, best[i].count);
  }
  result.attr("names") = names;
  return result;
}

// [[Rcpp::export(rng = false)]]
SEXP counter_most_common(SEXP ptr, int k) {
  return with_counter(ptr, [k](const auto& x) -> SEXP { return most_common(x, k); });
}
