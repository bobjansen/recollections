library(recollections)
library(utils)

hashkeys <- function(h) {
  val <- vector("list", numhash(h))
  idx <- 0
  maphash(h, function(k, v) {
    idx <<- idx + 1
    val[idx] <<- list(k)
  })
  val
}

n <- 1000L

fill_hashtab <- function() {
  set.seed(42L)
  hashmap <- hashtab(size=length(letters))
  for (i in 1:n) {
    sethash(hashmap, as.character(i), runif(1))
  }
  hashmap
}

fill_dict <- function() {
  set.seed(42L)
  dict <- dictionary()
  for (i in 1:n) {
    setValue(dict, as.character(i), runif(1))
  }
  dict
}

print(microbenchmark::microbenchmark(
  fill_hashtab = fill_hashtab(),
  recollections = fill_dict()
))

shuffle = sample(1:n, n)

read_hashtab <- function(hashmap) {
  sum <- 0
  for (key in shuffle) {
    sum <- sum + gethash(hashmap, as.character(key))
  }
  sum
}

read_dict <- function(dict) {
  sum <- 0
  for (key in shuffle) {
    sum <- sum + dict$container$at(as.character(key))
  }
  sum
}

hashmap <- fill_hashtab()
dict <- fill_dict()
print(microbenchmark::microbenchmark(
  hashtab = read_hashtab(hashmap),
  recollections = read_dict(dict)
))
