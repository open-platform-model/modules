#!/usr/bin/env bash
# The trial of the move, on a scratch copy of every module. It publishes nothing and reads no
# cluster. It needs cue, the registry (CUE_REGISTRY and OPM_REGISTRY, read only) and two
# released builds of the opm CLI.
#
#   trial.sh <repo root> <work folder> <opm on core 2> <opm on core 1>
#
# Before: the module as the repo holds it, rendered with the cli on core 2.
# After:  the module moved by the planned commands, rendered with the cli on core 1.
# It prints one row for each module: the files that differ, each exit status, the count of
# rendered objects and the sha256 of both outputs.
set -u
ROOT=$1 WORK=$2 OPM_OLD=$3 OPM_NEW=$4
CORE=${CORE:-opmodel.dev/core@v1.2.0}
CATALOG=${CATALOG:-opmodel.dev/catalogs/opm@v4.9.0}
mkdir -p "$WORK/before" "$WORK/after" "$WORK/out" "$WORK/home-old" "$WORK/home-new"
opm_old() { env -u OPM_CONFIG -u KUBECONFIG HOME="$WORK/home-old" "$OPM_OLD" "$@"; }
opm_new() { env -u OPM_CONFIG -u KUBECONFIG HOME="$WORK/home-new" "$OPM_NEW" "$@"; }

printf '| Module | Files that differ | get | tidy | cue vet | fmt check | opm vet | build | Objects | Output |\n'
printf '| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |\n'
for dir in "$ROOT"/*/; do
  m=$(basename "$dir")
  [ -d "$dir/cue.mod" ] || continue
  cp -R "$dir" "$WORK/before/$m"
  cp -R "$dir" "$WORK/after/$m"
  (cd "$WORK/before/$m" && opm_old module build . -o yaml >"$WORK/out/$m.before.yaml" 2>"$WORK/out/$m.before.err")
  b=$?
  cd "$WORK/after/$m" || exit 1
  # The one import line of module.cue. It is source, not a pin.
  sed -i 's|"opmodel.dev/core@v2"|"opmodel.dev/core@v1"|' module.cue
  cue mod get "$CORE" "$CATALOG" >"$WORK/out/$m.get.txt" 2>&1; g=$?
  cue mod tidy >"$WORK/out/$m.tidy.txt" 2>&1; t=$?
  cue vet ./... >"$WORK/out/$m.cuevet.txt" 2>&1; v=$?
  cue fmt --check ./... >"$WORK/out/$m.fmt.txt" 2>&1; f=$?
  opm_new module vet . >"$WORK/out/$m.opmvet.txt" 2>&1; ov=$?
  opm_new module build . -o yaml >"$WORK/out/$m.after.yaml" 2>"$WORK/out/$m.after.err"; a=$?
  files=$(cd "$WORK" && diff -rq "before/$m" "after/$m" | sed -e "s|^Files before/$m/||" -e 's| and .*||' | tr '\n' ' ')
  n=$(grep -c '^kind:' "$WORK/out/$m.after.yaml")
  hb=$(sha256sum <"$WORK/out/$m.before.yaml" | cut -c1-16)
  ha=$(sha256sum <"$WORK/out/$m.after.yaml" | cut -c1-16)
  if [ "$b" = 0 ] && [ "$a" = 0 ] && cmp -s "$WORK/out/$m.before.yaml" "$WORK/out/$m.after.yaml"; then res="equal ($ha)"; else res="DIFFERS (before $b $hb, after $a $ha)"; fi
  printf '| %s | %s| %s | %s | %s | %s | %s | %s | %s | %s |\n' "$m" "$files" "$g" "$t" "$v" "$f" "$ov" "$a" "$n" "$res"
done
