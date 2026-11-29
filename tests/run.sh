#!/bin/sh
# Pruebas de la lógica (sin Roku) con el intérprete brs. El registro de la Roku
# no existe en el intérprete: se sustituye por uno en memoria.
set -e
HERE="$(cd "$(dirname "$0")/.." && pwd)"
OUT=/tmp/ytclean-brs
rm -rf "$OUT" && mkdir -p "$OUT/source" "$OUT/tests"
cp "$HERE"/app/source/Config.brs "$HERE"/app/source/Util.brs "$HERE"/app/source/Search.brs "$HERE"/app/source/Http.brs "$HERE"/app/source/Dash.brs "$HERE"/app/source/Innertube.brs "$OUT/source/"
cp "$HERE"/tests/*.json "$HERE"/tests/*.txt "$HERE"/tests/test.brs "$OUT/tests/"
mkdir -p "$OUT/tests/live-samples" && cp "$HERE"/tests/live-samples/* "$OUT/tests/live-samples/"
python3 - "$HERE/app/source/Store.brs" "$OUT/source/Store.brs" <<'PY'
import re, sys
s = open(sys.argv[1]).read()
def swap(name, body):
    global s
    s, n = re.subn(r"(?ms)^(function|sub) %s\(.*?^end (function|sub)\n" % name, body, s)
    assert n == 1, name
swap("StoreRawRead", '''function StoreRawRead(key as string) as string
    reg = GetGlobalAA().reg
    if reg = invalid or reg[key] = invalid then return ""
    return reg[key]
end function
''')
swap("StoreRawWrite", '''function StoreRawWrite(key as string, text as string) as boolean
    if GetGlobalAA().reg = invalid then GetGlobalAA().reg = {}
    GetGlobalAA().reg[key] = text
    return true
end function
''')
swap("StoreRawDelete", '''sub StoreRawDelete(keys as object)
    if GetGlobalAA().reg = invalid then GetGlobalAA().reg = {}
    for each key in keys
        GetGlobalAA().reg.Delete(key)
    end for
end sub
''')
open(sys.argv[2], "w").write(s)
PY
cd "$OUT"
"$HERE"/tools/node_modules/.bin/brs --root "$OUT" source/Config.brs source/Util.brs source/Search.brs source/Store.brs source/Http.brs source/Dash.brs source/Innertube.brs tests/test.brs > "$OUT/salida.txt" 2>&1 || true
grep -E "^(FAIL|FAILED|ALL OK|comprobaciones)|\.brs\(" "$OUT/salida.txt" || true
grep -q "^ALL OK" "$OUT/salida.txt" || { echo "Las pruebas no han pasado (salida completa en $OUT/salida.txt)"; exit 1; }
