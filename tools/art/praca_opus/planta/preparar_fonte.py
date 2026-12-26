#!/usr/bin/env python3
"""Etapa 2 da praça (a fonte): prepara a arte do Scenario para a página.

O desenho veio com a água em ciano liso. Aqui o ciano vira máscara (tanque, taça e a parte
de cima, que cobre os fios d'água de trás) e a pedra fica limpa, sem ciano na beirada.
Grava `pagina/arte_fonte.js`.

Uso: python3 planta/preparar_fonte.py
"""
import base64
import io
import json
import math

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

from preparar_ipe import AQUI, abrir, b64, embalar, sangrar, tom

LADO = 1024  # textura da fonte (o desenho original tem 1280)
# contorno da metade esquerda da taça e da coluna, no desenho original; a direita é o espelho em x = 639
CONTORNO = [(327, 40), (327, 337), (363, 410), (375, 447), (400, 480), (450, 517), (477, 531), (537, 555), (543, 562), (562, 583), (560, 603),
            (543, 617), (513, 643), (510, 673), (493, 690), (491, 723), (500, 750), (537, 780), (583, 797), (639, 803)]
TACA = (639, 326, 262, 118)  # centro e meio-tamanho da água da taça (com folga)

# nome: (caixa, x do pé, y do pé) em fonte/pombas.webp
POMBAS = {
    "parada": ((24, 88, 348, 364), 212, 356), "passo1": ((412, 92, 740, 360), 600, 352), "passo2": ((800, 84, 1092, 364), 980, 356),
    "bica": ((1188, 136, 1496, 372), 1296, 352), "salta": ((32, 412, 368, 708), 200, 702), "olha": ((412, 432, 692, 720), 580, 712),
    "dorme": ((808, 448, 1088, 724), 960, 712), "asa1": ((44, 724, 360, 1052), 205, 1010), "asa2": ((392, 852, 804, 1040), 598, 1010),
    "asa3": ((796, 860, 1112, 1088), 960, 1010), "plana": ((1176, 856, 1512, 1024), 1312, 1000),
}
ESCALA = .40


