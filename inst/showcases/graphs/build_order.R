# Schedule a build in parallel stages using Kahn's topological sort.
# Each task lists its prerequisites. Include tasks with no dependencies too.
build_stages <- function(requires) {
  tasks <- names(requires)
  if (!length(requires)) return(list())
  stopifnot(is.list(requires), !is.null(tasks), !anyNA(tasks),
            all(nzchar(tasks)), !anyDuplicated(tasks))
  requires <- lapply(requires, unique)
  parents <- unlist(requires, use.names = FALSE)
  if (!all(parents %in% tasks)) stop("Unknown prerequisite")

  # Reverse the edges so each completed task can find its dependents.
  children <- rep(tasks, lengths(requires))
  next_tasks <- recollections::dictionary()
  if (length(parents)) stats::update(next_tasks, split(children, parents))
  pending <- recollections::counter(tasks, weights = lengths(requires))
  ready <- tasks[lengths(requires) == 0L]
  stages <- list()
  done <- 0L
  while (length(ready)) {
    stages[[length(stages) + 1L]] <- ready
    done <- done + length(ready)
    affected <- unlist(next_tasks[ready], use.names = FALSE)
    if (!length(affected)) break

    # A task may lose several prerequisites in the same stage.
    stats::update(pending, affected, weights = rep.int(-1L, length(affected)))
    candidates <- unique(affected)
    ready <- candidates[pending[candidates] == 0L]
  }
  if (done != length(tasks)) stop("Dependency cycle")
  stages
}

run_showcase <- function() {
  build_stages(list(fetch = character(), compile = "fetch", docs = "fetch",
                    test = "compile", publish = c("docs", "compile", "test")))
}

if (sys.nframe() == 0L) print(run_showcase())
