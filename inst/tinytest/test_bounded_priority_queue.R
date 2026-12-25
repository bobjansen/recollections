library(recollections)
bpq <- recollections::boundedPriorityQueue(4L)

expect_equal(
  capture.output(print(bpq)),
  "[1] \"Bounded Priority Queue container\""
)

# Check the empty method on priority queue ---
expect_true(empty(bpq))

setValue(bpq, 2L, 'second')
expect_false(empty(bpq))
setValue(bpq, 1L, 'first')
expect_false(empty(bpq))

setValue(bpq, 3L, 'third')
expect_false(empty(bpq))

expect_equal(topAndPop(bpq), 'third')
expect_equal(topAndPop(bpq), 'second')

#' Check clearing ----
expect_false(empty(bpq))
clear(bpq)
expect_true(empty(bpq))

bpq <- recollections::boundedPriorityQueue(2L, `1` = 'f', `2` = 's', `3` = 't')
expect_equal(size(bpq), 2L)
expect_equal(toList(bpq), list(`2` = 's', `3` = 't'))
expect_equal(topAndPop(bpq), 't')
expect_equal(topAndPop(bpq), 's')
expect_true(empty(bpq))

expect_error(boundedPriorityQueue(0))
expect_error(boundedPriorityQueue(1.5))
expect_error(boundedPriorityQueue(2, "unnamed"))
q <- boundedPriorityQueue(1, `5` = "best", `1` = "worse")
expect_equal(top(q), "best")
q <- boundedPriorityQueue(2, `3` = "first", `3` = "second", `3` = "third")
expect_equal(length(toList(q)), 2L)
expect_equal(topAndPop(q), "first")
expect_equal(topAndPop(q), "second")
set.seed(42)
for (k in c(1L, 5L, 25L)) {
  x <- sample(-10:10, 100, TRUE)
  q <- boundedPriorityQueue(k)
  for (i in seq_along(x)) setValue(q, x[i], i)
  expect_identical(replicate(k, topAndPop(q)), head(order(-x, seq_along(x)), k))
}
