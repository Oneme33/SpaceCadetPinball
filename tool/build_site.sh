#!/bin/bash
# Puts the website together in build/site/ (git-ignored: the game in it
# carries the original files):
#   index.html …   the landing page, from site/
#   stats/         the visit counter (hit.php, dashboard.php, visits.js)
#   play/          the web build of the game
#   download/      the newest APK from dist/
#
#   tool/build_site.sh            build only
#   tool/build_site.sh --serve    and serve it on http://localhost:8124
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
OUT=build/site
rm -rf "$OUT"
mkdir -p "$OUT/download"
flutter build web --release --no-web-resources-cdn --base-href /play/
cp -R build/web "$OUT/play"
cp site/*.html site/*.css site/*.js site/*.txt site/*.xml site/*.png "$OUT/"
cp -R site/stats "$OUT/stats"
# The guide pages, each in its own folder (/how-to-play/ and so on).
for page in site/*/index.html; do
  dir=$(dirname "$page")
  [ "$dir" = site/stats ] && continue
  mkdir -p "$OUT/${dir#site/}"
  cp "$page" "$OUT/${dir#site/}/"
done
cp web/icons/Icon-512.png "$OUT/icon.png"
# The date of this build as the sitemap's lastmod, so search engines see the
# pages changed (every page is rebuilt and deployed together).
sed -i '' "s#</loc>#</loc>\n    <lastmod>$(date +%F)</lastmod>#" "$OUT/sitemap.xml"
ZIP=$(ls -t dist/space-cadet-*.zip 2>/dev/null | head -1)
if [ -n "$ZIP" ]; then
  unzip -p "$ZIP" '*.apk' > "$OUT/download/space-cadet.apk"
  # The size in the pages from the start, so the button does not grow later.
  MB=$(( ($(stat -f%z "$OUT/download/space-cadet.apk") + 500000) / 1000000 ))
  for page in "$OUT/index.html" "$OUT/android/index.html"; do
    sed -i '' "s#<small id=\"apk-size\"></small>#<small id=\"apk-size\">$MB MB</small>#" "$page"
  done
else
  echo "No APK in dist/ yet: run tool/release_apk.sh for the download." >&2
fi
echo "Site in $OUT"
if [ "$1" = "--serve" ]; then
  python3 -m http.server 8124 --directory "$OUT"
fi
