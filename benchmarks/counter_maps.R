# Run in a separate R process for each installed backend:
# R_LIBS=/path/to/library Rscript --vanilla benchmarks/counter_maps.R
library(recollections)
library(microbenchmark)

set.seed(42)
samples <- list(
  repeated = sample(sprintf("k%03d", 1:100), 10000, TRUE),
  distinct = sprintf("k%05d", 1:10000),
  mixed = sample(c(NA_character_, "", "NA", letters), 100000, TRUE),
  long = rep(sprintf("project/component/customer/%05d", 1:1000), 10)
)

measure <- function(x) {
  expected <- table(x)
  obj <- counterFromList(x)
  keys <- names(expected)
  check <- function(n) {
    stopifnot(size(obj) == length(keys),
              identical(obj[keys], as.integer(expected) * n))
  }
  check(1L)
  queries <- sample(keys, 10000, TRUE)
  stopifnot(identical(obj[queries], as.integer(expected)[match(queries, keys)]))
  # Repeated updates touch existing keys, and all samples use the same batch.
  runs <- microbenchmark(
    build = counterFromList(x),
    update = update(obj, x),
    read = obj[queries],
    times = 31L
  )
  check(32L)
  tapply(runs$time, runs$expr, median) / 1e6
}
result <- t(vapply(samples, measure, numeric(3)))
args <- commandArgs(trailingOnly = TRUE)
if (length(args)) {
  write.csv(result, args[1])
} else {
  cat("Medians in milliseconds\n")
  print(result)
}
