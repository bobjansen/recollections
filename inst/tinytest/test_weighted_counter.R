library(recollections)

expect_identical(counter(count = 2L)["count"], 2L)
expect_identical(counter(weights = 4L)["weights"], 4L)
expect_error(counter(count = "logical"))
expect_error(counter(1:2, weights = 1))
expect_error(counter(1:2, weights = c(1, NA)))
expect_error(counter(1:2, weights = c(1, 0.1)))
expect_error(counter(1:2, weights = factor(c("1", "2"))))
expect_error(counter(1:2, count = "double", weights = c(1, Inf)))
expect_error(counter(1:2, count = "integer64x"))

pools <- list(letters[1:4], 1:4, (1:4) / 8)
types <- c("integer", "double")
if (requireNamespace("bit64", quietly = TRUE)) {
  i64 <- bit64::as.integer64
  pools <- c(pools, list(i64(c("9007199254740992", "9007199254740993",
                              "-9223372036854775807", "9223372036854775807"))))
  types <- c(types, "integer64")
}

for (pool in pools) {
  for (type in types) {
    cast <- switch(type, integer = as.integer, double = as.double, integer64 = i64)
    x <- counter(pool[c(1, 2, 1, 3)], count = type, weights = c(2, 3, 5, 0))
    alias <- x
    expect_identical(keys(x), pool[1:3])
    expect_identical(x[pool], cast(c(7, 3, 0, 0)))
    expect_identical(values(x), x[keys(x)])
    before <- values(x)
    update(alias, pool[c(1, 3, 3)], weights = cast(c(-7, 2, 5)))
    update(x, pool[2])
    expect_identical(values(x), cast(c(0, 4, 7)))
    expect_identical(before, cast(c(7, 3, 0)))
    expect_identical(toList(x)[[2]], cast(4))
    expect_identical(unname(mostCommon(x, 2)), cast(c(7, 4)))
    expect_identical(sum(x), if (type == "integer64") cast(11) else 11)
    x[pool[3]] <- cast(-2)
    expect_identical(x[pool[3]], cast(-2))
    expect_error(update(x, pool[1:2], weights = 2L))
    expect_error(update(x, pool[1:2], weights = c(1, NA)))
    expect_error(update(x, pool[1:2], weights = c(1, NaN)))
    expect_identical(values(x), cast(c(0, 4, -2)))
    clear(x)
    expect_identical(values(x), cast(numeric()))
    expect_identical(unname(mostCommon(x)), cast(numeric()))
  }
}

for (pool in pools) {
  x <- counter(pool[1:2], weights = c(1, -.Machine$integer.max))
  expect_error(update(x, pool[c(1, 4, 2)], weights = c(1, 1, -1)))
  expect_identical(values(x), c(1L, -.Machine$integer.max))
  x <- counter(pool[1], count = "double", weights = .Machine$double.xmax)
  expect_error(update(x, pool[c(2, 1)], weights = c(2, .Machine$double.xmax)))
  expect_identical(values(x), .Machine$double.xmax)
}

x <- counter(c(1, NA, 1, NaN, 2), count = "double", weights = c(1.25, 4, 0.5, 3, -0.5))
expect_identical(values(x), c(1.75, -0.5))
expect_identical(sum(x), 1.25)
expect_identical(mostCommon(x), c("1" = 1.75, "2" = -0.5))
expect_identical(toList(x), list("1" = 1.75, "2" = -0.5))
expect_identical(values(counter(tea = 0.5, count = "double")), 0.5)
expect_identical(values(counter(1:2, weights = c(1, 2))), 1:2)
expect_identical(values(counter(c("a", NA, "a"), weights = c(1, 5, 3))), 4L)

if (requireNamespace("bit64", quietly = TRUE)) {
  high <- i64("9007199254740993")
  max64 <- i64("9223372036854775807")
  min64 <- i64("-9223372036854775807")
  na64 <- i64(NA_integer_)
  x <- counter(type = "integer64", count = "integer64")
  update(x, c(high, na64, high), weights = c(high, high, i64(1)))
  expect_identical(keys(x), high)
  expect_identical(sum(x), i64("9007199254740994"))
  expect_identical(sum(x, 1L, NA, na.rm = TRUE), i64("9007199254740995"))
  expect_identical(sum(x, NA), na64)
  expect_identical(names(mostCommon(x)), "9007199254740993")
  expect_identical(names(toList(x)), "9007199254740993")
  expect_error(update(x, 2^53))
  expect_error(update(x, 1.5))
  expect_error(x[na64])
  expect_error(x[high] <- 1.5)
  expect_error(x[high] <- 2^53)
  expect_error(x[high] <- na64)
  expect_error(counter(1:2, weights = i64(1:2), count = "double"))
  for (pool in pools) {
    x <- counter(pool[1], count = "integer64", weights = max64)
    expect_error(update(x, pool[c(2, 1)]), pattern = "overflow")
    expect_identical(values(x), max64)
    expect_error(sum(x, 1L), pattern = "overflow")
    x[pool[2]] <- 1L
    expect_error(sum(x), pattern = "overflow")
    x[pool[1]] <- min64
    expect_error(update(x, pool[c(2, 1)], weights = i64(c(1, -1))))
    expect_identical(values(x), c(min64, i64(1)))
  }
}
