#!/usr/bin/env bash
# Run from the repository root. Build two isolated copies sharing the same
# native code, leaving both the source checkout and user library untouched.
set -eu
out=$(mktemp -d)
echo "Builds and logs: $out"
export R_PROFILE_USER=/dev/null
extra=${R_LIBS:-}
mkdir "$out/pkg" "$out/base" "$out/prototype" "$out/pkg/src"
cp -r DESCRIPTION NAMESPACE R inst tests man demo "$out/pkg/"
cp -r src/*.cpp src/*.h src/Makevars src/vendor "$out/pkg/src/"
patchfile="$PWD/benchmarks/scalar_dispatch.patch"
for version in base prototype; do
  if [[ $version == prototype ]]; then
    (cd "$out/pkg" && patch -s -p1 < "$patchfile")
  fi
  echo "Testing $version"
  R CMD INSTALL -l "$out/$version" "$out/pkg" >"$out/$version.install" 2>&1
  export R_LIBS="$out/$version${extra:+:$extra}"
  Rscript --vanilla tests/tinytest.R >"$out/$version.tests" 2>&1
  tail -n 1 "$out/$version.tests"
  for script in scalar_dispatch scalar_workloads; do
    Rscript --vanilla "benchmarks/$script.R" >"$out/$version.$script"
    cat "$out/$version.$script"
  done
done
