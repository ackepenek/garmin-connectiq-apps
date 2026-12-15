#!/usr/bin/env bash
# Take store screenshots of an app from the Connect IQ simulator.
# Usage: tools/screens.sh PRG DEVICE OUT_DIR   (make screens APP=rally calls it)
# The app must be the screens build: it prints "SHOT <n> <name>" when a page is ready and "SHOT done" at the end.
# The simulator runs on its own X display (Xvfb if installed, else a rootful Xwayland window),
# so it must not be open already: the SDK allows one simulator at a time.
set -euo pipefail

PRG=$1 DEVICE=$2 OUT=$3
SDK=${SDK:?SDK path needed}
DISP=${DISP:-:99}
SIZE=${SIZE:-454}                 # screen size of the device in pixels (fr965: 454)
CROP=${CROP:-}                    # WxH+X+Y of the watch screen on the display; empty = find it
TMP=$(mktemp -d)
pids=()
cleanup() { for p in "${pids[@]}"; do kill "$p" 2>/dev/null || true; done; rm -rf "$TMP"; }
trap cleanup EXIT

die() { echo "ERROR: $*" >&2; exit 1; }
! pgrep -x simulator >/dev/null || die "a simulator is already open. Close it, then run this again."
command -v magick >/dev/null || die "ImageMagick (magick) not found"

if command -v Xvfb >/dev/null; then
  Xvfb "$DISP" -screen 0 1600x1200x24 -nolisten tcp & pids+=($!)
else
  Xwayland "$DISP" -geometry 1600x1200 -nolisten tcp & pids+=($!)
fi
sleep 2
env -u WAYLAND_DISPLAY DISPLAY="$DISP" GDK_BACKEND=x11 "$SDK/bin/simulator" >/dev/null 2>&1 & pids+=($!)
for _ in $(seq 30); do
  xwininfo -display "$DISP" -root -tree 2>/dev/null | grep -qi "simulator" && break
  sleep 1
done
sleep 3

mkdir -p "$OUT"
n=0
while IFS= read -r line; do
  [[ $line == "SHOT done" ]] && break
  [[ $line =~ ^SHOT\ ([0-9]+)\ ([a-z]+) ]] || continue
  name=$(printf '%02d-%s' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}")
  import -display "$DISP" -window root "$TMP/$name.png"
  if [ -z "$CROP" ]; then
    # The watch screen is the largest SIZE x SIZE area that is not the window background:
    # trim the simulator window to the device picture and take its centre.
    CROP=$(magick "$TMP/$name.png" -format "%@" info: )
    read -r w h x y < <(echo "$CROP" | tr 'x+' '  ')
    CROP="${SIZE}x${SIZE}+$((x + (w - SIZE) / 2))+$((y + (h - SIZE) / 2))"
    echo "crop: $CROP (set CROP=... if the pictures are off)"
  fi
  r=$((SIZE / 2))
  magick "$TMP/$name.png" -crop "$CROP" +repage \
    \( -size "${SIZE}x${SIZE}" xc:black -fill white -draw "circle $r,$r $r,0" \) \
    -compose multiply -composite "$OUT/$name.png"
  echo "OK  $OUT/$name.png"
  n=$((n + 1))
done < <(timeout 120 "$SDK/bin/monkeydo" "$PRG" "$DEVICE" 2>&1)

[ "$n" -gt 0 ] || die "no screenshot taken (no SHOT lines from the app)"
echo "$n screenshots in $OUT"
