library(recollections)
dict <- recollections::dictionary()

expect_equal(
  capture.output(print(dict)),
  "Dictionary<character, list> [0]"
)

# Check the empty method on dictionary ---
expect_true(empty(dict))

# Fill the dictionary with values and check the correct mapping ----
dict['foo'] <- 1L
setValue(dict, 'bar', 2L)
expect_false(empty(dict))
expect_equal(dict['foo'], 1L)
expect_equal(getValue(dict, 'foo'), 1L)
expect_equal(dict['bar'], 2L)
expect_equal(getValue(dict, 'bar'), 2L)

#' Check that the keys are exactly as expected ----
expect_equal(sort(keys(dict)), c('bar', 'foo'))

# Check updating ----
dict['foo'] <- 2L
expect_equal(dict['foo'], 2L)

# Check clearing ----
clear(dict)
expect_true(empty(dict))

# Key type conversion handling ----
dict <- recollections::dictionary()
expect_warning(setValue(dict, 1L, 1L))
expect_equal(dict['1'], 1L)
expect_equal(getValue(dict, '1'), 1L)
expect_warning(dict[1])

# List conversion and storing a data.frame ----
lst <- toList(dict)
expect_equal(lst, list(`1` = 1))
testDf <- data.frame(a = 1:3)
setValue(dict, 'df', testDf)
lst <- toList(dict)
expect_equal(lst$`1`, 1)
expect_equal(lst$df, testDf)

# Map, filter, reduce ----
dict <- recollections::dictionary()
setValue(dict, 'foo', 1L)
dict <- map(dict, function(x) x * 2)
expect_equal(dict['foo'], 2L)

dict <- recollections::dictionary(keys = letters[1:10], values = 1:10)
dict <- map(filter(dict, function(x) x %% 2 == 0), function(x) x * x)
expect_equal(size(dict), 5L)
expect_equal(dict['b'], 4L)
expect_equal(dict['d'], 16L)
expect_equal(dict['f'], 36L)
expect_equal(dict['h'], 64L)
expect_equal(dict['j'], 100L)

expect_equal(dict[c('b', 'd')], list(4L, 16L))

expect_error(dictionary(keys = letters[1:2], values = 1L))
expect_error(dictionary(keys = "a", values = 1:2))
expect_error(dictionary(1L))
expect_error(dict[NA_character_])
d <- dictionary(a = 1L, b = NULL, a = 2L)
expect_identical(d[c("a", "missing", "b", "a")], list(2L, NULL, NULL, 2L))
expect_true("b" %in% keys(d))
expect_identical(d["missing"], NULL)
snapshot <- map(d, function(value) { clear(d); value })
expect_equal(size(snapshot), 2L)
expect_true(empty(d))

expect_identical(size(d), 0L)
expect_identical(keys(d), character())
expect_identical(toList(d), list())
expect_true(empty(map(d, identity)))
expect_true(empty(filter(d, is.null)))
expect_identical(d[character()], NULL)

# Force several capacity changes while retaining R objects and long key strings.
growing <- dictionary(lst = list(a = NULL, b = 1L))
alias <- growing
longKeys <- sprintf("dictionary-key-%05d", seq_len(1000L))
for (i in seq_along(longKeys)) growing[longKeys[i]] <- list(i, i + 1L)
growing["\u732b"] <- data.frame(id = 1:3)
growing[""] <- "empty name"
invisible(gc())
expect_identical(alias[longKeys[1000]], list(1000L, 1001L))
expect_identical(alias["\u732b"], data.frame(id = 1:3))
expect_identical(alias[""], "empty name")
expect_identical(alias[c("b", "a", "missing")], list(1L, NULL, NULL))
expect_identical(size(alias), 1004L)
exported <- toList(alias)
expect_identical(names(exported), keys(alias))
expect_identical(unname(exported), alias[keys(alias)])
alias["b"] <- 42L
expect_identical(exported$b, 1L)
clear(growing)
expect_true(empty(alias))
expect_identical(exported[[longKeys[1]]], list(1L, 2L))
alias["new"] <- 9L
expect_identical(toList(growing), list(new = 9L))

# Callbacks may mutate the source. Iteration must use the original snapshot.
sourceDict <- dictionary(a = 1L, b = 2L)
selected <- filter(sourceDict, function(x) { clear(sourceDict); x > 1 })
expect_identical(toList(selected), list(b = 2L))
expect_true(empty(sourceDict))
expect_error(filter(selected, function(x) c(TRUE, TRUE)))
expect_true(empty(filter(selected, function(x) NA)))
expect_error(map(selected, function(x) stop("callback failed")), pattern = "callback failed")
expired <- unserialize(serialize(selected, NULL))
expect_error(expired["b"], pattern = "Invalid or expired dictionary pointer")
expect_error(size(structure(counter(), class = "Dictionary")), pattern = "Invalid or expired")

# Snapshots follow insertion order and stay independent of later writes.
d <- dictionary(keys = c(3L, 1L, 3L), values = c(1, 2, 4))
expect_identical(length(d), size(d))
expect_identical(values(d), c(4, 2))
expect_identical(capture.output(print(d)),
                 c("Dictionary<integer, double> [2]", "  3 -> 4", "  1 -> 2"))
saved <- values(d)
d[1] <- 9
delete(d, 3)
expect_identical(saved, c(4, 2))
expect_identical(values(d), 9)
clear(d)
expect_identical(length(d), 0L)
expect_identical(values(d), double())

d <- dictionary(a = NULL)
expect_identical(values(d), list(NULL))
d["table"] <- data.frame(id = 1:10)
d["text"] <- strrep("x", 100)
preview <- capture.output(result <- withVisible(print(d)))
expect_identical(result$value, d)
expect_false(result$visible)
expect_identical(preview[2:3], c('  "a" -> NULL', '  "table" -> <data.frame>'))
expect_true(nchar(preview[4]) < 60L)
d <- dictionary(keys = 1:1000, values = 1:1000)
preview <- capture.output(print(d))
expect_identical(length(preview), 7L)
expect_identical(preview[7], "  ... 995 more")
expect_identical(values(d), 1:1000)
