# Use the same installed library as scalar_dispatch.R. See plans/scalar-dispatch.md.
library(recollections)
library(microbenchmark)

fifo <- function(x) {
  q <- deque(type = "integer")
  out <- integer(length(x))
  for (v in x) pushRight(q, v)
  for (i in seq_along(out)) out[i] <- popLeft(q)
  out
}

indexed <- function(x) {
  buffer <- out <- integer(length(x))
  for (i in seq_along(x)) buffer[i] <- x[i]
  for (i in seq_along(out)) out[i] <- buffer[i]
  out
}

# Stop short of the end for the last, partial block.
batched <- function(x, width) {
  q <- deque(type = "integer")
  out <- integer(length(x))
  for (i in seq.int(1L, length(x), width)) {
    j <- min(length(x), i + width - 1L)
    pushRight(q, x[i:j])
  }
  for (i in seq.int(1L, length(x), width)) {
    j <- min(length(x), i + width - 1L)
    out[i:j] <- popLeft(q, j - i + 1L)
  }
  out
}

# Keep the entire visited set and queue inside each traversal. This loop
# intentionally uses scalar calls. Cells are encoded as R matrix indices.
scalar_maze <- function(lines) {
  grid <- rbind("#", cbind("#", do.call(rbind, strsplit(lines, "", fixed = TRUE)), "#"), "#")
  start <- which(grid == "S")
  goal <- which(grid == "E")
  q <- deque(start)
  visited <- set(start)
  distance <- 0L
  steps <- c(-1L, 1L, -nrow(grid), nrow(grid))
  while (!empty(q)) {
    for (i in seq_len(length(q))) {
      cell <- popLeft(q)
      if (cell == goal) return(distance)
      for (offset in steps) {
        candidate <- cell + offset
        if (grid[candidate] == "#" || hasKey(visited, candidate)) next
        update(visited, candidate)
        pushRight(q, candidate)
      }
    }
    distance <- distance + 1L
  }
  NA_integer_
}

lookup <- function(index, query) {
  out <- integer(length(query))
  for (i in seq_along(query)) out[i] <- index[query[i]]
  out
}

membership <- function(index, query) {
  out <- logical(length(query))
  for (i in seq_along(query)) out[i] <- hasKey(index, query[i])
  out
}

set.seed(173)
x <- sample.int(10000L)
domain <- seq_len(5000L)
d <- dictionary(keys = domain, values = domain)
dl <- dictionary(keys = domain, values = as.list(domain))
list_keys <- rep(domain, 2L)
df <- dictionary(keys = as.double(domain), values = domain)
s <- set(domain)
freq <- counter(domain)
f <- as.double(x)
chars <- sprintf("item-%05d", x)
labels <- sprintf("item-%05d", domain)
dc <- dictionary(keys = labels, values = domain)
sc <- set(labels)
cc <- counter(labels)
cells <- matrix(".", 32L, 32L)
cells[1, 1] <- "S"
cells[32, 32] <- "E"
lines <- unname(apply(cells, 1L, paste0, collapse = ""))
solver <- new.env()
sys.source(showcase("graphs/maze", run = FALSE), envir = solver)

matches <- match(x, domain)
hits <- !is.na(matches)
stopifnot(identical(fifo(x), x), identical(indexed(x), x),
          identical(batched(x, 32L), x), identical(batched(x, length(x)), x),
          identical(scalar_maze(lines), 62L), identical(solver$maze_distance(lines), 62L),
          identical(lookup(d, x), matches), identical(lookup(d, f), matches),
          identical(lookup(dl, list_keys), list_keys), identical(lookup(df, f), matches),
          identical(membership(s, x), hits),
          identical(lookup(dc, chars), matches), identical(membership(s, f), hits),
          identical(membership(sc, chars), hits), identical(lookup(cc, chars), as.integer(hits)),
          identical(hasKey(s, x), hits), identical(d[x], matches),
          identical(freq[x], as.integer(hits)))

runs <- microbenchmark(
  preallocated = indexed(x), fifo = fifo(x), blocks32 = batched(x, 32L),
  one_batch = batched(x, length(x)), scalar_bfs = scalar_maze(lines),
  layer_bfs = solver$maze_distance(lines),
  dict_list_hits = lookup(dl, list_keys), dict_double = lookup(df, f),
  set_int = membership(s, x),
  dict_int = lookup(d, x), dict_double_to_int = lookup(d, f),
  dict_chr = lookup(dc, chars), set_double_to_int = membership(s, f),
  set_chr = membership(sc, chars), counter_chr = lookup(cc, chars),
  dict_bulk = d[x], set_bulk = hasKey(s, x), counter_bulk = freq[x],
  times = 11L
)
print(summary(runs, unit = "ms", include_cld = FALSE)[c("expr", "median", "lq", "uq")], row.names = FALSE)
