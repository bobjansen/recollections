# R_LIBS=/path/to/installed/build Rscript --vanilla benchmarks/set.R
library(recollections)
library(microbenchmark)

set.seed(42)
ids <- sample.int(10000000L, 100000L)
query <- sample(c(ids, -ids), 10000L, replace = TRUE)
measure <- function(x, q) {
  seen <- set(x)
  stopifnot(identical(sort(values(seen)), sort(unique(x))))
  cat(typeof(x), "membership queries, milliseconds\n")
  print(microbenchmark(
    existing_set = hasKey(seen, q),
    build_and_query = hasKey(set(x), q),
    base = q %in% x,
    check = "identical", times = 31L, unit = "ms"
  ))
}
measure(ids, query)
measure(ids / 8, query / 8)
measure(as.character(ids), as.character(query))
