#!/usr/bin/env bash
# Render the Rally store art and launcher icon from SVG with headless Chrome.
# ImageMagick's own SVG renderer breaks gradients, arcs and letter-spacing.
# Usage: tools/render_store_art.sh [APP]   (default APP=rally)
set -euo pipefail

APP="${1:-rally}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STORE="$ROOT/$APP/store"
CHROME="${CHROME:-google-chrome}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# render SVG WIDTH HEIGHT OUT_PNG
render() {
  local svg="$1" w="$2" h="$3" out="$4"
  local html="$STORE/.render-$(basename "$svg" .svg).html"
  # The SVG is inlined (an <img> SVG cannot load other files) and the page sits
  # next to it, so relative image paths inside the SVG work.
  { printf '<html><body style="margin:0;background:transparent">'
    sed '1{/^<?xml/d}' "$svg"
    printf '</body></html>'; } > "$html"
  "$CHROME" --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files \
    --default-background-color=00000000 --window-size="$w,$h" \
    --screenshot="$out" "file://$html" >/dev/null 2>&1
  rm -f "$html"
}

render "$STORE/cover.svg" 500 500 "$STORE/cover.png"
render "$STORE/hero.svg" 1440 720 "$STORE/hero.png"
render "$STORE/launcher.svg" 520 520 "$TMP/launcher.png"
magick "$TMP/launcher.png" -filter Lanczos -resize 65x65 "$ROOT/$APP/res/base/drawables/launcher_icon.png"
# Devices with another launcher icon size get their own folder res/icon<size> (see monkey.jungle).
for size in 54 56 60 70; do
  mkdir -p "$ROOT/$APP/res/icon$size/drawables"
  magick "$TMP/launcher.png" -filter Lanczos -resize "${size}x${size}" "$ROOT/$APP/res/icon$size/drawables/launcher_icon.png"
done
# 38x38 is too small for the dotted shot path: draw the icon without it.
sed '/<!-- shot path/,/<\/g>/d' "$STORE/launcher.svg" > "$STORE/.launcher-nodots.svg"
render "$STORE/.launcher-nodots.svg" 520 520 "$TMP/launcher-nodots.png"
rm -f "$STORE/.launcher-nodots.svg"
mkdir -p "$ROOT/$APP/res/icon38/drawables"
magick "$TMP/launcher-nodots.png" -filter Lanczos -resize 38x38 "$ROOT/$APP/res/icon38/drawables/launcher_icon.png"
echo "rendered: $APP/store/cover.png $APP/store/hero.png $APP/res/base/drawables/launcher_icon.png $APP/res/icon{38,54,56,60,70}/drawables/launcher_icon.png"
