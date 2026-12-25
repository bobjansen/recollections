library(recollections)

# LeetCode 692. Break ties alphabetically, including at the cutoff.
words <- c("refund", "login", "crash", "login")
print(mostCommon(counter(words), 2))

# A million simulated help-centre searches, one batch at a time.
# Halfway through the day, a checkout outage changes what users search for.
local({
  set.seed(692)
  other <- sprintf("topic%05d", 1:50000)
  searches <- counter()
  for (batch in 1:100) {
    popular <- if (batch <= 50) c("login", "refund", "shipping") else
      c("checkout", "payment", "refund")
    hits <- sample(popular, 2000, replace = TRUE, prob = c(5, 3, 2))
    update(searches, c(hits, sample(other, 8000, replace = TRUE)))
    if (batch %in% c(50, 75, 100)) {
      cat(sprintf("\nTop 3 after %s searches\n", format(sum(searches), big.mark = ",",
                                                          scientific = FALSE)))
      print(mostCommon(searches, 3))
    }
  }
})
