# Review of `recollections`

I think this project is absolutely worth reviving. There is a compelling package here, particularly if you lean into **mutable collections, streaming algorithms and efficient incremental computation in R**.

Your original idea of bringing Python's `collections` and `itertools` functionality to R is a good starting point. I'd expand that ambition somewhat.

I reviewed the R and C++ implementations, built the package, ran the tests, wrote some additional probes, benchmarked it against base R, and experimented with an optimization.

I left your working tree untouched, including your existing uncommitted changes.

## 1. The most interesting discovery

There are some enormous performance improvements available with relatively little effort.

I benchmarked the committed version against a small experimental change to `dictionary.h`, which preallocates R lists instead of growing them incrementally.

| Operation | Current | Experimental | Speedup |
|---|---:|---:|---:|
| Dictionary lookup, 1,000 keys | 2.57 ms | 0.118 ms | **22×** |
| `toList()`, 1,000 entries | 10.77 ms | 0.043 ms | **251×** |
| `toList()`, 2,000 entries | 39.02 ms | 0.090 ms | **432×** |
| `toList()`, 4,000 entries | 145.48 ms | 0.170 ms | **854×** |

These are local median timings on R 4.5.2, with relatively small benchmark samples. The experimental implementation passed all 84 existing tests, and I separately verified the names and values of the 4,000-entry result.

The issue is here in [dictionary.h](src/dictionary.h).

```cpp
List list = List::create();
for (auto const& kv : innerMap) {
  list[kv.first] = kv.second;
}
```

Repeatedly growing an R list is extraordinarily expensive.

The replacement is straightforward.

```cpp
List list(size());
CharacterVector names(size());

int i = 0;
for (auto const& kv : innerMap) {
  names[i] = kv.first;
  list[i++] = kv.second;
}

if (!empty()) list.attr("names") = names;

return list;
```

The empty-list guard is a final adjustment to preserve the original empty result, added after benchmarking.

This is the kind of optimization I'd systematically apply throughout the package.

## 2. How competitive is it with R?

Some additional measurements from the committed version.

| Operation | recollections | Base R |
|---|---:|---:|
| Count 10,000 strings, 100 distinct | 168.72 ms | 0.52 ms (`table`) |
| Read 1,000 keys individually | 17.80 ms | 0.52 ms (environment) |
| Read 1,000 keys in bulk | 2.57 ms | 0.11 ms (`mget`) |
| Read 1,000 keys in bulk, optimized | 0.118 ms | 0.11 ms (`mget`) |

The results are quite revealing.

Your optimized dictionary can already get close to native R environment performance for bulk reads. The current counter is approximately **322× slower than `table()`** for this workload.

The main architectural issue is how often execution crosses the R/C++ boundary.

For example, [counter.R](R/counter.R) currently does this.

```r
for (elem in lst) {
  tryCatch({
    val <- container$at(elem)
    container$insert(elem, val + 1L)
  }, error = function(e) container$insert(elem, 1L))
}
```

Every element involves multiple Rcpp module calls, R arithmetic, and potentially an exception.

I'd move the entire operation into C++, using a dedicated counter implementation.

```cpp
void update(const CharacterVector& values) {
  for (auto value : values) {
    ++counts[as<std::string>(value)];
  }
}
```

With appropriate missing-value handling and overflow checks, this would be a much better foundation.

**The guiding principle I'd adopt is that R expresses the operation and C++ performs the iteration.**

---

# 3. Correctness review

There are several issues I'd address before adding features.

The committed version passed all 84 tests. Your current working tree failed 17 of 84, primarily because of unfinished dictionary changes.

### 🔴 Critical and high-priority issues

