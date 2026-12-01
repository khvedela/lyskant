#!/bin/zsh
# Renders design/*.svg into shipping assets:
#   Resources/AppIcon.icns, docs/favicon.svg, docs/img/{mark.svg,wordmark.svg,icon-512.png,social.png}, docs/apple-touch-icon.png
# Uses headless Chrome so SVG filters (glows, blurs) render exactly as designed.
set -euo pipefail
cd "${0:A:h}/.."
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
TMP=$(mktemp -d)

render() { # svg, width, height, out.png
  cat > "$TMP/r.html" <<HTML
<!doctype html><html><head><style>html,body{margin:0;background:transparent}img{display:block;width:$2px;height:$3px}</style></head>
<body><img src="file://$PWD/$1"></body></html>
HTML
  "$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 \
    --default-background-color=00000000 --window-size=$2,$3 --screenshot="$4" "file://$TMP/r.html" >/dev/null 2>&1
}

# App icon: one 1024 master, downsampled for each slot.
render design/app-icon.svg 1024 1024 "$TMP/icon-1024.png"
ICONSET="$TMP/AppIcon.iconset"; mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s "$TMP/icon-1024.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  d=$((s*2)); sips -z $d $d "$TMP/icon-1024.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
mkdir -p Resources
iconutil -c icns "$ICONSET" -o Resources/AppIcon.icns

# Web assets.
mkdir -p docs/img
cp design/mark.svg docs/img/mark.svg
cp design/favicon.svg docs/favicon.svg
cp design/mark-light.svg docs/img/mark-light.svg
cp design/wordmark.svg docs/img/wordmark.svg
cp design/wordmark-light.svg docs/img/wordmark-light.svg
sips -z 512 512 "$TMP/icon-1024.png" --out docs/img/icon-512.png >/dev/null
sips -z 180 180 "$TMP/icon-1024.png" --out docs/apple-touch-icon.png >/dev/null
render design/social.svg 1200 630 docs/img/social.png

rm -rf "$TMP"
echo "Icons built: Resources/AppIcon.icns ($(du -h Resources/AppIcon.icns | cut -f1)), docs/img/{mark,wordmark}.svg, icon-512.png, social.png, apple-touch-icon.png"
