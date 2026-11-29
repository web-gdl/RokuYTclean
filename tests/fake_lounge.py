#!/usr/bin/env python3
"""Servidor Lounge falso para probar la app en el simulador (brs-cli).

Imita lo que hace YouTube: da pantalla y token, abre la sesión y, en las
esperas largas, entrega órdenes como lo haría un celular: se conecta, envía
un vídeo, lo detiene y caduca el token una vez. Anota todo en un JSON para
que la prueba compruebe qué respondió la tele.

Uso: fake_lounge.py PUERTO REGISTRO.json
"""
import json, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

PORT, LOG = int(sys.argv[1]), sys.argv[2]
# "prueba" (por defecto): envía un vídeo, lo detiene y caduca el token.
# "codigo": solo se conecta un celular (para capturar el código y el aviso).
# "robustez": cola que cambia, «siguiente», respuestas vacías y sesión perdida (400).
SCENARIO = sys.argv[3] if len(sys.argv) > 3 else "prueba"
state = {"events": [], "polls": 0, "aid": 0}
lock = threading.Lock()

def frames(entries):
    body = json.dumps(entries, ensure_ascii=False, separators=(",", ":"))
    data = body.encode("utf-8")
    return str(len(data)).encode() + b"\n" + data

def record(kind, **data):
    with lock:
        state["events"].append(dict(kind=kind, t=round(time.time(), 2), **data))
        json.dump(state, open(LOG, "w"), ensure_ascii=False, indent=1)

class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def reply(self, code, body=b"", ctype="text/plain"):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def form(self):
        n = int(self.headers.get("Content-Length") or 0)
        raw = self.rfile.read(n).decode("utf-8") if n else ""
        return {k: v[0] for k, v in parse_qs(raw, keep_blank_values=True).items()}

    def do_GET(self):
        url = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(url.query).items()}
        if url.path.endswith("/pairing/generate_screen_id"):
            record("generate_screen_id")
            return self.reply(200, b"pantallaFalsa123")
        if url.path.endswith("/bc/bind") and q.get("RID") == "rpc":
            with lock:
                state["polls"] += 1
                n = state["polls"]
            record("poll", n=n, aid=q.get("AID"), sid=q.get("SID"), gsid=q.get("gsessionid"))
            if SCENARIO == "robustez":
                script = {
                    1: (1, 200, [[3, ["remoteConnected", {"name": "Pixel de José", "user": "José Pérez"}]],
                                 [4, ["setPlaylist", {"videoId": "BBBBBBBBBBB", "currentTime": "0", "currentIndex": "1",
                                                      "videoIds": "AAAAAAAAAAA,BBBBBBBBBBB,CCCCCCCCCCC", "listId": "RQr"}]]]),
                    2: (3, 200, [[5, ["updatePlaylist", {"videoIds": "AAAAAAAAAAA,BBBBBBBBBBB,CCCCCCCCCCC,DDDDDDDDDDD", "listId": "RQr"}]]]),
                    3: (3, 200, [[6, ["next", {}]]]),
                    4: (2, 200, None),
                    5: (1, 200, None),
                    6: (1, 200, None),
                }
                if n in script:
                    delay, code, entries = script[n]
                    time.sleep(delay)
                    return self.reply(code, frames(entries) if entries else b"")
                with lock:
                    first_after = "lost" not in state
                    state["lost"] = True
                if first_after:
                    time.sleep(1)
                    return self.reply(400, b"Unknown SID")
                time.sleep(20)
                return self.reply(200, frames([[200 + n, ["noop"]]]))
            if SCENARIO == "codigo":
                if n == 1:
                    time.sleep(9)
                    return self.reply(200, frames([[3, ["remoteConnected", {"name": "Pixel de Ana", "user": "Ana"}]]]))
                time.sleep(20)
                return self.reply(200, frames([[100 + n, ["noop"]]]))
            if n == 1:
                time.sleep(1)
                return self.reply(200, frames([
                    [3, ["remoteConnected", {"name": "Pixel de prueba", "user": "Ana"}]],
                    [4, ["setPlaylist", {"videoId": "dQw4w9WgXcQ", "currentTime": "42", "currentIndex": "1",
                                         "videoIds": "AAAAAAAAAAA,dQw4w9WgXcQ,BBBBBBBBBBB", "listId": "RQprueba"}]],
                ]))
            if n == 2:
                time.sleep(8)
                return self.reply(200, frames([[5, ["getNowPlaying", {}]], [6, ["stopVideo", {}]]]))
            if n == 3:
                time.sleep(1)
                return self.reply(401, b"Expired lounge id token")
            time.sleep(20)
            return self.reply(200, frames([[100 + n, ["noop"]]]))
        return self.reply(404, b"no")

    def do_POST(self):
        url = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(url.query).items()}
        f = self.form()
        if url.path.endswith("/pairing/get_lounge_token_batch"):
            record("token", screen=f.get("screen_ids"))
            body = {"screens": [{"screenId": f.get("screen_ids"), "loungeToken": "tokenFalso", "expiration": 1}]}
            return self.reply(200, json.dumps(body).encode(), "application/json")
        if url.path.endswith("/pairing/get_pairing_code"):
            record("pairing_code", form=f)
            return self.reply(200, b"123456789012")
        if url.path.endswith("/pairing/register_pairing_code"):
            record("register", form=f)
            return self.reply(200, b"")
        if url.path.endswith("/bc/bind"):
            if "SID" not in q:
                record("bind", query=q, form=f)
                return self.reply(200, frames([[0, ["c", "SIDfalso", "", 8]], [1, ["S", "GSfalso"]], [2, ["noop"]]]))
            record("send", aid=q.get("AID"), form=f, phase="start")
            time.sleep(0.4)
            record("send_end")
            return self.reply(200, b"")
        return self.reply(404, b"no")

ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
