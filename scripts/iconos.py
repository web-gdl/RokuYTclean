#!/usr/bin/env python3
"""Genera los iconos de la interfaz en app/images (blancos sobre transparente, 48 px;
la app los muestra a 24 px en HD). Uso: python3 scripts/iconos.py"""
import os
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "app", "images")
N, S = 48, 4  # tamaño final y supermuestreo
W = (255, 255, 255, 255)

def canvas():
    im = Image.new("RGBA", (N * S, N * S), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)

def save(im, name):
    im.resize((N, N), Image.LANCZOS).save(os.path.join(OUT, name), optimize=True)

def p(v):
    return v * S

# Lupa: buscar.
im, d = canvas()
d.ellipse([p(7), p(7), p(31), p(31)], outline=W, width=p(4))
d.line([p(28), p(28), p(41), p(41)], fill=W, width=p(5))
save(im, "ic_search.png")

# Reloj con flecha: búsqueda reciente.
im, d = canvas()
d.arc([p(7), p(7), p(41), p(41)], start=-200, end=150, fill=W, width=p(4))
d.polygon([(p(3), p(17)), (p(13), p(17)), (p(8), p(25))], fill=W)
d.line([p(24), p(14), p(24), p(25), p(31), p(30)], fill=W, width=p(4), joint="curve")
save(im, "ic_recent.png")

# Flecha diagonal: completar el texto con la sugerencia.
im, d = canvas()
d.line([p(14), p(14), p(34), p(34)], fill=W, width=p(4))
d.line([p(14), p(14), p(14), p(28)], fill=W, width=p(4))
d.line([p(14), p(14), p(28), p(14)], fill=W, width=p(4))
save(im, "ic_suggest.png")

print("Iconos creados en app/images")
