#!/bin/sh
# Looks at every screen of all nine classes in the simulator (tools/shots/shot.sh), in every spec, at four levels and on
# three screens: the narrowest the game allows, a laptop and a very wide one. Each picture has a black board on top that
# names what does not fit; no board means that the scene stopped on an error.
#   tools/shots/audit.sh folder            all of it, about two minutes
#   tools/shots/audit.sh folder MAGE ...   some classes
cd "$(dirname "$0")/../.."
OUT=$1; mkdir -p "$OUT"; shift
[ $# -gt 0 ] || set -- WARRIOR PALADIN HUNTER ROGUE PRIEST SHAMAN MAGE WARLOCK DRUID
for class in "$@"; do for size in 1024x768 1366x768 3440x1440; do echo "$class $size"; done; done |
  xargs -P 4 -L 1 sh -c 'CLASS=$1 W=${2%x*} H=${2#*x} tools/shots/shot.sh tools/shots/audit.lua "$0/$1-$2.png" || echo "$1 $2: no picture"' "$OUT"
