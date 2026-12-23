#!/bin/bash
# Downloads the prebuilt files the web build needs into web/, where
# `flutter build web` / `flutter run -d chrome` pick them up:
#
#   web/drift_worker.js - drift's web worker, from the drift release
#   web/sqlite3.wasm    - sqlite3 compiled to WebAssembly, from the sqlite3 release
#   web/m3u-web/        - M3U Web (github.com/m3ue/m3u-web), WebVideoBackend's
#     playback engine, which M3U Editor's in-app player shares: hls.js,
#     mpegts.js and Mediabunny with its FFmpeg audio coders, built in, and the
#     licenses of what it bundles (web/m3u-web/licenses/)
#
# drift_worker.js/sqlite3.wasm must match the drift and sqlite3 package
# versions the app is built with, so those two are read from pubspec.lock
# rather than pinned here: a mismatched worker or module fails only at
# runtime, in the browser. M3U Web isn't a Dart package, so its release is
# pinned below with its tarball's SHA-256 (the .sha256 file on its GitHub
# release): bump both together. None of these files are committed (see
# .gitignore). Re-run after bumping drift, sqlite3, or M3U Web; it is a no-op
# while web/.web_assets already records the versions last fetched.
#
# Usage: scripts/fetch-web-assets.sh   (from flutter_client/)

set -euo pipefail

cd "$(dirname "$0")/.."

M3U_WEB_VERSION="0.3.0"
M3U_WEB_SHA256="08d02cbb1cb30e6c839db59d4c918e89853c90dc26eda4349698e7910046258b"

locked_version() {
  awk -v pkg="  $1:" '$0 == pkg { found = 1 } found && /^    version:/ { gsub(/"/, "", $2); print $2; exit }' pubspec.lock
}

DRIFT_VERSION="$(locked_version drift)"
SQLITE3_VERSION="$(locked_version sqlite3)"
if [ -z "$DRIFT_VERSION" ] || [ -z "$SQLITE3_VERSION" ]; then
  echo "ERROR: could not read the drift/sqlite3 versions from pubspec.lock (run flutter pub get)." >&2
  exit 1
fi

STAMP="web/.web_assets"
WANTED="drift=$DRIFT_VERSION sqlite3=$SQLITE3_VERSION m3u-web=$M3U_WEB_VERSION"
if [ -f "$STAMP" ] && [ "$(cat "$STAMP")" = "$WANTED" ] &&
  [ -s web/drift_worker.js ] && [ -s web/sqlite3.wasm ] &&
  [ -s web/m3u-web/standalone.js ] && [ ! -e web/js ]; then
  echo "Web assets already match pubspec.lock / pinned versions ($WANTED)."
  exit 0
fi

download() {
  local url="$1" dest="$2"
  echo "Fetching $url"
  curl --fail --location --silent --show-error --retry 3 --retry-all-errors \
    --output "$dest.tmp" "$url"
  mv "$dest.tmp" "$dest"
}

M3U_WEB_TARBALL="web/.m3u-web.tgz"

download "https://github.com/simolus3/drift/releases/download/drift-$DRIFT_VERSION/drift_worker.js" web/drift_worker.js
download "https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-$SQLITE3_VERSION/sqlite3.wasm" web/sqlite3.wasm
download "https://github.com/m3ue/m3u-web/releases/download/v$M3U_WEB_VERSION/m3ue-web-$M3U_WEB_VERSION.tgz" "$M3U_WEB_TARBALL"

# A CDN error page or truncated body still downloads "successfully".
if [ "$(head -c 4 web/sqlite3.wasm | od -An -tx1 | tr -d ' \n')" != "0061736d" ]; then
  echo "ERROR: web/sqlite3.wasm is not a WebAssembly module." >&2
  exit 1
fi
if head -c 512 web/drift_worker.js | grep -qi '<html'; then
  echo "ERROR: web/drift_worker.js is an HTML page, not the worker script." >&2
  exit 1
fi

verify_sha256() {
  local file="$1" expected="$2" actual
  actual="$(shasum -a 256 "$file" | awk '{print $1}')"
  if [ "$actual" != "$expected" ]; then
    rm -f "$file"
    echo "ERROR: $file sha256 $actual does not match the pinned $expected." >&2
    exit 1
  fi
}
verify_sha256 "$M3U_WEB_TARBALL" "$M3U_WEB_SHA256"

# The package's dist/ and its license, without the type declarations and
# source maps. web/js/ held the separate hls.js, mpegts.js and Mediabunny
# bundles before M3U Web: `flutter build web` copies all of web/, so it goes.
rm -rf web/m3u-web web/js
mkdir -p web/m3u-web
# -m stamps the files with now: npm packs every file with the same fixed date
# (1985), so the editor's Last-Modified wouldn't change between M3U Web
# versions and browsers revalidating standalone.js would keep the old one.
tar -xzmf "$M3U_WEB_TARBALL" -C web/m3u-web --strip-components=2 \
  --exclude='*.map' --exclude='package/dist/types' package/dist
tar -xzf "$M3U_WEB_TARBALL" -O package/LICENSE > web/m3u-web/LICENSE
rm -f "$M3U_WEB_TARBALL"

echo "$WANTED" > "$STAMP"
echo "Web assets ready ($WANTED)."
