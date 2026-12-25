library(recollections)

q <- deque(3:4)
alias <- q
expect_identical(pushLeft(q, 1:2), q)
expect_identical(pushRight(q, 5:6), q)
expect_identical(length(q), 6L)
expect_identical(size(alias), 6L)
expect_identical(peekLeft(q, 3), 1:3)
expect_identical(peekRight(q, 3), 6:4)
expect_identical(as.integer(q), 1:6)
expect_identical(as.double(q), as.double(1:6))
expect_identical(as.vector(q), 1:6)
expect_identical(toList(q), as.list(1:6))
expect_identical(popLeft(alias, 2), 1:2)
expect_identical(popRight(q, 2), 6:5)
expect_identical(values(q), 3:4)
expect_identical(popRight(q, NULL), 4:3)
expect_true(empty(alias))
expect_identical(popLeft(q, 0), integer())
expect_identical(popRight(q, NULL), integer())
expect_error(popLeft(q))
expect_error(peekRight(q))
expect_identical(capture.output(print(q)), "Deque<integer> [0]")

q <- deque(1:5, maxlen = 3)
expect_identical(values(q), 3:5)
pushLeft(q, -2:2)
expect_identical(values(q), -2:0)
pushRight(q, 1:2)
expect_identical(values(q), 0:2)
pushLeft(q, -1)
expect_identical(values(q), -1:1)
expect_identical(capture.output(print(q))[1], "Deque<integer> [3/3]")
for (n in list(4, -1, 0.1, NA, Inf, 1:2, "2", TRUE)) expect_error(popLeft(q, n))
expect_error(pushRight(q, c(2, 3.5)))
expect_error(pushLeft(q, 2^31))
expect_error(pushRight(q, factor("1")))
expect_identical(values(q), -1:1)
expect_error(deque(maxlen = 0))
expect_error(deque(maxlen = -2))
expect_error(deque(maxlen = 1.5))
expect_error(deque(type = "complex"))
expect_error(deque(type = NA_character_))
expect_error(deque(1:3, type = "character"))
expect_error(popLeft(unserialize(serialize(q, NULL))))
expect_error(size(structure(counter(), class = "Deque")), pattern = "Invalid")

# A wrapped queue that grows must linearize the two live segments.
q <- deque(1:8)
popLeft(q, 5)
pushRight(q, 9:13)
pushLeft(q, 1:5)
expect_identical(values(q), 1:13)
q <- deque()
pushRight(q, list(NULL, data.frame(x = 1:3), list("nested")))
invisible(gc())
expect_identical(popLeft(q), list(NULL))
expect_identical(popRight(q), list(list("nested")))
expect_identical(values(q), list(data.frame(x = 1:3)))
clear(q)
expect_identical(values(q), list())
q <- deque(type = "double")
pushLeft(q, 1:2)
expect_identical(values(q), c(1, 2))

# Compare mixed batches to a simple vector model after every operation.
set.seed(427)
pools <- list(c(1:5, NA_integer_), c(1.25, 0, Inf, -Inf, NA_real_, NaN),
              c(TRUE, FALSE, NA), c("a", "", "\u732b", NA_character_),
              list(1:2, NULL, data.frame(x = 2L), list(3)))
for (pool in pools) {
  for (limit in list(NULL, 1L, 7L, 21L)) {
    ref <- pool[0]
    q <- deque(ref, maxlen = limit)
    for (i in seq_len(120)) {
      left <- sample(c(TRUE, FALSE), 1)
      if (runif(1) < 0.6) {
        batch <- pool[sample.int(length(pool), sample.int(15, 1) - 1L, TRUE)]
        if (left) {
          pushLeft(q, batch)
          ref <- c(batch, ref)
          if (!is.null(limit)) ref <- head(ref, limit)
        } else {
          pushRight(q, batch)
          ref <- c(ref, batch)
          if (!is.null(limit)) ref <- tail(ref, limit)
        }
      } else {
        n <- sample.int(length(ref) + 1L, 1) - 1L
        expected <- head(if (left) ref else rev(ref), n)
        actual <- if (left) popLeft(q, n) else popRight(q, n)
        stopifnot(identical(actual, expected))
        if (n) ref <- if (left) tail(ref, -n) else head(ref, -n)
      }
      stopifnot(identical(values(q), ref), identical(peekRight(q, NULL), rev(ref)))
    }
    snapshot <- values(q)
    clear(q)
    expect_identical(values(q), pool[0])
    expect_identical(snapshot, ref)
  }
}

if (requireNamespace("bit64", quietly = TRUE)) {
  x <- bit64::as.integer64(c("9007199254740993", "-1", NA, "9223372036854775807"))
  q <- deque(x, maxlen = 4L)
  expect_identical(as.character(values(q)), as.character(x))
  expect_identical(as.character(popRight(q, 2)), as.character(x[4:3]))
  pushLeft(q, 1L)
  expect_identical(as.character(values(q)), c("1", "9007199254740993", "-1"))
  expect_error(pushLeft(q, 0.25))
  expect_error(pushRight(deque(type = "double"), x))
}
