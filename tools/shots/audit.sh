#!/bin/sh
# Looks at every screen of all nine classes in the simulator (tools/shots/shot.sh). Each picture has a black board on
# top that names what does not fit; no board means that the scene stopped on an error.
#   tools/shots/audit.sh folder
cd "$(dirname "$0")/../.."
mkdir -p "$1"
printf '%s\n' WARRIOR PALADIN HUNTER ROGUE PRIEST SHAMAN MAGE WARLOCK DRUID |
  xargs -P 4 -I{} sh -c 'CLASS={} tools/shots/shot.sh tools/shots/audit.lua "$0/{}.png" || echo "{}: no picture"' "$1"
