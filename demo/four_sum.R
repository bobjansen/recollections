library(recollections)

# LeetCode 454. Count index tuples satisfying a + b = -(c + d).
fourSumCount <- function(a, b, c, d) {
  pairs <- counter(outer(a, b, "+"))
  sum(pairs[-outer(c, d, "+")])
}

# Four ways to make 3, two ways to make -3.
stopifnot(fourSumCount(c(1L, 1L), c(2L, 2L), c(-3L, 0L), c(0L, 0L)) == 8)

set.seed(454)
vectors <- replicate(4, sample(-1000:1000, 1000, TRUE), simplify = FALSE)
elapsed <- system.time(matches <- do.call(fourSumCount, vectors))
cat("Possible tuples:", format(prod(lengths(vectors)), scientific = FALSE, big.mark = ","), "\n")
cat("Matching tuples:", format(matches, scientific = FALSE, big.mark = ","), "\n")
cat("Elapsed seconds:", elapsed[["elapsed"]], "\n")
