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
magick "$TMP/launcher.png" -filter Lanczos -resize 65x65 "$ROOT/$APP/resources/drawables/launcher_icon.png"
# Some devices want a 60x60 launcher icon (see monkey.jungle)
mkdir -p "$ROOT/$APP/resources-icon60/drawables"
magick "$TMP/launcher.png" -filter Lanczos -resize 60x60 "$ROOT/$APP/resources-icon60/drawables/launcher_icon.png"
echo "rendered: $APP/store/cover.png $APP/store/hero.png $APP/resources/drawables/launcher_icon.png $APP/resources-icon60/drawables/launcher_icon.png"
