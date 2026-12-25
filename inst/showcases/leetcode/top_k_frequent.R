# https://leetcode.com/problems/top-k-frequent-words/
# The Counter ranks by decreasing frequency, then by ascending UTF-8 bytes.
# Taking the names gives the words in rank order, including ties at the cutoff.
topKFrequent <- function(words, k) {
  names(recollections::mostCommon(recollections::counter(words), k))
}

run_showcase <- function() {
  topKFrequent(c("refund", "login", "crash", "login"), 2L)
}

if (sys.nframe() == 0L) print(run_showcase())
