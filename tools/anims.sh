#!/usr/bin/env bash
# Record the win animations of an app as GIFs from the Connect IQ simulator (for the README).
# Usage: tools/anims.sh PRG DEVICE OUT_DIR   (make anims APP=rally calls it)
# The app must be the anims build: it prints "SHOT <n> <name>" when a score screen is ready,
# "ANIM <name> <ms>" when a scene starts and "SHOT done" at the end.
# The whole run is recorded with ffmpeg; each ANIM line gives the part to cut out.
set -euo pipefail

PRG=$1 DEVICE=$2 OUT=$3
SDK=${SDK:?SDK path needed}
DISP=${DISP:-:99}
SIZE=${SIZE:-454}                 # screen size of the device in pixels (fr965: 454)
GIF=${GIF:-240}                   # GIF size in pixels
FPS=${FPS:-20}
DEV_DIR=${DEV_DIR:-$HOME/.Garmin/ConnectIQ/Devices}
CROP=${CROP:-}                    # WxH+X+Y of the watch screen on the display; empty = find it
TMP=$(mktemp -d)
pids=()
cleanup() { for p in "${pids[@]}"; do kill "$p" 2>/dev/null || true; done; rm -rf "$TMP"; }
trap cleanup EXIT

die() { echo "ERROR: $*" >&2; exit 1; }
! pgrep -x simulator >/dev/null || die "a simulator is already open. Close it, then run this again."
command -v magick >/dev/null || die "ImageMagick (magick) not found"
command -v ffmpeg >/dev/null || die "ffmpeg not found"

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

ffmpeg -loglevel error -use_wallclock_as_timestamps 1 -f x11grab -framerate "$FPS" -video_size 1600x1200 -i "$DISP" \
  -copyts -c:v libx264 -preset ultrafast -qp 0 "$TMP/run.mkv" & rec=$!
pids+=($rec)
sleep 1

mkdir -p "$OUT"
shots=() anims=()
while IFS= read -r line; do
  [[ $line == "SHOT done" ]] && break
  if [[ $line =~ ^SHOT\ ([0-9]+)\ ([a-z]+) ]]; then
    name=${BASH_REMATCH[2]}
    import -display "$DISP" -window root "$TMP/$name.png"
    shots+=("$name")
  elif [[ $line =~ ^ANIM\ ([a-z-]+)\ ([0-9]+) ]]; then
    anims+=("${BASH_REMATCH[1]} $(date +%s.%N) ${BASH_REMATCH[2]}")
  fi
done < <(timeout 300 "$SDK/bin/monkeydo" "$PRG" "$DEVICE" 2>&1 | tee "$TMP/app.log")
grep -E "Error|Exception|at .*\.mc" "$TMP/app.log" | head -n 8 || true
sleep 1
kill -INT "$rec"; wait "$rec" 2>/dev/null || true

[ "${#shots[@]}" -gt 0 ] || die "no screen shot taken (no SHOT lines from the app)"
[ "${#anims[@]}" -gt 0 ] || die "no animation recorded (no ANIM lines from the app)"
if [ -z "$CROP" ]; then
  CROP=$(python3 "$(dirname "$0")/find_screen.py" "$TMP/${shots[0]}.png" "$DEV_DIR/$DEVICE" "$SIZE")
  echo "crop: $CROP (set CROP=... if the pictures are off)"
fi
r=$((SIZE / 2))
magick -size "${SIZE}x${SIZE}" xc:black -fill white -draw "circle $r,$r $r,0" "$TMP/mask.png"
for name in "${shots[@]}"; do
  magick "$TMP/$name.png" -crop "$CROP" +repage "$TMP/mask.png" -compose multiply -composite "$OUT/$name.png"
  echo "OK  $OUT/$name.png"
done
# The recording keeps wall clock time stamps: its start time turns the ANIM times into offsets.
start=$(ffprobe -v error -show_entries format=start_time -of csv=p=0 "$TMP/run.mkv")
# ffmpeg crop wants W:H:X:Y
IFS='x+' read -r cw ch cx cy <<<"$CROP"
for a in "${anims[@]}"; do
  read -r name t ms <<<"$a"
  at=$(echo "$t - $start" | bc -l)
  ffmpeg -loglevel error -y -ss "$at" -t "$(echo "$ms / 1000 + 0.3" | bc -l)" -i "$TMP/run.mkv" -i "$TMP/mask.png" \
    -filter_complex "[0:v]crop=$cw:$ch:$cx:$cy,fps=$FPS,format=gbrp[v];[1:v]format=gbrp[m];[v][m]blend=all_mode=multiply,scale=$GIF:$GIF:flags=lanczos,split[a][b];[a]palettegen=max_colors=96[p];[b][p]paletteuse=dither=bayer:bayer_scale=4" \
    "$OUT/$name.gif"
  echo "OK  $OUT/$name.gif ($(du -k "$OUT/$name.gif" | cut -f1) KB)"
done
