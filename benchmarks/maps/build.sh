#!/usr/bin/env bash
# From the project root, provide three include directories and a new output directory.
set -eu
out=${1:?output directory}
mkdir -p "$out"
out=$(realpath "$out")
export R_PROFILE_USER=/dev/null R_MAKEVARS_USER="$out/Makevars"
printf 'CXX17FLAGS=-O2 -g0\nCXXFLAGS=-O2 -g0\n' > "$R_MAKEVARS_USER"
export PKG_CPPFLAGS="-I${BH_INCLUDE:?} -I${ANKERL_INCLUDE:?} -I${TSL_INCLUDE:?}"
pkg="$out/pkg"
mkdir -p "$pkg/src"
cp -r DESCRIPTION NAMESPACE R inst tests man "$pkg/"
cp src/*.{cpp,h} src/Makevars "$pkg/src/"
cp -r src/vendor "$pkg/src/"
cp benchmarks/maps/*.hpp "$pkg/src/"
build() {
  local lib="$out/$1"
  mkdir -p "$lib"
  echo "$1"
  touch "$pkg/src/counter.cpp"
  R CMD INSTALL --no-multiarch -l "$lib" "$pkg" > "$lib/build.log" 2>&1
  R_LIBS="$lib" Rscript --vanilla tests/tinytest.R > "$lib/test.log" 2>&1
}
build production
for backend in std boost ankerl tessil; do
  case $backend in
    std) header=unordered_map; map=std::unordered_map ;;
    boost) header=boost/unordered/unordered_flat_map.hpp; map=boost::unordered_flat_map ;;
    ankerl) header=ankerl/unordered_dense.h; map=ankerl::unordered_dense::map ;;
    tessil) header=tsl/robin_map.h; map=tsl::robin_map ;;
  esac
  for layout in direct index cached; do
    {
      echo "#include <$header>"
      echo "#define MAP $map"
      if [[ $backend == tessil ]]; then echo '#define TESSIL 1'; fi
      if [[ $layout != direct ]]; then echo '#define INDEXED 1'; fi
      if [[ $layout == cached ]]; then echo '#define CACHE 1'; fi
    } > "$out/$backend-$layout.hpp"
    cp "$out/$backend-$layout.hpp" "$pkg/src/counter.h"
    echo '#include "counter.hpp"' >> "$pkg/src/counter.h"
    build "$backend-$layout"
  done
done
