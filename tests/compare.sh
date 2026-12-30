#!/bin/sh
# What does the coach show differently since a commit? Records every profile of that
# commit and of the working tree (tests/snapshot.lua) and prints the difference.
#
#   tests/compare.sh main                    every profile
#   tests/compare.sh main MAGE SHAMAN/Resto  only profiles whose name starts like this
#   LINES_SHOWN=200 tests/compare.sh main    more of each difference (default 12)
#   JOBS=4 tests/compare.sh main             fewer processes at once (default: the cores)
#
# Both sides are played by this checkout's snapshot.lua and mock.lua, so an old commit
# needs neither. A move of code must print no difference (exit 0); a change of a
# profile may only change that profile. Exit 1: something differs. 2: a recording failed.
cd "$(dirname "$0")/.." || exit 2
[ -n "$1" ] || { sed -n '2,8p' "$0" >&2; exit 2; }
COMMIT=$1; shift
LUA="${LUA:-lua5.1}"
JOBS="${JOBS:-$(getconf _NPROCESSORS_ONLN)}"
DIR=$(mktemp -d "${TMPDIR:-/tmp}/classcoach-compare.XXXXXX")
mkdir "$DIR/old" "$DIR/out"
git archive "$COMMIT" ClassCoach | tar -x -C "$DIR/old" || { rm -rf "$DIR"; exit 2; }

cat >"$DIR/one.sh" <<'ONE'
name=$(echo "$1" | tr '/ ' '__')
a="$DIR/out/$name.old"; b="$DIR/out/$name.new"
say() { printf '%s\n' "$*" >>"$DIR/out/$name.txt"; }
for side in old new; do
  root=$PWD; [ $side = old ] && root="$DIR/old"
  if ! grep -qxF "$1" "$DIR/$side.list"; then : >"$DIR/out/$name.$side"
  elif ! "$LUA" tests/snapshot.lua "$root" "$1" >"$DIR/out/$name.$side" 2>"$DIR/out/$name.err"; then
    say "FAILED  $1 ($side): $(head -3 "$DIR/out/$name.err")"; echo 2 >"$DIR/out/$name.code"; exit 0
  fi
done
if cmp -s "$a" "$b"; then say "same    $1"; rm -f "$a" "$b"; exit 0; fi
echo 1 >"$DIR/out/$name.code"
diff "$a" "$b" >"$DIR/out/$name.diff"
say "DIFFERS $1: $(grep -c '^<' "$DIR/out/$name.diff") lines gone, $(grep -c '^>' "$DIR/out/$name.diff") new"
# each distinct change once, where it is first seen: the same line often changes at sixty levels
awk '/^[<>]/ { what = $0; sub(/ L[0-9]+ v[0-9]( elite)?( \+[0-9]+)?/, "", what); if (!seen[what]++) print }' "$DIR/out/$name.diff" |
  head -"${LINES_SHOWN:-12}" | cut -c1-300 | sed 's/^/          /' >>"$DIR/out/$name.txt"
ONE

"$LUA" tests/snapshot.lua "$DIR/old" --list >"$DIR/old.list" && "$LUA" tests/snapshot.lua "$PWD" --list >"$DIR/new.list" || { rm -rf "$DIR"; exit 2; }
sort -u "$DIR/old.list" "$DIR/new.list" >"$DIR/all.list"
for want in "$@"; do grep "^$want" "$DIR/all.list"; done >"$DIR/some.list"
[ $# -gt 0 ] && cp "$DIR/some.list" "$DIR/all.list"
export DIR LUA LINES_SHOWN
tr '\n' '\0' <"$DIR/all.list" | xargs -0 -n1 -P "$JOBS" sh "$DIR/one.sh"
cat "$DIR"/out/*.txt
code=$(cat "$DIR"/out/*.code 2>/dev/null | sort -n | tail -1)
if [ "${code:-0}" = 0 ]; then rm -rf "$DIR"; else echo "The whole recordings and differences: $DIR/out"; fi
exit "${code:-0}"
