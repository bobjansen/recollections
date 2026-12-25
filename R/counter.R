#' Count observations by character key
#'
#' Named arguments set integer counts. A single unnamed vector supplies
#' observations. Missing observations are skipped. Absent keys return zero.
#' Counts may be negative. Updates mutate the counter by reference.
#' @param ... Named integer counts or one vector of observations.
#' @return A Counter.
#' @export
counter <- function(...) {
  dots <- list(...)
  if (length(dots) == 1L && is.null(names(dots))) return(counterFromList(dots[[1L]]))
  if (length(dots) && (is.null(names(dots)) || any(!nzchar(names(dots))))) {
    stop("Initial counts must be named")
  }
  result <- structure(list(container = new(NativeCounter)), class = 'Counter')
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
  object$container$update(enc2utf8(as.character(items)))
  invisible(object)
}

#' @export
size.Counter <- function(container) {
  container$container$size()
}

#' @export
`[.Counter` <- function(container, key) {
  getValue.Counter(container, key)
}

#' @export
getValue.Counter <- function(container, key) {
  container$container$at(collectionKeys(key))
}

#' @export
setValue.Counter <- function(container, key, value) {
  container$container$insert(collectionKeys(key, TRUE), scalarInteger(value))
  container
}

#' @export
`[<-.Counter` <- function(container, key, value) {
  setValue.Counter(container, key, value)
}

#' @export
empty.Counter <- function(container) {
  container$container$empty()
}

#' @export
clear.Counter <- function(container) {
  container$container$clear()
  invisible(container)
}

#' @export
keys.Counter <- function(container) {
  container$container$keys()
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
  container$container$list()
}

#' @export
sum.Counter <- function(..., na.rm = FALSE) {
  values <- lapply(list(...), function(x) {
    if (inherits(x, "Counter")) x$container$total() else x
  })
  do.call(base::sum, c(unname(values), list(na.rm = na.rm)))
}
