#' @import methods
#' @importFrom Rcpp evalCpp
#' @useDynLib recollections, .registration=TRUE

.onLoad <- function(libname, pkgname) {
  Rcpp::loadModule('bounded_priority_queue_module', TRUE)
  Rcpp::loadModule('priority_queue_module', TRUE)
  Rcpp::loadModule('sequence_module', TRUE)
  Rcpp::loadModule('string_builder_module', TRUE)
}

scalarInteger <- function(x, minimum = -.Machine$integer.max) {
  if (!is.numeric(x) || length(x) != 1L || !is.finite(x) ||
      x != trunc(x) || x < minimum || x > .Machine$integer.max) {
    stop("Expected a single integer in range")
  }
  as.integer(x)
}

collectionKeys <- function(key, single = FALSE) {
  if (!is.character(key)) {
    warning("Converting key of class '", class(key), "' to 'character'")
    key <- as.character(key)
  }
  if (anyNA(key) || (single && length(key) != 1L)) stop("Invalid key")
  enc2utf8(key)
}

typedAtomic <- function(x, type) {
  if (!is.object(x)) {
    if (typeof(x) == type) return(x)
    if (type == "double" && is.integer(x)) return(as.double(x))
    if (type == "integer" && is.double(x)) {
      # Ordinary R literals like 42 are doubles. Avoid setting up a warning
      # handler when the scalar can be converted exactly.
      if (length(x) == 1L && is.finite(x) && abs(x) <= .Machine$integer.max &&
          x == trunc(x)) return(as.integer(x))
      integers <- suppressWarnings(as.integer(x))
      if (identical(as.double(integers), as.vector(x)))
        return(integers)
    }
    if (is.logical(x) && all(is.na(x))) return(as.vector(x, type))
  }
  stop("Expected ", type, " data")
}

typedKeys <- function(x, type) {
  if (type == "character") return(collectionKeys(x))
  x <- typedAtomic(x, type)
  if (anyNA(x)) stop("Invalid key")
  x
}

# Avoid invoking arbitrary print methods on objects in list dictionaries.
collectionPreview <- function(x) {
  if (is.null(x)) return("NULL")
  if (is.object(x) || !is.atomic(x) || length(x) != 1L)
    return(paste0("<", class(x)[1L], ">"))
  if (!is.character(x)) return(as.character(x))
  if (is.na(x)) return("NA")
  if (nchar(x) > 30L) x <- paste0(substr(x, 1L, 27L), "...")
  encodeString(x, quote = '"')
}

wholeInteger64 <- function(x) {
  if (inherits(x, "integer64")) return(x)
  if (is.object(x) || !(is.integer(x) || is.double(x) || (is.logical(x) && all(is.na(x)))))
    stop("Expected integer64 or whole numeric data")
  if (is.double(x) && any(abs(x) >= 2^53 | x != trunc(x), na.rm = TRUE))
    stop("Use integer64 for large integers and whole numbers for integer64 data")
  bit64::as.integer64(x)
}
