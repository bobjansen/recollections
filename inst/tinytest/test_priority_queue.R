library(recollections)
pq <- recollections::priorityQueue()

expect_equal(
  capture.output(print(pq)),
  "[1] \"Priority Queue container\""
)

# Check the empty method on priority queue ---
expect_true(empty(pq))

push(pq, 2L)
expect_false(empty(pq))
push(pq, 1L)
expect_false(empty(pq))

push(pq, 3L)
expect_false(empty(pq))

expect_equal(topAndPop(pq), 3L)
expect_equal(topAndPop(pq), 2L)

#' Check clearing ----
expect_false(empty(pq))
clear(pq)
expect_true(empty(pq))

pq <- priorityQueue(1, 3, 2, 3)
expect_identical(toList(pq), list(3L, 3L, 2L, 1L))
expect_equal(size(pq), 4L)
expect_equal(topAndPop(pq), 3L)
expect_error(push(pq, NA_integer_))
expect_error(push(pq, 1.5))
expect_error(pop(priorityQueue()))
