#include <Rcpp.h>
#include <string_view>
#include <variant>
#include "vendor/ankerl/unordered_dense.h"

namespace {
namespace dense = ankerl::unordered_dense;

// Own stored strings, but probe with a view into the caller's UTF-8 vector.
struct StringHash : dense::hash<std::string_view> {
  using is_transparent = void;
};
using Strings = dense::set<std::string, StringHash, std::equal_to<>>;
using Sets = std::variant<Strings, dense::set<int>, dense::set<double>>;
using SetPtr = Rcpp::XPtr<Sets>;

SEXP set_tag() {
  static SEXP tag = Rf_install("recollections.Set");
  return tag;
}

Sets& checked_set(SEXP ptr) {
  if (TYPEOF(ptr) != EXTPTRSXP || R_ExternalPtrTag(ptr) != set_tag() ||
      !R_ExternalPtrAddr(ptr))
    Rcpp::stop("Invalid or expired set pointer");
  return *SetPtr(ptr);
}

template<class T>
constexpr int item_type = std::is_same_v<T, int> ? INTSXP :
                          std::is_same_v<T, double> ? REALSXP : STRSXP;

template<class Set, class F>
void scan(const Set&, SEXP items, F visit) {
  using T = typename Set::key_type;
  if (TYPEOF(items) != item_type<T>) Rcpp::stop("Incorrect set type");
  const auto n = XLENGTH(items);
  if constexpr (std::is_same_v<T, std::string>) {
    for (R_xlen_t i = 0; i < n; ++i) {
      if (i % 65536 == 0) Rcpp::checkUserInterrupt();
      SEXP s = STRING_ELT(items, i);
      visit(std::string_view(CHAR(s), LENGTH(s)), i);
    }
  } else {
    const auto* data = static_cast<const T*>(DATAPTR_RO(items));
    for (R_xlen_t i = 0; i < n; ++i) {
      if (i % 65536 == 0) Rcpp::checkUserInterrupt();
      visit(data[i] == 0 ? T(0) : data[i], i);
    }
  }
}

SetPtr make_set(int type) {
  SetPtr ptr(new Sets(), true, set_tag());
  if (type == INTSXP) ptr->emplace<1>();
  else if (type == REALSXP) ptr->emplace<2>();
  else if (type != STRSXP) Rcpp::stop("Unsupported set type");
  ptr.attr("key_type") = Rf_type2char(type);
  ptr.attr("class") = "Set";
  return ptr;
}

template<class Set>
void insert_items(Set& s, SEXP items) {
  scan(s, items, [&](auto key, R_xlen_t) { s.emplace(key); });
}
} // namespace

// [[Rcpp::export(rng = false)]]
SEXP set_create(SEXP items) {
  auto ptr = make_set(TYPEOF(items));
  std::visit([&](auto& s) { insert_items(s, items); }, *ptr);
  return ptr;
}

// [[Rcpp::export(rng = false)]]
void set_update(SEXP ptr, SEXP items) {
  std::visit([&](auto& s) { insert_items(s, items); }, checked_set(ptr));
}

// [[Rcpp::export(rng = false)]]
void set_delete(SEXP ptr, SEXP items) {
  std::visit([&](auto& s) {
    scan(s, items, [&](auto key, R_xlen_t) { s.erase(key); });
  }, checked_set(ptr));
}

// [[Rcpp::export(rng = false)]]
Rcpp::LogicalVector set_has(SEXP ptr, SEXP items) {
  Rcpp::LogicalVector result(XLENGTH(items));
  std::visit([&](const auto& s) {
    scan(s, items, [&](auto key, R_xlen_t i) { result[i] = s.contains(key); });
  }, checked_set(ptr));
  return result;
}

// [[Rcpp::export(rng = false)]]
void set_clear(SEXP ptr) {
  std::visit([](auto& s) { s.clear(); }, checked_set(ptr));
}

// [[Rcpp::export(rng = false)]]
SEXP set_size(SEXP ptr) {
  auto n = std::visit([](const auto& s) { return s.size(); }, checked_set(ptr));
  return n <= INT_MAX ? Rf_ScalarInteger(static_cast<int>(n)) : Rf_ScalarReal(n);
}

// [[Rcpp::export(rng = false)]]
SEXP set_values(SEXP ptr, int limit = -1) {
  return std::visit([&](const auto& s) -> SEXP {
    using T = typename std::decay_t<decltype(s)>::key_type;
    const auto n = limit < 0 ? s.size() : std::min<size_t>(limit, s.size());
    Rcpp::Vector<item_type<T>> out(n);
    auto it = s.begin();
    for (size_t i = 0; i < n; ++i, ++it) {
      if constexpr (std::is_same_v<T, std::string>)
        SET_STRING_ELT(out, i, Rf_mkCharLenCE(it->data(), it->size(), CE_UTF8));
      else out[i] = *it;
    }
    return out;
  }, checked_set(ptr));
}

// [[Rcpp::export(rng = false)]]
SEXP set_combine(SEXP left, SEXP right, std::string op) {
  const auto& a = checked_set(left);
  const auto& b = checked_set(right);
  if (a.index() != b.index()) Rcpp::stop("Set types must match");
  return std::visit([&](const auto& x) -> SEXP {
    using Set = std::decay_t<decltype(x)>;
    const auto& y = std::get<Set>(b);
    auto result = make_set(item_type<typename Set::key_type>);
    auto& out = std::get<Set>(*result);
    if (op == "|") {
      out = x;
      out.insert(y.begin(), y.end());
    } else {
      const bool intersection = op == "&";
      const bool swap = intersection && x.size() > y.size();
      const auto& source = swap ? y : x;
      const auto& other = swap ? x : y;
      for (const auto& item : source)
        if (other.contains(item) == intersection) out.insert(item);
    }
    return result;
  }, a);
}
