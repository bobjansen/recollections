#' A double-ended queue with optional bounded storage
#'
#' Use \code{pushRight()} and \code{popLeft()} for a FIFO queue, or push and
#' pop at the same end for a stack. Pushes preserve the input vector's order
#' at either end. Peeks and pops return items in removal order, so reading
#' from the right returns the rightmost item first. Asking for more items
#' than are available raises an error without removing anything.
#'
#' Push, pop and clear operations mutate all references. \code{values(q)}
#' returns a left-to-right snapshot. Each end operation takes amortized
#' constant time per item. A bounded deque discards items from the opposite
#' end when full. Use \code{clear(q)} to release the backing buffer.
#'
#' The type is inferred from plain input vectors. An empty \code{deque()}
#' uses list storage. Wrap an object in \code{list(object)} to add it as
#' one item. List deques always return lists, even for one element. Names
#' are discarded. Integer64 storage requires the optional package bit64.
#' Save the values and capacity to reconstruct a deque in another session.
#'
#' @param x Initial items, ordered from left to right.
#' @param type One of "logical", "integer", "double", "character",
#'   "integer64" or "list".
#' @param maxlen Positive integer capacity or NULL for an unbounded deque.
#'   If initial items exceed capacity, the rightmost items are retained.
#' @param q A deque.
#' @param items Items to insert as one batch.
#' @param n Number of items to read, or NULL for all available items.
#' @return \code{deque()} returns a Deque. Pushes return it invisibly.
#'   Peeks and pops return a vector of its storage type. Peeks leave the
#'   deque unchanged.
#' @examples
#' q <- deque(3:4)
#' pushLeft(q, 1:2)
#' pushRight(q, 5:6)
#' popLeft(q, 2)   # 1 2
#' peekRight(q, 2) # 6 5
#' popRight(q)     # 6
#' values(q)       # 3 4 5
#'
#' window <- deque(type = "double", maxlen = 3)
#' pushRight(window, 1:5)
#' values(window)  # 3 4 5
#' @export
deque <- function(x = NULL, type = NULL, maxlen = NULL) {
  if (is.null(type)) {
    type <- if (is.null(x)) "list" else if (inherits(x, "integer64")) "integer64" else typeof(x)
  }
  if (!is.character(type) || length(type) != 1L ||
      !type %in% c("logical", "integer", "double", "character", "integer64", "list"))
    stop("Invalid deque type")
  if (type == "integer64" && !requireNamespace("bit64", quietly = TRUE))
    stop("Install the bit64 package for integer64 deques")
  limit <- if (is.null(maxlen)) 0L else scalarInteger(maxlen, 1L)
  if (is.null(x)) x <- if (type == "integer64") numeric() else vector(type)
  deque_create(dequeItems(x, type), limit)
}

dequeItems <- function(x, type) {
  if (!is.object(x) && typeof(x) == type) return(x)
  if (type == "list") return(as.list(x))
  if (type == "integer64") return(wholeInteger64(x))
  typedAtomic(x, type)
}

#' @rdname deque
#' @export
pushLeft <- function(q, items) {
  type <- attr(q, "value_type")
  if (is.object(items) || typeof(items) != type) items <- dequeItems(items, type)
  .Call(`_recollections_deque_push`, q, items, TRUE)
  invisible(q)
}

#' @rdname deque
#' @export
pushRight <- function(q, items) {
  type <- attr(q, "value_type")
  if (is.object(items) || typeof(items) != type) items <- dequeItems(items, type)
  .Call(`_recollections_deque_push`, q, items, FALSE)
  invisible(q)
}

#' @rdname deque
#' @export
popLeft <- function(q, n = 1L) .Call(`_recollections_deque_read`, q, n, FALSE, TRUE)

#' @rdname deque
#' @export
popRight <- function(q, n = 1L) .Call(`_recollections_deque_read`, q, n, TRUE, TRUE)

#' @rdname deque
#' @export
peekLeft <- function(q, n = 1L) .Call(`_recollections_deque_read`, q, n, FALSE, FALSE)

#' @rdname deque
#' @export
peekRight <- function(q, n = 1L) .Call(`_recollections_deque_read`, q, n, TRUE, FALSE)

#' @export
size.Deque <- function(container) deque_size(container)

#' @export
length.Deque <- function(x) deque_size(x)

#' @export
empty.Deque <- function(container) deque_size(container) == 0L

#' @export
clear.Deque <- function(container) {
  deque_clear(container)
  invisible(container)
}

#' @export
values.Deque <- function(container) deque_read(container, NULL, FALSE, FALSE)

#' @export
as.vector.Deque <- function(x, mode = "any") {
  out <- values.Deque(x)
  if (mode == "any") out else as.vector(out, mode)
}

#' @export
as.integer.Deque <- function(x, ...) as.integer(values.Deque(x), ...)

#' @export
as.double.Deque <- function(x, ...) as.double(values.Deque(x), ...)

#' @export
toList.Deque <- function(container) as.list(values.Deque(container))

#' @export
print.Deque <- function(x, ...) {
  n <- length(x)
  limit <- attr(x, "maxlen")
  capacity <- if (is.null(limit)) "" else paste0("/", limit)
  cat(sprintf("Deque<%s> [%s%s]\n", attr(x, "value_type"), n, capacity))
  if (n) {
    items <- peekLeft(x, min(n, 5L))
    display <- if (inherits(items, "integer64")) as.character(items) else
      vapply(items, collectionPreview, "")
    cat("  ", paste(display, collapse = ", "), sep = "")
    if (n > 5L) cat(", ... ", n - 5L, " more", sep = "")
    cat("\n")
  }
  invisible(x)
}
