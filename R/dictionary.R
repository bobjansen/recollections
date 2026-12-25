#' Dictionary object
#'
#' A mutable dictionary backed by \code{ankerl::unordered_dense}. Duplicate
#' keys keep the last value and their original position. Keys cannot be missing.
#' Double keys use exact equality. Assignments update all references.
#'
#' Plain vectors supplied as \code{keys} and \code{values} infer their types.
#' Typed lookups return an atomic vector in query order, using a typed NA
#' for absent keys unless a scalar default is supplied to \code{getValue()}.
#' Integer storage accepts whole doubles in range. Double storage accepts
#' integers. Other incompatible inputs are rejected before assignment.
#'
#' Empty dictionaries and named entries default to character keys and list
#' values. In list mode one lookup returns the object itself, multiple lookups
#' return a list and absent keys default to NULL. Use \code{value = "list"}
#' to retain this behavior with atomic input vectors. \code{filter()} preserves
#' both types. \code{map()} keeps the key type and stores arbitrary results
#' in a list. \code{toList()} produces a snapshot with character names.
#' Native pointers are valid only in the current R session.
#'
#' @param ... Named entries. Use \code{lst} for names matching formal arguments.
#' @param lst A named list of entries.
#' @param keys A vector of keys paired with \code{values}.
#' @param values A vector or list of the same length as \code{keys}.
#' @param key Key type, one of "character", "integer", "double".
#' @param value Value type, one of "logical", "integer", "double",
#'   "character", "list".
#' @return A dictionary object.
#' @examples
#' prices <- dictionary(keys = c("tea", "coffee"), values = c(2, 3.5))
#' length(prices)
#' values(prices)
#' prices[c("coffee", "cake", "tea")]
#' ids <- dictionary(key = "integer", value = "character")
#' ids[c(10, 20)] <- c("Alice", "Bob")
#' getValue(ids, c(20, 30), default = "unknown")
#' @export
dictionary <- function(..., lst = NULL, keys = NULL, values = NULL,
                       key = NULL, value = NULL) {
  keyTypes <- c("character", "integer", "double")
  valueTypes <- c(keyTypes, "logical", "list")
  if (!is.null(key) && (!is.character(key) || length(key) != 1L || !key %in% keyTypes))
    stop("Invalid dictionary key type")
  if (!is.null(value) && (!is.character(value) || length(value) != 1L || !value %in% valueTypes))
    stop("Invalid dictionary value type")
  if (!is.null(lst) || (is.null(keys) && is.null(values))) {
    if (!is.null(lst)) {
      if (is.null(names(lst))) stop("List needs to be named")
      values <- lst
    } else {
      values <- list(...)
      if (length(values) && (is.null(names(values)) || any(!nzchar(names(values)))))
        stop("Dictionary entries must be named")
    }
    keys <- names(values)
    if (!length(values)) keys <- vector(if (is.null(key)) "character" else key)
    if (is.null(value)) value <- "list"
  } else if (is.null(keys) || is.null(values)) {
    stop("Supply both keys and values")
  }
  if (is.null(key)) {
    key <- if (!is.object(keys) && typeof(keys) %in% keyTypes) typeof(keys) else "character"
  }
  if (is.null(value)) {
    value <- if (!is.object(values) && typeof(values) %in% valueTypes) typeof(values) else "list"
  }
  dictionary_create(dictionaryKeys(keys, key), dictionaryValues(values, value))
}

dictionaryAtomic <- function(x, type) {
  if (!is.object(x)) {
    if (typeof(x) == type) return(x)
    if (type == "double" && is.integer(x)) return(as.double(x))
    if (type == "integer" && is.double(x)) {
      integers <- suppressWarnings(as.integer(x))
      if (identical(as.double(integers), as.vector(x)))
        return(integers)
    }
    if (is.logical(x) && all(is.na(x))) return(as.vector(x, type))
  }
  stop("Expected ", type, " dictionary data")
}

dictionaryKeys <- function(x, type) {
  if (type == "character") return(collectionKeys(x))
  x <- dictionaryAtomic(x, type)
  if (anyNA(x)) stop("Invalid key")
  x
}

