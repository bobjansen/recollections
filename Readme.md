# recollections

R collections for data that arrives in batches. Keep running counts, look up
many keys at once, or keep the highest-priority items as they arrive.

## What did we sell today?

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
prices <- dictionary()
prices[menu] <- c(3, 2, 4, 3.50)
units <- sold[menu]
revenue <- units * unlist(prices[menu], use.names = FALSE)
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

## What about a million orders?

On one Linux machine with R 4.5.2, counting 100 batches of 10,000 orders
across 100 menu items took **6.1 ms** with `counter()`, **13.4 ms** with
`match()` and `tabulate()`, and **26.2 ms** with `factor()` and `table()`.

These are medians of 21 runs with input generation excluded. All three
returned identical counts in menu order. The [benchmark](benchmarks/orders.R)
uses a fixed menu. A counter also accepts new items as they appear.

## Install from a checkout

With R 4.1 or later, a C++17 compiler and the `pak` package, run
`pak::local_install()` from the repository root. The counter and dictionary
use the bundled [ankerl headers](https://github.com/martinus/unordered_dense/tree/v5.5.0).

## More examples

### Dictionary

For multiple keys, supply one value per key. Values are matched by position
without recycling. A single key can still hold an entire vector or list.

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
| Inspect a collection | `size()`, `empty()`, `keys()`, `toList()` |
| Read or change entries | `hasKey()`, `getValue()`, `setValue()`, `update()`, `delete()`, `clear()` |
| Transform a dictionary | `map()`, `filter()` |
| Work with queues | `push()`, `top()`, `pop()`, `topAndPop()` |
| Read a sequence | `peek()`, `nextItem()`, `take()`, `takeWhile()` |

</details>
