# Rscript --vanilla benchmarks/orders.R
library(recollections)
library(microbenchmark)

set.seed(42)
menu <- sprintf("item-%03d", 1:100)
batches <- replicate(100, sample(menu, 10000, replace = TRUE), simplify = FALSE)

with_counter <- function() {
  sold <- counter()
  for (order in batches) update(sold, order)
  sold[menu]
}

with_table <- function() {
  sold <- integer(length(menu))
  for (order in batches) sold <- sold + as.integer(table(factor(order, levels = menu)))
  sold
}

with_tabulate <- function() {
  sold <- integer(length(menu))
  for (order in batches) sold <- sold + tabulate(match(order, menu), length(menu))
  sold
}

# Inputs are generated outside the timer. Every order is a known menu item.
expected <- with_table()
stopifnot(identical(expected, with_counter()), identical(expected, with_tabulate()),
          sum(expected) == 1e6)
timings <- microbenchmark(counter = with_counter(), table = with_table(),
                          tabulate = with_tabulate(), times = 21L)
print(summary(timings, unit = "ms")[c("expr", "median")])
