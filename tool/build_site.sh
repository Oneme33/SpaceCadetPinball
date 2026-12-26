#!/bin/bash
# Puts the website together in build/site/ (git-ignored: the game in it
# carries the original files):
#   index.html …   the landing page, from site/
#   api/           the online high scores (scores.php; database: tool/server/setup-scores.sh)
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
cp -R site/api "$OUT/api"
# The guide pages, each in its own folder (/how-to-play/ and so on).
for page in site/*/index.html; do
  dir=$(dirname "$page")
  mkdir -p "$OUT/${dir#site/}"
  cp "$page" "$OUT/${dir#site/}/"
  # And a page's own pictures (the screenshots of /vote/).
  if [ -d "$dir/img" ]; then cp -R "$dir/img" "$OUT/${dir#site/}/"; fi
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
  # And the day of that APK (from the zip's name, space-cadet-<version>-<yyyymmdd>-<sha>).
  DAY=$(basename "$ZIP" | sed -n 's/.*-\([0-9]\{8\}\)-[0-9a-f]*\.zip$/\1/p')
  for page in "$OUT/index.html" "$OUT/android/index.html"; do
    sed -i '' "s#<small id=\"apk-size\"></small>#<small id=\"apk-size\">$MB MB</small>#" "$page"
    if [ -n "$DAY" ]; then
      ISO=$(date -j -f %Y%m%d "$DAY" +%F)
      LONG=$(LC_ALL=en_GB.UTF-8 date -j -f %Y%m%d "$DAY" "+%-d %B %Y")
      sed -i '' -e "s#\(<p class=\"apk-updated[^\"]*\"\) hidden>#\1>#" \
        -e "s#<time></time>#<time datetime=\"$ISO\">$LONG</time>#" "$page"
    fi
  done
else
  echo "No APK in dist/ yet: run tool/release_apk.sh for the download." >&2
fi
echo "Site in $OUT"
if [ "$1" = "--serve" ]; then
  python3 -m http.server 8124 --directory "$OUT"
fi
