#!/bin/sh
# Pruebas de la lógica (sin Roku) con el intérprete brs-engine (brs-cli), que
# incluye el registro, roByteArray y codificación de URL como una Roku.
set -e
HERE="$(cd "$(dirname "$0")/.." && pwd)"
OUT=/tmp/ytclean-brs
rm -rf "$OUT" && mkdir -p "$OUT/source" "$OUT/tests"
for f in Config Util Store Http Dash Search Innertube Cast; do
    cp "$HERE/app/source/$f.brs" "$OUT/source/"
done
cp "$HERE"/tests/*.json "$HERE"/tests/*.txt "$HERE"/tests/test.brs "$OUT/tests/"
mkdir -p "$OUT/tests/live-samples" && cp "$HERE"/tests/live-samples/* "$OUT/tests/live-samples/"
cp "$HERE/app/manifest" "$OUT/manifest"
cd "$OUT"
timeout 300 "$HERE"/tools/node_modules/.bin/brs-cli --root "$OUT" --no-sg \
    source/Config.brs source/Util.brs source/Store.brs source/Http.brs source/Dash.brs source/Search.brs \
    source/Innertube.brs source/Cast.brs tests/test.brs > "$OUT/salida.txt" 2>&1 || true
grep -E "^(FAIL|FAILED|ALL OK)|\.brs\(|ERROR|Crash|CRASH" "$OUT/salida.txt" | grep -v "ParseJSON" || true
grep -q "^ALL OK" "$OUT/salida.txt" || { echo "Las pruebas no han pasado (salida completa en $OUT/salida.txt)"; exit 1; }
