#!/usr/bin/env python3
"""Genera las ilustraciones de docs/img. Son maquetas de la interfaz con
contenido inventado (títulos y canales ficticios), no capturas de vídeos reales."""
import os, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

S = 2  # supermuestreo
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "docs", "img")
BG, PANEL, CARD = "#111214", "#16171A", "#1C1D21"
ACC, FG, MUTED, DIM = "#2B5FD9", "#F2F2F4", "#B4B6BE", "#8A8D96"
DIRS = ["/usr/share/fonts/truetype/dejavu/", "/usr/share/fonts/truetype/liberation/"]

def font(size, bold=False):
    for d, n in [(DIRS[0], "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"),
                 (DIRS[1], "LiberationSans-Bold.ttf" if bold else "LiberationSans-Regular.ttf")]:
        try:
            return ImageFont.truetype(d + n, int(size * S))
        except OSError:
            pass
    return ImageFont.load_default()

class C:
    def __init__(self, w, h, bg=BG):
        self.w, self.h = w, h
        self.im = Image.new("RGB", (w * S, h * S), bg)
        self.d = ImageDraw.Draw(self.im, "RGBA")
    def rect(self, x, y, w, h, fill, r=0, outline=None, width=0):
        self.d.rounded_rectangle([x * S, y * S, (x + w) * S, (y + h) * S], radius=r * S, fill=fill,
                                 outline=outline, width=int(width * S))
    def text(self, x, y, s, size=18, fill=FG, bold=False, anchor="la", maxw=None):
        f = font(size, bold)
        if maxw:
            while self.d.textlength(s, font=f) > maxw * S and len(s) > 4:
                s = s[:-2].rstrip() + "…"
        self.d.text((x * S, y * S), s, font=f, fill=fill, anchor=anchor)
    def tw(self, s, size, bold=False):
        return self.d.textlength(s, font=font(size, bold)) / S
    def wrap(self, x, y, s, size, fill, maxw, bold=False, lines=2, lh=1.3, anchor="la"):
        words, out, cur = s.split(), [], ""
        for w in words:
            t = (cur + " " + w).strip()
            if self.tw(t, size, bold) <= maxw:
                cur = t
            else:
                out.append(cur); cur = w
        out.append(cur)
        if len(out) > lines:
            out = out[:lines]; out[-1] = out[-1][:-1].rstrip() + "…"
        for i, l in enumerate(out):
            self.text(x, y + i * size * lh, l, size, fill, bold, anchor)
        return len(out)
    def poly(self, pts, fill):
        self.d.polygon([(x * S, y * S) for x, y in pts], fill=fill)
    def line(self, pts, fill, width=2):
        self.d.line([(x * S, y * S) for x, y in pts], fill=fill, width=int(width * S), joint="curve")
    def paste(self, other, x, y, w, h, r=0):
        src = other.im.resize((int(w * S), int(h * S)), Image.LANCZOS)
        mask = Image.new("L", src.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, src.size[0], src.size[1]], radius=r * S, fill=255)
        self.im.paste(src, (int(x * S), int(y * S)), mask)
    def dim(self, alpha=150):
        self.d.rectangle([0, 0, self.w * S, self.h * S], fill=(0, 0, 0, alpha))
    def save(self, name):
        os.makedirs(OUT, exist_ok=True)
        self.im.resize((self.w, self.h), Image.LANCZOS).save(os.path.join(OUT, name), optimize=True)
        print("ok", name)

def logo(c, x, y, w):
    h = w * 0.66
    c.rect(x, y, w, h, ACC, r=w * 0.16)
    cx, cy, t = x + w / 2, y + h / 2, h * 0.28
    c.poly([(cx - t * 0.75, cy - t), (cx - t * 0.75, cy + t), (cx + t * 1.05, cy)], "#F6F6F4")

def arrow(c, x1, y1, x2, y2, fill=MUTED, width=2.5, head=9):
    import math
    c.line([(x1, y1), (x2, y2)], fill, width)
    a = math.atan2(y2 - y1, x2 - x1)
    c.poly([(x2, y2), (x2 - head * math.cos(a - 0.45), y2 - head * math.sin(a - 0.45)),
            (x2 - head * math.cos(a + 0.45), y2 - head * math.sin(a + 0.45))], fill)

