#!/bin/sh
# Runs every scenario, each in a fresh Lua 5.1 with its own time limit: a
# scenario that hangs is a finding, and it does not stop the rest.
#
#   tests/run.sh                 everything
#   tests/run.sh forever ui      only these scenarios
#   tests/run.sh sweep:MAGE      the sweeps of one class, or sweep:MAGE/Arcane ("sweep" is all of them)
#   tests/run.sh --print sweep   the sweep also prints what it plays
#   tests/run.sh --faults        also prints the failures of the known faults below
#   LUA=luajit tests/run.sh      another Lua 5.1 interpreter
#   JOBS=12 tests/run.sh         more processes at once (default: a third of the cores)
#
# A file in tests/engine or tests/classes is a scenario: nothing to register here.
# The game runs Lua 5.1, so the tests do too (PUC-Rio lua5.1; LuaJIT also works).
cd "$(dirname "$0")/.." || exit 1

# KNOWN FAULTS: "sweep:CLASS/Spec=number", one a line: sweeps that fail on the profile itself, and
# how many checks fail. They are shown and do not fail the run; one failure more does. Empty is right.
export KNOWN_FAULTS=""
export LUA="${LUA:-lua5.1}" LIMIT="${LIMIT:-60}" SWEEP_PRINT="" FAULTS=""
if ! command -v "$LUA" >/dev/null 2>&1; then
  echo "No $LUA found: install Lua 5.1 (apt install lua5.1) or set LUA=..." >&2
  exit 2
fi
ONLY=""
for a in "$@"; do
  case "$a" in
    --print) SWEEP_PRINT=yes ;;
    --faults) FAULTS=yes ;;
    *) ONLY="$ONLY $a" ;;
  esac
done
export OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT

for file in tests/classes/*.lua tests/engine/*.lua; do
  name=$(basename "$file" .lua)
  if [ "$name" = sweep ]; then
    "$LUA" tests/snapshot.lua . --list >"$OUT/profiles" || echo "sweep (the addon does not load)" >>"$OUT/failed"
    sort "$OUT/profiles" | while read -r profile; do echo "sweep:$profile|$file|$profile"; done
    # and the profiles the addon does not ship: the file a class author copies, and the small ones for rage, energy and forms
    for what in "MAGE/My Spec@docs/ProfileTemplate.lua" WARRIOR/Arms@tests/fixtures/warrior.lua WARRIOR/Protection@tests/fixtures/warrior.lua \
      ROGUE/Combat@tests/fixtures/rogue.lua DRUID/Feral@tests/fixtures/druid.lua; do echo "sweep:$what|$file|$what"; done
  else
    echo "$name|$file|"
  fi
done >"$OUT/all"
n=0
while IFS= read -r line; do
  if [ -n "$ONLY" ]; then
    name=${line%%|*}
    case " $ONLY " in *" $name "* | *" ${name%%/*} "* | *" ${name%%:*} "*) ;; *) continue ;; esac
  fi
  n=$((n + 1))
  echo "$n|$line"
done <"$OUT/all" >"$OUT/list"
[ -s "$OUT/list" ] || { echo "No scenario matched:$ONLY" >&2; exit 2; }

# Preparing the addon's source for the tests takes half a second: once, not in every process. When it fails, each scenario says why.
mkdir "$OUT/addon"
export COMPILED="$OUT/addon"
"$LUA" -e 'print_real = print; dofile("tests/lib.lua").compile()' 2>/dev/null

cat >"$OUT/one.sh" <<'ONE'
IFS='|' read -r n name file what <<LINE
$1
LINE
timeout "$LIMIT" "$LUA" tests/run.lua "$name" "$file" "$what" >"$OUT/$n.log" 2>&1
code=$?
[ $code -eq 124 ] && echo "$name: HUNG (more than ${LIMIT}s)" >>"$OUT/$n.log"
[ $code -eq 0 ] && exit 0
known=$(echo "$KNOWN_FAULTS" | sed -n "s|^$name=||p")
faults=$(sed -n 's/^.*: [0-9]* passed, \([0-9]*\) failed$/\1/p' "$OUT/$n.log")
if [ -n "$known" ] && [ -n "$faults" ] && [ "$faults" -le "$known" ]; then
  tail -1 "$OUT/$n.log" | sed "s/$/ (known faults of the profile: see the top of tests\/run.sh; tests\/run.sh --faults shows them)/" >"$OUT/$n.short"
  [ -n "$FAULTS" ] || mv "$OUT/$n.short" "$OUT/$n.log"
else
  echo "$name" >>"$OUT/failed"
fi
ONE
tr '\n' '\0' <"$OUT/list" | xargs -0 -n1 -P "${JOBS:-$(( ($(getconf _NPROCESSORS_ONLN) + 2) / 3 ))}" sh "$OUT/one.sh"
while IFS='|' read -r n _; do cat "$OUT/$n.log"; done <"$OUT/list"
[ ! -e "$OUT/failed" ] || { echo "FAILED: $(tr '\n' ' ' <"$OUT/failed")"; exit 1; }
