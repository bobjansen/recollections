# Advent of Code 2024, Day 11 — Plutonian Pebbles
# https://adventofcode.com/2024/day/11
# Source this file for the solvers or run it with Rscript [input.txt] [--bench].

check_inputs <- function(stones, blinks) {
  if (!is.numeric(stones) || !length(stones) || any(!is.finite(stones)) ||
      any(stones < 0 | stones != floor(stones) | stones >= 2^53))
    stop("Expected non-negative integer stones below 2^53")
  if (!is.numeric(blinks) || length(blinks) != 1L || !is.finite(blinks) ||
      blinks < 0 || blinks != floor(blinks) || blinks > .Machine$integer.max)
    stop("Expected a non-negative integer blink count")
}

exact_total <- function(n) {
  if (n >= 2^53) stop("Stone count exceeds the safe integer range")
  n
}

# One primary child per stone and a second child only for even digit counts.
# Count digits by comparing to powers of ten to avoid rounding near boundaries.
blink <- function(x) {
  digits <- findInterval(x, 10^(1:15)) + 1L
  split <- digits %% 2L == 0L
  grow <- !split & x != 0
  half <- 10^(digits[split] / 2)
  left <- rep(1, length(x))
  left[grow] <- x[grow] * 2024
  if (any(left >= 2^53)) stop("Stone label exceeds the safe integer range")
  left[split] <- x[split] %/% half
  list(left = left, right = x[split] %% half, split = split)
}

# Each label has one row. Evaluate the number of descendants of every label
# together. A label first reached on the last blink needs no outgoing edges.
descendants <- function(start, n, left, right, split, blinks) {
  counts <- rep(1, n)
  rows <- seq_along(left)
  both <- which(split)
  for (i in seq_len(blinks)) {
    children <- counts[left]
    children[both] <- children[both] + counts[right]
    counts[rows] <- children
  }
  exact_total(sum(counts[start]))
}

# Discover each reachable label once. Dictionary assigns stable row numbers
# as new labels arrive, then translates all edges to integer indices.
day11 <- function(stones, blinks = 75L) {
  check_inputs(stones, blinks)
  layer <- unique(as.double(stones))
  id <- recollections::dictionary(keys = layer, values = seq_along(layer))
  left <- right <- numeric()
  split <- logical()
  for (i in seq_len(blinks)) {
    edge <- blink(layer)
    left <- c(left, edge$left)
    right <- c(right, edge$right)
    split <- c(split, edge$split)

    candidates <- unique(c(edge$left, edge$right))
    layer <- candidates[!recollections::hasKey(id, candidates)]
    if (!length(layer)) break
    id[layer] <- length(id) + seq_along(layer)
  }
  descendants(id[stones], length(id), id[left], id[right], split, blinks)
}

# Same discovery order and recurrence, using a vector and base R matching.
day11_match <- function(stones, blinks = 75L) {
  check_inputs(stones, blinks)
  labels <- layer <- unique(as.double(stones))
  left <- right <- numeric()
  split <- logical()
  for (i in seq_len(blinks)) {
    edge <- blink(layer)
    left <- c(left, edge$left)
    right <- c(right, edge$right)
    split <- c(split, edge$split)

    candidates <- unique(c(edge$left, edge$right))
    layer <- candidates[!candidates %in% labels]
    if (!length(layer)) break
    labels <- c(labels, layer)
  }
  descendants(match(stones, labels), length(labels), match(left, labels),
              match(right, labels), split, blinks)
}

# Alternatively, propagate multiplicities forward and regroup after each blink.
day11_counter <- function(stones, blinks = 75L, count = "double") {
  check_inputs(stones, blinks)
  state <- recollections::counter(as.double(stones), count = count)
  for (i in seq_len(blinks)) {
    edge <- blink(recollections::keys(state))
    n <- recollections::values(state)
    state <- recollections::counter(c(edge$left, edge$right), count = count,
                     weights = c(n, n[edge$split]))
  }
  if (count == "double") exact_total(sum(state)) else sum(state)
}

day11_rowsum <- function(stones, blinks = 75L) {
  check_inputs(stones, blinks)
  x <- as.double(stones)
  count <- rep(1, length(x))
  for (i in seq_len(blinks)) {
    edge <- blink(x)
    child <- c(edge$left, edge$right)
    weight <- c(count, count[edge$split])
    # Group by small integer indices to avoid formatting large labels as row names.
    x <- unique(child)
    count <- drop(rowsum(weight, match(child, x), reorder = FALSE))
  }
  exact_total(sum(count))
}

day11_dt <- function(stones, blinks = 75L) {
  check_inputs(stones, blinks)
  state <- data.table::data.table(label = as.double(stones), count = 1)
  for (i in seq_len(blinks)) {
    edge <- blink(state$label)
    children <- data.table::data.table(
      label = c(edge$left, edge$right),
      weight = c(state$count, state$count[edge$split])
    )
    state <- children[, list(count = sum(weight)), by = label]
  }
  exact_total(sum(state$count))
}

benchmark_day11 <- function(stones, times = 11L) {
  threads <- data.table::setDTthreads(1L)
  on.exit(data.table::setDTthreads(threads))
  for (n in c(25L, 75L)) {
    cat(n, "blinks, medians in milliseconds\n")
    runs <- microbenchmark::microbenchmark(
      dictionary = day11(stones, n),
      base_match = day11_match(stones, n),
      weighted_counter = day11_counter(stones, n),
      base_rowsum = day11_rowsum(stones, n),
      data_table = day11_dt(stones, n),
      times = times, check = "identical"
    )
    print(summary(runs, unit = "ms")[c("expr", "median")], row.names = FALSE)
  }
}

run_showcase <- function() {
  stones <- c(125, 17)
  c(blinks25 = day11(stones, 25L), blinks75 = day11_counter(stones, 75L))
}

if (sys.nframe() == 0L) {
  args <- commandArgs(trailingOnly = TRUE)
  paths <- args[args != "--bench"]
  if (length(paths) > 1L) stop("Usage: Rscript day11.R [input.txt] [--bench]")
  stones <- if (length(paths)) scan(paths, what = double(), quiet = TRUE) else c(125, 17)
  for (n in c(25L, 75L)) cat(sprintf("%d blinks: %.0f\n", n, day11(stones, n)))
  if ("--bench" %in% args) benchmark_day11(stones)
}
