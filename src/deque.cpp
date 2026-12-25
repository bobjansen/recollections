#include <Rcpp.h>
#include <algorithm>
#include <cstring>

namespace {
// Copy contiguous runs. Use R's write barrier for objects and strings, and
// preserve the raw bits of doubles (including bit64 payloads) in both directions.
void copy_run(SEXP dst, R_xlen_t to, SEXP src, R_xlen_t from, R_xlen_t n, bool reverse) {
  if (!n) return;
  const int type = TYPEOF(dst);
  if (type == VECSXP || type == STRSXP) {
    for (R_xlen_t i = 0; i < n; ++i) {
      auto j = reverse ? from + n - 1 - i : from + i;
      if (type == VECSXP) SET_VECTOR_ELT(dst, to + i, VECTOR_ELT(src, j));
      else SET_STRING_ELT(dst, to + i, STRING_ELT(src, j));
    }
  } else {
    // A compact R sequence may be much larger than the retained window.
    if (!reverse && !DATAPTR_OR_NULL(src)) {
      for (R_xlen_t i = 0; i < n; ++i) {
        if (type == INTSXP) INTEGER(dst)[to + i] = INTEGER_ELT(src, from + i);
        else if (type == REALSXP) REAL(dst)[to + i] = REAL_ELT(src, from + i);
        else LOGICAL(dst)[to + i] = LOGICAL_ELT(src, from + i);
      }
      return;
    }
    const size_t width = type == REALSXP ? sizeof(double) : sizeof(int);
    void* data;
    if (type == REALSXP) data = REAL(dst);
    else if (type == INTSXP) data = INTEGER(dst);
    else data = LOGICAL(dst);
    auto* out = static_cast<unsigned char*>(data) + to * width;
    auto* in = static_cast<const unsigned char*>(DATAPTR_RO(src)) + from * width;
    if (!reverse) std::memcpy(out, in, n * width);
    else for (R_xlen_t i = 0; i < n; ++i)
      std::memcpy(out + i * width, in + (n - 1 - i) * width, width);
  }
}

// The external pointer roots a private R vector. Logical position i is
// (head + i) modulo capacity, so each batch spans at most two runs.
struct Deque {
  R_xlen_t head = 0;
  R_xlen_t size = 0;
  R_xlen_t limit;
  bool integer64;

  void read(SEXP buffer, SEXP out, R_xlen_t n, bool right) const {
    if (!n) return;
    const auto capacity = XLENGTH(buffer);
    const auto start = right ? (head + size - n) % capacity : head;
    const auto first = std::min(n, capacity - start);
    copy_run(out, right ? n - first : 0, buffer, start, first, right);
    copy_run(out, right ? 0 : first, buffer, 0, n - first, right);
  }

  void discard(SEXP buffer, R_xlen_t n, bool right) {
    if (!n) return;
    const auto capacity = XLENGTH(buffer);
    const auto start = right ? head + size - n : head;
    // Release references promptly, even if the buffer won't grow again.
    if (TYPEOF(buffer) == VECSXP || TYPEOF(buffer) == STRSXP) {
      for (R_xlen_t i = 0; i < n; ++i) {
        const auto j = (start + i) % capacity;
        if (TYPEOF(buffer) == VECSXP) SET_VECTOR_ELT(buffer, j, R_NilValue);
        else SET_STRING_ELT(buffer, j, R_BlankString);
      }
    }
    if (!right) head = (head + n) % capacity;
    size -= n;
  }

