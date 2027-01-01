#!/usr/bin/env python3
"""Desenhos do pomar: recorta as fontes do Scenario (`tools/art/pomar/fonte/*.webp`) para `game/assets/sprites/ui/orchard/`.
py -X utf8 tools/pomar_art.py   (depois: --import, com mipmaps/generate=true nos .import)
Fruta nova: uma coluna em FRUTAS e a árvore em ARVORES; laranja e limão já estão nas fontes, fora do jogo por decisão do Vitor."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps

AQUI = Path(__file__).resolve().parent
FONTE, SAIDA = AQUI / "art/pomar/fonte", AQUI.parent / "game/assets/sprites/ui/orchard"
ARVORES = {"apple": (0, 0, 745, 750), "banana": (745, 0, 1536, 750)}
FRUTAS = {"apple": (0, 383), "banana": (383, 785)}


def limpa(im):
    a = np.array(im.convert("RGBA"))
    a[..., 3] = np.where(a[..., 3] < 24, 0, a[..., 3])
    return Image.fromarray(a)


def grava(nome, im, lado):
    im = im.crop(im.getbbox())
    k = min(1.0, lado / max(im.size))
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    im.save(SAIDA / nome)
    print(nome, im.size)


arvores, frutas = limpa(Image.open(FONTE / "arvores.webp")), limpa(Image.open(FONTE / "frutas.webp"))
for fruta, caixa in ARVORES.items():
    grava(f"tree_{fruta}.png", arvores.crop(caixa), 480)
for fruta, (x0, x1) in FRUTAS.items():
    grava(f"ripe_{fruta}.png", frutas.crop((x0, 0, x1, 490)), 180)
    grava(f"green_{fruta}.png", frutas.crop((x0, 540, x1, 1024)), 180)
# O gramado: o lado de baixo à direita da fonte tem um desenho a mais; o espelho do outro lado cobre.
fundo = Image.open(FONTE / "fundo.webp").convert("RGB")
mancha = Image.new("L", fundo.size, 0)
ImageDraw.Draw(mancha).rectangle((560, 520, 1100, 1560), fill=255)
fundo = Image.composite(ImageOps.mirror(fundo), fundo, mancha.filter(ImageFilter.GaussianBlur(40)))
grava("lawn.png", fundo.crop((0, 90, 1024, 980)).convert("RGBA"), 1000)
