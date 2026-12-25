library(recollections)

menu <- c("coffee", "tea", "cocoa", "juice")
prices <- dictionary()
prices[menu] <- c(3, 2, 4, 3.50)

sold <- counter()
report <- function() {
  units <- sold[menu]
  revenue <- units * unlist(prices[menu], use.names = FALSE)
  print(data.frame(drink = menu, units, revenue), row.names = FALSE)
  cat(sprintf("Total: $%.2f\n", sum(revenue)))
}

cat("Morning sales\n")
update(sold, c("coffee", "tea", "coffee"))
report()

cat("\nFull day, including afternoon orders\n")
update(sold, c("cocoa", "coffee", "tea"))
report()
