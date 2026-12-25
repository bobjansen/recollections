# Deliveries can be retried, even within a batch. Count each event ID once.
# Keep the Set and Counter between calls. Memory grows with distinct IDs.
apply_shipments <- function(seen, stock, id, sku, quantity) {
  stopifnot(length(id) == length(sku), length(sku) == length(quantity),
            is.character(id), is.character(sku), !anyNA(id), !anyNA(sku))
  fresh <- !duplicated(id) & !recollections::hasKey(seen, id)
  # A failed quantity update should leave the events eligible for retry.
  stats::update(stock, sku[fresh], weights = quantity[fresh])
  stats::update(seen, id[fresh])
  invisible(stock)
}

run_showcase <- function() {
  seen <- recollections::set()
  stock <- recollections::counter()
  apply_shipments(seen, stock, c("a", "b", "b"), c("tea", "rice", "rice"), c(8, 4, 4))
  apply_shipments(seen, stock, c("a", "c", "d"), c("tea", "tea", "tea"), c(8, 3, -2))
  data.frame(sku = recollections::keys(stock), units = recollections::values(stock))
}

if (sys.nframe() == 0L) print(run_showcase())
