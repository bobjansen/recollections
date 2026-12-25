#!/usr/bin/env bash
# Run after build.sh, with the same include paths.
set -eu
out=$(realpath "$1")
includes=(-I"$BH_INCLUDE" -I"$ANKERL_INCLUDE" -I"$TSL_INCLUDE")
rinc=$(Rscript --vanilla -e 'cat(R.home("include"))')
rcpp=$(Rscript --vanilla -e 'cat(system.file("include", package="Rcpp"))')
echo 'backend,layout,keys,allocations,retained_bytes,peak_bytes,update_allocations,update_peak_bytes' > "$out/memory.csv"
echo 'backend,user_seconds,compiler_peak_kib' > "$out/compile.csv"
mkdir -p "$out/costs"
cp src/counter.cpp src/counter_types.h src/numeric_counter.h src/numeric_label.h benchmarks/maps/*.hpp "$out/costs/"
cp -r src/vendor "$out/costs/"
for backend in std boost ankerl tessil; do
  for layout in direct index; do
    g++ -O2 -std=c++17 "${includes[@]}" -include "$out/$backend-$layout.hpp" \
      benchmarks/maps/memory.cpp -o "$out/costs/memory"
    "$out/costs/memory" | sed "s/^/$backend,$layout,/" >> "$out/memory.csv"
  done
done
for backend in production std boost ankerl tessil tessil ankerl boost std production; do
  if [[ $backend == production ]]; then
    cp src/counter.h "$out/costs/"
  else
    cp "$out/$backend-cached.hpp" "$out/costs/counter.h"
    echo '#include "counter.hpp"' >> "$out/costs/counter.h"
  fi
  /usr/bin/time -a -o "$out/compile.csv" -f "$backend,%U,%M" \
    g++ -std=gnu++17 -I"$rinc" -I"$rcpp" "${includes[@]}" -DNDEBUG -fPIC -O2 -g0 \
      -c "$out/costs/counter.cpp" -o "$out/costs/counter.o"
done
