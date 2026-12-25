# recollections

R collections for data that arrives in batches. Keep running counts, look up
many keys at once, or keep the highest-priority items as they arrive.

## Explore the installed examples

```r
library(recollections)
catalog <- showcase()
catalog[c("id", "title", "functions")]
showcase("aoc/2024/day11")
readLines(showcase("leetcode/top_k_frequent", run = FALSE))
```

The [catalog](inst/showcases/index.csv) ships with the package. Filter its
`functions` column to find examples of a particular operation. Each ID runs a
small example in a private environment and returns its result. Use
`run = FALSE` to get the installed source path for inspection or reuse.

| Try with `showcase(id)` | What the example demonstrates |
|---|---|
| `graphs/maze` | Find a shortest path using a deque and a visited set, one layer at a time. |
| `graphs/build_order` | Find tasks that can run together and detect dependency cycles. |
| `streams/inventory` | Ignore retried shipments and apply signed quantities to stock. |
| `streams/slow_requests` | Keep the three slowest requests across batches, resolving ties by arrival. |
| `aoc/2025/day07` | Count beam splits and timelines in one pass with a weighted Counter. |

To reuse an algorithm with your own input, load it in a separate environment.

```r
build <- new.env()
sys.source(showcase("graphs/build_order", run = FALSE), envir = build)
build$build_stages(list(fetch = character(), test = "fetch", docs = "fetch"))
# Stage 1 runs fetch. Stage 2 can run test and docs together.
```

## What are people searching for during an outage?

Halfway through a million help-centre searches, checkout breaks. How soon
does "checkout" appear in the day's top three?

```r
demo(top_words, package = "recollections", echo = FALSE, ask = FALSE)
```

The [demo](demo/top_words.R) simulates 100 batches of 10,000 searches.
Each row shows the cumulative ranking at that point.

| Searches so far | 1st | 2nd | 3rd |
|---:|---|---|---|
| 500,000 | login · 49,741 | refund · 30,163 | shipping · 20,096 |
| 750,000 | login · 49,741 | refund · 40,173 | **checkout · 25,105** |
| 1,000,000 | refund · 50,255 | **checkout · 49,898** | login · 49,741 |

### The challenge in two lines of R

