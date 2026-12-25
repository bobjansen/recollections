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

# Compare equivalent overwrites of an existing dictionary.
k <- sprintf("item-%06d", 1:10000)
v <- sample.int(length(k))
d <- dictionary(keys = k, values = v)
scalar_write <- function() {
  for (i in seq_along(k)) setValue(d, k[i], v[i])
}
bulk_write <- function() d[k] <- v
bulk_write()
stopifnot(identical(d[k], v), all(hasKey(d, k)))
print(microbenchmark(scalar_write(), bulk_write(), hasKey(d, k),
                     times = 15L, unit = "ms"))

# Repeated batch queries against an existing integer-to-double price table.
set.seed(42)
ids <- sample.int(1000000L, 100000L)
prices <- runif(length(ids))
query <- sample(c(ids, -1L), 100000L, replace = TRUE)
query[1] <- -1L
typed <- dictionary(keys = ids, values = prices)
boxed <- dictionary(keys = ids, values = prices, value = "list")
print(microbenchmark(
  typed = typed[query],
  boxed = unlist(getValue(boxed, query, default = NA_real_), use.names = FALSE),
  base = prices[match(query, ids)],
  check = "identical", times = 31L, unit = "ms"
))
