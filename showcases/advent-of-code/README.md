# Advent of Code in R

## [2024 Day 11 — Plutonian Pebbles](https://adventofcode.com/2024/day/11)

**65,601,038,650,482 stones, just 54 distinct labels.** That's the population
after 75 blinks starting from the two stones in the public example.

[Four solvers](2024/day11.R) · [Correctness checks](2024/check-day11.R)

Run from the repository root with this checkout of recollections installed.
The default run uses the public example. Pass a path to your own whitespace-
separated input to solve both parts. The checks also need data.table, and
the benchmarks need data.table and microbenchmark.

```sh
Rscript --vanilla showcases/advent-of-code/2024/day11.R
Rscript --vanilla showcases/advent-of-code/2024/day11.R path/to/input.txt --bench
Rscript --vanilla showcases/advent-of-code/2024/check-day11.R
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

### How much does Dictionary help?

| Solver | Sample, 25 | Sample, 75 | Synthetic, 25 | Synthetic, 75 |
|---|---:|---:|---:|---:|
| Dictionary + indexed descendants | 0.49 ms | 0.53 ms | 1.08 ms | **6.00 ms** |
| Base R match + indexed descendants | **0.27 ms** | **0.36 ms** | **0.88 ms** | 7.12 ms |
| Base R rowsum, grouping each blink | 0.82 ms | 2.63 ms | 1.38 ms | 46.73 ms |
| data.table, grouping each blink | 12.68 ms | 38.45 ms | 13.42 ms | 79.36 ms |

Local medians of 11 runs on Linux, R 4.5.2, data.table 1.17.0 with one
thread. Each timing includes discovery and solving from scratch. File I/O
and package loading are excluded. The benchmark checks identical totals.
Reproduce both workloads from R at the repository root.

```r
source("showcases/advent-of-code/2024/day11.R")
benchmark_day11(c(125, 17))
benchmark_day11(c(0, 7, 42, 123, 1234, 12345, 123456, 1234567))
```

The first two rows isolate the indexing choice. Base R wins on the small
example. The synthetic input reaches 3,828 labels over 75 blinks, and
Dictionary starts to benefit from reusing its index. The larger gain comes
from discovering transitions once. The last two rows illustrate the cost of
regrouping a new population every blink, a different algorithm.

### What would make Counter a fit?

The forward solution needs to add a weight for each child. If 1,000 stones
labelled 11 split, each of the two resulting entries for label 1 contributes
1,000. Counter currently adds one per observation. Expanding those weights
would undo the memory savings. On the sample a single label also exceeds
the signed 32-bit count limit at blink 58.

The useful extensions would be vectorized weighted updates that sum duplicate
keys and a wider count type. This showcase uses the existing public API.
It stores whole numbers in R doubles and stops when a label or the total
would reach 2^53. It does not provide arbitrary-precision arithmetic.
