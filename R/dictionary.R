#' Dictionary object
#'
#' A mutable dictionary backed by \code{ankerl::unordered_dense}.
#' Assignments update all references to the dictionary. Duplicate keys keep
#' the last value. Save \code{toList(x)} for storage across R sessions.
#'
#' @param ... Argument value pairs to put in the dictionary.
#' @param lst A list to put into the dictionary.
#' @param keys Keys to put into a dictionary. Needs to have the same length as
#' \code{values}.
#' @param values Values to put into a dictionary. Needs to have the same length
#' as \code{keys}.
#'
#' @return A dictionary object.
#'
#' @export
dictionary <- function(..., lst = NULL, keys = NULL, values = NULL) {
  if (!is.null(lst)) {
    if (is.null(names(lst))) stop("List needs to be named")
    return(dictionary_create(collectionKeys(names(lst)), lst))
  }
  if (!is.null(keys) || !is.null(values)) {
    if (is.null(keys) || is.null(values)) stop("Supply both keys and values")
    return(dictionary_create(collectionKeys(keys), values))
  }
  dots <- list(...)
  if (!length(dots)) return(dictionary_create(character(), dots))
  if (is.null(names(dots)) || any(!nzchar(names(dots)))) {
    stop("Dictionary entries must be named")
  }
  dictionary_create(collectionKeys(names(dots)), dots)
}

#' @export
`[.Dictionary` <- function(container, key) {
  getValue.Dictionary(container, key)
}

#' @export
getValue.Dictionary <- function(container, key) {
  dictionary_get(container, collectionKeys(key))
}

#' @export
setValue.Dictionary <- function(container, key, value) {
  dictionary_insert(container, collectionKeys(key, TRUE), value)
  container
}

#' @export
`[<-.Dictionary` <- function(container, key, value) {
  setValue.Dictionary(container, key, value)
}

#' @export
empty.Dictionary <- function(container) {
  dictionary_size(container) == 0L
}

#' @export
clear.Dictionary <- function(container) {
  dictionary_clear(container)
  invisible(container)
}

#' @export
filter.Dictionary <- function(container, fun) {
  snapshot <- dictionary_list(container)
  if (!length(snapshot)) return(dictionary())
  keep <- vapply(snapshot, function(x) as.logical(fun(x)), logical(1))
  keep[is.na(keep)] <- FALSE
  dictionary_create(names(snapshot)[keep], snapshot[keep])
}

#' @export
keys.Dictionary <- function(container) {
  dictionary_keys(container)
}

#' @export
map.Dictionary <- function(container, fun) {
  snapshot <- dictionary_list(container)
  if (!length(snapshot)) return(dictionary())
  dictionary_create(names(snapshot), lapply(snapshot, fun))
}

#' @export
print.Dictionary <- function(x, ...) {
  print("Dictionary container", ...)
}

#' @export
size.Dictionary <- function(container) {
  dictionary_size(container)
}

#' @export
toList.Dictionary <- function(container) {
  dictionary_list(container)
}
