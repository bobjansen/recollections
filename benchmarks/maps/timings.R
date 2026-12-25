# Rscript --vanilla benchmarks/maps/timings.R /path/to/build-output
out <- normalizePath(commandArgs(trailingOnly = TRUE)[1], mustWork = TRUE)
variants <- c("production", sub("\\.hpp$", "", list.files(out, pattern = "\\.hpp$")))
stopifnot(length(variants) == 13L)
set.seed(42)
samples <- list()
for (round in 1:3) {
  for (variant in sample(variants)) {
    lib <- file.path(out, variant)
    stopifnot(any(grepl("All ok", readLines(file.path(lib, "test.log")))))
    dest <- tempfile()
    code <- system2(file.path(R.home("bin"), "Rscript"),
                    c("--vanilla", "benchmarks/counter_maps.R", shQuote(dest)),
                    env = paste0("R_LIBS=", shQuote(lib)))
    stopifnot(code == 0L)
    values <- read.csv(dest, row.names = 1)
    samples[[length(samples) + 1L]] <- data.frame(
      variant, round, workload = rownames(values), values)
  }
}
raw <- do.call(rbind, samples)
write.csv(raw, file.path(out, "raw.csv"), row.names = FALSE)
result <- aggregate(cbind(build, update, read) ~ variant + workload, raw, median)
write.csv(result, file.path(out, "medians.csv"), row.names = FALSE)
