# Check the installed solver from any working directory.
source(recollections::showcase("aoc/2024/day11", run = FALSE), local = TRUE)

# Small independent oracle using decimal strings and one entry per physical stone.
expand_one <- function(stone) {
  if (stone == 0) return(1)
  text <- sprintf("%.0f", stone)
  n <- nchar(text)
  if (n %% 2L) return(stone * 2024)
  as.double(c(substr(text, 1, n / 2), substring(text, n / 2 + 1)))
}

check <- function(x, n, expected) {
  for (solve in list(day11, day11_match, day11_counter, day11_rowsum, day11_dt))
    stopifnot(identical(solve(x, n), as.double(expected)))
}

sample_stones <- c(125, 17)
check(sample_stones, 6, 22)
check(sample_stones, 25, 55312)
check(sample_stones, 75, 65601038650482)
if (requireNamespace("bit64", quietly = TRUE)) {
  stopifnot(
    as.character(day11_counter(sample_stones, 75, "integer64")) == "65601038650482",
    as.character(day11_counter(sample_stones, 87, "integer64")) == "9894529270137391",
    as.character(day11_counter(sample_stones, 103, "integer64")) == "7942788070643033364",
    inherits(try(day11_counter(sample_stones, 104, "integer64"), silent = TRUE), "try-error")
  )
}
check(c(0, 0, 11), 0, 3)
check(c(0, 0, 11), 1, 4)
check(c(11, 11), 2, 4)
check(1000, 2, 3)

# Compare the actual split labels too, including a 16-digit boundary.
x <- c(0, 9, 10, 11, 99, 100, 1000, 99999999999999, 2^53 - 1)
edge <- blink(x)
stopifnot(identical(sort(c(edge$left, edge$right)), sort(unlist(lapply(x, expand_one)))))

set.seed(202411)
for (i in seq_len(50)) {
  x <- sample(0:9999, sample.int(10, 1), replace = TRUE)
  n <- sample(0:10, 1)
  expanded <- x
  for (j in seq_len(n)) expanded <- unlist(lapply(expanded, expand_one))
  check(x, n, length(expanded))
}

for (expr in list(quote(day11(-1)), quote(day11(0.5)), quote(day11(NA_real_)),
                  quote(day11(1, -1)), quote(day11(1, 1.5)), quote(day11(2^53)),
                  quote(day11(10^14, 1)), quote(day11(0, 100)))) {
  stopifnot(inherits(try(eval(expr), silent = TRUE), "try-error"))
}
cat("Day 11 checks passed.\n")