  void push(SEXP ptr, SEXP input, bool left) {
    SEXP buffer = R_ExternalPtrProtected(ptr);
    if (TYPEOF(input) != TYPEOF(buffer) || Rf_inherits(input, "integer64") != integer64)
      Rcpp::stop("Incorrect deque type");
    const auto len = XLENGTH(input);
    if (!len) return;
    if (limit == R_XLEN_T_MAX && len > limit - size)
      Rcpp::stop("Deque exceeds R vector length limit");
    const auto n = std::min(len, limit);
    const auto keep = std::min(size, limit - n);
    R_xlen_t capacity = XLENGTH(buffer);
    if (keep + n > capacity) {
      capacity = std::min(limit, std::max({keep + n, capacity * 2, R_xlen_t(8)}));
      Rcpp::Shield<SEXP> grown(Rf_allocVector(TYPEOF(buffer), capacity));
      read(buffer, grown, size, false);
      R_SetExternalPtrProtected(ptr, grown);
      buffer = grown;
      head = 0;
    }
    discard(buffer, size - keep, left);
    if (left) head = (head + capacity - n) % capacity;
    const auto start = left ? head : (head + size) % capacity;
    const auto first = std::min(n, capacity - start);
    const auto from = left ? 0 : len - n;
    copy_run(buffer, start, input, from, first, false);
    copy_run(buffer, 0, input, from + first, n - first, false);
    size += n;
  }
};

SEXP deque_tag() {
  static SEXP tag = Rf_install("recollections.Deque");
  return tag;
}

Deque& checked_deque(SEXP ptr) {
  if (TYPEOF(ptr) != EXTPTRSXP || R_ExternalPtrTag(ptr) != deque_tag() ||
      !R_ExternalPtrAddr(ptr))
    Rcpp::stop("Invalid or expired deque pointer");
  return *static_cast<Deque*>(R_ExternalPtrAddr(ptr));
}
} // namespace

// [[Rcpp::export(rng = false)]]
SEXP deque_create(SEXP items, int maxlen) {
  const int type = TYPEOF(items);
  if (type != LGLSXP && type != INTSXP && type != REALSXP && type != STRSXP && type != VECSXP)
    Rcpp::stop("Unsupported deque type");
  if (maxlen < 0) Rcpp::stop("Invalid deque capacity");
  const bool wide = Rf_inherits(items, "integer64");
  Rcpp::XPtr<Deque> ptr(new Deque{0, 0, maxlen ? maxlen : R_XLEN_T_MAX, wide}, true, deque_tag());
  ptr.attr("class") = "Deque";
  ptr.attr("value_type") = wide ? "integer64" : Rf_type2char(type);
  if (maxlen) ptr.attr("maxlen") = maxlen;
  R_SetExternalPtrProtected(ptr, Rf_allocVector(type, 0));
  ptr->push(ptr, items, false);
  return ptr;
}

// [[Rcpp::export(rng = false)]]
void deque_push(SEXP ptr, SEXP items, bool left) {
  checked_deque(ptr).push(ptr, items, left);
}

// [[Rcpp::export(rng = false)]]
SEXP deque_read(SEXP ptr, SEXP count, bool right, bool remove) {
  auto& q = checked_deque(ptr);
  R_xlen_t n = q.size;
  if (!Rf_isNull(count)) {
    if (Rf_isObject(count) || XLENGTH(count) != 1 ||
        (TYPEOF(count) != INTSXP && TYPEOF(count) != REALSXP))
      Rcpp::stop("Expected a non-negative integer count");
    double requested = Rf_asReal(count);
    if (!std::isfinite(requested) || requested < 0 || requested != std::trunc(requested))
      Rcpp::stop("Expected a non-negative integer count");
    if (requested > q.size) Rcpp::stop("Not enough items in deque");
    n = static_cast<R_xlen_t>(requested);
  }
  SEXP buffer = R_ExternalPtrProtected(ptr);
  Rcpp::Shield<SEXP> result(Rf_allocVector(TYPEOF(buffer), n));
  if (q.integer64) Rf_setAttrib(result, R_ClassSymbol, Rf_mkString("integer64"));
  q.read(buffer, result, n, right);
  if (remove) q.discard(buffer, n, right);
  return result;
}

// [[Rcpp::export(rng = false)]]
SEXP deque_size(SEXP ptr) {
  auto n = checked_deque(ptr).size;
  return n <= INT_MAX ? Rf_ScalarInteger(n) : Rf_ScalarReal(n);
}

// [[Rcpp::export(rng = false)]]
void deque_clear(SEXP ptr) {
  auto& q = checked_deque(ptr);
  R_SetExternalPtrProtected(ptr, Rf_allocVector(TYPEOF(R_ExternalPtrProtected(ptr)), 0));
  q.head = q.size = 0;
}