def separar(im):
    """Tira o ciano: devolve a pedra limpa e quanto de água há em cada ponto (0 a 255)."""
    a = np.asarray(im).astype(np.int32)
    r, menor = a[..., 0], np.minimum(a[..., 1], a[..., 2])
    agua = np.clip((menor - r - 14) * 255 // 215, 0, 255).astype(np.uint8)
    mascara = Image.fromarray(agua).filter(ImageFilter.MaxFilter(3))
    # a cor da pedra entra por baixo da água, para a beirada não ficar azulada
    seca = Image.fromarray(np.where(np.asarray(mascara) > 8, 0, 255).astype(np.uint8))
    pedra = im.convert("RGB")
    fora = np.asarray(pedra).copy()
    base = Image.composite(pedra, Image.new("RGB", im.size), seca)
    for raio in (48, 14, 4):
        c = np.asarray(base.filter(ImageFilter.BoxBlur(raio))).astype(np.uint16)
        p = np.asarray(seca.filter(ImageFilter.BoxBlur(raio))).astype(np.uint16)
        ok = (p > 10) & (np.asarray(seca) == 0)
        fora[ok] = np.minimum(255, c[ok] * 255 // p[ok][:, None])
    limpa = Image.fromarray(fora)
    limpa.putalpha(im.getchannel("A"))
    return limpa, Image.fromarray(agua)


def gotas():
    """Peças da água: gota, brilho em estrela, anel de onda, espuma e luz macia."""
    def macia(w, h, f):
        y, x = np.mgrid[0:h, 0:w]
        a = np.clip(f((x + .5) / w * 2 - 1, (y + .5) / h * 2 - 1), 0, 1)
        im = np.full((h, w, 4), 255, np.uint8)
        im[..., 3] = (a * 255).astype(np.uint8)
        return Image.fromarray(im)
    r = lambda x, y: np.sqrt(x * x + y * y)
    espuma = Image.new("L", (192, 192), 0)
    d, sorte = ImageDraw.Draw(espuma), np.random.default_rng(4)
    for _ in range(46):
        ang, dist, t = sorte.uniform(0, math.tau), sorte.uniform(0, 1) ** .7 * 66, sorte.uniform(5, 17)
        x, y = 96 + math.cos(ang) * dist, 96 + math.sin(ang) * dist
        d.ellipse((x - t, y - t, x + t, y + t), fill=int(sorte.uniform(150, 255)))
    e = Image.new("RGBA", (64, 64), (255, 255, 255, 0))
    e.putalpha(espuma.resize((64, 64), Image.LANCZOS))
    return {
        "gota": macia(20, 32, lambda x, y: 1.25 - r(x * (1.5 - y * .45), y * 1.02) * 1.25),
        "estrela": macia(96, 96, lambda x, y: np.clip(1 - r(x, y), 0, 1) ** 1.2 * (.045 / (np.abs(x) + .03) * (1 - np.abs(y)) + .045 / (np.abs(y) + .03) * (1 - np.abs(x)))),
        "anel": macia(128, 128, lambda x, y: np.exp(-((r(x, y) - .84) / .060) ** 2) * .9 + np.exp(-((r(x, y) - .58) / .05) ** 2) * .35),
        "luz": macia(64, 64, lambda x, y: np.clip(1 - r(x, y), 0, 1) ** 1.6),
        "espuma": e,
    }


def exata(nome, im):
    """WebP sem perda: na máscara cada cor é uma informação, e a compressão comum mistura as cores."""
    s = io.BytesIO()
    im.save(s, "WEBP", lossless=True, method=5)
    print(f"{nome:7} {im.size} {len(s.getvalue()) // 1024} KB")
    return "data:image/webp;base64," + base64.b64encode(s.getvalue()).decode()


def main():
    im = abrir("fonte_iso")
    pedra, agua = separar(im)
    n = im.width
    y, x = np.mgrid[0:n, 0:n]
    na_taca = Image.fromarray(((((x - TACA[0]) / TACA[2]) ** 2 + ((y - TACA[1]) / TACA[3]) ** 2 < 1) * 255).astype(np.uint8))
    meia = CONTORNO + [(2 * 639 - a, b) for a, b in reversed(CONTORNO)]
    cima = Image.new("L", (n * 2, n * 2), 0)
    ImageDraw.Draw(cima).polygon([(a * 2, b * 2) for a, b in meia], fill=255)
    cima = cima.resize((n, n), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1))
    tanque = ImageChops.subtract(agua, na_taca)
    mascaras = Image.merge("RGB", (tanque, ImageChops.darker(agua, na_taca), cima)).resize((LADO, LADO), Image.LANCZOS)
    pedra = sangrar(pedra.resize((LADO, LADO), Image.LANCZOS))

    folha = abrir("pombas")
    pecas, pes = gotas(), {}
    for nome, (caixa, px, py) in POMBAS.items():
        p = folha.crop(caixa)
        p = p.resize((round(p.width * ESCALA), round(p.height * ESCALA)), Image.LANCZOS)
        pecas[nome] = sangrar(tom(p, (1.0, .95, .90)), 3)
        pes[nome] = [round((px - caixa[0]) / (caixa[2] - caixa[0]), 4), round((py - caixa[1]) / (caixa[3] - caixa[1]), 4)]
    atlas, lugar = embalar(pecas)
    arte = {
        "pedra": b64("pedra", pedra, 88), "mascaras": exata("mascaras", mascaras), "atlas": b64("atlas", atlas, 88),
        "tam": atlas.size, "q": {k: [*lugar[k], *pecas[k].size] for k in lugar}, "pes": pes, "escala": ESCALA,
    }
    (AQUI / "pagina" / "arte_fonte.js").write_text("const FONTE_ARTE = " + json.dumps(arte, separators=(",", ":")) + ";\n")
    return pedra, mascaras, atlas


if __name__ == "__main__":
    import sys
    partes = main()
    if len(sys.argv) > 1:  # folha para conferir com os olhos
        v = Image.new("RGB", (2048, 1024 + 400), (120, 90, 150))
        v.paste(partes[0], (0, 0), partes[0])
        v.paste(partes[1], (1024, 0))
        v.paste(partes[2], (0, 1030), partes[2])
        v.resize((1024, 712)).save(sys.argv[1], quality=88)