[LeetCode 692, Top K Frequent Words](https://leetcode.com/problems/top-k-frequent-words/)
adds a wrinkle. When two words have the same count, the alphabetically earlier
word wins, even if it appeared later.

```r
library(recollections)
topKFrequent <- function(words, k) names(mostCommon(counter(words), k))

topKFrequent(c("refund", "login", "crash", "login"), 2)
# [1] "login" "crash"
```

For a live feed, keep the counter and add each batch as it arrives. You
can discard the original searches and still ask for a different number of
results later.

```r
searches <- counter(c("refund", "login", "crash", "login"))
update(searches, c("checkout", "checkout", "checkout", "refund"))
mostCommon(searches, 3)
# checkout    login   refund
#        3        2        2
```

The counter keeps one count per distinct term. To rank them, `mostCommon()`
scans the counts once and keeps only the best *k* candidates in a heap.
Ties use UTF-8 byte order, which gives alphabetical order for lowercase English.

### Time to count and rank one million searches

| Distinct terms | Base R table + order | Base R match + tabulate + order | recollections |
|---:|---:|---:|---:|
| 1,000 | 37.4 ms | 21.5 ms | **6.9 ms** |
| 80,881 | 405.6 ms | 45.2 ms | **39.7 ms** |

The [benchmark](benchmarks/top_words.R) checks that all three methods return
identical top-ten names and counts. It times a single vector of simulated
terms with a skewed frequency distribution, separately from the streaming
demo. These are local medians of 11 runs on Linux with R 4.5.2, excluding
data generation. The advantage over `match()` narrows with more distinct terms.

## Add weights by key

Warehouse reports already contain quantities. Count a shipment in one batch
and use negative weights for returns.

```r
library(recollections)
stock <- counter(c("tea", "coffee", "tea"), weights = c(10, 4, 5))
update(stock, c("tea", "coffee"), weights = c(-2, 3))
stock[c("tea", "coffee", "cocoa")]  # 13 7 0
data.frame(item = keys(stock), units = values(stock))
```

Weights default to one. Supply one finite weight per observation. Duplicate
keys accumulate in order, and a zero balance keeps its key. Invalid weights
and overflow leave the whole batch unapplied.

Choose the count type independently of the key type. The default is
`count = "integer"`. Use `"double"` for fractional weights or `"integer64"`
for exact large counts. The optional bit64 package also lets you supply
integer64 keys. Start large integers from decimal strings to preserve every digit.

```r
hours <- counter(count = "double")
update(hours, c("design", "design"), weights = c(1.5, 0.75))
hours["design"]  # 2.25

if (requireNamespace("bit64", quietly = TRUE)) {
  ids <- bit64::as.integer64(c("9007199254740992", "9007199254740993"))
  hits <- counter(ids, count = "integer64", weights = c(2^31, 1))
  update(hits, ids[2], weights = bit64::as.integer64("9007199254740993"))
  as.character(hits[ids])  # "2147483648" "9007199254740994"
}
```

## Advent of Code in R

How many stones will you have after 75 blinks? For the example in
[2024 Day 11 — Plutonian Pebbles](inst/showcases/advent-of-code/README.md),
the answer is over 65 trillion. A typed Dictionary gives each distinct
stone label a row number so the simulation fits in a handful of R vectors.
A weighted Counter can also track the population directly. Try both parts
and compare five solutions on your own input.

## One trillion combinations, two lines of R

[4Sum II](https://leetcode.com/problems/4sum-ii/) asks how many ways you
can pick one number from each of four vectors and get a sum of zero.
Repeated values count separately. The trick is that **a + b = −(c + d)**.

```r
library(recollections)
fourSumCount <- function(a, b, c, d) {
  pairs <- counter(outer(a, b, "+"))
  sum(pairs[-outer(c, d, "+")])
}

fourSumCount(c(1L, 1L), c(2L, 2L), c(-3L, 0L), c(0L, 0L))
# [1] 8
```

Four pairs make 3 and two pairs make −3. Those give eight matches.
With 1,000 numbers per vector, the same code considers two million
pair sums to count matches among a trillion possible tuples. It uses
quadratic time on average and quadratic space.

```r
demo(four_sum, package = "recollections", echo = FALSE, ask = FALSE)
# Possible tuples: 1,000,000,000,000
# Matching tuples: 331,889,155
```

### How much do numeric keys help?

| Pair sums | Character Counter | Base R match + tabulate | Base R dense histograms | Numeric Counter |
|---|---:|---:|---:|---:|
| Compact integers | 227.8 ms | 32.3 ms | **14.3 ms** | 16.4 ms |
| Wide-range integers | 1,483.7 ms | 139.4 ms | — | **98.0 ms** |
| Exact binary fractions | 1,079.2 ms | 87.0 ms | — | **50.9 ms** |

[Reproduce the comparison](benchmarks/four_sum.R). Local medians of seven
runs on Linux with R 4.5.2, including both calls to `outer()`. The matching
column shows the faster of two base R implementations. Dense histograms
are a good choice when sums cover a small integer range. They need a bin
for every integer in the range, so we skipped them for wide or fractional
sums. All timed methods gave the same answers.

### Choosing a key type

```r
visits <- counter(type = "integer")
update(visits, c(42L, 7L, 42L))
visits[c(7, 42, 99)]  # 1 2 0

weights <- counter(c(1.25, 2.5, 1.25))
keys(weights)          # 1.25 2.50
```

Plain integer and double vectors and matrices now select numeric keys
automatically. Look them up with numbers. For the previous string-key
behavior, use `counter(x, type = "character")` or `counterFromList(x)`.
An empty `counter()` still starts with character keys. Double keys use exact
equality, so round inputs first if you need approximate grouping. For 4Sum
use inputs whose pair sums fit the numeric type and contain no missing values.

## Install from a checkout

With R 4.1 or later, a C++17 compiler and the `pak` package, run
`pak::local_install()` from the repository root. The counter and dictionary
use the bundled [ankerl headers](https://github.com/martinus/unordered_dense/tree/v5.5.0).

## More examples

<details>
<summary>Track café sales and revenue with a counter and a dictionary</summary>

### What did we sell today?

Each order is a drink name. Start a tally in the morning and add the afternoon
orders to the same counter.

```r
library(recollections)

menu <- c("coffee", "tea", "cocoa", "juice")
sold <- counter(c("coffee", "tea", "coffee"))
sold[menu]  # 2 1 0 0

update(sold, c("cocoa", "coffee", "tea"))
sold[menu]  # 3 2 1 0
```

You can discard each batch after counting it. Ask for drinks in any order,
and a drink that hasn't sold yet gets a zero.

Now look up the prices in the same order and calculate revenue.

```r
prices <- dictionary(value = "double")
prices[menu] <- c(3, 2, 4, 3.50)
units <- sold[menu]
revenue <- units * prices[menu]
data.frame(drink = menu, units, revenue)
sum(revenue)  # 17
```

| Drink | Units | Revenue |
|:---|---:|---:|
| Coffee | 3 | $9 |
| Tea | 2 | $4 |
| Cocoa | 1 | $4 |
| Juice | 0 | $0 |
| **Total** | **6** | **$17** |

Run the [full demo](demo/cafe.R) to see both the morning and closing reports.

```r
demo(cafe, package = "recollections", echo = FALSE, ask = FALSE)
```

**Updates happen in place.** If you write `backup <- sold`, both names refer to
the same counter. Use `toList(sold)` to take a snapshot of the counts.

### What about a million orders?

On one Linux machine with R 4.5.2, counting 100 batches of 10,000 orders
across 100 menu items took **6.1 ms** with `counter()`, **13.4 ms** with
`match()` and `tabulate()`, and **26.2 ms** with `factor()` and `table()`.

These are medians of 21 runs with input generation excluded. All three
returned identical counts in menu order. The [benchmark](benchmarks/orders.R)
uses a fixed menu. A counter also accepts new items as they appear.

</details>

### Deque

A double-ended queue can serve as a FIFO queue, a stack or a rolling window.
Pushes preserve the input order. Pops return items in the order they leave.

```r
library(recollections)
q <- deque(3:4)
pushLeft(q, 1:2)
pushRight(q, 5:6)
popLeft(q, 2)         # 1 2
peekRight(q, 2)       # 6 5
popRight(q)           # 6
values(q)             # 3 4 5
popLeft(q, NULL)      # drain the queue
```

With a capacity, a push evicts items from the opposite end. The buffer
reuses space as the window advances.

```r
recent <- deque(type = "double", maxlen = 3)
pushRight(recent, c(20.1, 21.3))
pushRight(recent, c(21.9, 22.4))
values(recent)        # 21.3 21.9 22.4
showcase("graphs/maze")  # 8 steps
```

Initial vectors infer their storage type. Options are logical, integer,
double, character, integer64 (with bit64) and list. An empty `deque()` stores
list elements. Use `pushRight(q, list(object))` on a list deque to enqueue
an entire object. Pops from a list deque always return a list.

The [maze solver](inst/showcases/graphs/maze.R) drains the current layer in
one call and enqueues unseen neighbors in batches. Batching matters when
each item would otherwise require a separate call from R into C++. See the
[deque benchmark](benchmarks/deque.R) for a comparison with an indexed R
vector, Rcpp Modules, external pointers and a loop in C++.

For a rolling window of 10,000 integers updated with 1,000 batches of 1,000,
the local medians were **1.81 ms** for the bounded deque, **4.13 ms** for
a preallocated R ring buffer specialized to aligned batches, and **41.80 ms**
for repeated `tail(c(window, batch), capacity)`. All three returned the same
window over 11 runs on Linux with R 4.5.2.

Scalar calls have a cost. In a separate FIFO test, individually pushing
and popping 10,000 integers took 25.69 ms with the deque and 0.67 ms with
manual indices into a preallocated R vector. The deque took 0.035 ms when
the same work was done with one batch push and one batch pop.

### Set

Which visitors are new today? A set keeps each ID once, even when a visitor
shows up in several batches.

```r
library(recollections)
seen <- set(c(10L, 20L, 10L))
today <- set(c(20L, 30L, 30L, 40L))

sort(values(today - seen))          # 30 40
values(today & seen)                # 20
length(today | seen)                # 4

update(seen, today)
hasKey(seen, c(40L, 50L, 10L))       # TRUE FALSE TRUE
delete(seen, 20L)
length(seen)                        # 3
```

Start empty with `set(type = "integer")`, `set(type = "double")` or
`set()` for character data. `hashSet()` is an alias. Missing elements are
rejected. Element order is unspecified. The operators return independent
sets, while `update()`, `push()`, `delete()` and `clear()` mutate by reference.

Use `hasKey(seen, batch)` for repeated membership checks. Base R's
`batch %in% values(seen)` takes a snapshot and builds a new lookup table.

| 10,000 queries against 100,000 IDs | Existing Set | Build Set and query | Base R `%in%` |
|---|---:|---:|---:|
| Integer | 0.14 ms | 1.59 ms | 1.63 ms |
| Double | 0.23 ms | 2.48 ms | 2.21 ms |
| Character | 0.58 ms | 6.32 ms | 1.97 ms |

[Reproduce the benchmark](benchmarks/set.R). Local medians of 31 runs on
Linux with R 4.5.2. The base column uses the original vector. For a single
batch of character queries, base R wins. Reusing the Set pays off across batches.

### Dictionary

Build a lookup table from two vectors. The dictionary infers the types,
so you can use the result directly in calculations.

```r
library(recollections)
prices <- dictionary(keys = c(101L, 203L), values = c(3.50, 2))
order <- c(203L, 101L, 203L)
sum(prices[order])                              # 7.5
prices[c(101, 999)]                             # 3.5 NA
getValue(prices, c(101, 999), default = 0)      # 3.5 0

stock <- dictionary(key = "integer", value = "integer")
stock[c(101, 203)] <- c(20L, 12L)
stock[order]                                    # 12 20 12
length(stock)                                   # 2
values(stock)                                   # 20 12
stock
# Dictionary<integer, integer> [2]
#   101 -> 20
#   203 -> 12
```

Keys can be character, integer or double. Values can be logical, integer,
double, character or list. Double keys use exact equality. Missing keys in a
query return a typed NA for atomic values. Use `hasKey()` to distinguish an
absent entry from a stored NA. Assign one value per key without recycling.

**Compatibility.** When constructing from atomic vectors, use
`value = "list"` for the previous list results and `key = "character"`
for string keys. The names `key` and `value` are now constructor arguments.
Use `dictionary(lst = list(key = 1, value = 2))` to store them as entries.

An empty `dictionary()` still accepts arbitrary R objects. In this mode a
single key can hold an entire vector or list.

```r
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

<details>
<summary>Single keys and pipes</summary>

```r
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

</details>

### Keep the two most urgent tickets

```r
tickets <- boundedPriorityQueue(2L)
setValue(tickets, 5L, "Printer jam")
setValue(tickets, 9L, "Checkout offline")
setValue(tickets, 2L, "Update signage")
topAndPop(tickets)  # "Checkout offline"
top(tickets)        # "Printer jam"
```

### Lazy sequences

```r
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

## Other collections

- `priorityQueue()` keeps integers in priority order.
- `stringBuilder()` collects text chunks for `toString()`.
- `integerSequence()` generates natural numbers on demand.

Use `help(package = "recollections")` for the function reference.

<details>
<summary>Common operations</summary>

| Task | Functions |
|:---|:---|
| Inspect a collection | `length()`, `values()`, `size()`, `empty()`, `keys()`, `toList()` |
| Read or change entries | `hasKey()`, `getValue()`, `setValue()`, `update()`, `delete()`, `clear()` |
| Work at either end of a deque | `pushLeft()`, `pushRight()`, `popLeft()`, `popRight()`, `peekLeft()`, `peekRight()` |
| Transform a dictionary | `map()`, `filter()` |
| Work with queues | `push()`, `top()`, `pop()`, `topAndPop()` |
| Read a sequence | `peek()`, `nextItem()`, `take()`, `takeWhile()` |

</details>
