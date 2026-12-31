#!/bin/sh
# A picture of ClassCoach inside Blizzard's own Forever interface, without the game:
#   tools/shots/shot.sh tools/shots/list.lua list.png [--crop 640x420+520+140]
# The scene is Lua that runs after the login, with the addon's own table as CCNS. Drawn by wow-ui-sim
# (github.com/Osso/wow-ui-sim, GPL-3.0; a tool on this computer, never part of the addon) from the art and
# fonts of the installed game. SIM: the folder of its "forever-linux" release. LOG: a file for the simulator's own log.
# WITH: folders of other addons to load beside it. ADDON: another ClassCoach to draw.
#
# Its program was not written by us, so it runs in a box: no network, no home folder, and of the game only
# Data and two build files. Never WTF: that holds the player's account.
set -e
cd "$(dirname "$0")/../.."
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/classcoach-work/sim"
SIM="${SIM:-$(ls -d "$CACHE"/app/wow-ui-sim-*-forever-linux-x86_64 2>/dev/null | tail -1)}"
GAME="${GAME:-/mnt/c/Program Files (x86)/World of Warcraft}"
[ -x "$SIM/wow-sim" ] || { echo "No simulator: unpack a forever-linux release of github.com/Osso/wow-ui-sim and set SIM to its folder." >&2; exit 2; }
SCENE=$1; PICTURE=$2; shift 2
RUN=$(mktemp -d); trap '[ -z "$LOG" ] || cp "$RUN/log" "$LOG"; rm -rf "$RUN"' EXIT
mkdir -p "$RUN/addons" "$RUN/out" "$CACHE/home"
cp -r "${ADDON:-ClassCoach}" "$RUN/addons/ClassCoach"
for other in $WITH; do cp -r "$other" "$RUN/addons/"; done
printf 'local _, ns = ...\nCCNS = ns\n' >"$RUN/addons/ClassCoach/Shot.lua"
printf '\nShot.lua\n' >>"$RUN/addons/ClassCoach/ClassCoach.toc"
cp "$SCENE" "$RUN/out/scene.lua"
box() {
  timeout 170 bwrap --unshare-all --die-with-parent --proc /proc --dev /dev --tmpfs /tmp \
    --ro-bind /usr /usr --ro-bind /etc/fonts /etc/fonts --ro-bind /etc/ld.so.cache /etc/ld.so.cache \
    --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin \
    --bind "$SIM" /app --bind "$CACHE/home" /home/sim --ro-bind "$RUN/addons" /addons --bind "$RUN/out" /out \
    --ro-bind "$GAME/Data" /wow/Data --ro-bind "$GAME/.build.info" /wow/.build.info --ro-bind "$GAME/.product.db" /wow/.product.db --dir /wow/_forever_ \
    --setenv HOME /home/sim --setenv WOW_INSTALL_PATH /wow --setenv WOW_SIM_SOFTWARE_RENDER 1 --setenv WOW_SIM_NO_SOUND 1 \
    --setenv WOW_SIM_MAX_CORES 6 --chdir /app "$@"
}
[ -d "$CACHE/home/.cache/wow-ui-sim/blizzard-ui" ] || box /app/wow-cli --allow-ui-version-mismatch casc sync-blizzard-ui
box /app/wow-sim --allow-ui-version-mismatch --addons-path /addons --no-saved-vars --class "${CLASS:-MAGE}" --race "${RACE:-Human}" --delay 1500 \
  --exec-lua @/out/scene.lua screenshot --png --width "${W:-1600}" --height "${H:-900}" -o /out/picture.png "$@" >"$RUN/log" 2>&1 || { tail -20 "$RUN/log" >&2; exit 1; }
if grep -iE "lua error:|attempt to" "$RUN/log" >&2; then echo "The picture was made, but something raised an error." >&2; mv "$RUN/out/picture.png" "$PICTURE"; exit 1; fi
mv "$RUN/out/picture.png" "$PICTURE"
