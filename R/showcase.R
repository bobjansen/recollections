#' Discover and run installed recollections examples
#'
#' The catalog lists the ID, title, relevant functions and relative source file
#' of each example. Only IDs in the catalog can be run. Each example uses a
#' small built-in input and runs in a private environment.
#'
#' @param id An exact showcase ID from the catalog. Omit to list all examples.
#' @param run If FALSE, return the installed script path without executing it.
#' @return A data frame when listing examples, the example result when running
#'   one, or a single file path when \code{run = FALSE} and an ID is supplied.
#' @examples
#' showcase()
#' showcase("leetcode/top_k_frequent")
#' script <- showcase("aoc/2024/day11", run = FALSE)
#' head(readLines(script))
#' @export
showcase <- function(id = NULL, run = TRUE) {
  root <- system.file("showcases", package = "recollections", mustWork = TRUE)
  catalog <- utils::read.csv(file.path(root, "index.csv"), stringsAsFactors = FALSE)
  if (is.null(id)) return(catalog)
  if (!is.character(id) || length(id) != 1L || !id %in% catalog$id)
    stop("Unknown showcase ID. Call showcase() to list available IDs.")
  if (!is.logical(run) || length(run) != 1L || is.na(run))
    stop("run must be TRUE or FALSE")
  path <- file.path(root, catalog$file[match(id, catalog$id)])
  if (!run) return(path)
  example <- new.env(parent = baseenv())
  sys.source(path, envir = example)
  example$run_showcase()
}
