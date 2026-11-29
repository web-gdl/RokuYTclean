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

def grid(c, heading, items, focus=0, x0=290, y0=40, rows=2):
    """Cuadrícula de tarjetas (300×250, como VideoGrid). heading=None: sin título."""
    gy = y0
    if heading:
        c.text(x0, y0, heading, 28, FG, True, maxw=940)
        gy = y0 + 64
    for i, (title, channel, dur, views, when) in enumerate(items[:rows * 3]):
        x = x0 + (i % 3) * 320
        y = gy + (i // 3) * 262
        if i == focus:
            c.rect(x - 8, y - 8, 316, 262, None, r=10, outline=ACC, width=4)
        thumb(c, x, y, 300, 169, i + (3 if heading and heading.startswith("Sus") else 0))
        if dur:
            special = dur in ("EN DIRECTO",) or dur.startswith("LISTA") or dur == "CANAL"
            color = "#C62828" if dur == "EN DIRECTO" else ACC if special else (0, 0, 0, 208)
            bw = c.tw(dur, 13, True) + 14
            c.rect(x + 300 - bw - 6, y + 169 - 32, bw, 26, color, r=3)
            c.text(x + 300 - bw - 6 + 7, y + 169 - 19, dur, 13, "#FFFFFF", True, "lm")
        c.wrap(x, y + 178, title, 17, FG, 300, True)
        meta = " · ".join(p for p in (channel, views, when) if p)
        c.text(x, y + 231, meta, 14, MUTED, maxw=300)

def searchbar(c, text, focused=False, placeholder=False):
    c.rect(290, 40, 940, 56, ACC if focused else "#2A2C33", r=6)
    c.rect(293, 43, 934, 50, CARD, r=5)
    c.d.ellipse([(310) * S, (56) * S, (326) * S, (72) * S], outline="#FFFFFF", width=int(3 * S))
    c.line([(324, 70), (332, 78)], "#FFFFFF", 3.5)
    c.text(350, 68, text, 18, DIM if placeholder else FG, False, "lm")

CHIPS = ["Prioridad: Relevancia", "Fecha: Esta semana", "Tipo: Vídeos", "Duración: Cualquiera"]
def chips(c, values=CHIPS, focus=None, active=(1,)):
    for i, label in enumerate(values):
        x = 290 + i * 240
        if i == focus:
            fill, col = ACC, "#FFFFFF"
        elif i in active:
            fill, col = "#24365F", "#FFFFFF"
        else:
            fill, col = "#24262C", "#D6D8DE"
        c.rect(x, 108, 220, 40, fill, r=6)
        c.text(x + 110, 128, label, 14, col, i == focus, "mm")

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

RECENT = [
    ("Pan de masa madre sin amasar, de principio a fin", "Horno de Barrio", "18:20", "52 K vistas", "hace 1 semana"),
    ("Arpegios para empezar: lección 1 de guitarra", "Seis Cuerdas MX", "12:34", "48 K vistas", "hace 3 semanas"),
    ("Monté un huerto en 2 m² de balcón", "Verde en Casa", "11:05", "88 K vistas", "hace 1 mes"),
    ("Reparo una radio de bulbos que no encendía", "Taller del Sonido", "27:33", "130 K vistas", "hace 2 meses"),
    ("Acuarela para principiantes: cielos", "Papel Mojado", "9:48", "21 K vistas", "hace 4 días"),
    ("Recorrido en bici por la sierra: etapa 3", "Rueda Libre", "42:51", "7,4 K vistas", "hace 6 días"),
]

def inicio():
    c = shell(0, menu_focus=False)
    searchbar(c, "Buscar en YouTube o escribir un enlace", focused=True, placeholder=True)
    c.text(290, 112, "Vistos recientemente", 18, MUTED, True)
    grid(c, None, RECENT, focus=-1, y0=148)
    return c

def buscar():
    c = shell(0, menu_focus=False)
    searchbar(c, "guitarra para principiantes")
    chips(c)
    grid(c, None, VIDEOS, 0, y0=162)
    return c

def filtros():
    c = shell(0, menu_focus=False)
    searchbar(c, "guitarra para principiantes")
    chips(c, focus=0)
    grid(c, None, VIDEOS, -1, y0=162)
    dialog(c, "Prioridad", "Para ver lo más reciente, usa el filtro Fecha.",
           ["Relevancia  (actual)", "Popularidad (más vistos)"], 1, w=600)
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

def icon_recent(c, x, y):
    c.d.arc([x * S, y * S, (x + 20) * S, (y + 20) * S], start=-200, end=150, fill="#FFFFFF", width=int(2.5 * S))
    c.line([(x + 10, y + 5), (x + 10, y + 11), (x + 14, y + 14)], "#FFFFFF", 2.5)

def icon_suggest(c, x, y):
    c.line([(x + 4, y + 4), (x + 17, y + 17)], "#FFFFFF", 2.5)
    c.line([(x + 4, y + 4), (x + 4, y + 13)], "#FFFFFF", 2.5)
    c.line([(x + 4, y + 4), (x + 13, y + 4)], "#FFFFFF", 2.5)

def icon_search(c, x, y):
    c.d.ellipse([x * S, y * S, (x + 14) * S, (y + 14) * S], outline="#FFFFFF", width=int(2.5 * S))
    c.line([(x + 12, y + 12), (x + 19, y + 19)], "#FFFFFF", 3)

def teclado():
    """Pantalla de búsqueda: teclado de la Roku y sugerencias."""
    c = C(1280, 720)
    c.text(80, 40, "Buscar en YouTube", 30, FG, True)
    c.text(80, 96, "Escribe lo que quieres ver, o el enlace o ID de un vídeo.", 15, DIM)
    # caja de texto y teclado (aproximación del DynamicMiniKeyboard de Roku)
    c.rect(80, 136, 540, 56, "#15161A", r=6, outline="#3A3D45", width=2)
    c.text(98, 164, "guitarra par", 20, FG, False, "lm")
    c.rect(98 + c.tw("guitarra par", 20) + 3, 150, 2, 28, FG)
    keys = ["abcdef", "ghijkl", "mnopqr", "stuvwx", "yz1234", "567890"]
    for r, row in enumerate(keys):
        for k, ch in enumerate(row):
            kx, ky = 80 + k * 90, 210 + r * 62
            foc = (r == 2 and k == 3)
            c.rect(kx, ky, 82, 54, ACC if foc else "#2A2C33", r=6)
            c.text(kx + 41, ky + 27, ch, 20, "#FFFFFF" if foc else "#D6D8DE", foc, "mm")
    for i, label in enumerate(["espacio", "borrar", "vaciar"]):
        c.rect(80 + i * 180, 584, 172, 50, "#2A2C33", r=6)
        c.text(80 + i * 180 + 86, 609, label, 15, "#D6D8DE", False, "mm")
    # lista de la derecha
    c.text(700, 140, "Sugerencias", 18, MUTED, True)
    rows = [("search", "Buscar «guitarra par»"), ("recent", "guitarra para principiantes"),
            ("suggest", "guitarra para niños"), ("suggest", "guitarra para principiantes acordes"),
            ("suggest", "guitarra para principiantes canciones fáciles"), ("suggest", "guitarra para zurdos"),
            ("suggest", "guitarra para dormir")]
    for i, (kind, text) in enumerate(rows):
        y = 176 + i * 56
        if i == 0:
            c.rect(690, y, 520, 52, (43, 95, 217, 90), r=6)
        {"search": icon_search, "recent": icon_recent, "suggest": icon_suggest}[kind](c, 704, y + 16)
        c.text(742, y + 26, text, 17, FG, kind == "search", "lm", maxw=455)
    c.text(80, 676, "Reproducir/Pausa: buscar · Derecha: recientes y sugerencias · Atrás: salir", 14, DIM)
    return c

def ajustes():
    c = shell(4, menu_focus=False)
    c.text(290, 40, "Ajustes", 28, FG, True)
    rows = ["Calidad máxima:  720p", "SponsorBlock (saltar patrocinios):  Activado", "Shorts:  Ocultos",
            "Historial de vídeos y búsquedas:  Activado", "Sugerencias al escribir:  Activado",
            "País o región del contenido:  Automático", "Borrar historial y búsquedas recientes",
            "Borrar guardados, suscripciones e historial"]
    for i, r in enumerate(rows):
        y = 104 + i * 58
        if i == 4:
            c.rect(290, y, 760, 52, ACC, r=8)
        c.text(308, y + 26, r, 18, "#FFFFFF" if i == 4 else "#D6D8DE", i == 4, "lm")
    c.wrap(290, 600, "Todo se guarda solo en esta Roku: hasta 40 vídeos guardados, 40 canales, 15 vídeos de historial y "
           "20 búsquedas. Sin cuenta, sin anuncios y sin rastreo. Con las sugerencias activadas, YouTube recibe lo que "
           "escribes mientras escribes.", 14, DIM, 900, lines=3, lh=1.5)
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

def portada():
    c = C(1280, 640)
    logo(c, 72, 150, 96)
    c.text(72, 250, "YT Clean", 56, FG, True)
    c.text(74, 322, "para Roku TV", 30, ACC, True)
    c.wrap(74, 380, "Vídeos de YouTube sin anuncios, sin cuenta y sin rastreo, con el reproductor de tu tele.", 20, MUTED, 420, lines=4, lh=1.45)
    for i, t in enumerate(["Sin anuncios", "SponsorBlock", "Sin cuenta"]):
        w = c.tw(t, 14, True) + 28
        x = 74 + sum(c.tw(p, 14, True) + 28 + 10 for p in ["Sin anuncios", "SponsorBlock", "Sin cuenta"][:i])
        c.rect(x, 520, w, 34, "#1F2A44", r=17)
        c.text(x + w / 2, 537, t, 14, "#9DB8F5", True, "mm")
    tv(c, buscar(), 560, 110, 660)
    return c

def step(c, x, y, n, title, lines):
    c.d.ellipse([x * S, y * S, (x + 44) * S, (y + 44) * S], fill=ACC)
    c.text(x + 22, y + 22, str(n), 20, "#FFFFFF", True, "mm")
    c.text(x + 60, y + 22, title, 20, FG, True, "lm")
    for i, l in enumerate(lines):
        c.text(x, y + 66 + i * 26, l, 15, MUTED)

def instalar():
    c = C(1280, 560)
    c.text(64, 40, "Instalar en una Roku en modo desarrollador", 28, FG, True)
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
    tv(c, buscar(), 906, 300, 300)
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
    c = C(1280, 640)
    c.text(48, 32, "Cómo funciona", 28, FG, True)
    c.text(48, 72, "Todo ocurre dentro de la Roku: no hay ningún servidor de YT Clean.", 16, MUTED)
    # Roku
    c.rect(48, 116, 800, 484, "#14151880", r=16, outline=ACC, width=2)
    c.text(72, 134, "Roku TV  ·  app YT Clean (BrightScript + SceneGraph)", 15, "#9DB8F5", True)
    box(c, 80, 180, 220, 70, "MainScene", "pantallas, diálogos, enlaces")
    box(c, 80, 290, 220, 70, "Vistas", "HomeView · ChannelView")
    box(c, 80, 400, 220, 70, "PlayerView", "reproductor + SponsorBlock")
    box(c, 80, 510, 220, 60, "Registro (16 KB)", "guardados, canales, ajustes")
    box(c, 380, 235, 200, 80, "ApiTask", "hilo de red")
    box(c, 600, 180, 220, 60, "Innertube.brs", "búsqueda, canal, flujos")
    box(c, 600, 262, 220, 60, "Dash.brs", "manifiesto H.264 + AAC")
    box(c, 380, 400, 200, 70, "DashServerTask", "127.0.0.1:8087")
    box(c, 600, 400, 220, 70, "Video (Roku)", "DASH · HLS · MP4")
    arrow(c, 190, 250, 190, 288); arrow(c, 190, 360, 190, 398); arrow(c, 190, 470, 190, 508)
    arrow(c, 300, 325, 378, 290); arrow(c, 300, 420, 378, 300)
    arrow(c, 580, 262, 598, 215); arrow(c, 580, 285, 598, 290)
    arrow(c, 480, 315, 480, 398); arrow(c, 580, 435, 598, 435)
    # Internet
    c.text(900, 134, "Internet", 15, MUTED, True)
    box(c, 900, 170, 330, 74, "YouTube · InnerTube", "youtube.com/youtubei/v1  (buscar, canal, flujos)")
    box(c, 900, 262, 330, 60, "YouTube · RSS de canales", "novedades de las suscripciones")
    box(c, 900, 340, 330, 60, "SponsorBlock", "sponsor.ajay.app  (4 caracteres del hash)")
    box(c, 900, 418, 330, 60, "googlevideo.com", "vídeo y audio")
    box(c, 900, 496, 330, 60, "i.ytimg.com", "miniaturas de las cuadrículas")
    arrow(c, 820, 200, 898, 200); arrow(c, 820, 214, 898, 285); arrow(c, 820, 228, 898, 362)
    arrow(c, 820, 440, 898, 447)
    return c

if __name__ == "__main__":
    for name, fn in [("portada", portada), ("inicio", inicio), ("buscar", buscar), ("filtros", filtros),
                     ("teclado", teclado), ("acciones", acciones),
                     ("suscripciones", suscripciones), ("ajustes", ajustes), ("reproductor", reproductor),
                     ("instalar", instalar), ("arquitectura", arquitectura)]:
        fn().save(name + ".png")
