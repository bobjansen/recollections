# Advent of Code in R

## [2025 Day 7 — Laboratories](https://adventofcode.com/2025/day/7)

The [solver](2025/day07.R) uses one weighted Counter for both parts.
Each key represents a column occupied by a beam. Its count tells us how
many timelines reach that column. When two paths meet, the next splitter
counts once for part one, but both paths branch for part two.

```r
library(recollections)
showcase("aoc/2025/day07")  # 4 splits, 6 timelines on a small custom grid
lab <- new.env()
sys.source(showcase("aoc/2025/day07", run = FALSE), envir = lab)
lab$laboratories(c(".S.", ".^."))  # 1 split, 2 timelines
```

For puzzle input, pass `readLines("input.txt")` to `lab$laboratories()`.
Use `count = "integer64"` with bit64 for exact counts above 2^53.

## [2024 Day 11 — Plutonian Pebbles](https://adventofcode.com/2024/day/11)

**65,601,038,650,482 stones, just 54 distinct labels.** That's the population
after 75 blinks starting from the two stones in the public example.

[Five solvers](2024/day11.R) · [Correctness checks](2024/check-day11.R)

Run the installed sample from any working directory. To try your own
starting stones, load the functions into a separate environment.

```r
library(recollections)
showcase("aoc/2024/day11")
solver <- new.env()
source(showcase("aoc/2024/day11", run = FALSE), local = solver)
solver$day11(c(125, 17), 25L)
```

From a repository checkout with recollections installed, run the scripts below.
The default run uses the public example. Pass a path to your own whitespace-
separated input to solve both parts. The checks also need data.table, and
the benchmarks need data.table and microbenchmark.

```sh
Rscript --vanilla inst/showcases/advent-of-code/2024/day11.R
Rscript --vanilla inst/showcases/advent-of-code/2024/day11.R path/to/input.txt --bench
Rscript --vanilla inst/showcases/advent-of-code/2024/check-day11.R
```

### Count descendants of each label

A stone's children depend entirely on the number written on it. If two
stones have the same label, we only need to work out their children once.
For the sample, by blink 15 we've found all 76 labels that ever occur.
Only 54 are present at blink 75.

`day11()` gives each label a permanent row number in a typed Dictionary.
The following lines discover one more layer and assign IDs to unseen labels.

```r
candidates <- unique(c(edge$left, edge$right))
layer <- candidates[!hasKey(id, candidates)]
if (!length(layer)) break
id[layer] <- length(id) + seq_along(layer)
```

We then translate the child labels into indices in one batch. At zero blinks,
every stone contributes one descendant. Each additional blink uses the
previous counts for its children. The update reads all the old counts before
writing any new ones, so even cycles are safe.

```r
children <- counts[left]
children[both] <- children[both] + counts[right]
counts[rows] <- children
```

A stone labelled 11 produces two stones labelled 1. Both children point to
the same row, and both contributions count. We also sum over the original
input positions, preserving duplicate starting stones.

### Count the population directly

A weighted Counter expresses the same rule going forward. If 1,000 stones
labelled 11 split, each child contributes 1,000 to the count for label 1.
Both contributions are added in a single batch.

```r
library(recollections)
source(showcase("aoc/2024/day11", run = FALSE))
state <- counter(c(125, 17), count = "double")
for (i in seq_len(75)) {
  edge <- blink(keys(state))
  n <- values(state)
  state <- counter(c(edge$left, edge$right), count = "double",
                   weights = c(n, n[edge$split]))
}
sum(state)  # 65601038650482
```

The sample exceeds the 32-bit limit for one label at blink 58. Double
counts suffice for 75 blinks. At blink 87, the exact total lies between
representable doubles. Install the optional bit64 package for larger runs.

```r
as.character(day11_counter(c(125, 17), 87, count = "integer64"))
# "9894529270137391"
```

The integer64 version counts exactly through blink 103 and raises overflow
at blink 104 on this input. All versions still use double labels below 2^53.

### How do the solutions compare?

| Solver | Sample, 25 | Sample, 75 | Synthetic, 25 | Synthetic, 75 |
|---|---:|---:|---:|---:|
| Dictionary + indexed descendants | 0.46 ms | 0.56 ms | 1.07 ms | **6.08 ms** |
| Base R match + indexed descendants | **0.27 ms** | **0.35 ms** | **0.84 ms** | 7.38 ms |
| Weighted Counter, double counts | 0.84 ms | 2.58 ms | 1.16 ms | 27.91 ms |
| Base R rowsum, grouping each blink | 0.79 ms | 2.59 ms | 1.22 ms | 47.11 ms |
| data.table, grouping each blink | 12.36 ms | 37.62 ms | 13.09 ms | 78.35 ms |

Local medians of 11 runs on Linux, R 4.5.2, data.table 1.17.0 with one
thread. Each timing includes discovery and solving from scratch. File I/O
and package loading are excluded. The benchmark checks identical totals.
Reproduce both workloads from R at the repository root.

```r
library(recollections)
source(showcase("aoc/2024/day11", run = FALSE))
benchmark_day11(c(125, 17))
benchmark_day11(c(0, 7, 42, 123, 1234, 12345, 123456, 1234567))
```

The first two rows isolate the indexing choice. Base R wins on the small
example. The synthetic input reaches 3,828 labels over 75 blinks, and
Dictionary starts to benefit from reusing its index. The larger gain comes
from discovering transitions once. The last three rows regroup the population each
blink. Weighted Counter and rowsum were close on the sample. Counter took
about 41% less time than rowsum on the larger 75-blink case.
