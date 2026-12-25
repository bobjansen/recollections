#' Count observations by character, integer or double key
#'
#' Named arguments set integer counts. A single unnamed vector supplies
#' observations. Numeric matrices are counted across all entries. Missing
#' observations (including numeric NaN) are skipped. Absent keys return zero.
#' Numeric counters accept plain integers and doubles. Integer counters reject
#' fractional and out-of-range keys. Double keys use exact equality.
#' Use \code{keys()} to get the original key type. List names are always strings.
#' Counts may be negative. Updates mutate the counter by reference.
#' Counters hold a native pointer valid only in the current session.
#' For storage or transfer, save the counts returned by \code{toList()}.
#' @param ... Named integer counts or one vector of observations.
#' @param type Optional key type: \code{"character"}, \code{"integer"} or
#'   \code{"double"}. Inferred for plain integer and double observations.
#'   Empty counters, named counts, factors and lists default to character keys.
#'   Use \code{type = "character"} to convert numeric observations to strings.
#' @examples
#' pairs <- counter(outer(1:3, 1:3, "+"))
#' pairs[c(2, 4, 6)]
#' x <- counter(type = "double")
#' update(x, c(0.5, 0.5, 2))
#' keys(x)
#' @return A Counter.
#' @export
counter <- function(..., type = NULL) {
  dots <- list(...)
  # Preserve named initial counts such as counter(type = 2L).
  if (is.numeric(type)) {
    dots$type <- type
    type <- NULL
  }
  observations <- length(dots) == 1L && is.null(names(dots))
  if (is.null(type)) {
    type <- "character"
    if (observations && !is.object(dots[[1L]]) &&
        typeof(dots[[1L]]) %in% c("integer", "double")) {
      type <- typeof(dots[[1L]])
    }
  } else if (!is.character(type) || length(type) != 1L ||
             !type %in% c("character", "integer", "double")) {
    stop("type must be character, integer or double")
  }
  result <- counter_create(type)
  if (observations) {
    update.Counter(result, dots[[1L]])
  } else if (length(dots)) {
    if (type != "character") stop("Named initial counts require character keys")
    if (is.null(names(dots)) || any(!nzchar(names(dots)))) stop("Initial counts must be named")
    for (i in seq_along(dots)) setValue.Counter(result, names(dots)[i], dots[[i]])
  }
  result
}

#' Create a counter from observations
#' @param lst Observations coerced to character. Missing strings are skipped.
#' @return A Counter.
#' @export
counterFromList <- function(lst) {
  counter(lst, type = "character")
}

#' @rdname counter
#' @param object A Counter.
#' @param items Observations to add. Counts above the integer limit raise an error.
#' @importFrom stats update
#' @export
update.Counter <- function(object, items, ...) {
  if (...length()) stop("Unexpected arguments")
  if (identical(attr(object, "key_type"), "character")) {
    items <- enc2utf8(as.character(items))
  }
  counter_update(object, items)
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
  if (identical(attr(container, "key_type"), "character")) key <- collectionKeys(key)
  counter_get(container, key)
}

#' @export
setValue.Counter <- function(container, key, value) {
  if (identical(attr(container, "key_type"), "character")) key <- collectionKeys(key, TRUE)
  counter_insert(container, key, scalarInteger(value))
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
#' changing it. Ties use ascending numeric order for numeric keys and
#' UTF-8 byte order for character keys, independent of locale. Ranking uses a heap of at most \code{k} entries.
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
