#' Bounded Priority Queue object
#'
#' Retains the largest priorities. Earlier entries win ties.
#'
#' @param size Size of the queue. If not given, the size of the arguments is
#' used.
#' @param ... Values named by integer priority.
#'
#' @export
boundedPriorityQueue <- function(size = NULL, ...) {
  dots <- list(...)
  if (is.null(size)) {
    size = length(dots)
  }
  size <- scalarInteger(size, 1L)

  container <- new(BoundedPriorityQueue, size)

  for (i in seq_along(dots)) {
    priority <- scalarInteger(as.numeric(names(dots)[i]))
    container$insert(priority, dots[[i]])
  }

  structure(list(container = container), class = 'boundedPriorityQueue')
}

#' @export
empty.boundedPriorityQueue <- function(container) {
  container$container$empty()
}

#' @export
clear.boundedPriorityQueue <- function(container) {
  container$container$clear()
  container
}

#' @export
pop.boundedPriorityQueue <- function(container) {
  container$container$pop()
  container
}

#' @export
print.boundedPriorityQueue <- function(x, ...) {
  print("Bounded Priority Queue container", ...)
}

#' @export
setValue.boundedPriorityQueue <- function(container, key, value) {
  container$container$insert(scalarInteger(key), value)
  container
}

#' @export
size.boundedPriorityQueue <- function(container) {
  container$container$size()
}

#' @export
top.boundedPriorityQueue <- function(container) {
  container$container$top()
}

#' @export
topAndPop.boundedPriorityQueue <- function(container) {
  container$container$topAndPop()
}

#' @export
toList.boundedPriorityQueue <- function(container) {
  container$container$toList()
}
