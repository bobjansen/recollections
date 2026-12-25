#' @import methods
#' @importFrom Rcpp evalCpp
#' @useDynLib recollections, .registration=TRUE

.onLoad <- function(libname, pkgname) {
  Rcpp::loadModule('bounded_priority_queue_module', TRUE)
  Rcpp::loadModule('dictionary_module', TRUE)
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
