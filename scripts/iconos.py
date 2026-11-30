#!/usr/bin/env python3
"""Genera los iconos de la interfaz en app/images (blancos sobre transparente, 48 px;
la app la muestra a 24 px en HD). Uso: python3 scripts/iconos.py"""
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

print("Iconos creados en app/images")
