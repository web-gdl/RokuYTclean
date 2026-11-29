#!/bin/sh
# Capturas reales de la interfaz para docs/img, con el simulador brs-engine.
# Usa una variante «demo» de la app (no se publica): miniaturas dibujadas y
# resultados/sugerencias de ejemplo, porque el simulador no llega a YouTube.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK=/tmp/ytclean-capturas
REG="$HOME/.local/share/brs-cli/registry.json"
rm -rf "$WORK" && mkdir -p "$WORK"
cp -r "$ROOT/app" "$WORK/app"
python3 "$ROOT/scripts/demo.py" "$WORK/app" "$REG"
(cd "$WORK/app" && zip -q -r "$WORK/demo.zip" manifest source components images)
python3 "$ROOT/tests/fake_lounge.py" 8765 "$WORK/lounge.json" codigo &
FAKE=$!
trap 'kill $FAKE 2>/dev/null || true' EXIT
python3 "$ROOT/scripts/simulador.py" "$WORK/demo.zip" "$WORK/shots" "$ROOT/scripts/capturas.txt"
python3 "$ROOT/scripts/imagenes.py" "$WORK/shots"
