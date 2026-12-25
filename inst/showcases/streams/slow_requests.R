# Retain the k slowest requests across batches without sorting the full log.
# The queue holds the original rows. Earlier arrivals win ties at the cutoff.
slow_requests <- function(batches, k) {
  queue <- recollections::boundedPriorityQueue(k)
  for (batch in batches) {
    for (i in seq_len(nrow(batch))) {
      recollections::setValue(queue, batch$ms[i], batch[i, , drop = FALSE])
    }
  }

  # Popping returns the highest remaining latency first.
  if (recollections::empty(queue)) return(data.frame())
  rows <- lapply(seq_len(recollections::size(queue)), function(i) {
    recollections::topAndPop(queue)
  })
  result <- do.call(rbind, rows)
  rownames(result) <- NULL
  result
}

run_showcase <- function() {
  batches <- list(
    data.frame(route = c("/home", "/search", "/cart"), ms = c(30L, 810L, 500L)),
    data.frame(route = c("/pay", "/login", "/help"), ms = c(920L, 500L, 80L))
  )
  slow_requests(batches, 3L)
}

if (sys.nframe() == 0L) print(run_showcase())