| Location | Finding |
|---|---|
| [R/dictionary.R:49](R/dictionary.R#L49) | An uncommitted `sum <- sum +` expression breaks dictionary retrieval. The surrounding `tryCatch` silently converts the error into `NULL`. |
| [src/dictionary.h:18](src/dictionary.h#L18) | The constructor indexes values using the number of keys without validating equal lengths. Shorter values can cause out-of-bounds access. |
| [src/bounded_priority_queue.h:41](src/bounded_priority_queue.h#L41) | A full queue always evicts its smallest entry, even when the incoming priority is smaller. |
| [R/priorityQueue.R:64](R/priorityQueue.R#L64) | `toList()` calls `$list()`, which doesn't exist on the C++ class. |
| [src/priority_queue.h](src/priority_queue.h) | The underlying `toList()` implementation empties the queue during conversion. |
| [src/sequence.h:85](src/sequence.h#L85) | Cycle wrapping produces unexpected results and can escape the specified range. |
| [src/sequence.h:106](src/sequence.h#L106) | `prime * prime` can overflow a signed integer. |
| [R/counter.R:43](R/counter.R#L43) | A missing key in a multiple-key lookup causes the entire result to become zero. |

### The bounded priority queue needs a redesign

Consider this example, which I reproduced.

```r
q <- boundedPriorityQueue(2L, `10` = "a", `20` = "b")

setValue(q, 1L, "c")

toList(q)
```

The current result is:

```r
$`1`
[1] "c"

$`20`
[1] "b"
```

For a top-K queue, you'd expect priorities 10 and 20 to survive.

There is a second problem. `std::map` only supports unique priorities. Inserting another value with priority 20 can evict an existing item and subsequently fail to insert the new one, shrinking the queue.

I'd implement two clearly defined structures.

- **Priority queue** supporting arbitrary payloads, duplicate priorities and stable tie-breaking.
- **Top-K collector** retaining the best K observations encountered so far.

A min-heap works particularly well for the latter.

### Dictionary error handling is too permissive

```r
tryCatch({
  container$container$at(key)
}, error = function(e) NULL)
```

This hides essentially every implementation error. The current working tree demonstrates exactly why that is dangerous.

I'd implement explicit missing-key handling in C++ and provide distinct operations.

```r
d[["missing"]]                   # NULL
getValue(d, "missing", default = 42)
hasKey(d, "missing")              # FALSE
getRequired(d, "missing")         # Error
```

This also allows you to distinguish an absent key from a stored `NULL`.

### Lazy sequence semantics need clarification

Currently:

```r
unlist(take(cycleSequence(1, 3), 7))
# 1 2 3 2 3 2 3
```

And with a sufficiently large step:

```r
unlist(take(cycleSequence(1, 3, 10), 5))
# 1 9 17 25 33
```

The documentation describes an exclusive endpoint, while existing tests and examples imply different behavior.

I'd define separate concepts.

```r
cycle(c(1, 2, 3))
# 1 2 3 1 2 3 ...

cycleRange(1, 5, step = 2)
# 1 3 5 1 3 5 ...
```

Also add input validation for negative `take()` sizes, missing values, invalid ranges, zero steps and arithmetic overflow.

---

# 4. Rethinking the public API

I like the decision to put S3 wrappers around C++ implementations. I'd retain that general approach.

The API could feel considerably more natural to R users.

## Dictionary

I'd aim for something like this.

```r
d <- dictionary(a = 1, b = 2)

d[["a"]]
# 1

d[["c"]] <- 3

d[c("a", "c")]
# $a
# [1] 1
#
# $c
# [1] 3

length(d)
# 3

names(d)
# "a" "b" "c"

as.list(d)

hasKey(d, "a")

delete(d, "b")

getValue(d, "missing", default = 0)
```

Supporting standard R generics would make this considerably easier to discover.

| Current | Additional idiomatic R method |
|---|---|
| `size(x)` | `length(x)` |
| `toList(x)` | `as.list(x)` |
| `keys(x)` | `names(x)` |
| `getValue(x, key)` | `x[[key]]` |
| `setValue(x, key, value)` | `x[[key]] <- value` |
| `empty(x)` | `isEmpty(x)` |

I'd keep the current functions as aliases where useful.

### Make reference semantics explicit

One of the biggest surprises for an R user will be this.

```r
a <- dictionary(x = 1)
b <- a

b["x"] <- 42

a["x"]
# 42
```

This is potentially one of the package's strongest features, provided it is very clearly documented.

I'd introduce:

```r
b <- clone(a)
```

And document the difference between copying a container and copying its contents.

Also consider explicit serialization support. Rcpp-backed objects need a strategy for surviving `saveRDS()` and `readRDS()`, workspace restores and transfers to parallel workers.

### Improve printing

Currently, printing a dictionary produces:

```r
[1] "Dictionary container"
```

I'd prefer something informative and bounded.

```r
<Dictionary> 4 entries
  "name"     → "Bob"
  "country"  → "NL"
  "age"      → 35
  "scores"   → <integer [100]>
```

Or:

```r
<PriorityQueue> 124 entries
  mode: max
  top:  98.7
```

Avoid materializing the entire collection just to print a preview.

### Make mutation pipe-friendly

Your README already suggests this usage.

```r
dictionary() |>
  setValue("foo", 1L) |>
  setValue("bar", 2L)
```

I'd make every mutating operation return the container invisibly, unless the operation explicitly returns a removed value.

Currently `clear()`, `push()` and other methods behave inconsistently across classes.

---

# 5. Data structures I'd add

This is where the project could become really interesting.

## Tier 1 — The core collections

| Structure | Implementation | Why I'd add it |
|---|---|---|
| **Deque** | `std::deque` | Efficient insertion and removal at both ends |
| **Queue** | `std::deque` | Breadth-first search, scheduling, simulation |
| **Stack** | `std::vector` | Parsing, traversal, backtracking |
| **Hash set** | `std::unordered_set` | Incremental membership checks and deduplication |
| **Default dictionary** | Hash map | Grouping and automatic initialization |
| **Counter** | Dedicated typed hash map | Incremental frequency counting |
| **Ordered dictionary** | Hash map plus insertion order | Predictable iteration |
| **Multimap** | Hash map of vectors | One-to-many relationships |
| **Ring buffer** | Fixed-capacity vector | Streaming data and rolling windows |
| **Priority queue** | Binary heap | Scheduling, optimization and graph algorithms |

The deque would be my first addition.

```r
q <- deque(1:5)

pushLeft(q, 0)
pushRight(q, 6)

popLeft(q)
# 0

popRight(q)
# 6
```

And a bounded deque becomes a useful streaming primitive.

```r
window <- deque(maxlen = 3)

pushRight(window, 1:5)

as.integer(window)
# 3 4 5
```

## Tier 2 — More specialized structures

| Structure | Applications |
|---|---|
| **Disjoint-set / Union-Find** | Connected components, clustering, graph problems |
| **Trie** | Prefix matching, autocomplete, string dictionaries |
| **LRU cache** | Memoization and bounded caches |
| **Bitset** | Compact membership, Boolean algebra |
| **Bloom filter** | Approximate membership for large datasets |
| **Fenwick tree** | Incremental cumulative sums and range queries |
| **Segment tree** | Dynamic range minima, maxima and aggregates |
| **Indexed priority queue** | Efficient priority updates and shortest paths |
| **Interval tree** | Overlap queries, scheduling, genomic intervals |
| **Sparse set** | Fast integer membership and deletion |

These are especially interesting because implementing them efficiently in ordinary R can be cumbersome.

## Tier 3 — Streaming and approximate data structures

This could become a distinctive part of the package.

- HyperLogLog for approximate distinct counts.
- Count-Min Sketch for approximate frequencies.
- T-digest or KLL sketches for approximate quantiles.
- Reservoir sampling.
- Streaming heavy hitters.
- Online variance and covariance.
- Mergeable aggregate states.

For example:

```r
stats <- runningStats()

update(stats, first_chunk)
update(stats, second_chunk)

mean(stats)
var(stats)
sd(stats)
```

Or:

```r
h <- hyperLogLog()

update(h, customer_ids)

estimate(h)
```

The ability to process data incrementally while retaining a small state would be compelling for R users working with large datasets.

---

# 6. Turn `Counter` into a flagship feature

Python's `Counter` is a lovely abstraction. Your current implementation is a good seed for it.

I'd aim for this.

```r
x <- counter(c("a", "b", "a", "c", "a", "b"))

x[["a"]]
# 3

x[["missing"]]
# 0

mostCommon(x, 2)
#   key count
# 1   a     3
# 2   b     2

increment(x, "a")

update(x, c("a", "d", "d"))

total(x)

elements(x)
```

And support counter algebra.

```r
a <- counter(c("a", "a", "b"))
b <- counter(c("a", "c"))

a + b
a - b

union(a, b)
intersect(a, b)
```

The really valuable use case is repeated updates.

```r
counts <- counter()

for (chunk in chunks) {
  update(counts, chunk$category)
}

mostCommon(counts, 20)
```

That is where I'd benchmark it against `table()`, `tabulate()` and `data.table`.

A single call to `table()` is already extremely efficient. Incrementally maintaining a frequency table across thousands of chunks is a different workload, and one that suits your design well.

---

# 7. Algorithms and lazy iteration

I'd develop your sequence implementation into a counterpart to Python's `itertools`.

## Generators

```r
countFrom(10, step = 2)
cycle(letters)
repeatValue("hello")
primeSequence()
fibonacciSequence()
```

## Combinators

```r
chain(a, b, c)
zip(a, b)
enumerate(x)
pairwise(x)
batched(x, 100)
slidingWindow(x, 5)
accumulate(x, sum)
```

## Consumers

```r
take(x, 100)
takeWhile(x, predicate)
drop(x, 10)
collect(x)
first(x)
```

## Combinatorics

```r
permutations(letters, 3)
combinations(letters, 4)
product(1:5, letters)
```

Lazy combinatorics in particular could be very useful.

```r
combinations(1:100, 10) |>
  take(5)
```

There are over 17 trillion possible combinations in that example. The ability to generate only the first five without materializing the full result is a great demonstration of the value of the package.

### Optimize sequence output

Currently, `take()` produces a list of boxed R objects.

```r
unlist(take(integerSequence(), 100000))
```

For integer sequences, return an integer vector directly.

```r
take(integerSequence(), 100000)
```

A specialized implementation can allocate the result once.

```cpp
IntegerVector take(int n) {
  IntegerVector result(n);

  for (int i = 0; i < n; ++i) {
    result[i] = nextInteger();
  }

  return result;
}
```

Similarly, [takeWhile()](R/lazySequence.R#L93) currently repeatedly concatenates its output.

```r
output <- c(output, nextItem(sequence))
```

This has the same general allocation problem as the dictionary conversion.

---

# 8. C++ architecture

I'd make a few foundational changes before the package grows substantially.

## Separate algorithms from R integration

At present, most structures directly store `RObject` and contain Rcpp-specific logic.

I'd gradually work toward this layout.

```text
src/
├── core/
│   ├── counter.hpp
│   ├── deque.hpp
│   ├── heap.hpp
│   ├── dictionary.hpp
│   ├── ring_buffer.hpp
│   └── union_find.hpp
├── algorithms/
│   ├── top_k.hpp
│   ├── sequences.hpp
│   └── streaming.hpp
├── bindings/
│   ├── counter.cpp
│   ├── dictionary.cpp
│   └── queue.cpp
└── RcppExports.cpp
```

This makes the algorithms independently testable, reusable and easier to benchmark.

## Introduce typed collections

A dictionary storing arbitrary R objects is useful. But an integer-to-integer mapping should be able to avoid boxing every element into an R object.

```r
dictionary(key = "character", value = "integer")

hashSet(type = "integer")

deque(type = "double")
```

Possible C++ implementations include:

```cpp
std::unordered_map<std::string, int>
std::unordered_map<int, double>
std::unordered_set<int>
std::deque<double>
```

I'd retain a generic R-object implementation and specialize the common numeric and character cases.

## Benchmark alternatives to Rcpp Modules

Rcpp Modules made this project straightforward to implement, but their dispatch overhead deserves attention.

I'd benchmark:

- Existing Rcpp Modules.
- Rcpp exported functions with external pointers.
- Direct `.Call` bindings for exceptionally hot operations.

I'd do that after implementing bulk operations. Your measurements suggest that batching and allocation improvements are likely to deliver the largest immediate gains.

## Other C++ improvements

- Reserve hash-map capacity during bulk construction.
- Avoid unnecessary string and container copies.
- Use `const auto&` when iterating over strings.
- Move completed maps into their destinations.
- Add consistent include guards.
- Remove `using namespace Rcpp` from headers.
- Add interrupt checks to long-running operations.
- Handle integer overflow and R's `NA` representation explicitly.
- Specify duplicate-key behavior.
- Prevent callbacks from invalidating containers while `map()` and `filter()` iterate over them.

In particular, the current [string_builder.cpp](src/string_builder.cpp) maintains an unused `sizes` vector and copies strings during output construction. Both are easy improvements.

I'd also investigate whether a growing `std::string` provides a simpler implementation than storing every individual chunk.

---

# 9. Testing and benchmarking

You already have a reasonable starting point with `tinytest`. I'd keep it and expand coverage substantially.

### Property-based and differential tests

Compare the implementation to a simple reference after randomly generated operations.

For example, a priority queue should satisfy:

```r
x <- sample.int(100000, 1000)

q <- priorityQueue()
push(q, x)

result <- drain(q)

identical(result, sort(x, decreasing = TRUE))
```

For a bounded top-K collector:

```r
identical(
  topK(x, 10),
  head(sort(x, decreasing = TRUE), 10)
)
```

Test those properties across many seeds, sizes and input distributions.

### Edge cases

- Empty collections.
- Single-element collections.
- Duplicate priorities.
- Missing keys.
- Stored `NULL` values.
- `NA`, `NaN` and infinities.
- Unicode strings.
- Negative and zero capacities.
- Mismatched vector lengths.
- Reference aliasing.
- Garbage collection.
- Serialization.
- Mutation during callbacks.
- Interrupted computations.

I'd replace the existing test that asserts R's major version is exactly `4` with a proper minimum version declaration in `DESCRIPTION`.

### Establish a benchmark suite

The existing benchmark scripts are useful beginnings, but I'd organize them around workloads.

```text
benchmarks/
├── dictionary.R
├── counter.R
├── queue.R
├── top_k.R
├── string_builder.R
├── sequences.R
└── streaming.R
```

Compare against:

- Base R lists and environments.
- `utils::hashtab`.
- `table()` and `tabulate()`.
- `data.table`.
- `fastmap`.
- `collections`.
- `Rcpp` implementations of equivalent algorithms.

Measure construction, scalar operations, bulk operations, memory consumption, conversion and end-to-end workloads independently.

The important result is knowing **when users should reach for recollections**.

---

# 10. Package maintenance

A handful of housekeeping improvements would make this feel like a modern R package.

- Restore the benchmark vignette to `vignettes/`.
- Update the README to include the counter and integer sequence.
- Add a `pkgdown` website.
- Add GitHub Actions for Linux, macOS and Windows.
- Run `R CMD check` in CI.
- Add sanitizer builds for native code.
- Remove the custom stripping logic in [src/Makevars](src/Makevars).
- Remove or complete the unfinished linked list and palindrome example.
- Document mutation semantics and complexity for every operation.
- Avoid masking `stats::filter` unnecessarily.
- Standardize class naming, particularly `boundedPriorityQueue` versus `PriorityQueue`.

I'd also reconsider how much of the internal Rcpp module surface is exposed to users. The public S3 interface should be sufficient for most operations.

---

# 11. What I would build first

If this were my project, I'd organize the next few releases as follows.

| Release | Focus | Deliverables |
|---|---|---|
| **0.2.0** | Correctness and performance | Fix existing bugs, preallocation, bulk APIs, native counter, regression tests |
| **0.3.0** | Core collections | Deque, stack, queue, hash set, ring buffer, improved priority queue |
| **0.4.0** | R integration | Standard generics, typed containers, cloning, serialization, improved printing |
| **0.5.0** | Algorithms | Top-K, sliding windows, Union-Find, lazy combinatorics |
| **0.6.0** | Streaming | Online statistics, mergeable counters, approximate structures |
| **1.0.0** | Stable public API | Complete documentation, cross-platform CI, benchmarks and compatibility guarantees |

## My five highest-priority changes

1. **Fix the correctness issues and strengthen the test suite.**
2. **Move counting into a dedicated native implementation.**
3. **Implement bulk operations and eliminate incremental R-vector growth.**
4. **Build a high-quality deque, ring buffer and top-K collector.**
5. **Make the API feel like native R while explicitly documenting reference semantics.**

---

## Overall assessment

I really like the name `recollections`, too. I'd keep it.

The positioning I'd aim for is:

> **recollections — Efficient mutable data structures, lazy iterators and streaming algorithms for R.**

The real opportunity is giving R programmers tools for problems that are awkward to express through ordinary vectorized operations.

Things like maintaining a rolling window, incrementally counting millions of observations, processing a stream with bounded memory, walking a graph, tracking the largest K values, or lazily exploring a combinatorial search space.

And the dictionary experiment is encouraging. A very small implementation change produced an improvement of up to **854×** on one measured workload. There is a lot of unrealized potential in the existing codebase before you even need to introduce more sophisticated data structures.
