#!/usr/bin/env bash
# The render comparison of a section. It renders each named module twice and compares the two
# outputs byte for byte. It publishes nothing and reads no cluster. It needs the registry
# (OPM_REGISTRY, read only) and two released builds of the opm CLI.
#
#   compare.sh <base tree> <moved tree> <opm on core 2> <opm on core 1> <out folder> <module>...
#
# <base tree>   the repo at the base commit of the section, for example made with
#               `git archive <base commit> | tar -x -C <folder>`
# <moved tree>  the repo with the section built
# A module that holds testdata/values-full.cue is compared a second time with that file.
# Exit 0: every output is equal. Exit 1: an output differs, or a render failed.
set -u
BASE=$(cd "$1" && pwd) MOVED=$(cd "$2" && pwd) OPM_OLD=$3 OPM_NEW=$4 OUT=$5
shift 5
mkdir -p "$OUT/home-old" "$OUT/home-new"
OUT=$(cd "$OUT" && pwd)
opm_old() { env -u OPM_CONFIG -u KUBECONFIG HOME="$OUT/home-old" "$OPM_OLD" "$@"; }
opm_new() { env -u OPM_CONFIG -u KUBECONFIG HOME="$OUT/home-new" "$OPM_NEW" "$@"; }
rc=0
one() { # <module> <label> [build flags...]
  local m=$1 label=$2 b a n h
  shift 2
  (cd "$BASE/$m" && opm_old module build . -o yaml "$@" >"$OUT/$label.before.yaml" 2>"$OUT/$label.before.err"); b=$?
  (cd "$MOVED/$m" && opm_new module build . -o yaml "$@" >"$OUT/$label.after.yaml" 2>"$OUT/$label.after.err"); a=$?
  n=$(grep -c '^kind:' "$OUT/$label.after.yaml")
  h=$(sha256sum <"$OUT/$label.after.yaml" | cut -c1-16)
  if [ "$b" = 0 ] && [ "$a" = 0 ] && cmp -s "$OUT/$label.before.yaml" "$OUT/$label.after.yaml"; then
    printf '| %s | %s | equal | %s |\n' "$label" "$n" "$h"
  else
    printf '| %s | %s | DIFFERS (exit before %s, after %s) | %s |\n' "$label" "$n" "$b" "$a" "$h"
    rc=1
  fi
}
printf '| Module | Objects | Output | sha256, first 16 |\n| --- | --- | --- | --- |\n'
for m in "$@"; do
  one "$m" "$m"
  [ -f "$MOVED/$m/testdata/values-full.cue" ] && one "$m" "$m.values-full" -f testdata/values-full.cue
done
exit $rc
