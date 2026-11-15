#!/bin/sh
# Pruebas de la lógica (sin Roku) con el intérprete brs. El registro de la Roku
# no existe en el intérprete: se sustituye por uno en memoria.
set -e
HERE="$(cd "$(dirname "$0")/.." && pwd)"
OUT=/tmp/ytclean-brs
rm -rf "$OUT" && mkdir -p "$OUT/source" "$OUT/tests"
cp "$HERE"/app/source/Config.brs "$HERE"/app/source/Util.brs "$HERE"/app/source/Http.brs "$HERE"/app/source/Dash.brs "$HERE"/app/source/Innertube.brs "$OUT/source/"
cp "$HERE"/tests/*.json "$HERE"/tests/*.txt "$HERE"/tests/test.brs "$OUT/tests/"
python3 - "$HERE/app/source/Store.brs" "$OUT/source/Store.brs" <<'PY'
import re, sys
s = open(sys.argv[1]).read()
def swap(name, body):
    global s
    s, n = re.subn(r"(?ms)^(function|sub) %s\(.*?^end (function|sub)\n" % name, body, s)
    assert n == 1, name
swap("StoreRead", '''function StoreRead(key as string, fallback as dynamic) as dynamic
    reg = GetGlobalAA().reg
    if reg = invalid then return fallback
    if reg[key] = invalid then return fallback
    return ParseJson(reg[key])
end function
''')
swap("StoreWrite", '''function StoreWrite(key as string, value as dynamic) as boolean
    if GetGlobalAA().reg = invalid then GetGlobalAA().reg = {}
    GetGlobalAA().reg[key] = FormatJson(value)
    return true
end function
''')
swap("StoreClearAll", '''sub StoreClearAll()
    GetGlobalAA().reg = {}
end sub
''')
open(sys.argv[2], "w").write(s)
PY
cd "$OUT"
"$HERE"/tools/node_modules/.bin/brs --root "$OUT" source/Config.brs source/Util.brs source/Store.brs source/Http.brs source/Dash.brs source/Innertube.brs tests/test.brs > "$OUT/salida.txt" 2>&1 || true
grep -E "^(FAIL|FAILED|ALL OK)|\.brs\(" "$OUT/salida.txt" || true
grep -q "^ALL OK" "$OUT/salida.txt" || { echo "Las pruebas no han pasado (salida completa en $OUT/salida.txt)"; exit 1; }
