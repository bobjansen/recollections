# Run with Rscript --vanilla benchmarks/counter.R against an installed build.
library(recollections)
library(microbenchmark)

compare_counts <- function(x) {
  expected <- table(x)
  counts <- counterFromList(x)
  stopifnot(size(counts) == length(expected),
            identical(counts[names(expected)], as.integer(expected)))
  timings <- microbenchmark(
    counter = counterFromList(x),
    table = table(x),
    times = 31L
  )
  medians <- tapply(timings$time, timings$expr, median) / 1e6
  data.frame(rows = length(x), distinct = length(expected),
             counter_ms = medians[["counter"]], table_ms = medians[["table"]])
}

set.seed(42)
print(do.call(rbind, lapply(list(
  original = sample(sprintf("k%03d", 1:100), 10000, TRUE),
  small = sample(letters, 100, TRUE),
  repeated = rep("same", 10000),
  unique = sprintf("k%05d", 1:10000),
  mixed = sample(c(NA_character_, "", "NA", letters), 100000, TRUE)
), compare_counts)))
