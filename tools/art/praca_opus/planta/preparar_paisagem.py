#!/usr/bin/env python3
"""A paisagem em volta da praça: a pintura e o mapa do que se mexe nela.

A pintura cobre 2400 por 5009 unidades da tela, com x = 0 no meio e o alto em y = 2950.
O mapa pequeno diz à página o que é água (vermelho), folha que balança (verde) e céu (azul).
Grava `pagina/arte_paisagem.js`.

Uso: python3 planta/preparar_paisagem.py
"""
import json

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from preparar_ipe import AQUI, FONTE, b64, tom

# a linha das montanhas, em pontos da metade da pintura (920 de largura)
SERRA = [(0, 247), (60, 238), (115, 220), (150, 232), (190, 245), (250, 250), (300, 240), (345, 222), (400, 195), (440, 172), (480, 147), (520, 172),
         (560, 198), (600, 210), (650, 232), (690, 212), (740, 186), (780, 205), (830, 222), (880, 222), (919, 215)]


def main():
    im = Image.open(FONTE / "paisagem.webp").convert("RGB")
    meia = im.resize((920, 1920), Image.BOX)
    r, g, b = (np.asarray(c).astype(int) for c in meia.split())
    linhas = np.arange(1920)[:, None]
    agua = (b > r + 25) & (b > 105) & (b > g - 25) & (linhas > 470)
    agua[:, :560] &= False
    folha = (g > b + 22) & (g > r * .86) & (linhas > 250)
    serra = np.interp(np.arange(920), *zip(*SERRA))
    ceu = np.clip((serra - 4 - linhas) / 110, 0, 1)
    limpa = lambda m: Image.fromarray((m * 255).astype(np.uint8))
    agua_im = limpa(agua).filter(ImageFilter.MedianFilter(5))
    ImageDraw.Draw(agua_im).rectangle((0, 0, 919, 470), fill=0)
    mapa = Image.merge("RGB", (agua_im.filter(ImageFilter.GaussianBlur(1.5)), limpa(folha).filter(ImageFilter.MinFilter(5)).filter(ImageFilter.GaussianBlur(6)), limpa(ceu)))
    # por onde o rio passa: o meio da mancha mais larga de cada faixa
    rio, ultimo = [], 743.0
    a = np.asarray(agua_im) > 128
    for y in range(480, 1920, 24):
        xs = np.nonzero(a[y:y + 12].sum(0) > 5)[0]
        if len(xs) > 12:
            ultimo = float(np.median(xs))
        rio.append([round(2950 - (y + 6) * 2 / .7667, 1), round(ultimo * 2 / .7667 - 1200, 1)])
    # umas folhas saíram brancas numa árvore e pareciam letras: voltam a ser folha
    x, y, x2, y2 = 345, 1055, 430, 1135
    p = np.asarray(im.crop((x, y, x2, y2))).astype(np.float32)
    claro = np.clip((p[..., 2:] - 70) / 60, 0, 1)
    p = p * (1 - claro) + p.max(-1, keepdims=True) * np.array([.72, .70, .22], np.float32) * claro
    im.paste(Image.fromarray(p.astype(np.uint8)), (x, y))
    fina = tom(im, (1.0, .965, .9))
    arte = {"img": b64("pintura", fina, 80), "mapa": b64("mapa", mapa.resize((460, 960), Image.BOX), 82), "rio": rio}
    (AQUI / "pagina" / "arte_paisagem.js").write_text("const PAISAGEM = " + json.dumps(arte, separators=(",", ":")) + ";\n")


if __name__ == "__main__":
    main()
