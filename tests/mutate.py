#!/usr/bin/env python3
"""Prueba de mutaciones: introduce, de una en una, fallos realistas en la lógica y
comprueba que tests/run.sh los detecta. Si una mutación sobrevive, falta una prueba.
Uso: python3 tests/mutate.py"""
import os, shutil, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MUTATIONS = [
    ("app/source/Search.brs", "inner.Append([16, typeCode])", "inner.Append([16, 1])", "tipo ignorado"),
    ("app/source/Search.brs", 'if f.type = "live" then inner.Append([64, 1])', "", "sin marca de directo"),
    ("app/source/Search.brs", "if f.sort = 3 then bytes.Append([8, 3])", "", "orden por vistas ignorado"),
    ("app/source/Search.brs", "if f.sort = 3 then bytes.Append([8, 3])", "if f.sort > 0 then bytes.Append([8, f.sort])", "«más recientes» enviado a YouTube"),
    ("app/source/Search.brs", 'known.SortBy("agekey")', 'known.SortBy("agekey", "r")', "orden por fecha invertido"),
    ("app/source/Search.brs", "    known.Append(unknown)", "    unknown.Append(known)\n    known = unknown", "sin fecha primero"),
    ("app/source/Search.brs", "    if out.type = \"channel\" or out.type = \"playlist\"\n        out.date = 0", "    if false\n        out.date = 0", "canales con filtros de vídeo"),
    ("app/source/Util.brs", 'out = out + "="\n        end if\n        if i + 2', 'out = out + "A"\n        end if\n        if i + 2', "relleno Base64"),
    ("app/source/Util.brs", "+ (low - &hDC00)", "+ low", "pares sustitutos"),
    ("app/source/Util.brs", 'hexDigits = "0123456789ABCDEF"', 'hexDigits = "0123456789abcdef"', "hex en minúsculas"),
    ("app/source/Search.brs", '{ words: ["hora", "hour"], secs: 3600 }', '{ words: ["hora", "hour"], secs: 360 }', "unidad hora"),
    ("app/source/Search.brs", "    return age <= limit", "    return age < limit", "límite de fecha"),
    ("app/source/Search.brs", "if rows.Count() < 3 and rows.Count() < max", "if rows.Count() < 4 and rows.Count() < max", "tope de recientes"),
    ("app/source/Search.brs", "if UIsStr(entry) and rows.Count() < max and not seen.DoesExist(LCase(entry))", "if UIsStr(entry) and rows.Count() < max", "sugerencias repetidas"),
    ("app/source/Innertube.brs", "else if UIsArray(entry) and entry.Count() > 0 and UIsStr(entry[0])", "else if false", "formato de sugerencias de YouTube"),
    ("app/source/Store.brs", "                value.Pop()\n                text = FormatJson(value)", "                value.Shift()\n                text = FormatJson(value)", "recorte quita lo nuevo"),
    ("app/source/Store.brs", "if LCase(list[i]) = LCase(clean) then list.Delete(i)", "if list[i] = clean then list.Delete(i)", "búsquedas repetidas por mayúsculas"),
    ("app/source/Innertube.brs", ' or contentType = "LOCKUP_CONTENT_TYPE_SHOW"', "", "listas tipo SHOW"),
    ("app/source/Innertube.brs", 'if style.Instr("LIVE_NOW") >= 0 then item.live = true', "", "insignia de directo"),
    ("app/source/Innertube.brs", "if item.kind = wanted and SearchKeepByDate(item, f.date) then kept.Push(item)", "if item.kind = wanted then kept.Push(item)", "sin filtro propio de fecha"),
    ("app/source/Innertube.brs", 'if text.Left(2) = "//" then return "https:" + text', "", "miniaturas sin https"),
    ("app/source/Store.brs", 'if not StoreWrite("saved", list) then return "nospace"', 'StoreWrite("saved", list)', "guardado sin aviso de espacio"),
    ("app/source/Store.brs", "                while UByteLen(text) > room and StoreShrink(spare)", "                while false and StoreShrink(spare)", "sin recuperar espacio"),
    ("app/source/Store.brs", '    if not StoreSettings().history then return []\n    return StoreRead("history", [])', '    return StoreRead("history", [])', "historial visible estando desactivado"),
    ("app/source/Innertube.brs", 'if isList and model["contentId"].Left(2) = "RD" then return invalid', "", "mezclas como listas"),
    ("app/source/Innertube.brs", "&ie=utf-8&oe=utf-8", "", "sugerencias sin UTF-8"),
    ("app/source/Search.brs", 'if lower.Instr("youtu") >= 0 or lower.Instr("http") >= 0 or lower.Instr("/") >= 0 then return true', "", "enlaces enviados a sugerencias"),
    ("app/source/Store.brs", "history: true, suggest: true", "history: false, suggest: true", "historial desactivado por defecto"),
]

def run(tree):
    r = subprocess.run(["sh", os.path.join(tree, "tests", "run.sh")], capture_output=True, text=True)
    return r.returncode == 0

survivors = []
for path, old, new, name in MUTATIONS:
    tree = tempfile.mkdtemp(prefix="mut-")
    for d in ["app", "tests"]:
        shutil.copytree(os.path.join(ROOT, d), os.path.join(tree, d))
    os.makedirs(os.path.join(tree, "tools"))
    os.symlink(os.path.join(ROOT, "tools", "node_modules"), os.path.join(tree, "tools", "node_modules"))
    target = os.path.join(tree, path)
    src = open(target, encoding="utf-8").read()
    if src.count(old) != 1:
        print(f"?? {name}: el texto a mutar aparece {src.count(old)} veces"); survivors.append(name); continue
    open(target, "w", encoding="utf-8").write(src.replace(old, new))
    caught = not run(tree)
    print(("detectada  " if caught else "SOBREVIVE  ") + name)
    if not caught:
        survivors.append(name)
    shutil.rmtree(tree)
print(f"\n{len(MUTATIONS) - len(survivors)}/{len(MUTATIONS)} mutaciones detectadas")
sys.exit(1 if survivors else 0)
