# Scalar dispatch in recollections

## Recommendation

Keep the public functions and S3 methods. Shorten the path from those
functions to the registered native routines for common inputs. Start with
Deque and numeric Set and Dictionary operations. Keep conversion, UTF-8
normalization, missing-key checks and typed defaults. Leave Rcpp's generated
files alone. The [prototype patch](../benchmarks/scalar_dispatch.patch)
changes only handwritten R functions in a temporary build.

Prefer batch algorithms wherever callers have a natural batch. For 10,000
integer enqueues and dequeues, the prototype saved 11 ms. A preallocated
R vector with manual indices still took just 0.66 ms. A full rewrite of
the containers or removal of S3 has little support in these measurements.

## What a scalar call costs

Median nanoseconds per operation on a single Linux machine. Each path
includes loop overhead and result handling. Reads alternate misses and hits
using integer keys. Pushes include buffer growth and a final snapshot.
Pops start with a full deque. The input and result checks are outside the
timer, except for filling the output vector or taking the snapshot.

| Operation | Public | Method | Generated wrapper | Native call | Prototype public |
|---|---:|---:|---:|---:|---:|
| pushRight | 1740 | — | 663 | 171 | 940 |
| popLeft | 1150 | — | 798 | 304 | 696 |
| hasKey on Set | 4135 | 3301 | 726 | 396 | 2163 |
| Dictionary indexing | 5127 | 4476 | 714 | 313 | 2529 |
| Counter indexing | 2605 | 2081 | 754 | 396 | 2059 |

The columns describe alternative entry points into the same operation.
They are inclusive timings, so do not sum them. Direct method calls skip
S3 selection. Generated wrappers call the functions in R/RcppExports.R
with already prepared arguments. Native calls invoke those same registered
Rcpp routines from the loop with `.Call`. They still include Rcpp conversion,
pointer checks, container operations and return allocation. Both lower-level
paths skip some public validation and are measurement controls only.

- Deque uses ordinary functions. On push, calling the native routine directly
  from the public wrapper while retaining the conversion helper cut 1740 ns
  to 1211 ns. Inlining the matching-type check brought it to 944 ns.
- S3 selection accounted for about 0.52–0.83 microseconds across these three
  hash-container reads. Dictionary spent about 3.76 microseconds between the
  method and the generated wrapper, including preparing a typed missing value.
- The prototype avoids revalidating plain matching numeric types, keeps
  missing-key checks, selects an already typed default in Dictionary and
  calls registered symbols directly. An exact whole double such as `42`
  can be checked for range and converted without setting up a warning handler.
  Input needing special handling still goes through the original helpers.
- The trade-off is more coupling to the registered symbol names and some
  duplicated type checks. Before adopting the patch, cover conversion
  boundaries and ensure new key types update the fast paths as well.

## Workloads

Median milliseconds. Lookup rows use 10,000 queries, half hits. The scalar
FIFO uses 10,000 pushes followed by 10,000 pops. Block variants include
slicing the input and assigning into an output vector. Both maze traversals
cross the same open 32 by 32 grid from corner to corner in 62 steps.

| Workload | Current | Prototype |
|---|---:|---:|
| Preallocated R FIFO | 0.66 | 0.66 |
| Scalar deque FIFO | 26.48 | 15.53 |
| FIFO in blocks of 32 | 1.31 | 0.94 |
| FIFO in one block | 0.116 | 0.106 |
| Scalar maze traversal | 25.81 | 15.76 |
| Layer-at-a-time maze traversal | 2.51 | 1.85 |
| Dictionary, integer keys | 51.93 | 25.73 |
| Dictionary, whole doubles against integer keys | 79.36 | 44.80 |
| Dictionary, character keys | 51.50 | 34.17 |
| Set, whole doubles against integer keys | 71.30 | 53.05 |
| Set, character keys | 41.76 | 40.66 |
| Counter, character keys | 32.93 | 27.54 |
| Dictionary, integer batch | 0.233 | 0.222 |
| Set, integer batch | 0.123 | 0.114 |
| Counter, integer batch | 0.120 | 0.117 |

The improvements also show up in the layer-at-a-time maze because each
layer still makes several calls. Character Set membership barely changed.
Treat small differences in the bulk rows as inconclusive. The benchmark
covers specific read and queue paths, not all mutations or all data types.

## Reproduce

From the repository root at the revision containing this investigation,
with Rcpp, tinytest, microbenchmark, bit64, a C++17 toolchain and patch available:

```sh
bash benchmarks/scalar_dispatch.sh
```

The script copies package sources into a fresh temporary directory, builds
the baseline, applies the patch to the copy and installs the prototype into
a second library. It runs the package tests and both benchmarks in separate
R sessions for each build. It prints the temporary directory containing
the libraries, logs, medians and quartiles. It does not modify the checkout.
The patch targets the package at b0fa049. Once these paths change, use the
investigation revision to reproduce the original experiment.

The recorded run used R 4.5.2, Rcpp 1.1.1, GCC 15.2 with -O2 and an
Intel i7-13700. The native shared libraries were byte-identical.
Both builds passed all 981 tests. The dispatch probe uses 11 randomized
rounds of 10,000 operations per path after warmup. The workload probe
uses 11 repetitions per expression. The baseline ran first, so small
differences can reflect clock speed, garbage collection or run order.
