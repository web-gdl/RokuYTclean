#!/usr/bin/env python3
"""Prepara la variante «demo» para capturas: miniaturas locales, búsquedas y
sugerencias de ejemplo, e historial sembrado en el registro del simulador.
Uso: demo.py CARPETA_APP REGISTRO.json"""
import json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from imagenes import C, thumb, VIDEOS, FEED

app, reg = sys.argv[1], sys.argv[2]
ids = ["demo%07d" % i for i in range(12)]
os.makedirs(os.path.join(app, "images", "demo"), exist_ok=True)
for i, vid in enumerate(ids):
    c = C(320, 180)
    thumb(c, 0, 0, 320, 180, i)
    c.im.resize((320, 180)).save(os.path.join(app, "images", "demo", vid + ".png"))

def patch(path, old, new):
    full = os.path.join(app, path)
    text = open(full, encoding="utf-8").read()
    assert old in text, (path, old[:40])
    open(full, "w", encoding="utf-8").write(text.replace(old, new, 1))

patch("manifest", "bs_const=DEBUG_LOUNGE=false", "bs_const=DEBUG_LOUNGE=true")
patch("components/MainScene.brs", 'return "YT Clean (" + UTruncate(name, 30) + ")"', 'return "YT Clean (Sala)"')
patch("source/Util.brs", 'return "https://i.ytimg.com/vi/" + videoId + "/mqdefault.jpg"',
      'return "pkg:/images/demo/" + videoId + ".png"')
items = []
for i, (title, channel, dur, views, when) in enumerate(VIDEOS):
    live = dur == "EN DIRECTO"
    items.append({"id": ids[i], "title": title, "channel": channel, "channelid": "UCdemo%d" % i,
                  "dur": "" if live else dur, "views": views, "when": when, "live": live, "short": False, "kind": "video"})
# Un canal y una lista, para las capturas del filtro «Tipo».
items.append({"id": "UCdemo9", "kind": "channel", "title": "Seis Cuerdas MX", "channel": "", "channelid": "UCdemo9",
              "views": "@seiscuerdas · 1,2 M de suscriptores", "when": "", "dur": "", "live": False, "short": False,
              "thumb": "pkg:/images/demo/" + ids[0] + ".png"})
items.append({"id": "PLdemo1", "kind": "playlist", "title": "Curso de guitarra desde cero", "channel": "Seis Cuerdas MX",
              "channelid": "UCdemo9", "count": "24 vídeos", "views": "", "when": "", "dur": "", "live": False, "short": False,
              "thumb": "pkg:/images/demo/" + ids[1] + ".png"})
json.dump({"items": items, "cont": "", "error": ""}, open(os.path.join(app, "images", "demo", "search.json"), "w"), ensure_ascii=False)
patch("source/Innertube.brs", "function YtSearch(query as string, cont as string, visitor as string, filters as dynamic) as object",
      "function YtSearch(query as string, cont as string, visitor as string, filters as dynamic) as object\n"
      "    if cont <> \"\" then return { items: [], cont: \"\", error: \"\" }\n"
      "    demo = ParseJson(ReadAsciiFile(\"pkg:/images/demo/search.json\"))\n"
      "    demo.items = YtFilterResults(demo.items, filters)\n"
      "    if SearchSortsByAge(filters) then demo.items = SearchSortByAge(demo.items)\n"
      "    return demo\nend function\n\nfunction YtSearchReal(query as string, cont as string, visitor as string, filters as dynamic) as object")
patch("source/Innertube.brs", "function YtSuggest(query as string) as object",
      "function YtSuggest(query as string) as object\n"
      "    q = query.Trim()\n"
      "    return { suggestions: [q + \"tarra para principiantes\", q + \"tarra acústica\", q + \"tarra eléctrica\", q + \"tarra acordes fáciles\", q + \"ón de viaje\"], error: \"\" }\n"
      "end function\n\nfunction YtSuggestReal(query as string) as object")
feed = []
for i, (title, channel, dur, views, when) in enumerate(FEED):
    feed.append({"id": ids[6 + i], "title": title, "channel": channel, "channelid": "UCfeed%d" % i,
                 "dur": dur, "views": "", "when": when, "live": False, "short": False})
json.dump({"items": feed, "cont": "", "error": ""}, open(os.path.join(app, "images", "demo", "feed.json"), "w"), ensure_ascii=False)
patch("source/Innertube.brs", "function YtSubscriptions(channels as object) as object",
      "function YtSubscriptions(channels as object) as object\n"
      "    return ParseJson(ReadAsciiFile(\"pkg:/images/demo/feed.json\"))\nend function\n\nfunction YtSubscriptionsReal(channels as object) as object")

pre = None
data = json.load(open(reg)) if os.path.exists(reg) else []
for key, _ in data:
    m = re.match(r"(.*)\.ytclean\.", key)
    if m:
        pre = m.group(1)
pre = pre or "34c6fceca75e456f25e7e99531e2425c6c1de443"
data = [e for e in data if ".ytclean." not in e[0]]
hist = []
for i, (title, channel, dur, views, when) in enumerate(FEED[:5]):
    m, s = dur.split(":")
    length = int(m) * 60 + int(s)
    hist.append({"id": ids[6 + i], "title": title, "channel": channel, "channelid": "UCfeed%d" % i,
                 "dur": dur, "pos": [length * 2 // 5, 0, length * 4 // 5, length // 9, 0][i], "len": length})
data.append([pre + ".ytclean.history", json.dumps(hist, ensure_ascii=False)])
data.append([pre + ".ytclean.searches", json.dumps(["guitarra para principiantes", "pan de masa madre", "huerto en balcón"], ensure_ascii=False)])
data.append([pre + ".ytclean.debug_lounge", "http://127.0.0.1:8765/api/lounge/"])
data.append([pre + ".ytclean.settings", json.dumps({"v": 2, "history": True, "cast": True})])
data.append([pre + ".ytclean.subs", json.dumps([{"id": "UCfeed%d" % i, "name": f[1]} for i, f in enumerate(FEED)], ensure_ascii=False)])
os.makedirs(os.path.dirname(reg), exist_ok=True)
json.dump(data, open(reg, "w"))
print("demo lista")
