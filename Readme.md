# recollections

Collections for R are collections as can be found in Python's collections
module implemented using Rcpp.

Very much a work in progress.

# Supported data structures

Source builds require C++17. The counter and dictionary use the bundled headers from
[ankerl::unordered_dense 5.5.0](https://github.com/martinus/unordered_dense/tree/v5.5.0).

- Counter with a dense hash index and contiguous integer counts
- Bounded priority queue based on `std::multimap`
- Dictionary with a dense hash index and R-managed values
- Priority queue based on `std::priority_queue`
- String Builder (custom implementation based on `std::vector<std::string>`

and several sequences:
- Cyclic Sequence
- Prime Sequence
- Step Sequence

which can be accessed using `nextItem(sequence)`, `take(sequence, n)` and
`takeWhile(sequence, fun)`.

# Example use

## Counter

```R
counts <- recollections::counter(c("a", "a", "b"))
update(counts, c("a", "c", NA_character_))
counts[c("a", "b", "c", "missing")] # 3 1 1 0
```

## Dictionary

For multiple keys, supply one value per key. Values are matched by position
without recycling. A single key can still hold an entire vector or list.

```R
library(recollections)
d <- dictionary()
d[c("a", "b", "c")] <- 1:3
setValue(d, c("b", "c"), list(NULL, 4L))
hasKey(d, c("a", "b", "missing"))                # TRUE TRUE FALSE
getValue(d, c("b", "missing"), default = NA)     # list(NULL, NA)
update(d, c("c", "d"), 5:6)
update(d, dictionary(e = 7L))
delete(d, c("a", "b"))
toList(d)                                        # list(c = 5L, d = 6L, e = 7L)
```

```R
# Function and indexing style
dict <- recollections::dictionary()
dict['foo'] <- 1L
setValue(dict, 'bar', 2L)
dict['foo'] # 1L
getValue(dict, 'bar')  # 2L

# Pipes
dict <- recollections::dictionary() |>
  setValue('foo', 1L) |>
  setValue('bar', 2L)
dict['bar'] # 2L
dict['foo'] # 1L
```

## Lazy sequences

```R
cycleSeq <- cycleSequence(5, 25, 5)
unlist(take(cycleSeq, 10L))  # [1]  5 10 15 20 5 10 15 20 5 10

primeSeq <- recollections::primeSequence()
for (i in 1:10) {
  cat(nextItem(primeSeq), ' ')  # 2  3  5  7  11  13  17  19  23  29
}
unlist(takeWhile(primeSeq, \(val) val < 50L))  # [1] 31 37 41 43 47
unlist(take(primeSeq, 5L))  # [1] 53 59 61 67 71

stepSeq <- stepSequence(5L, 4L)
unlist(take(stepSeq, 10L))  # [1]  5  9 13 17 21 25 29 33 37 41
```

# API

The data structures have the following S3-methods (where applicable):

- `clear()` clears the contents of a container
- `empty()` check for emptiness
- `filter()` find all elements that satisfy a test
- `keys()` gathers all keys in a container
- `map()` applies a function to all values in a container
- `pop()` removes the top item from a container
- `push()` adds an element to a container
- `setValue()` sets a value for a key
- `size()` the size of a container
- `top()` the top item from a container
- `topAndPop()` returns and removes the top element of a container
