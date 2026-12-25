# R_LIBS=/path/to/installed/build Rscript --vanilla benchmarks/four_sum.R
library(recollections)
library(microbenchmark)

fourSumCount <- function(a, b, c, d) {
  pairs <- counter(outer(a, b, "+"))
  sum(pairs[-outer(c, d, "+")])
}

via_strings <- function(a, b, c, d) {
  pairs <- counterFromList(outer(a, b, "+"))
  sum(pairs[as.character(-outer(c, d, "+"))])
}

via_match <- function(a, b, c, d) {
  left <- outer(a, b, "+")
  distinct <- unique(as.vector(left))
  freq <- tabulate(match(left, distinct))
  sum(freq[match(-outer(c, d, "+"), distinct, nomatch = 0L)])
}

# Index counts by the first occurrence of each sum. No unique() pass.
via_first <- function(a, b, c, d) {
  left <- outer(a, b, "+")
  freq <- tabulate(match(left, left))
  sum(freq[match(-outer(c, d, "+"), left, nomatch = 0L)])
}

# Only practical for compact integer ranges. Widen before multiplying.
via_dense <- function(a, b, c, d) {
  left <- outer(a, b, "+")
  right <- -outer(c, d, "+")
  shift <- 1L - min(left, right)
  bins <- max(left, right) + shift
  sum(as.double(tabulate(left + shift, bins)) * tabulate(right + shift, bins))
}

# Verify multiplicities independently on small inputs.
set.seed(454)
for (i in seq_len(100)) {
  args <- replicate(4, sample(-3:3, sample.int(7, 1), TRUE), simplify = FALSE)
  expected <- sum(rowSums(do.call(expand.grid, args)) == 0)
  for (f in list(fourSumCount, via_strings, via_match, via_first, via_dense)) {
    stopifnot(do.call(f, args) == expected)
  }
}

measure <- function(x, dense = FALSE) {
  a <- x[[1]]; b <- x[[2]]; c <- x[[3]]; d <- x[[4]]
  methods <- list(typed = quote(fourSumCount(a, b, c, d)),
                  strings = quote(via_strings(a, b, c, d)),
                  match = quote(via_match(a, b, c, d)),
                  first = quote(via_first(a, b, c, d)))
  if (dense) methods$dense <- quote(via_dense(a, b, c, d))
  answer <- fourSumCount(a, b, c, d)
  cat("Distinct sums:", length(unique(as.vector(outer(a, b, "+")))),
      " Matching tuples:", answer, "\n")
  runs <- microbenchmark(list = methods, check = "equal", times = 7L)
  print(summary(runs, unit = "ms")[c("expr", "median")])
}

set.seed(454)
compact <- replicate(4, sample(-1000:1000, 1000, TRUE), simplify = FALSE)
wide <- replicate(4, sample.int(200000001L, 1000, TRUE) - 100000001L, simplify = FALSE)
measure(compact, dense = TRUE)
measure(wide)
# Binary fractions are exactly representable, so all methods can agree.
measure(lapply(compact, function(x) x / 8))
