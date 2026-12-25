# Choosing a container library for recollections

## Recommendation

Use [Boost through CRAN's BH](https://cran.r-project.org/package=BH)
if we add a container dependency. Start with
[unordered_node_map](https://www.boost.org/doc/libs/latest/libs/unordered/doc/html/unordered/reference/unordered_node_map.html)
for the counter. Its stable element addresses fit the existing pointer cache.
Use flat sets for membership where no element pointers escape. Keep the
standard library for ordinary stacks, queues and deques.

The BH 1.93.0-1 archive included headers for these additional uses.

| Feature | Building block |
|---|---|
| Bounded history | CircularBuffer |
| Insertion-ordered dictionary or LRU cache | [MultiIndex](https://www.boost.org/doc/libs/latest/libs/multi_index/doc/tutorial/basics.html) with hashed and sequenced indices |
| Priority updates by handle | [Heap](https://www.boost.org/doc/libs/latest/doc/html/heap/concepts.html) with a mutable d-ary heap |
| Union-Find | pending/disjoint_sets.hpp |
| Compact logical sets | DynamicBitset |
| Combining values over overlapping ranges | ICL interval_map |

BH is a build dependency via LinkingTo. Its installed footprint here was
156 MiB. Keep heavy includes local to implementation files. Check the
minimum supported BH version and other operating systems before release.

[parallel-hashmap](https://github.com/greg7mdp/parallel-hashmap) also offers
header-only hash sets and ordered B-trees. It covers fewer planned features.
[Abseil](https://abseil.io/docs/cpp/guides/container) has a similar range
but requires additional [build and link setup](https://abseil.io/docs/cpp/quickstart-cmake.html).
Abseil was not timed.

## Installed-package measurements

Linux x86-64, GCC 15.2, C++17 -O2, R 4.5.2, commit 4b132fc.
Each cell is milliseconds, the median of five fresh R process medians
with 31 iterations per operation. Backend order was randomized per round.
All five builds passed 149 tinytest checks.

| Map | Build | Update | Read |
|---|---:|---:|---:|
| **10k distinct keys** | | | |
| std::unordered_map | 0.895 | 1.749 | 0.577 |
| Boost node | 0.690 | 1.296 | 0.386 |
| Boost flat | 0.624 | 0.906 | 0.361 |
| phmap node | 0.759 | 1.513 | 0.438 |
| phmap flat | 0.612 | 1.062 | 0.413 |
| **10k rows, 100 keys** | | | |
| std::unordered_map | 0.101 | 0.108 | 0.458 |
| Boost node | 0.036 | 0.040 | 0.339 |
| Boost flat | 0.035 | 0.036 | 0.336 |
| phmap node | 0.083 | 0.088 | 0.368 |
| phmap flat | 0.094 | 0.089 | 0.365 |
| **100k rows, 28 keys plus missing values** | | | |
| std::unordered_map | 0.338 | 0.337 | 0.348 |
| Boost node | 0.326 | 0.326 | 0.259 |
| Boost flat | 0.324 | 0.324 | 0.257 |
| phmap node | 0.342 | 0.341 | 0.277 |
| phmap flat | 0.345 | 0.344 | 0.271 |

Update adds the same vector to a populated counter. Read requests 10k
random existing keys in one call. Compare default hashes and growth policies
as a package. Timings include R conversion and dispatch. Repeated-key
timings are sensitive to the address-based cache. A second run with
different library paths moved phmap node build from 83 to 54 microseconds
on 100 keys. Give more weight to the distinct-key results.

## Reproduction

Use separate source copies and library directories. Change both maps in
`src/counter.h` (persistent counts and pending batch) in each copy.

- For Boost, append BH to LinkingTo and include the matching header under
  `boost/unordered/` for `boost::unordered_node_map` or `boost::unordered_flat_map`.
  The tests used BH 1.93.0-1.
- For parallel-hashmap v2.0.0, add its root to PKG_CPPFLAGS with -I and
  include `parallel_hashmap/phmap.h` for `phmap::node_hash_map` or
  `phmap::flat_hash_map`.
- For both flat variants only, snapshot `pending.bucket_count()` immediately
  before emplace and reset all 1024 cache entries with
  `std::fill_n(cache, 1024, Entry{})` if it changed, before populating the
  current slot. The scratch map only grows during this loop.

[Flat maps can invalidate pointers on rehash](https://www.boost.org/doc/libs/latest/libs/unordered/doc/html/unordered/reference/unordered_flat_map.html).
The experimental bucket-count check is not a general pointer lifetime
guarantee. Before shipping a flat map, prefer caching indices into a separate
count vector or prove the invalidation rules for the supported versions.
Do not reserve one bucket per observation for low-cardinality streams.

Run from each source copy with LIB set to its own empty library directory.

```sh
R CMD INSTALL --preclean -l "$LIB" .
R_LIBS="$LIB" Rscript --vanilla tests/tinytest.R
R_LIBS="$LIB" Rscript --vanilla benchmarks/counter_maps.R
```
