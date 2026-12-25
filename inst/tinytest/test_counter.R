library(recollections)
countingDictionary <- recollections::counter()

expect_equal(
  capture.output(print(countingDictionary)),
  "[1] \"Counter container\""
)

# Check the empty method on counterionary ---
expect_true(empty(countingDictionary))

countingDictionary['foo'] = 1L
expect_false(empty(countingDictionary))
setValue(countingDictionary, 'bar', 2L)
expect_false(empty(countingDictionary))
expect_equal(countingDictionary['foo'], 1L)
expect_equal(getValue(countingDictionary, 'foo'), 1L)
expect_equal(countingDictionary['bar'], 2L)
expect_equal(getValue(countingDictionary, 'bar'), 2L)

expect_equal(sum(countingDictionary), 3L)

#' Check clearing ----
clear(countingDictionary)
expect_true(empty(countingDictionary))

set.seed(42)
observations <- sample(c(letters, NA_character_, "NA", ""), 10000, TRUE)
expected <- table(observations)
counts <- counterFromList(observations)
expect_identical(counts[names(expected)], as.integer(expected))
expect_equal(size(counts), length(expected))
expect_identical(counts[c("missing", "a", "missing")], c(0L, counts["a"], 0L))
expect_identical(counts[character()], integer())
expect_equal(sum(counts), sum(expected))
expect_identical(toList(counts)[match(names(expected), names(toList(counts)))], setNames(as.list(as.integer(expected)), names(expected)))
pieces <- counter(observations[1:5000])
update(pieces, observations[5001:10000])
expect_identical(pieces[names(expected)], counts[names(expected)])
expect_equal(sum(pieces, 5L, NA, na.rm = TRUE), sum(expected) + 5)
expect_true(empty(counterFromList(character())))
expect_equal(counterFromList(list("x", "x"))["x"], 2L)
overflow <- counter(x = .Machine$integer.max - 1L)
expect_error(update(overflow, c("y", "x", "x")))
expect_equal(overflow[c("x", "y")], c(.Machine$integer.max - 1L, 0L))
expect_error(counter(x = 1.5))
expect_error(counter(x = NA_integer_))
expect_error(counts[NA_character_])
unicode <- c("\u00e9", "\u732b", "\u00e9")
expect_identical(counter(unicode)[unicode], c(2L, 1L, 2L))

# Exercise repeated keys across map growth, cache collisions and updates.
many <- sprintf("item-%05d", seq_len(5000L))
batch <- c(many, rev(many), many[1:100], NA_character_)
growing <- counter(batch)
update(growing, rev(batch))
expect_identical(growing[many], c(rep(6L, 100), rep(4L, 4900)))
expect_equal(size(growing), length(many))
expect_identical(counter(as.character(1:1000))[c("1", "1000")], c(1L, 1L))
