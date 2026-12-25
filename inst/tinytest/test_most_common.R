library(recollections)

# Ties straddle the cutoff, and arrive in reverse alphabetical order.
x <- counter(c("refund", "login", "crash", "login", NA_character_))
expect_identical(mostCommon(x, 2), c(login = 2L, crash = 1L))
expect_identical(mostCommon(x, 1), c(login = 2L))
expect_identical(mostCommon(x), c(login = 2L, crash = 1L, refund = 1L))
update(x, c("refund", "refund"))
expect_identical(mostCommon(x, 2), c(refund = 3L, login = 2L))
expect_identical(mostCommon(counter(z = -2, a = 0, b = -1)), c(a = 0L, b = -1L, z = -2L))
expect_identical(names(mostCommon(counter(c("\u00e9", "z", "", "a")))),
                 c("", "a", "z", "\u00e9"))
expect_identical(mostCommon(x, 0), setNames(integer(), character()))
expect_identical(mostCommon(counter()), setNames(integer(), character()))
expect_error(mostCommon(x, NA_integer_))
expect_error(mostCommon(x, -1))
expect_error(mostCommon(x, 1.5))
expect_error(mostCommon(dictionary()))
expect_error(mostCommon(unserialize(serialize(x, NULL))))

set.seed(692)
words <- sprintf("term%05d", sample.int(10000L, 50000, replace = TRUE))
x <- counter(words)
ref <- table(words)
counts <- setNames(as.integer(ref), names(ref))
expected <- counts[order(-counts, names(counts), method = "radix")]
for (k in c(1L, 7L, 100L, 10000L)) {
  expect_identical(mostCommon(x, k), head(expected, k))
}
expect_equal(sum(x), length(words))
