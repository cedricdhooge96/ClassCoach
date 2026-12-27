#!/bin/sh
# Runs every scenario, each in a fresh Lua 5.1 with its own time limit: a
# scenario that hangs is a finding, and it does not stop the rest.
#
#   tests/run.sh                 everything
#   tests/run.sh forever ui      only these scenarios
#   tests/run.sh sweep:MAGE      one sweep ("sweep" is all of them)
#   tests/run.sh --print sweep   the sweep also prints what it plays
#   LUA=luajit tests/run.sh      another Lua 5.1 interpreter
#   JOBS=2 tests/run.sh          fewer processes at once (default: the cores)
#
# A file in tests/engine or tests/classes is a scenario: nothing to register here.
# The game runs Lua 5.1, so the tests do too (PUC-Rio lua5.1; LuaJIT also works).
cd "$(dirname "$0")/.." || exit 1
export LUA="${LUA:-lua5.1}" LIMIT="${LIMIT:-300}" SWEEP_PRINT=""
if ! command -v "$LUA" >/dev/null 2>&1; then
  echo "No $LUA found: install Lua 5.1 (apt install lua5.1) or set LUA=..." >&2
  exit 2
fi
ONLY=""
for a in "$@"; do
  case "$a" in
    --print) SWEEP_PRINT=yes ;;
    *) ONLY="$ONLY $a" ;;
  esac
done
export OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT

for file in tests/classes/*.lua tests/engine/*.lua; do
  name=$(basename "$file" .lua)
  if [ "$name" = sweep ]; then
    "$LUA" tests/snapshot.lua . --list >"$OUT/profiles" || echo "sweep (the addon does not load)" >>"$OUT/failed"
    cut -d/ -f1 "$OUT/profiles" | sort -u | while read -r class; do echo "sweep:$class|$file|$class"; done
  else
    echo "$name|$file|"
  fi
done >"$OUT/all"
n=0
while IFS= read -r line; do
  if [ -n "$ONLY" ]; then
    name=${line%%|*}
    case " $ONLY " in *" $name "* | *" ${name%%:*} "*) ;; *) continue ;; esac
  fi
  n=$((n + 1))
  echo "$n|$line"
done <"$OUT/all" >"$OUT/list"
[ -s "$OUT/list" ] || { echo "No scenario matched:$ONLY" >&2; exit 2; }

cat >"$OUT/one.sh" <<'ONE'
IFS='|' read -r n name file what <<LINE
$1
LINE
timeout "$LIMIT" "$LUA" tests/run.lua "$name" "$file" "$what" >"$OUT/$n.log" 2>&1
code=$?
[ $code -eq 124 ] && echo "$name: HUNG (more than ${LIMIT}s)" >>"$OUT/$n.log"
[ $code -eq 0 ] || echo "$name" >>"$OUT/failed"
ONE
tr '\n' '\0' <"$OUT/list" | xargs -0 -n1 -P "${JOBS:-$(getconf _NPROCESSORS_ONLN)}" sh "$OUT/one.sh"
while IFS='|' read -r n _; do cat "$OUT/$n.log"; done <"$OUT/list"
[ ! -e "$OUT/failed" ] || { echo "FAILED: $(tr '\n' ' ' <"$OUT/failed")"; exit 1; }
