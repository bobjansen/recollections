# From the repository root, Rscript --vanilla benchmarks/deque.R
library(Rcpp)
library(microbenchmark)
sourceCpp("benchmarks/deque_bindings.cpp")

# Each run enqueues n integers, then drains them in FIFO order.
indexed <- function(x) {
  buffer <- out <- integer(length(x))
  for (i in seq_along(x)) buffer[i] <- x[i]
  for (i in seq_along(x)) out[i] <- buffer[i]
  out
}
module <- function(x) {
  q <- new(ProbeFIFO)
  out <- integer(length(x))
  for (v in x) q$append(v)
  for (i in seq_along(out)) out[i] <- q$take()
  out
}
pointer <- function(x) {
  q <- probe_new()
  out <- integer(length(x))
  for (v in x) probe_append(q, v)
  for (i in seq_along(out)) out[i] <- probe_take(q)
  out
}

set.seed(42)
x <- sample.int(10000L)
report <- function(runs) print(summary(runs, unit = "ms")[c("expr", "median")])
report(microbenchmark(indexed(x), module(x), pointer(x), probe_native(x),
                      check = "identical", times = 7L))

library(recollections)
scalar <- function(x) {
  q <- deque(type = "integer")
  out <- integer(length(x))
  for (v in x) pushRight(q, v)
  for (i in seq_along(out)) out[i] <- popLeft(q)
  out
}
bulk <- function(x) {
  q <- deque(type = "integer")
  pushRight(q, x)
  popLeft(q, length(x))
}
report(microbenchmark(indexed(x), scalar(x), bulk(x), probe_native(x),
                      check = "identical", times = 11L))

# Same rolling window, 1,000 batches. Exclude generation for both methods.
batches <- replicate(1000L, sample.int(100000L, 1000L), simplify = FALSE)
capacity <- 10000L
base_window <- function() {
  window <- integer()
  for (items in batches) window <- tail(c(window, items), capacity)
  window
}
# Specialize the indexed R buffer for fixed-size, aligned batches.
# The final batch ends exactly at the window boundary.
indexed_window <- function() {
  window <- integer(capacity)
  start <- 1L
  for (items in batches) {
    end <- start + length(items) - 1L
    window[start:end] <- items
    start <- if (end == capacity) 1L else end + 1L
  }
  window
}
deque_window <- function() {
  window <- deque(type = "integer", maxlen = capacity)
  for (items in batches) pushRight(window, items)
  values(window)
}
stopifnot(identical(deque_window(), tail(unlist(batches), capacity)))
report(microbenchmark(base_window(), indexed_window(), deque_window(), check = "identical", times = 11L))
