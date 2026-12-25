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
getValue.Dictionary <- function(container, key, default = NULL, ...) {
  if (...length()) stop("Unexpected arguments")
  dictionary_get(container, collectionKeys(key), default)
}

#' @export
setValue.Dictionary <- function(container, key, value) {
  key <- collectionKeys(key)
  if (length(key) == 1L) {
    dictionary_insert(container, key, value)
  } else {
    assignPairs(container, key, value)
  }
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

assignPairs <- function(container, keys, values) {
  if (length(keys) != length(values)) stop("keys and values must have equal lengths")
  if (!is.list(values)) values <- as.list(values)
  dictionary_assign(container, keys, values)
}

#' @export
hasKey.Dictionary <- function(container, key) {
  dictionary_has(container, collectionKeys(key))
}

#' @export
delete.Dictionary <- function(container, key) {
  dictionary_delete(container, collectionKeys(key))
  invisible(container)
}

#' Update a dictionary by reference
#'
#' Supply another dictionary, a named vector or list, or separate key and
#' value vectors. Pairs are applied in order without recycling. For a single
#' pair, \code{update(d, "a", list(x))} stores \code{x} under \code{"a"}.
#' @param object A dictionary to modify.
#' @param keys Source dictionary, named values, or keys paired with \code{values}.
#' @param values A vector or list with one element per key.
#' @param ... Unused.
#' @return The updated dictionary, invisibly.
#' @examples
#' d <- dictionary()
#' d[c("a", "b")] <- 1:2
#' update(d, c("b", "c"), list(3L, NULL))
#' hasKey(d, c("a", "c", "missing"))
#' getValue(d, c("c", "missing"), default = NA)
#' delete(d, c("a", "b"))
#' @export
update.Dictionary <- function(object, keys, values, ...) {
  if (...length()) stop("Unexpected arguments")
  if (missing(values)) {
    values <- if (inherits(keys, "Dictionary")) dictionary_list(keys) else keys
    keys <- names(values)
    if (is.null(keys)) {
      if (length(values)) stop("Supply named values or both keys and values")
      keys <- character()
    }
  }
  assignPairs(object, collectionKeys(keys), values)
  invisible(object)
}
