# Shortest four-direction path from S to E. A wall border prevents a step
# past an edge from wrapping around to the next column of the R matrix.
maze_distance <- function(lines) {
  stopifnot(length(lines) > 0L, all(nchar(lines) == nchar(lines[1L])))
  cells <- do.call(rbind, strsplit(lines, "", fixed = TRUE))
  grid <- rbind("#", cbind("#", cells, "#"), "#")
  start <- which(grid == "S")
  goal <- which(grid == "E")
  stopifnot(length(start) == 1L, length(goal) == 1L)

  queue <- recollections::deque(start)
  visited <- recollections::set(start)
  distance <- 0L
  while (!recollections::empty(queue)) {
    # All cells at this distance leave together. Their neighbors form
    # the next layer, so the first visit to the goal is a shortest path.
    layer <- recollections::popLeft(queue, NULL)
    if (goal %in% layer) return(distance)
    for (offset in c(-1L, 1L, -nrow(grid), nrow(grid))) {
      candidate <- layer + offset
      fresh <- candidate[grid[candidate] != "#" & !recollections::hasKey(visited, candidate)]
      if (!length(fresh)) next
      stats::update(visited, fresh)
      recollections::pushRight(queue, fresh)
    }
    distance <- distance + 1L
  }
  NA_integer_
}

run_showcase <- function() {
  maze_distance(c("S.#.E",
                  "..#..",
                  "....."))
}

if (sys.nframe() == 0L) print(run_showcase())