# Miniaturas abstractas (formas geométricas, sin contenido real).
PAL = [("#27406B", "#5B8DEF"), ("#5A2E4A", "#E07A9B"), ("#234F47", "#5CC2A6"),
       ("#5C4420", "#E8B45A"), ("#3B2F66", "#9A86F0"), ("#5A2B26", "#EC8A6B")]
def thumb(c, x, y, w, h, i):
    a, b = PAL[i % len(PAL)]
    c.rect(x, y, w, h, a)
    k = i % 3
    if k == 0:
        c.poly([(x, y + h), (x + w * .35, y + h * .45), (x + w * .6, y + h * .75), (x + w * .8, y + h * .5), (x + w, y + h * .8), (x + w, y + h)], b)
        c.d.ellipse([(x + w * .72) * S, (y + h * .14) * S, (x + w * .84) * S, (y + h * .14 + w * .12) * S], fill="#FFFFFF55")
    elif k == 1:
        for j in range(5):
            bh = h * (0.25 + 0.13 * ((j * 3 + i) % 5))
            c.rect(x + w * (0.14 + j * 0.155), y + h - bh - h * .12, w * .1, bh, b, r=3)
    else:
        c.d.ellipse([(x + w * .3) * S, (y + h * .16) * S, (x + w * .7) * S, (y + h * .16 + w * .4) * S], fill=b)
        c.d.ellipse([(x + w * .42) * S, (y + h * .16 + w * .12) * S, (x + w * .58) * S, (y + h * .16 + w * .28) * S], fill=a)

VIDEOS = [
    ("Arpegios para empezar: lección 1 de guitarra", "Seis Cuerdas MX", "12:34", "48 K vistas", "hace 3 semanas"),
    ("Cómo afinar sin afinador (método de oído)", "Taller del Sonido", "8:02", "210 K vistas", "hace 2 años"),
    ("Concierto íntimo en la azotea — sesión completa", "Azotea Sessions", "EN DIRECTO", "312 mirando", ""),
    ("5 errores al cambiar las cuerdas y cómo evitarlos", "Lutería Casera", "15:47", "9,1 K vistas", "hace 5 días"),
    ("Rumba fácil paso a paso para principiantes", "Seis Cuerdas MX", "21:09", "1,2 M de vistas", "hace 4 años"),
    ("Restauré una guitarra de 1970 encontrada en un tianguis", "Madera y Barniz", "32:15", "640 K vistas", "hace 8 meses"),
]
FEED = [
    ("Pan de masa madre sin amasar, de principio a fin", "Horno de Barrio", "18:20", "", "hace 2 horas"),
    ("Recorrido en bici por la sierra: etapa 3", "Rueda Libre", "42:51", "", "hace 5 horas"),
    ("Monté un huerto en 2 m² de balcón", "Verde en Casa", "11:05", "", "hace 1 día"),
    ("Reparo una radio de bulbos que no encendía", "Taller del Sonido", "27:33", "", "hace 1 día"),
    ("Arpegios intermedios: lección 7", "Seis Cuerdas MX", "14:12", "", "hace 2 días"),
    ("Acuarela para principiantes: cielos", "Papel Mojado", "9:48", "", "hace 3 días"),
]
MENU = ["Buscar", "Suscripciones", "Guardados", "Historial", "Ajustes"]

def shell(sel, menu_focus=True):
    c = C(1280, 720)
    c.rect(0, 0, 250, 720, PANEL)
    logo(c, 36, 44, 52)
    c.text(100, 61, "YT Clean", 21, FG, True, "lm")
    for i, name in enumerate(MENU):
        y = 120 + i * 60
        if i == sel:
            c.rect(24, y, 202, 54, ACC if menu_focus else "#2A2C33", r=8)
            c.text(42, y + 27, name, 18, "#FFFFFF", True, "lm")
        else:
            c.text(42, y + 27, name, 18, MUTED, False, "lm")
    c.text(24, 644, "OK: reproducir", 14, DIM)
    c.text(24, 666, "*: más acciones", 14, DIM)
    return c

