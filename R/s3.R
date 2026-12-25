# S3 methods and default implementations

#' Clear (empty) a container
#'
#' See \code{\link{empty}()} to check whether a container is empty.
#'
#' @param container A container object.
#' @export
clear <- function(container) {
  UseMethod('clear')
}

#' @export
clear.default <- function(container) {
  stop('clear not implemented for ', class(container))
}

#' Check whether the given container is empty
#'
#' See \code{\link{clear}()} to clear a container.
#'
#' @param container A container object.
#' @export
empty <- function(container) {
  UseMethod('empty')
}

#' @export
empty.default <- function(container) {
  stop('empty not implemented for ', class(container))
}

#' Filter a container using \code{fun()}
#' @param container The container to filter.
#' @param fun A function that returns a logical based on a value in the
#' container.
#' @return The container after filtering.
#' @export
filter <- function(container, fun) {
  UseMethod('filter')
}

#' Get the current index of a sequence
#' @param sequence A lazy sequence.
#' @return The index.
#' @export
getIndex <- function(sequence) {
  UseMethod('getIndex')
}

#' Get a value from a container
#' @param container A container object.
#' @param key One key or a vector of keys.
#' @param ... For dictionaries, \code{default} supplies a fallback for each
#'   absent key. It defaults to a typed NA for atomic values and NULL for list values.
#' @return Dictionaries with atomic values return a vector in request order.
#'   List dictionaries return one object for one key, an unnamed list for multiple
#'   keys in request order, or \code{NULL} for no keys.
#' @export
getValue <- function(container, key, ...) {
  UseMethod('getValue')
}

#' Get the keys in a container
#' @param container A container object.
#' @export
keys <- function(container) {
  UseMethod('keys')
}

#' Get the values in a container
#'
#' @param container A dictionary, set, counter or deque.
#' @return An unnamed snapshot from left to right for a deque, or in the
#'   same order as \code{keys(container)} for keyed collections.
#'   Counter values retain the count type. Atomic dictionaries return a vector of their value type. List dictionaries
#'   always return a list, even for zero or one entry.
#' @examples
#' d <- dictionary(keys = c("tea", "coffee"), values = c(2, 3.5))
#' values(d)
#' @export
values <- function(container) {
  UseMethod("values")
}

#' Map the values in the container to new values suing \code{fun()}
#' @param container The container to map.
#' @param fun A function that returns a new value for each value in the
#' container.
#' @return The container with the values transformed using map.
#' @export
map <- function(container, fun) {
  UseMethod('map')
}

#' Get the next value in a sequence
#' @param sequence A lazy sequence.
#' @return The next item.
#' @export
nextItem <- function(sequence) {
  UseMethod('nextItem')
}

#' Peek at the next value in a sequence but don't advance in the sequence
#' @param sequence A lazy sequence.
#' @return The next item.
#' @export
peek <- function(sequence) {
  UseMethod('peek')
}
#' Pop a value from a container
#' @param container A container object.
#' @export
pop <- function(container) {
  UseMethod('pop')
}

#' Push a value to a container
#' @param container A container object.
#' @param value Value to add to the container.
#' @export
push <- function(container, value) {
  UseMethod('push')
}

#' Set a value with the given key in the given container
#' @param container A container object.
#' @param key A key, or a vector of keys for a dictionary.
#' @param value In a list dictionary one key stores the entire object. For typed or multiple
#'   keys, supply an equally long vector or list. Values are paired by position
#'   without recycling. Later occurrences of a key overwrite earlier ones.
#' @export
setValue <- function(container, key, value) {
  UseMethod('setValue')
}

#' Get the size in a container
#' @param container A container object.
#' @export
size <- function(container) {
  UseMethod('size')
}

#' @export
size.default <- function(container) {
  stop('size not implemented for ', class(container))
}

#' Take n elements
#' @param sequence A lazy sequence.
#' @param n The number of elements to take.
#' @export
#' @examples
#' seq <- primeSequence()
#' unlist(take(seq, 10))
take <- function(sequence, n) {
  UseMethod('take')
}


#' Take elements while the condition is true
#' @param sequence A lazy sequence.
#' @param condition Take numbers until this condition function is \code{FALSE}.
#' @export
#' @examples
#' seq <- primeSequence()
#' unlist(takeWhile(seq, \(x) x < 100L))
takeWhile <- function(sequence, condition) {
  UseMethod('takeWhile')
}


#' Return the top element
#' @param container A container object.
#' @export
top <- function(container) {
  UseMethod('top')
}

#' Remove and return the top element
#' @param container A container object.
#' @export
topAndPop <- function(container) {
  UseMethod('topAndPop')
}

#' Convert container to list.
#' @param container The container.
#' @return The list
#' @export
toList <- function(container) {
  UseMethod('toList')
}

#' Check dictionary or set membership
#' @param container A dictionary or set.
#' @param key One key or a vector of keys.
#' @return A logical vector in request order. Stored \code{NULL} counts as present.
#' @export
hasKey <- function(container, key) {
  UseMethod('hasKey')
}

#' Delete dictionary entries or set elements
#' @param container A dictionary or set.
#' @param key One key or a vector of keys. Absent and repeated keys are ignored.
#' @return The modified container, invisibly. Dictionary keys retain their order.
#'   Set elements may change order after deletion.
#' @export
delete <- function(container, key) {
  UseMethod('delete')
}
