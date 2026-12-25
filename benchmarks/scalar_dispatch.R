# R_LIBS=/path/to/installed/build Rscript --vanilla benchmarks/scalar_dispatch.R
# All native calls use fixtures of the exact required types. Internal entry
# points bypass R-level validation and are for measurement only.
library(recollections)
set.seed(173)
ops <- 10000L
rounds <- 11L
ns <- asNamespace("recollections")
probe <- new.env(parent = ns)

# Resolve internal functions and registered symbols outside the hot loop.
# No assignments to the package namespace or its S3 method table.
evalq({
  push_inline <- function(q, items) {
    type <- attr(q, "value_type")
    if (is.object(items) || typeof(items) != type) items <- dequeItems(items, type)
    .Call(`_recollections_deque_push`, q, items, FALSE)
    invisible(q)
  }
  pop_inline <- function(q, n = 1L) .Call(`_recollections_deque_read`, q, n, FALSE, TRUE)
  push_direct <- function(q, items) {
    .Call(`_recollections_deque_push`, q, dequeItems(items, attr(q, "value_type")), FALSE)
    invisible(q)
  }
}, probe)
for (name in ls(probe)) probe[[name]] <- compiler::cmpfun(probe[[name]])

# Time whole byte-compiled loops. Prepare containers and verify answers
# outside the interval. Report inclusive ns/op, without baseline subtraction.
measure <- function(label, setup, variants, expected, n = ops) {
  tests <- lapply(variants, function(expr) {
    f <- function(x, n) NULL
    body(f) <- expr
    environment(f) <- probe
    compiler::cmpfun(f)
  })
  one <- function(i) {
    x <- setup()
    f <- tests[[i]]
    begin <- microbenchmark::get_nanotime()
    result <- f(x, n)
    elapsed <- microbenchmark::get_nanotime() - begin
    stopifnot(identical(result, expected))
    elapsed / n
  }
  for (i in seq_along(tests)) one(i)
  timings <- matrix(0, rounds, length(tests))
  for (r in seq_len(rounds)) {
    for (i in sample.int(length(tests))) timings[r, i] <- one(i)
  }
  data.frame(operation = label, path = names(tests),
             ns = round(apply(timings, 2, median)),
             p25 = round(apply(timings, 2, quantile, probs = .25)),
             p75 = round(apply(timings, 2, quantile, probs = .75)))
}

# Construct direct call sites, without eval(), do.call() or callback dispatch
# inside the timed loop. All paths include the same input/output bookkeeping.
pushes <- function(expr) substitute({
  for (i in seq_len(n)) EXPR
  values(x)
}, list(EXPR = expr))
reads <- function(expr, logical_result = FALSE) substitute({
  out <- if (LOGICAL) logical(n) else integer(n)
  for (i in seq_len(n)) out[i] <- EXPR
  out
}, list(EXPR = expr, LOGICAL = logical_result))

run <- function() {
  ids <- seq_len(ops)
  present <- ids[ids %% 2L == 0L]
  dict <- dictionary(keys = present, values = present)
  counts <- counter(present)
  seen <- set(present)
  rbind(
    measure("pushRight", function() deque(type = "integer"), lapply(alist(
      public = pushRight(x, i),
      direct = push_direct(x, i),
      inline = push_inline(x, i),
      generated = deque_push(x, i, FALSE),
      native = .Call(`_recollections_deque_push`, x, i, FALSE)
    ), pushes), ids),
    measure("popLeft", function() deque(ids), lapply(alist(
      public = popLeft(x),
      direct = pop_inline(x),
      generated = deque_read(x, 1L, FALSE, TRUE),
      native = .Call(`_recollections_deque_read`, x, 1L, FALSE, TRUE)
    ), reads), ids),
    measure("hasKey.Set", function() seen, lapply(alist(
      public = hasKey(x, i),
      method = hasKey.Set(x, i),
      generated = set_has(x, i),
      native = .Call(`_recollections_set_has`, x, i)
    ), reads, logical_result = TRUE), ids %in% present),
    measure("[.Dictionary", function() dict, lapply(alist(
      public = x[i],
      method = `[.Dictionary`(x, i),
      generated = dictionary_get(x, i, NA_integer_),
      native = .Call(`_recollections_dictionary_get`, x, i, NA_integer_)
    ), reads), present[match(ids, present)]),
    measure("[.Counter", function() counts, lapply(alist(
      public = x[i],
      method = `[.Counter`(x, i),
      generated = counter_get(x, i),
      native = .Call(`_recollections_counter_get`, x, i)
    ), reads), as.integer(ids %in% present))
  )
}
cat(R.version.string, "Rcpp", as.character(packageVersion("Rcpp")), "\n")
print(run(), row.names = FALSE)
