#!/usr/bin/env python3
"""Comprueba lo que la tele envió al Lounge falso durante tests/e2e_cast.sh."""
import json, sys

log, scenario = json.load(open(sys.argv[1])), sys.argv[2]
events = log["events"]
fails = []

def expect(cond, text):
    print(("ok   " if cond else "FAIL ") + text)
    if not cond:
        fails.append(text)

def sends():
    out = []
    for e in events:
        if e["kind"] == "send":
            f = e["form"]
            n = int(f.get("count", 0))
            msgs = []
            for i in range(n):
                p = "req%d_" % i
                msgs.append((f.get(p + "_sc"), {k[len(p):]: v for k, v in f.items() if k.startswith(p) and k != p + "_sc"}))
            out.append(msgs)
    return out

kinds = [e["kind"] for e in events]
expect("bind" in kinds, "la tele abrió sesión (bind)")
expect(any(e["kind"] == "pairing_code" for e in events), "pidió el código de TV")
binds = [e for e in events if e["kind"] == "bind"]
expect(all(b["form"].get("count") == "0" for b in binds), "bind con count=0")

# Un envío a la vez: ninguno empieza antes de que termine el anterior.
open_send = False
overlap = False
for e in events:
    if e["kind"] == "send":
        overlap = overlap or open_send
        open_send = True
    elif e["kind"] == "send_end":
        open_send = False
expect(not overlap, "los envíos van de uno en uno")

all_msgs = [m for batch in sends() for m in batch]
playing = [a for n, a in all_msgs if n == "nowPlaying" and a.get("videoId")]

if scenario == "prueba":
    expect(any(a.get("videoId") == "dQw4w9WgXcQ" and a.get("currentIndex") == "1" for a in playing),
           "nowPlaying del vídeo enviado, con su posición en la cola")
    expect(any(n == "nowPlaying" and not a for n, a in all_msgs), "al detener, nowPlaying vacío")
    expect(kinds.count("token") >= 2, "tras el 401 renovó el token")
    expect(len(binds) >= 2, "tras el 401 volvió a abrir sesión")

if scenario == "robustez":
    expect(any(a.get("videoId") == "BBBBBBBBBBB" and a.get("currentIndex") == "1" for a in playing), "vídeo B en la posición 1")
    after_update = [a for a in playing if a.get("videoId") == "BBBBBBBBBBB"]
    expect(all(a.get("currentIndex") == "1" for a in after_update), "updatePlaylist no cambia la posición del vídeo en curso")
    expect(any(a.get("videoId") == "CCCCCCCCCCC" and a.get("currentIndex") == "2" for a in playing), "«siguiente» pasa al vídeo C (posición 2)")
    # Entre B y C no debe colarse un nowPlaying vacío.
    seq = [a.get("videoId", "") for n, a in all_msgs if n == "nowPlaying"]
    if "CCCCCCCCCCC" in seq:
        i = seq.index("CCCCCCCCCCC")
        expect("" not in seq[max(0, i - 2):i], "sin «nada en reproducción» al cambiar de vídeo")
    polls = [e for e in events if e["kind"] == "poll"]
    expect(len(binds) >= 2, "tras respuestas vacías o «Unknown SID» volvió a abrir sesión")
    expect(len(polls) < 40, "sin tormenta de peticiones (%d esperas)" % len(polls))

print("\n%d fallos" % len(fails))
sys.exit(1 if fails else 0)
