#' A mutable hash set
#'
#' Store distinct character, integer or double elements. Plain numeric vectors
#' infer their type. Factors use their labels. Missing elements (including NaN)
#' are rejected. Integer sets accept whole doubles in range. Double sets use
#' exact equality. Element order is unspecified and may change after deletion.
#'
#' Use \code{hasKey(s, x)} for vectorized membership. \code{update(s, x)},
#' \code{push(s, x)}, \code{delete(s, x)} and \code{clear(s)} mutate all
#' references to the set. Duplicate additions and absent deletions are harmless.
#' Save \code{values(s)} for storage across R sessions.
#'
#' For two sets, \code{x | y}, \code{x & y} and \code{x - y} return new sets
#' containing the union, intersection and difference. Mixed numeric operands
#' promote to double. Character and numeric sets cannot be combined.
#' Base R's \code{union()}, \code{intersect()} and \code{setdiff()} return
#' vectors. For base membership use \code{x \%in\% values(s)}. This creates
#' a snapshot, whereas \code{hasKey(s, x)} queries the existing index.
#'
#' @param x A vector of elements or a set to copy.
#' @param type Optional "character", "integer" or "double". Defaults to
#'   "character" for an empty set.
#' @return A Set. \code{hashSet()} is an alias for \code{set()}.
#' @examples
#' seen <- set(c(10L, 20L, 10L))
#' batch <- c(20L, 30L, 40L)
#' batch[!hasKey(seen, batch)]
#' update(seen, batch)
#' delete(seen, 10L)
#' length(seen)
#' values(seen & set(30:50))
#' @export
set <- function(x = NULL, type = NULL) {
  if (inherits(x, "Set")) x <- values(x)
  if (is.null(type)) {
    type <- if (is.numeric(x) && !is.object(x)) typeof(x) else "character"
  }
  if (!is.character(type) || length(type) != 1L ||
      !type %in% c("character", "integer", "double"))
    stop("Invalid set type")
  if (is.null(x)) x <- vector(type)
  set_create(setItems(x, type))
}

#' @rdname set
#' @export
hashSet <- set

setItems <- function(items, type) {
  if (inherits(items, "Set")) items <- values(items)
  if (is.factor(items)) items <- as.character(items)
  if (!is.character(items) && !is.integer(items) && !is.double(items))
    stop("Expected character, integer or double set elements")
  if (type == "character" && !is.character(items) && anyNA(items))
    stop("Invalid key")
  typedKeys(items, type)
}

#' @export
hasKey.Set <- function(container, key) {
  type <- attr(container, "key_type")
  if (type == "character" || is.object(key) || typeof(key) != type || anyNA(key))
    key <- setItems(key, type)
  .Call(`_recollections_set_has`, container, key)
}

#' @export
update.Set <- function(object, items, ...) {
  if (...length()) stop("Unexpected arguments")
  set_update(object, setItems(items, attr(object, "key_type")))
  invisible(object)
}

#' @export
push.Set <- function(container, value) {
  update.Set(container, value)
}

#' @export
delete.Set <- function(container, key) {
  set_delete(container, setItems(key, attr(container, "key_type")))
  invisible(container)
}

#' @export
clear.Set <- function(container) {
  set_clear(container)
  invisible(container)
}

#' @export
size.Set <- function(container) set_size(container)

#' @export
length.Set <- function(x) set_size(x)

#' @export
empty.Set <- function(container) set_size(container) == 0L

#' @export
values.Set <- function(container) set_values(container)

#' @export
keys.Set <- function(container) set_values(container)

#' @export
toList.Set <- function(container) as.list(set_values(container))

#' @export
as.vector.Set <- function(x, mode = "any") {
  as.vector(set_values(x), mode)
}

#' @export
print.Set <- function(x, ...) {
  n <- length(x)
  cat(sprintf("Set<%s> [%s]\n", attr(x, "key_type"), n))
  if (n) {
    sample <- set_values(x, 5L)
    cat("  ", paste(vapply(sample, collectionPreview, ""), collapse = ", "), sep = "")
    if (n > 5L) cat(", ... ", n - 5L, " more", sep = "")
    cat("\n")
  }
  invisible(x)
}

combineSets <- function(x, y, op) {
  if (!inherits(x, "Set") || !inherits(y, "Set")) stop("Expected two sets")
  types <- c(attr(x, "key_type"), attr(y, "key_type"))
  if (types[1L] != types[2L]) {
    if ("character" %in% types) stop("Cannot combine character and numeric sets")
    if (types[1L] == "integer") x <- set(x, type = "double")
    if (types[2L] == "integer") y <- set(y, type = "double")
  }
  set_combine(x, y, op)
}

#' @export
`|.Set` <- function(e1, e2) combineSets(e1, e2, "|")

#' @export
`&.Set` <- function(e1, e2) combineSets(e1, e2, "&")

#' @export
`-.Set` <- function(e1, e2) combineSets(e1, e2, "-")
