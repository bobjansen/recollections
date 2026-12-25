library(recollections)

limits <- c(-2147483647L, 2147483647L)
s <- set(limits)
d <- dictionary(keys = limits, values = limits)
q <- deque(type = "integer")
for (k in as.double(limits)) {
  expect_true(hasKey(s, k))
  expect_identical(d[k], as.integer(k))
  pushRight(q, k)
  expect_identical(popLeft(q), as.integer(k))
}

for (k in list(1 + .Machine$double.eps, 2^31, -(2^31), Inf, -Inf, NaN,
               factor("1"), structure(1, class = "Date"))) {
  expect_error(hasKey(s, k))
  expect_error(d[k])
  expect_error(pushLeft(q, k))
}
expect_true(empty(q))
for (k in list(NA_integer_, NA_real_)) {
  expect_error(hasKey(s, k))
  expect_error(d[k])
  pushLeft(q, k)
  expect_identical(popRight(q), NA_integer_)
}

for (v in list(1L, 1, TRUE, "one")) {
  d <- dictionary(keys = -0.0, values = v)
  expect_identical(d[0L], v)
  expect_identical(d[1], v[NA_integer_])
  expect_identical(getValue(d, 1, default = v), v)
  expect_identical(d[c(0, 1)], c(d[0], d[1]))
}

word <- "caf\u00e9"
latin <- iconv(word, from = "UTF-8", to = "latin1")
if (!is.na(latin)) {
  Encoding(latin) <- "latin1"
  expect_true(hasKey(set(word), latin))
  expect_identical(dictionary(keys = word, values = 1L)[latin], 1L)
  expect_identical(counter(word)[latin], counter(word)[word])
}
