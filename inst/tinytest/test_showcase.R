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
