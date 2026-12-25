# Advent of Code 2025, Day 7 — Laboratories
# https://adventofcode.com/2025/day/7
# Each key is a column with a beam. Its count is the number of paths there.
# Use count = "integer64" with bit64 for exact totals beyond 2^53.
laboratories <- function(lines, count = "double") {
  stopifnot(length(lines) > 0L, all(nchar(lines) == nchar(lines[1L])))
  grid <- strsplit(lines, "", fixed = TRUE)
  start <- which(grid[[1L]] == "S")
  stopifnot(length(start) == 1L)
  beams <- recollections::counter(start, count = count)
  splits <- 0L
  for (row in grid[-1L]) {
    column <- recollections::keys(beams)
    hit <- row[column] == "^"
    if (!any(hit)) next
    stopifnot(!any(column[hit] %in% c(1L, length(row))))

    # Count a splitter once even when several paths reach it. Each child
    # inherits all of its parent's paths. Duplicate columns merge on insert.
    splits <- splits + sum(hit)
    paths <- recollections::values(beams)
    beams <- recollections::counter(
      c(column[!hit], column[hit] - 1L, column[hit] + 1L),
      weights = c(paths[!hit], paths[hit], paths[hit]), count = count
    )
  }
  timelines <- sum(beams)
  if (count == "double" && timelines >= 2^53)
    stop("Use count = 'integer64' for exact timeline counts")
  list(splits = splits, timelines = timelines)
}

run_showcase <- function() {
  # Two paths merge in the middle column before the final splitter.
  laboratories(c("...S...", "...^...", "..^.^..", "...^..."))
}

if (sys.nframe() == 0L) print(run_showcase())
