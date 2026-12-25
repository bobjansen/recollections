#' Count observations by character key
#'
#' Named arguments set integer counts. A single unnamed vector supplies
#' observations. Missing observations are skipped. Absent keys return zero.
#' Counts may be negative. Updates mutate the counter by reference.
#' Counters hold a native pointer valid only in the current session.
#' For storage or transfer, save the counts returned by \code{toList()}.
#' @param ... Named integer counts or one vector of observations.
#' @return A Counter.
#' @export
counter <- function(...) {
  dots <- list(...)
  if (length(dots) == 1L && is.null(names(dots))) return(counterFromList(dots[[1L]]))
  if (length(dots) && (is.null(names(dots)) || any(!nzchar(names(dots))))) {
    stop("Initial counts must be named")
  }
  result <- counter_create()
  for (i in seq_along(dots)) setValue.Counter(result, names(dots)[i], dots[[i]])
  result
}

#' Create a counter from observations
#' @param lst Observations coerced to character. Missing strings are skipped.
#' @return A Counter.
#' @export
counterFromList <- function(lst) {
  result <- counter()
  update.Counter(result, lst)
  result
}

#' @rdname counter
#' @param object A Counter.
#' @param items Observations to add. Counts above the integer limit raise an error.
#' @importFrom stats update
#' @export
update.Counter <- function(object, items, ...) {
  if (...length()) stop("Unexpected arguments")
  counter_update(object, enc2utf8(as.character(items)))
  invisible(object)
}

#' @export
size.Counter <- function(container) {
  counter_size(container)
}

#' @export
`[.Counter` <- function(container, key) {
  getValue.Counter(container, key)
}

#' @export
getValue.Counter <- function(container, key, ...) {
  if (...length()) stop("Unexpected arguments")
  counter_get(container, collectionKeys(key))
}

#' @export
setValue.Counter <- function(container, key, value) {
  counter_insert(container, collectionKeys(key, TRUE), scalarInteger(value))
  container
}

#' @export
`[<-.Counter` <- function(container, key, value) {
  setValue.Counter(container, key, value)
}

#' @export
empty.Counter <- function(container) {
  counter_empty(container)
}

#' @export
clear.Counter <- function(container) {
  counter_clear(container)
  invisible(container)
}

#' @export
keys.Counter <- function(container) {
  counter_keys(container)
}

#' @export
print.Counter <- function(x, ...) {
  print("Counter container", ...)
}

#' Convert a Counter to a list
#' @param container The Counter to convert.
#' @return A list.
#' @export
toList.Counter <- function(container) {
  counter_list(container)
}

#' @export
sum.Counter <- function(..., na.rm = FALSE) {
  values <- lapply(list(...), function(x) {
    if (inherits(x, "Counter")) counter_total(x) else x
  })
  do.call(base::sum, c(unname(values), list(na.rm = na.rm)))
}

#' Get the highest counts
#'
#' Returns up to \code{k} entries from a \code{\link{counter}} without
#' changing it. Ties are resolved by ascending UTF-8 byte order, independent
#' of locale. Ranking uses a heap of at most \code{k} entries.
#' @param x A Counter.
#' @param k Maximum number of entries to return, a non-negative integer.
#' @return A named integer vector in descending order of count.
#' @examples
#' words <- counter(c("pear", "apple", "pear", "plum"))
#' mostCommon(words, 2)
#' update(words, c("plum", "plum"))
#' mostCommon(words, 2)
#' @export
mostCommon <- function(x, k = 10L) {
  counter_most_common(x, scalarInteger(k, 0L))
}
