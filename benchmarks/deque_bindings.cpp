#include <Rcpp.h>
#include <deque>

// Identical integer FIFO for both R bindings, without package-level validation.
class ProbeFIFO {
  std::deque<int> data;
public:
  void append(int x) { data.push_back(x); }
  int take() {
    if (data.empty()) Rcpp::stop("Empty queue");
    int x = data.front();
    data.pop_front();
    return x;
  }
};

RCPP_MODULE(fifo_probe) {
  Rcpp::class_<ProbeFIFO>("ProbeFIFO")
    .constructor()
    .method("append", &ProbeFIFO::append)
    .method("take", &ProbeFIFO::take);
}

// [[Rcpp::export(rng = false)]]
SEXP probe_new() {
  return Rcpp::XPtr<ProbeFIFO>(new ProbeFIFO(), true);
}

// [[Rcpp::export(rng = false)]]
void probe_append(SEXP p, int x) {
  Rcpp::XPtr<ProbeFIFO>(p)->append(x);
}

// [[Rcpp::export(rng = false)]]
int probe_take(SEXP p) {
  return Rcpp::XPtr<ProbeFIFO>(p)->take();
}

// [[Rcpp::export(rng = false)]]
Rcpp::IntegerVector probe_native(Rcpp::IntegerVector x) {
  ProbeFIFO q;
  for (int value : x) q.append(value);
  Rcpp::IntegerVector result(x.size());
  for (int& value : result) value = q.take();
  return result;
}