def grid(c, heading, items, focus=0, x0=290, y0=40):
    c.text(x0, y0, heading, 28, FG, True, maxw=940)
    for i, (title, channel, dur, views, when) in enumerate(items):
        x = x0 + (i % 3) * 320
        y = y0 + 64 + (i // 3) * 300
        if i == focus:
            c.rect(x - 8, y - 8, 316, 300, None, r=10, outline=ACC, width=4)
        thumb(c, x, y, 300, 169, i + (3 if heading.startswith("Sus") else 0))
        live = dur == "EN DIRECTO"
        bw = c.tw(dur, 13, True) + 14
        c.rect(x + 300 - bw - 6, y + 169 - 32, bw, 26, "#C62828" if live else (0, 0, 0, 208), r=3)
        c.text(x + 300 - bw - 6 + 7, y + 169 - 19, dur, 13, "#FFFFFF", True, "lm")
        c.wrap(x, y + 178, title, 17, FG, 300, True)
        c.text(x, y + 236, channel, 14, MUTED, maxw=300)
        meta = " · ".join(p for p in (views, when) if p)
        c.text(x, y + 259, meta, 14, DIM, maxw=300)

def dialog(c, title, message, buttons, focus=0, w=640):
    c.dim(165)
    lines = 0
    h = 96 + (44 if message else 0) + len(buttons) * 58 + 20
    x, y = (1280 - w) / 2, (720 - h) / 2
    c.rect(x, y, w, h, "#24262C", r=14)
    c.wrap(x + 32, y + 26, title, 21, FG, w - 64, True, lines=2)
    yy = y + 92
    if message:
        c.text(x + 32, yy - 8, message, 15, MUTED, maxw=w - 64)
        yy += 36
    for i, b in enumerate(buttons):
        if i == focus:
            c.rect(x + 32, yy, w - 64, 48, ACC, r=8)
            c.text(x + w / 2, yy + 24, b, 17, "#FFFFFF", True, "mm")
        else:
            c.rect(x + 32, yy, w - 64, 48, "#32353D", r=8)
            c.text(x + w / 2, yy + 24, b, 17, "#D6D8DE", False, "mm")
        yy += 58

def buscar():
    c = shell(0, menu_focus=False)
    grid(c, "Resultados de «guitarra para principiantes»", VIDEOS, 0)
    return c

def suscripciones():
    c = shell(1, menu_focus=False)
    grid(c, "Suscripciones", FEED, 1)
    return c

def acciones():
    c = buscar()
    v = VIDEOS[0]
    dialog(c, v[0], " · ".join([v[1], v[2], v[3], v[4]]),
           ["Reproducir", "Guardar", "Ir a " + v[1], "Suscribirse a " + v[1], "Cancelar"], 1)
    return c

def teclado():
    c = shell(0)
    c.text(290, 40, "Buscar", 28, FG, True)
    c.dim(165)
    x, y, w, h = 190, 96, 900, 528
    c.rect(x, y, w, h, "#24262C", r=14)
    c.text(x + 32, y + 26, "Buscar en YouTube", 21, FG, True)
    c.text(x + 32, y + 62, "Escribe lo que quieres ver, o el enlace o ID de un vídeo.", 15, MUTED)
    c.rect(x + 32, y + 98, w - 64, 50, "#15161A", r=8, outline=ACC, width=2)
    c.text(x + 48, y + 123, "guitarra para principiantes", 18, FG, False, "lm")
    c.rect(x + 48 + c.tw("guitarra para principiantes", 18) + 3, y + 110, 2, 26, FG)
    rows = ["qwertyuiop", "asdfghjklñ", "zxcvbnm,.-"]
    kw = 62
    for r, row in enumerate(rows):
        for k, ch in enumerate(row):
            kx, ky = x + 32 + 110 + k * (kw + 6), y + 170 + r * 58
            foc = (r == 1 and k == 3)
            c.rect(kx, ky, kw, 50, ACC if foc else "#32353D", r=6)
            c.text(kx + kw / 2, ky + 25, ch, 18, "#FFFFFF" if foc else "#D6D8DE", foc, "mm")
    c.rect(x + 32 + 110, y + 344, 4 * 68 + 6 * 0 + 130, 50, "#32353D", r=6)
    c.text(x + 32 + 110 + 200, y + 369, "espacio", 15, "#D6D8DE", False, "mm")
    c.rect(x + 32 + 110 + 410, y + 344, 264, 50, "#32353D", r=6)
    c.text(x + 32 + 110 + 542, y + 369, "borrar", 15, "#D6D8DE", False, "mm")
    c.rect(x + 32, y + 420, 410, 50, ACC, r=8)
    c.text(x + 32 + 205, y + 445, "Buscar", 17, "#FFFFFF", True, "mm")
    c.rect(x + w - 32 - 410, y + 420, 410, 50, "#32353D", r=8)
    c.text(x + w - 32 - 205, y + 445, "Cancelar", 17, "#D6D8DE", False, "mm")
    return c

def ajustes():
    c = shell(4, menu_focus=False)
    c.text(290, 40, "Ajustes", 28, FG, True)
    rows = ["Calidad máxima:  720p", "SponsorBlock (saltar patrocinios):  Activado", "Shorts:  Ocultos",
            "Historial:  Desactivado", "País o región del contenido:  Automático",
            "Borrar guardados, suscripciones e historial", "Diagnóstico de la última reproducción",
            "Acerca de YT Clean"]
    for i, r in enumerate(rows):
        y = 104 + i * 58
        if i == 0:
            c.rect(290, y, 760, 52, ACC, r=8)
        c.text(308, y + 26, r, 18, "#FFFFFF" if i == 0 else "#D6D8DE", i == 0, "lm")
    c.wrap(290, 600, "Todo se guarda solo en esta Roku: hasta 40 vídeos guardados, 40 canales y 15 vídeos de historial. "
           "Sin cuenta, sin anuncios y sin rastreo.", 14, DIM, 900, lines=3, lh=1.5)
    return c

def reproductor():
    c = C(1280, 720, "#0B1626")
    # escena abstracta
    for i in range(24):
        c.rect(0, i * 30, 1280, 31, (20 + i * 2, 38 + i * 4, 70 + i * 5))
    c.d.ellipse([930 * S, 110 * S, 1070 * S, 250 * S], fill="#F4D58D")
    c.poly([(0, 720), (0, 470), (260, 330), (480, 470), (700, 300), (980, 480), (1280, 380), (1280, 720)], "#1E3A5F")
    c.poly([(0, 720), (0, 560), (340, 450), (640, 580), (900, 470), (1280, 590), (1280, 720)], "#14263F")
    # barra del reproductor
    c.d.rectangle([0, 540 * S, 1280 * S, 720 * S], fill=(0, 0, 0, 150))
    c.text(64, 572, "Arpegios para empezar: lección 1 de guitarra", 24, "#FFFFFF", True, maxw=1100)
    c.rect(64, 640, 1152, 6, "#FFFFFF55", r=3)
    c.rect(64, 640, 420, 6, ACC, r=3)
    for a, b in [(300, 372)]:
        c.rect(64 + a, 640, b - a, 6, "#3DDC84", r=3)
    c.d.ellipse([(64 + 420 - 9) * S, 634 * S, (64 + 420 + 9) * S, 652 * S], fill="#FFFFFF")
    c.text(64, 664, "4:35", 15, "#FFFFFF")
    c.text(1216, 664, "12:34", 15, "#FFFFFF", anchor="ra")
    c.rect(628, 656, 6, 22, "#FFFFFF"); c.rect(642, 656, 6, 22, "#FFFFFF")
    # aviso SponsorBlock
    c.rect(880, 40, 360, 48, (22, 23, 26, 235), r=6)
    c.rect(880, 40, 5, 48, "#3DDC84", r=2)
    c.text(900, 64, "Se saltó: patrocinio", 15, "#FFFFFF", False, "lm")
    return c

def tv(c, screen, x, y, w):
    h = w * 9 / 16
    c.rect(x - 14, y - 14, w + 28, h + 28, "#050506", r=14)
    c.rect(x - 14, y - 14, w + 28, h + 28, None, r=14, outline="#3A3D45", width=2)
    c.paste(screen, x, y, w, h, r=2)
    c.rect(x + w / 2 - 110, y + h + 14, 220, 10, "#2A2C33", r=4)
    c.rect(x + w / 2 - 24, y + h + 14, 48, 26, "#2A2C33")
    c.rect(x + w / 2 - 150, y + h + 38, 300, 8, "#2A2C33", r=4)

def step(c, x, y, n, title, lines):
    c.d.ellipse([x * S, y * S, (x + 44) * S, (y + 44) * S], fill=ACC)
    c.text(x + 22, y + 22, str(n), 20, "#FFFFFF", True, "mm")
    c.text(x + 60, y + 22, title, 20, FG, True, "lm")
    for i, l in enumerate(lines):
        c.text(x, y + 66 + i * 26, l, 15, MUTED)

def instalar():
    c = C(1280, 560)
    c.text(64, 40, "Instalar en una Roku en modo desarrollador", 28, FG, True)
    home = os.path.join(OUT, "inicio.png")
    screen = Shot(home) if os.path.exists(home) else buscar()
    # 1: mando
    step(c, 64, 110, 1, "Activa el modo desarrollador", ["En el control, desde Inicio:", "Inicio ×3, Arriba ×2,", "Derecha, Izquierda, Derecha,", "Izquierda, Derecha"])
    c.rect(150, 300, 96, 210, "#1C1D21", r=22, outline="#3A3D45", width=2)
    c.d.ellipse([174 * S, 322 * S, 222 * S, 370 * S], fill="#2A2C33")
    c.d.ellipse([189 * S, 337 * S, 207 * S, 355 * S], fill=ACC)
    for j in range(3):
        for k in range(2):
            c.rect(170 + k * 34, 392 + j * 34, 24, 22, "#2A2C33", r=6)
    # 2: navegador
    step(c, 470, 110, 2, "Abre la IP de la tele", ["En el navegador del ordenador:", "http://192.168.1.50", "Usuario: rokudev"])
    c.rect(470, 300, 340, 210, "#1C1D21", r=10, outline="#3A3D45", width=2)
    c.rect(470, 300, 340, 34, "#24262C", r=10)
    for j, col in enumerate(["#EC6A5E", "#F4BF4F", "#61C554"]):
        c.d.ellipse([(484 + j * 18) * S, 311 * S, (496 + j * 18) * S, 323 * S], fill=col)
    c.rect(548, 308, 248, 18, "#15161A", r=9)
    c.text(558, 317, "http://192.168.1.50", 11, MUTED, False, "lm")
    c.text(490, 352, "Development Application Installer", 13, FG, True)
    c.rect(490, 384, 200, 30, "#15161A", r=4, outline="#3A3D45", width=1)
    c.text(500, 399, "YTClean-Roku.zip", 12, MUTED, False, "lm")
    c.rect(700, 384, 90, 30, "#32353D", r=4)
    c.text(745, 399, "Upload", 12, FG, False, "mm")
    c.rect(490, 432, 150, 34, ACC, r=4)
    c.text(565, 449, "Install with zip", 12, "#FFFFFF", True, "mm")
    # 3: tele
    step(c, 900, 110, 3, "Listo", ["La app se abre sola y queda", "en Inicio como «YT Clean»."])
    tv(c, screen, 906, 300, 300)
    arrow(c, 380, 405, 450, 405); arrow(c, 826, 405, 880, 405)
    return c

def box(c, x, y, w, h, title, sub=None, fill="#1C1D21", outline="#3A3D45", tc=FG):
    c.rect(x, y, w, h, fill, r=10, outline=outline, width=2)
    if sub:
        c.text(x + w / 2, y + h / 2 - 11, title, 15, tc, True, "mm", maxw=w - 14)
        c.text(x + w / 2, y + h / 2 + 13, sub, 12, MUTED, False, "mm", maxw=w - 16)
    else:
        c.text(x + w / 2, y + h / 2, title, 16, tc, True, "mm")

def arquitectura():
    c = C(1280, 760)
    c.text(48, 30, "Cómo funciona", 28, FG, True)
    c.text(48, 70, "Todo ocurre en la Roku: no hay ningún servidor de YT Clean.", 16, MUTED)
    # Celular (red local)
    c.text(48, 118, "Red local", 15, MUTED, True)
    box(c, 48, 150, 200, 74, "Celular", "app de YouTube")
    box(c, 48, 246, 200, 74, "Celular", "app YT Clean (Android)")
    # Roku
    c.rect(290, 110, 620, 620, "#14151880", r=16, outline=ACC, width=2)
    c.text(312, 126, "Roku TV  ·  YT Clean (BrightScript + SceneGraph)", 15, "#9DB8F5", True)
    box(c, 312, 162, 180, 66, "DialTask", "SSDP 1900 · HTTP 9087")
    box(c, 312, 252, 180, 66, "ECP de Roku", "puerto 8060")
    box(c, 312, 342, 180, 66, "LoungeTask", "sesión con YouTube Lounge")
    box(c, 520, 162, 170, 66, "MainScene", "pantallas y cola")
    box(c, 520, 252, 170, 66, "Vistas", "Inicio, Buscar, canal")
    box(c, 520, 342, 170, 66, "PlayerView", "Video + SponsorBlock")
    box(c, 520, 432, 170, 66, "Registro", "historial, búsquedas")
    box(c, 718, 162, 172, 66, "ApiTask", "red en 2.º plano")
    box(c, 718, 252, 172, 66, "Innertube.brs", "buscar, canal, flujos")
    box(c, 718, 342, 172, 66, "Dash.brs", "manifiesto H.264")
    box(c, 718, 432, 172, 66, "DashServerTask", "127.0.0.1:8087")
    box(c, 312, 520, 578, 60, "Nodo Video de la Roku", "DASH · HLS · MP4 — sin el reproductor de YouTube ni sus anuncios")
    c.text(312, 604, "La sesión con el celular solo se abre cuando un celular", 13, DIM)
    c.text(312, 624, "busca la tele o se pide un código de TV.", 13, DIM)
    arrow(c, 248, 187, 310, 195); arrow(c, 248, 283, 310, 285)
    arrow(c, 492, 195, 518, 195); arrow(c, 492, 285, 518, 205); arrow(c, 492, 375, 518, 210)
    arrow(c, 605, 228, 605, 250); arrow(c, 605, 318, 605, 340); arrow(c, 605, 408, 605, 430)
    arrow(c, 690, 195, 716, 195); arrow(c, 803, 228, 803, 250); arrow(c, 803, 318, 803, 340); arrow(c, 803, 408, 803, 430)
    arrow(c, 605, 498, 605, 518); arrow(c, 803, 498, 803, 518)
    # Internet
    c.text(950, 118, "Internet", 15, MUTED, True)
    rows = [("YouTube · InnerTube", "buscar, canal, flujos"), ("YouTube · Lounge", "órdenes del celular"),
            ("Sugerencias", "suggestqueries.google.com"), ("RSS de canales", "suscripciones"),
            ("SponsorBlock", "4 caracteres del hash"), ("googlevideo.com", "vídeo y audio"), ("i.ytimg.com", "miniaturas")]
    for i, (title, sub) in enumerate(rows):
        box(c, 950, 150 + i * 80, 290, 64, title, sub)
    arrow(c, 890, 285, 948, 182); arrow(c, 890, 300, 948, 342, DIM, 1.5, 7)
    arrow(c, 890, 550, 948, 582, DIM, 1.5, 7)
    c.text(312, 664, "LoungeTask habla con «YouTube · Lounge»; el resto de la red pasa por ApiTask.", 13, DIM)
    return c


def phone(c, x, y, w, h):
    c.rect(x, y, w, h, "#050506", r=26)
    c.rect(x, y, w, h, None, r=26, outline="#3A3D45", width=2)
    sx, sy, sw, sh = x + 10, y + 30, w - 20, h - 60
    c.rect(sx, sy, sw, sh, "#18191C", r=10)
    return sx, sy, sw, sh


def cast_icon(c, x, y, s, color):
    c.rect(x, y, s, s * 0.75, None, r=3, outline=color, width=2)
    for k in range(3):
        r = s * (0.18 + 0.16 * k)
        c.d.arc([(x - r) * S, (y + s * 0.75 - r) * S, (x + r) * S, (y + s * 0.75 + r) * S], 270, 360, fill=color, width=int(2 * S))


def celular(shot_player=None):
    c = C(1280, 620)
    c.text(64, 36, "Enviar un vídeo desde el celular", 28, FG, True)
    c.text(64, 78, "Con YT Clean abierta en la tele y el celular en la misma red Wi-Fi.", 16, MUTED)
    sx, sy, sw, sh = phone(c, 90, 130, 250, 450)
    thumb(c, sx, sy, sw, sw * 9 / 16, 0)
    c.wrap(sx + 12, sy + sw * 9 / 16 + 14, "Arpegios para empezar: lección 1", 14, FG, sw - 24, True)
    cast_icon(c, sx + sw - 34, sy + 10, 22, "#FFFFFF")
    c.rect(sx, sy + 190, sw, sh - 190, "#24262C", r=10)
    c.text(sx + 16, sy + 214, "Transmitir a", 14, MUTED, True)
    c.rect(sx + 8, sy + 240, sw - 16, 44, "#2B5FD9", r=8)
    cast_icon(c, sx + 18, sy + 252, 18, "#FFFFFF")
    c.text(sx + 48, sy + 262, "YT Clean (Sala)", 15, "#FFFFFF", True, "lm")
    c.text(sx + 48, sy + 312, "Roku TV (YouTube)", 14, MUTED, False, "lm")
    c.text(sx + 48, sy + 352, "Vincular con código", 14, MUTED, False, "lm")
    arrow(c, 370, 355, 470, 355, ACC, 4, 14)
    screen = shot_player or reproductor()
    tv(c, screen, 500, 120, 560)
    steps = ["1  Abre YT Clean en la tele.", "2  En la app de YouTube, toca Transmitir (en YT Clean: Más > Enviar a Roku).",
             "3  Elige «YT Clean (…)»: el vídeo se ve sin anuncios y el celular lo controla."]
    for i, t in enumerate(steps):
        c.text(500, 520 + i * 28, t, 16, FG if i == 0 else MUTED, i == 0)
    return c


def portada(shot):
    c = C(1280, 640)
    logo(c, 72, 150, 96)
    c.text(72, 250, "YT Clean", 56, FG, True)
    c.text(74, 322, "para Roku TV", 30, ACC, True)
    c.wrap(74, 380, "Vídeos de YouTube sin anuncios y sin cuenta, con el reproductor de tu tele.", 20, MUTED, 420, lines=4, lh=1.45)
    tags = ["Sin anuncios", "Envío desde el celular", "SponsorBlock"]
    x = 74
    for t in tags:
        w = c.tw(t, 14, True) + 28
        c.rect(x, 520, w, 34, "#1F2A44", r=17)
        c.text(x + w / 2, 537, t, 14, "#9DB8F5", True, "mm")
        x += w + 10
    tv(c, shot, 560, 110, 660)
    return c


class Shot(C):
    def __init__(self, path):
        im = Image.open(path).convert("RGB").resize((1280 * S, 720 * S), Image.LANCZOS)
        self.w, self.h, self.im = 1280, 720, im
        self.d = ImageDraw.Draw(self.im, "RGBA")


if __name__ == "__main__":
    import shutil
    shots = sys.argv[1] if len(sys.argv) > 1 else None
    real = ["inicio", "buscar", "buscar-recientes", "resultados", "filtros", "acciones", "suscripciones", "ajustes", "codigo-tv", "conectado"]
    if shots:
        for name in real:
            src = os.path.join(shots, name + ".png")
            if os.path.exists(src):
                shutil.copy(src, os.path.join(OUT, name + ".png"))
                print("ok", name + ".png (captura real)")
    inicio = os.path.join(OUT, "inicio.png")
    if os.path.exists(inicio):
        portada(Shot(inicio)).save("portada.png")
    for name, fn in [("reproductor", reproductor), ("instalar", instalar), ("arquitectura", arquitectura), ("celular", celular)]:
        fn().save(name + ".png")