dictionaryValues <- function(x, type) {
  if (type == "list") return(as.list(x))
  if (is.list(x)) {
    return(vapply(x, dictionaryAtomic, vector(type, 1L), type = type, USE.NAMES = FALSE))
  }
  dictionaryAtomic(x, type)
}

#' @export
`[.Dictionary` <- function(container, key) {
  getValue.Dictionary(container, key)
}

#' @export
getValue.Dictionary <- function(container, key, default = NULL, ...) {
  if (...length()) stop("Unexpected arguments")
  key <- dictionaryKeys(key, attr(container, "key_type"))
  type <- attr(container, "value_type")
  if (type == "list") {
    result <- dictionary_get(container, key, list(default))
    if (!length(result)) return(NULL)
    if (length(result) == 1L) return(result[[1L]])
    return(result)
  }
  if (is.null(default)) default <- NA
  dictionary_get(container, key, dictionaryAtomic(default, type))
}

#' @export
setValue.Dictionary <- function(container, key, value) {
  if (length(key) == 1L && attr(container, "value_type") == "list") value <- list(value)
  assignPairs(container, key, value)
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
  k <- dictionary_keys(container)
  v <- dictionary_values(container)
  keep <- vapply(v, function(x) as.logical(fun(x)), logical(1))
  keep[is.na(keep)] <- FALSE
  dictionary_create(k[keep], v[keep])
}

#' @export
keys.Dictionary <- function(container) {
  dictionary_keys(container)
}

#' @export
map.Dictionary <- function(container, fun) {
  k <- dictionary_keys(container)
  dictionary_create(k, lapply(dictionary_values(container), fun))
}

#' @export
values.Dictionary <- function(container) {
  dictionary_values(container)
}

#' @export
length.Dictionary <- function(x) {
  dictionary_size(x)
}

# Avoid invoking arbitrary print methods on objects in list dictionaries.
dictionaryPreview <- function(x) {
  if (is.null(x)) return("NULL")
  if (is.object(x) || !is.atomic(x) || length(x) != 1L)
    return(paste0("<", class(x)[1L], ">"))
  if (!is.character(x)) return(as.character(x))
  if (is.na(x)) return("NA")
  if (nchar(x) > 30L) x <- paste0(substr(x, 1L, 27L), "...")
  encodeString(x, quote = '"')
}

#' @export
print.Dictionary <- function(x, ...) {
  n <- length(x)
  cat(sprintf("Dictionary<%s, %s> [%s]\n", attr(x, "key_type"), attr(x, "value_type"), n))
  if (n) {
    limit <- 5L
    k <- dictionary_keys(x, limit = limit)
    v <- dictionary_values(x, limit = limit)
    for (i in seq_along(k))
      cat("  ", dictionaryPreview(k[[i]]), " -> ", dictionaryPreview(v[[i]]), "\n", sep = "")
    if (n > limit) cat("  ... ", n - limit, " more\n", sep = "")
  }
  invisible(x)
}

#' @export
size.Dictionary <- function(container) {
  dictionary_size(container)
}

#' @export
toList.Dictionary <- function(container) {
  values <- as.list(dictionary_values(container))
  if (length(values)) names(values) <- dictionary_keys(container, TRUE)
  values
}

assignPairs <- function(container, keys, values) {
  if (length(keys) != length(values)) stop("keys and values must have equal lengths")
  dictionary_assign(container, dictionaryKeys(keys, attr(container, "key_type")),
                    dictionaryValues(values, attr(container, "value_type")))
}

#' @export
hasKey.Dictionary <- function(container, key) {
  dictionary_has(container, dictionaryKeys(key, attr(container, "key_type")))
}

#' @export
delete.Dictionary <- function(container, key) {
  dictionary_delete(container, dictionaryKeys(key, attr(container, "key_type")))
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
  if (missing(values) && inherits(keys, "Dictionary")) {
    values <- dictionary_values(keys)
    keys <- dictionary_keys(keys)
  } else if (missing(values)) {
    values <- keys
    keys <- names(values)
    if (is.null(keys)) {
      if (length(values)) stop("Supply named values or both keys and values")
      keys <- character()
    }
  }
  if (length(keys) || length(values)) assignPairs(object, keys, values)
  invisible(object)
}
