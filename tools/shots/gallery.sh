#!/bin/sh
# Makes the pictures of the README and of the CurseForge gallery (docs/images) with the simulator: see shot.sh.
#   tools/shots/gallery.sh            all of them, about a minute
#   tools/shots/gallery.sh journey    one
#   tools/shots/gallery.sh --check    were they made with the screens as they are now? A release asks this, because GitHub cannot
#                                     draw them itself and nobody notices an old picture
cd "$(dirname "$0")/../.."
MADE=docs/images/made-with
now() { cat $(git ls-files ClassCoach/UI ClassCoach/Media tools/shots/gallery tools/shots/gallery.sh) | tr -d '\r' | sha256sum | cut -c1-16; }
if [ "$1" = --check ]; then
  [ "$(cat $MADE 2>/dev/null)" = "$(now)" ] && exit 0
  echo "The pictures in docs/images are older than the screens: run tools/shots/gallery.sh, look at them, and commit them." >&2
  exit 1
fi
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
[ -n "$1" ] || now >$MADE
