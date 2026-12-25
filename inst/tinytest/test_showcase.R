library(recollections)

catalog <- showcase()
expect_true(is.data.frame(catalog))
expect_identical(anyDuplicated(catalog$id), 0L)
expect_true(all(nzchar(catalog$functions)))
for (i in seq_len(nrow(catalog))) {
  path <- showcase(catalog$id[i], run = FALSE)
  expect_true(file.exists(path))
  expect_identical(path, system.file("showcases", catalog$file[i], package = "recollections"))
}

expect_identical(showcase("aoc/2024/day11"), c(blinks25 = 55312, blinks75 = 65601038650482))
expect_identical(showcase("leetcode/four_sum"), 8L)
expect_identical(showcase("leetcode/top_k_frequent"), c("login", "crash"))
expect_identical(showcase("sets/visitors"), list(new = c(30L, 40L), returning = 20L, total = 4L))
expect_error(showcase("../index.csv"))
expect_error(showcase(NA_character_))
expect_error(showcase(catalog$id))
expect_error(showcase(catalog$id[1], run = NA))

expect_identical(showcase("graphs/build_order"),
                 list("fetch", c("compile", "docs"), "test", "publish"))
expect_identical(showcase("streams/inventory"),
                 data.frame(sku = c("tea", "rice"), units = c(9L, 4L)))
expect_identical(showcase("streams/slow_requests"),
                 data.frame(route = c("/pay", "/search", "/cart"), ms = c(920L, 810L, 500L)))
expect_identical(showcase("aoc/2025/day07"), list(splits = 4L, timelines = 6))

# Scripts can also be loaded separately to solve new inputs.
load_example <- function(id) {
  env <- new.env(parent = baseenv())
  sys.source(showcase(id, run = FALSE), envir = env)
  env
}

build <- load_example("graphs/build_order")
expect_error(build$build_stages(list(a = "b", b = "a")), pattern = "cycle")
expect_error(build$build_stages(list(a = "b")), pattern = "Unknown")
expect_identical(build$build_stages(list(a = character(), b = character(),
                                         c = c("a", "a", "b"))), list(c("a", "b"), "c"))

inventory <- load_example("streams/inventory")
seen <- recollections::set()
stock <- counter()
expect_error(inventory$apply_shipments(seen, stock, "one", "tea", NA_real_))
expect_true(empty(seen) && empty(stock))
for (i in 1:2) inventory$apply_shipments(seen, stock, "one", "tea", 3L)
expect_identical(stock["tea"], 3L)

requests <- load_example("streams/slow_requests")
tied <- data.frame(route = letters[1:4], ms = c(10L, 10L, 20L, 10L))
expect_identical(requests$slow_requests(list(tied), 2)$route, c("c", "a"))

lab <- load_example("aoc/2025/day07")
expect_identical(lab$laboratories(c(".S.", "...")), list(splits = 0L, timelines = 1))
if (requireNamespace("bit64", quietly = TRUE)) {
  result <- lab$laboratories(c("...S...", "...^...", "..^.^..", "...^..."), "integer64")
  expect_identical(result$timelines, bit64::as.integer64(6))
}
# The central beam splits, then the two adjacent beams split back toward
# the middle. Repeating the pair of rows doubles the middle path count.
large_grid <- c("..S..", rep(c("..^..", ".^.^."), 52))
expect_error(lab$laboratories(large_grid), pattern = "integer64")

expect_identical(showcase("graphs/maze"), 8L)
maze <- load_example("graphs/maze")
expect_identical(maze$maze_distance("SE"), 1L)
expect_identical(maze$maze_distance(c("S#", "#E")), NA_integer_)
expect_identical(maze$maze_distance(c("S..", "...", "..E")), 4L)
