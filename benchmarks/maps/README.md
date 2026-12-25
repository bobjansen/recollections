# Counter map experiment

The recorded Linux measurements used the standard-library counter at 4b132fc.
Check out 9596612 to rerun that baseline. On the current branch the production
build uses the bundled ankerl headers in src/vendor. Each variant keeps
the production XPtr bindings and runs the package tests before measurement.

## Reproduce

Use the include directories from [BH 1.93.0-1](https://cran.r-project.org/package=BH),
[unordered_dense v5.5.0](https://github.com/martinus/unordered_dense/releases/tag/v5.5.0)
and [robin-map v1.4.1](https://github.com/Tessil/robin-map/releases/tag/v1.4.1).
Run from the repository root with Rcpp, microbenchmark, tinytest, GNU time
and GCC installed. Use paths without spaces.

```sh
export BH_INCLUDE=$(Rscript --vanilla -e 'cat(system.file("include", package="BH"))')
export ANKERL_INCLUDE="$PWD/src/vendor" # or the upstream include directory for 9596612
export TSL_INCLUDE=/path/to/robin-map-1.4.1/include
out=$(mktemp -d)
bash benchmarks/maps/build.sh "$out"
bash benchmarks/maps/costs.sh "$out"
Rscript --vanilla benchmarks/maps/timings.R "$out"
```

The measured environment used R 4.5.2, GCC 15.2, C++17 and -O2 on Linux x86-64.
The CSV files in results/ are from this run. No dependency archives are vendored.

## Reading the results

- production uses the checkout’s counter. In the archived CSVs this was std::unordered_map with cached pointers.
- direct stores counts in the map and performs a lookup for every observation.
- index stores uint32 indices in the map and counts in a separate vector.
- cached adds the 1,024-slot R string cache to index. It keeps indices across
  insertions, so pointer invalidation during growth is safe. The vector
  adds allocation and indirection. The 32-bit index limit is experimental.
- std, boost, ankerl and tessil refer to std::unordered_map,
  boost::unordered_flat_map, ankerl::unordered_dense::map and tsl::robin_map
  with default hashes and growth policies. Both persistent and batch maps
  use the same backend. The experimental code uses a shared implementation,
  so compare layouts within that implementation to isolate storage effects.
- raw.csv reports milliseconds per operation (31 iterations), medians.csv
  the median across three fresh R processes per variant in randomized order.
  Build creates a fresh counter. Update adds the same data to a populated
  counter. Read fetches 10,000 random existing keys. Each process checks
  results against table(). The cache depends on R string addresses, making
  small differences on repeated keys sensitive to allocation patterns.
- memory.csv measures standalone C++ map and vector growth with short unique
  strings. It counts requested bytes and calls to ordinary C++ new/new[].
  The update peak includes the existing store and pending batch. Stack
  storage, allocator overhead, input strings and R are excluded. Both index
  layouts use the same dynamic storage. These are not process RSS figures.
- compile.csv covers two compilations of counter.cpp per cached backend
  and production, in forward and reverse order. User CPU is in seconds,
  maximum compiler RSS in KiB. These are indicative local costs.
