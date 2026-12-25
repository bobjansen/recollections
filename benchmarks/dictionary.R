# R_LIBS=/path/to/installed/build Rscript --vanilla benchmarks/dictionary.R
library(recollections)
library(microbenchmark)

set.seed(42)
measure <- function(n) {
  k <- sprintf("key-%06d", seq_len(n))
  values <- setNames(as.list(seq_len(n)), k)
  d <- dictionary(lst = values)
  e <- list2env(values, parent = emptyenv())
  query <- sample(k)
  key <- query[[1]]
  value <- values[[key]]
  stopifnot(identical(d[query], unname(mget(query, e))),
            identical(toList(d)[k], values), identical(d[key], e[[key]]))
  single <- microbenchmark(
    dict_empty = dictionary(), env_empty = new.env(parent = emptyenv()),
    dict_read = d[key], env_read = e[[key]],
    dict_write = setValue(d, key, value), env_write = e[[key]] <- value,
    times = 1000L
  )
  bulk <- microbenchmark(
    dict_build = dictionary(lst = values), env_build = list2env(values, parent = emptyenv()),
    dict_gather = d[query], env_gather = mget(query, e),
    dict_export = toList(d), env_export = as.list(e),
    times = 31L
  )
  c(tapply(single$time, single$expr, median), tapply(bulk$time, bulk$expr, median)) / 1000
}
cat("Medians in microseconds\n")
print(cbind(n1000 = measure(1000L), n10000 = measure(10000L)))
