#' Count observations with optional weights
#'
#' A single unnamed vector supplies observations. Named arguments initialize
#' individual counts. Numeric matrices are counted across all entries.
#' Missing observations (including NaN) are skipped. Absent keys return zero.
#' Integer keys reject fractional and out-of-range values. Double keys use
#' exact equality. List names are always strings.
#'
#' Updates mutate the counter by reference. Weights are added in input order,
#' including for repeated keys. Negative and zero weights are allowed. A key
#' whose count reaches zero is retained. Invalid weights, incompatible keys and
#' overflow reject the batch before any counts change.
#'
#' Use \code{keys()} and \code{values()} for aligned, typed snapshots.
#' Native pointers are valid only in the current R session. Save these
#' snapshots or \code{toList()} for storage across sessions.
#'
#' For integer64 keys or counts, install the optional package \pkg{bit64}.
#' Pass large numbers as \code{bit64::as.integer64("9007199254740993")} to
#' avoid precision loss. Plain doubles must be whole and smaller in magnitude
#' than 2^53 for conversion to integer64. The most negative signed integer
#' is reserved for NA. Integer64 totals use checked integer64 arithmetic.
#' @param ... Named initial counts or one vector of observations.
#' @param type Optional key type, one of "character", "integer", "double" or
#'   "integer64". Inferred for plain numeric and integer64 observations.
#'   Empty counters, named counts, factors and lists default to character keys.
#' @param count Storage type for counts, "integer" (default), "double" or
#'   "integer64". Only double counters accept fractional weights.
#' @param weights One finite weight per observation, without recycling.
#'   Defaults to one. Even skipped observations require valid weights.
#' @examples
#' pairs <- counter(outer(1:3, 1:3, "+"))
#' pairs[c(2, 4, 6)]
#' x <- counter(c("tea", "tea", "coffee"), weights = c(2, 3, 1))
#' update(x, c("tea", "coffee"), weights = c(-1, 4))
#' values(x)
#' counter(c(1, 1), count = "double", weights = c(0.5, 0.25))
#' if (requireNamespace("bit64", quietly = TRUE)) {
#'   visits <- counter(type = "integer", count = "integer64")
#'   update(visits, c(1L, 1L), weights = c(2^31, 1))
#'   sum(visits)
#' }
#' @return A Counter.
#' @export
counter <- function(..., type = NULL, count = "integer", weights = NULL) {
  dots <- list(...)
  # Preserve numeric named entries that share names with constructor options.
  if (is.numeric(type)) {
    dots$type <- type
    type <- NULL
  }
  if (is.numeric(count)) {
    dots$count <- count
    count <- "integer"
  }
  observations <- length(dots) == 1L && is.null(names(dots))
  if (!observations && !is.null(weights)) {
    dots$weights <- weights
    weights <- NULL
  }
  if (is.null(type)) {
    type <- "character"
    if (observations) {
      x <- dots[[1L]]
      if (inherits(x, "integer64")) type <- "integer64"
      else if (!is.object(x) && typeof(x) %in% c("integer", "double")) type <- typeof(x)
    }
  }
  types <- c("integer", "double", "integer64")
  if (!is.character(type) || length(type) != 1L || !type %in% c("character", types))
    stop("Invalid counter key type")
  if (!is.character(count) || length(count) != 1L || !count %in% types)
    stop("Invalid counter count type")
  if ((type == "integer64" || count == "integer64") && !requireNamespace("bit64", quietly = TRUE))
    stop("Install the bit64 package for integer64 counters")
  result <- counter_create(type, count)
  if (observations) {
    update.Counter(result, dots[[1L]], weights = weights)
  } else if (length(dots)) {
    if (type != "character") stop("Named initial counts require character keys")
    if (is.null(names(dots)) || any(!nzchar(names(dots)))) stop("Initial counts must be named")
    for (i in seq_along(dots)) setValue.Counter(result, names(dots)[i], dots[[i]])
  }
  result
}

counter64 <- function(x) {
  if (inherits(x, "integer64")) return(x)
  if (is.object(x) || !(is.integer(x) || is.double(x) || (is.logical(x) && all(is.na(x)))))
    stop("Expected integer64 or whole numeric data")
  if (is.double(x) && any(abs(x) >= 2^53 | x != trunc(x), na.rm = TRUE))
    stop("Use integer64 for large integers and whole numbers for integer64 data")
  bit64::as.integer64(x)
}

counterWeights <- function(x, weights) {
  type <- attr(x, "count_type")
  if (type == "integer64") {
    weights <- counter64(weights)
  } else {
    weights <- typedAtomic(weights, type)
    if (type == "double" && any(!is.finite(weights))) stop("Weights must be finite")
  }
  if (anyNA(weights)) stop("Missing weights are not allowed")
  weights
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
#' @param items Observations to add.
#' @importFrom stats update
#' @export
update.Counter <- function(object, items, weights = NULL, ...) {
  if (...length()) stop("Unexpected arguments")
  if (identical(attr(object, "key_type"), "character")) {
    items <- enc2utf8(as.character(items))
  }
  if (identical(attr(object, "key_type"), "integer64")) items <- counter64(items)
  if (!is.null(weights)) weights <- counterWeights(object, weights)
  counter_update(object, items, weights)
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
  if (identical(attr(container, "key_type"), "integer64")) key <- counter64(key)
  counter_get(container, key)
}

#' @export
setValue.Counter <- function(container, key, value) {
  if (identical(attr(container, "key_type"), "character")) key <- collectionKeys(key, TRUE)
  if (identical(attr(container, "key_type"), "integer64")) key <- counter64(key)
  if (length(value) != 1L) stop("Expected one count")
  counter_insert(container, key, counterWeights(container, value))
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
values.Counter <- function(container) {
  counter_values(container)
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
  if (any(vapply(values, inherits, logical(1), "integer64"))) {
    if (length(values) == 1L) return(values[[1L]])
    return(counter_sum64(lapply(values, counter64), na.rm))
  }
  do.call(base::sum, c(unname(values), list(na.rm = na.rm)))
}

#' Get the highest counts
#'
#' Returns up to \code{k} entries from a \code{\link{counter}} without
#' changing it. Ties use ascending numeric order for numeric keys and
#' UTF-8 byte order for character keys, independent of locale. Ranking uses a heap of at most \code{k} entries.
#' @param x A Counter.
#' @param k Maximum number of entries to return, a non-negative integer.
#' @return A named vector of the count type in descending order of count.
#' @examples
#' words <- counter(c("pear", "apple", "pear", "plum"))
#' mostCommon(words, 2)
#' update(words, c("plum", "plum"))
#' mostCommon(words, 2)
#' @export
mostCommon <- function(x, k = 10L) {
  counter_most_common(x, scalarInteger(k, 0L))
}
