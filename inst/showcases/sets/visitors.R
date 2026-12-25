# Count each visitor once per day. Set algebra returns independent sets.
# Updating the shared history changes what the next batch will see.
visit_report <- function(history, ids) {
  today <- recollections::set(ids)
  new <- today - history
  returning <- today & history
  stats::update(history, today)
  list(new = sort(recollections::values(new)),
       returning = sort(recollections::values(returning)),
       total = length(history))
}

run_showcase <- function() {
  seen <- recollections::set(c(10L, 20L))
  report <- visit_report(seen, c(20L, 30L, 30L, 40L))
  stopifnot(all(recollections::hasKey(seen, c(30L, 40L))))
  report
}

if (sys.nframe() == 0L) print(run_showcase())
