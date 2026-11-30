#!/bin/sh
# Prueba de contrato con YouTube real. Necesita acceso a internet (GitHub Actions).
set -e
HERE="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="${TMPDIR:-/tmp}/ytclean-live"
rm -rf "$TMP" && mkdir -p "$TMP/source"
cp "$HERE"/app/source/Util.brs "$HERE"/app/source/Search.brs "$HERE"/tests/live/params.brs "$TMP/source/"
(cd "$TMP" && "$HERE"/tools/node_modules/.bin/brs-cli --root "$TMP" --no-sg source/Util.brs source/Search.brs source/params.brs) | sed -n 's/^PARAMS //p' > "$TMP/params.json"
cat "$TMP/params.json"
node "$HERE/tests/live/contrato.mjs" "$TMP/params.json"
