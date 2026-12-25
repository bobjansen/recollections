#!/usr/bin/env bash
# Run from the repository root. Build two isolated copies for stage1 or native,
# leaving both the source checkout and user library untouched.
set -eu
out=$(mktemp -d)
echo "Builds and logs: $out"
export R_PROFILE_USER=/dev/null
extra=${R_LIBS:-}
mkdir "$out/pkg" "$out/base" "$out/prototype" "$out/pkg/src"
cp -r DESCRIPTION NAMESPACE R inst tests man demo "$out/pkg/"
cp -r src/*.cpp src/*.h src/Makevars src/vendor "$out/pkg/src/"
mode=${1:-stage1}
case "$mode" in
  stage1)
    patchfile="$PWD/benchmarks/scalar_dispatch.patch"
    (cd "$out/pkg" && patch --batch -s -R -p1 < "$patchfile")
    ;;
  native) patchfile="$PWD/benchmarks/scalar_native.patch" ;;
  *) echo "Usage: $0 [stage1|native]" >&2; exit 1 ;;
esac
for version in base prototype; do
  if [[ $version == prototype ]]; then
    (cd "$out/pkg" && patch --batch -s -p1 < "$patchfile")
    if [[ $mode == native ]]; then
      (cd "$out/pkg" && Rscript --vanilla -e 'Rcpp::compileAttributes()')
    fi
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
