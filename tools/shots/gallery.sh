#!/bin/sh
# Makes the pictures of the README and of the CurseForge gallery (docs/images) with the simulator: see shot.sh.
#   tools/shots/gallery.sh            all of them, about a minute
#   tools/shots/gallery.sh journey    one
cd "$(dirname "$0")/../.."
TEMP=$(mktemp -d); trap 'rm -rf "$TEMP"' EXIT
export W=2560 H=1440
# name  scene  class  page  crop
while read -r name scene class page crop; do
  [ -z "$1" ] || [ "$1" = "$name" ] || continue
  sed "s/PAGE/$(echo "$page" | tr _ ' ')/" "tools/shots/gallery/quiet.lua" "tools/shots/gallery/$scene.lua" >"$TEMP/$name.lua"
  echo "$name $class $crop"
done <<'LIST' | xargs -P 4 -L 1 sh -c 'CLASS=$2 tools/shots/shot.sh "$0/$1.lua" "docs/images/$1.png" --ui-scale 1.8 --crop "$3" || echo "$1: failed"' "$TEMP"
before-a-fight pull MAGE - 1240x700+660+740
in-a-fight fight WARLOCK - 1240x540+660+700
after-a-fight lesson MAGE - 1240x760+660+560
journey-list journey MAGE - 580x760+20+110
how-you-fight page MAGE learn 1220x840+670+0
what-to-use page PALADIN use 1220x840+670+0
your-road page WARLOCK road 1220x840+670+0
action-bars page SHAMAN Action_bars 1220x840+670+0
your-bars bars SHAMAN - 2300x700+130+740
LIST
