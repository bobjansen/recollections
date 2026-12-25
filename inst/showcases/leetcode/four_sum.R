# https://leetcode.com/problems/4sum-ii/
# Count index tuples satisfying a + b = -(c + d). The Counter stores the
# multiplicity of each left pair sum, including repeated values.
fourSumCount <- function(a, b, c, d) {
  pairs <- recollections::counter(outer(a, b, "+"))
  sum(pairs[-outer(c, d, "+")])
}

run_showcase <- function() {
  # Four ways to make 3 and two ways to make -3.
  fourSumCount(c(1L, 1L), c(2L, 2L), c(-3L, 0L), c(0L, 0L))
}

if (sys.nframe() == 0L) print(run_showcase())
