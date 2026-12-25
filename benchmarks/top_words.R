# R_LIBS=/path/to/installed/build Rscript --vanilla benchmarks/top_words.R
library(recollections)
library(microbenchmark)

rank_words <- function(words, counts, k) {
  best <- head(order(-counts, words, method = "radix"), k)
  setNames(counts[best], words[best])
}

via_table <- function(x, k) {
  freq <- table(x)
  rank_words(names(freq), as.integer(freq), k)
}

via_match <- function(x, k) {
  words <- unique(x)
  rank_words(words, tabulate(match(x, words), length(words)), k)
}

measure <- function(vocabulary, k = 10L) {
  # Synthetic search terms, skewed toward common terms. No known vocabulary
  # is passed to the solutions. All return the same named counts, ties included.
  terms <- sprintf("term%06d", seq_len(vocabulary))
  x <- sample(terms, 1e6, replace = TRUE, prob = 1 / seq_along(terms))
  expected <- via_match(x, k)
  stopifnot(identical(expected, via_table(x, k)),
            identical(expected, mostCommon(counter(x), k)))
  times <- microbenchmark(
    table = via_table(x, k),
    match_tabulate = via_match(x, k),
    recollections = mostCommon(counter(x), k),
    times = 11L
  )
  c(distinct = length(unique(x)), tapply(times$time, times$expr, median) / 1e6)
}

set.seed(42)
cat("Median milliseconds for the top 10 of one million tokens\n")
print(t(vapply(c(1000L, 100000L), measure, numeric(4))))
