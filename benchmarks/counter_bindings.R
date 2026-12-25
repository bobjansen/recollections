# Use R_LIBS to select the installed build, e.g. before and after the
# XPtr migration. Run with Rscript --vanilla benchmarks/counter_bindings.R.
library(recollections)
library(microbenchmark)

set.seed(42)
x <- sample(sprintf("k%03d", 1:100), 10000, TRUE)
obj <- counter(a = 1L)
cat("Counter representation:", typeof(obj), "\n")
operations <- microbenchmark(
  create = counter(),
  size = size(obj),
  get = obj["a"],
  set = setValue(obj, "a", 1L),
  increment = update(obj, "a"),
  times = 1000L
)
cat("Operation medians (microseconds)\n")
print(summary(operations, unit = "us")[c("expr", "median")])

# Keep input and total work fixed. Time only the update loop, with a fresh
# counter per sample. Validate every result outside the timed interval.
expected <- table(x)
measure_chunks <- function(chunk_size) {
  chunks <- split(x, (seq_along(x) - 1L) %/% chunk_size)
  times <- replicate(11L, {
    counts <- counter()
    start <- microbenchmark::get_nanotime()
    for (chunk in chunks) update(counts, chunk)
    elapsed <- microbenchmark::get_nanotime() - start
    stopifnot(size(counts) == length(expected),
              identical(counts[names(expected)], as.integer(expected)))
    elapsed
  })
  data.frame(chunk_size, calls = length(chunks), median_ms = median(times) / 1e6)
}
print(do.call(rbind, lapply(c(1L, 10L, 100L, 1000L, 10000L), measure_chunks)))
