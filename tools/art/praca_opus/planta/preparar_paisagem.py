#!/usr/bin/env python3
"""A paisagem em volta da praça: a pintura e o mapa do que se mexe nela.

A pintura cobre 2400 por 5009 unidades da tela, com x = 0 no meio e o alto em y = 2950.
A metade de cima (céu, serra, vila) vai com o dobro de pontos, porque é o fundo que se vê de longe.
O céu também vai sem nuvens, pequeno: a página tira um do outro e fica só com as nuvens, que passam andando.
O mapa pequeno diz à página o que é água (vermelho), folha que balança (verde) e céu (azul).
Grava `pagina/arte_paisagem.js`.

Uso: python3 planta/preparar_paisagem.py
"""
import json

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

from preparar_ipe import AQUI, FONTE, b64, tom

# a linha das montanhas, em pontos da metade da pintura (920 de largura)
SERRA = [(0, 247), (60, 238), (115, 220), (150, 232), (190, 245), (250, 250), (300, 240), (345, 222), (400, 195), (440, 172), (480, 147), (520, 172),
         (560, 198), (600, 210), (650, 232), (690, 212), (740, 186), (780, 205), (830, 222), (880, 222), (919, 215)]


# quanto da pintura vai em cada imagem, em linhas da original: a de cima no dobro, a de baixo como é (com uma sobra para emendar)
METADE, SOBRA = 1920, 60


def alto_nitido(im):
    """A metade de cima com o dobro de pontos, com as cores da pintura original."""
    dobro = Image.open(FONTE / "paisagem_alto.webp").convert("RGB")
    baixo = (230, 240)
    certo, veio = (np.asarray(i.resize(baixo, Image.BOX)).astype(np.int16) for i in (im.crop((0, 0, 1840, METADE)), dobro))
    falta = Image.fromarray(np.clip(certo - veio + 128, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)).resize(dobro.size, Image.BICUBIC)
    return ImageChops.add(dobro, falta, 1, -128)


def ceu_limpo(im):
    """O céu sem nuvens nem sol: a curva suave de cor que passa por trás deles."""
    a = np.asarray(im.crop((0, 0, 1840, 520)).resize((460, 130), Image.BOX)).astype(np.float64) / 255
    yy, xx = np.mgrid[0:130, 0:460]
    x, y, sol = xx / 230 - 1, yy / 65 - 1, np.hypot(xx - 102.6, yy - 109)
    curvas = np.stack([x ** i * y ** j for i in range(5) for j in range(5) if i + j <= 5] + [np.exp(-sol / r) for r in (30, 60, 110)], -1)
    vale = (yy < np.interp(np.arange(460) * 2, *zip(*SERRA)) / 2 - 3) & (sol > 21)
    out = np.zeros_like(a)
    for c in range(3):
        peso = np.ones(vale.sum())
        for _ in range(25):  # o que foge da curva é nuvem, e vai pesando menos
            k = np.linalg.lstsq(curvas[vale] * peso[:, None], a[..., c][vale] * peso, rcond=None)[0]
            peso = 1 / (1 + ((curvas[vale] @ k - a[..., c][vale]) / .02) ** 2)
        out[..., c] = curvas @ k
    return Image.fromarray((np.clip(out, 0, 1) * 255).round().astype(np.uint8))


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
    alto = alto_nitido(im)
    # umas folhas saíram brancas numa árvore e pareciam letras: voltam a ser folha
    onde = tuple(v * 2 for v in (345, 1055, 430, 1135))
    p = np.asarray(alto.crop(onde)).astype(np.float32)
    claro = np.clip((p[..., 2:] - 70) / 60, 0, 1)
    p = p * (1 - claro) + p.max(-1, keepdims=True) * np.array([.72, .70, .22], np.float32) * claro
    alto.paste(Image.fromarray(p.astype(np.uint8)), onde[:2])
    cor = (1.0, .965, .9)
    arte = {"alto": b64("alto", tom(alto, cor), 86), "baixo": b64("baixo", tom(im.crop((0, METADE - SOBRA, 1840, 3840)), cor), 80),
            "ceu": b64("ceu", tom(ceu_limpo(im), cor), 98), "mapa": b64("mapa", mapa.resize((460, 960), Image.BOX), 82), "rio": rio}
    (AQUI / "pagina" / "arte_paisagem.js").write_text("const PAISAGEM = " + json.dumps(arte, separators=(",", ":")) + ";\n")


if __name__ == "__main__":
    main()
