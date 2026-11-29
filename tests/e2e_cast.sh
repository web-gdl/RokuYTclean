#!/bin/sh
# Prueba de punta a punta del envío desde el celular: la app real (compilada con
# DEBUG_LOUNGE=true) en el simulador brs-engine, contra el Lounge falso.
# Uso: tests/e2e_cast.sh [prueba|robustez]
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCENARIO="${1:-prueba}"
WORK=/tmp/ytclean-e2e-$SCENARIO
REG="$HOME/.local/share/brs-cli/registry.json"
rm -rf "$WORK" && mkdir -p "$WORK"
cp -r "$ROOT/app" "$WORK/app"
sed -i 's/bs_const=DEBUG_LOUNGE=false/bs_const=DEBUG_LOUNGE=true/' "$WORK/app/manifest"
(cd "$WORK/app" && zip -q -r "$WORK/test.zip" manifest source components images)
python3 - "$REG" <<'PY'
import json, os, sys
reg = sys.argv[1]
data = json.load(open(reg)) if os.path.exists(reg) else []
pre = next((k.split(".ytclean.")[0] for k, _ in data if ".ytclean." in k), "34c6fceca75e456f25e7e99531e2425c6c1de443")
data = [e for e in data if ".ytclean." not in e[0]]
data.append([pre + ".ytclean.debug_lounge", "http://127.0.0.1:8765/api/lounge/"])
data.append([pre + ".ytclean.settings", json.dumps({"v": 2, "history": True, "cast": True})])
os.makedirs(os.path.dirname(reg), exist_ok=True)
json.dump(data, open(reg, "w"))
PY
python3 "$ROOT/tests/fake_lounge.py" 8765 "$WORK/lounge.json" "$SCENARIO" &
FAKE=$!
trap 'kill $FAKE 2>/dev/null || true' EXIT
# Ajustes > Vincular con código abre la sesión; después, el guion del servidor manda.
cat > "$WORK/keys.txt" <<'KEYS'
wait 2
key Left
key Down
key Down
key Down
key Down
key Right
key Down
key Down
key Down
key Down
key Down
key Down
key Down
key Select
wait 40
shot final
KEYS
python3 "$ROOT/scripts/simulador.py" "$WORK/test.zip" "$WORK/run" "$WORK/keys.txt"
python3 "$ROOT/tests/e2e_check.py" "$WORK/lounge.json" "$SCENARIO"
