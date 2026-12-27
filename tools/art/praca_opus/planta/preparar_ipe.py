#!/usr/bin/env python3
"""Etapa 1 da praça (ipê e chão): prepara as folhas do Scenario para a página.

Lê `../fonte/` e grava `pagina/arte_ipe.js`, com as texturas em base64 (a página
do artefato não busca arquivos) e o lugar de cada peça no atlas.

Uso: python3 planta/preparar_ipe.py
"""
import base64
import io
import json
import math
import pathlib

import numpy as np
from PIL import Image, ImageFilter

AQUI = pathlib.Path(__file__).resolve().parent
FONTE = AQUI.parent / "fonte"

# nome: (folha, caixa na folha, lado maior no atlas em pixels)
PECAS = {
    "cacho1": ("flores", (28, 48, 484, 536), 250),
    "cacho2": ("flores", (504, 92, 1068, 492), 280),
    "cacho3": ("flores", (1096, 132, 1392, 448), 180),
    "cacho4": ("flores", (1416, 60, 1768, 592), 290),
    "flor1": ("flores", (56, 1116, 372, 1420), 64),
    "flor2": ("flores", (440, 1128, 716, 1416), 60),
    "flor3": ("flores", (776, 1124, 976, 1436), 60),
    "flor4": ("flores", (1060, 1132, 1336, 1420), 60),
    "petala1": ("flores", (44, 1528, 188, 1700), 44),
    "petala2": ("flores", (248, 1536, 408, 1688), 44),
    "petala3": ("flores", (448, 1536, 552, 1700), 44),
    "petala4": ("flores", (600, 1556, 780, 1664), 44),
    "petala5": ("flores", (840, 1548, 980, 1696), 44),
    "petala6": ("flores", (996, 1536, 1148, 1696), 44),
    "folha1": ("flores", (1204, 1508, 1356, 1716), 52),
    "folha2": ("flores", (1416, 1504, 1552, 1720), 52),
    "folha3": ("flores", (1592, 1536, 1756, 1700), 52),
}
MATINHOS = ["capim1", "trigo1", "capim2", "trigo2", "margarida", "violeta", "trevo", "papoula", "musgo", "pedrinhas", "monte", "caidas"]
FOLGA, LARGURA = 6, 1536


def abrir(nome):
    im = Image.open(FONTE / f"{nome}.webp").convert("RGBA")
    im.putalpha(im.getchannel("A").point(lambda a: 0 if a < 20 else a))
    return im


def tom(im, mult, gama=1.0):
    """Muda a cor sem mexer na transparência."""
    a = np.asarray(im).copy()
    for c in range(3):
        t = np.clip((np.arange(256) / 255) ** gama * mult[c], 0, 1) * 255
        a[..., c] = t.astype(np.uint8)[a[..., c]]
    return Image.fromarray(a)


def sangrar(im, raio=6):
    """Espalha a cor da beirada para fora do recorte: sem isso a borda sai escura."""
    a = im.getchannel("A")
    duro = a.point(lambda v: 255 if v > 200 else 0)
    base = Image.composite(im.convert("RGB"), Image.new("RGB", im.size), duro)
    cor, peso = np.asarray(base), np.asarray(duro)
    fora = np.asarray(im.convert("RGB")).copy()
    for r in (raio * 4, raio, 2):
        c = np.asarray(base.filter(ImageFilter.BoxBlur(r))).astype(np.uint16)
        p = np.asarray(duro.filter(ImageFilter.BoxBlur(r))).astype(np.uint16)
        ok = (p > 8) & (peso == 0)
        fora[ok] = np.minimum(255, c[ok] * 255 // p[ok][:, None])
    return Image.merge("RGBA", (*Image.fromarray(fora.astype(np.uint8)).split(), a))


def firmar(im, de, ate):
    """Tira o halo claro que o recorte deixou em volta da copa."""
    im.putalpha(im.getchannel("A").point(lambda v: int(max(0, min(1, (v - de) / (ate - de))) * 255)))
    return im


def emendar(im, faixa=160):
    """Faz a textura repetir sem costura: a beirada vira mistura com o lado oposto."""
    n = im.width
    a = im.convert("RGB")
    lado = n - faixa
    rampa = Image.fromarray(np.tile((np.linspace(0, 1, faixa) ** 1.0 * 255).astype(np.uint8), (n, 1)))
    # em x
    b = a.crop((0, 0, lado, n))
    b.paste(Image.composite(a.crop((0, 0, faixa, n)), a.crop((lado, 0, n, n)), rampa), (0, 0))
    r2 = rampa.transpose(Image.ROTATE_270).crop((0, 0, lado, faixa))
    c = b.crop((0, 0, lado, lado))
    c.paste(Image.composite(b.crop((0, 0, lado, faixa)), b.crop((0, lado, lado, n)), r2), (0, 0))
    return c


def faixa_de_pedra(piso, r0, r1, alto, largo):
    """Desenrola um anel do piso numa faixa reta: é a pedra dos caminhos."""
    cx, cy, raio = piso.width / 2, piso.height * .4965, piso.width / 2
    # cada fatia do anel vira um quadradinho da faixa
    n = 128
    malha = []
    for i in range(n):
        x0, x1 = round(i * largo / n), round((i + 1) * largo / n)
        a0, a1 = i / n * math.tau, (i + 1) / n * math.tau
        p = lambda a, r: (cx + math.cos(a) * r * raio, cy + math.sin(a) * r * raio)
        malha.append(((x0, 0, x1, alto), (*p(a0, r1), *p(a0, r0), *p(a1, r0), *p(a1, r1))))
    return piso.convert("RGB").transform((largo, alto), Image.MESH, malha, Image.BICUBIC)


def embalar(pecas):
    ordem = sorted(pecas, key=lambda n: -pecas[n].height)
    x = y = FOLGA
    alto = 0
    lugar = {}
    for nome in ordem:
        im = pecas[nome]
        if x + im.width + FOLGA > LARGURA:
            x, y, alto = FOLGA, y + alto + FOLGA, 0
        lugar[nome] = (x, y)
        x += im.width + FOLGA
        alto = max(alto, im.height)
    atlas = Image.new("RGBA", (LARGURA, -(-(y + alto + FOLGA) // 64) * 64))
    for nome, onde in lugar.items():
        atlas.paste(pecas[nome], onde)
    return atlas, lugar


def b64(nome, im, q):
    s = io.BytesIO()
    im.save(s, "WEBP", quality=q, method=5, alpha_quality=88, exact=im.mode == "RGBA")
    print(f"{nome:7} {im.size} {len(s.getvalue()) // 1024} KB")
    return "data:image/webp;base64," + base64.b64encode(s.getvalue()).decode()


def main():
    # a copa nova saiu mais limão que os cachos: puxa um pouco para o mel
    ipe = sangrar(firmar(tom(abrir("ipe_iso"), (1.0, .945, .80), 1.08), 120, 235))
    piso = abrir("chao_planta")
    caixa = piso.getbbox()
    piso = piso.crop(caixa).resize((2048, 2048), Image.LANCZOS)
    pedra = faixa_de_pedra(piso, .665, .795, 224, 2048)
    grama = emendar(tom(Image.open(FONTE / "grama.webp").convert("RGBA"), (1.04, .93, .80)))
    grama = grama.resize((896, 896), Image.LANCZOS)

    pecas, folhas = {}, {}
    for nome, (folha, cx, lado) in PECAS.items():
        im = folhas.setdefault(folha, None) or abrir(folha)
        folhas[folha] = im
        im = im.crop(cx)
        k = min(1, lado / max(im.size))
        im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
        if nome.startswith("cacho"):
            im = tom(im, (1.0, 1.03, .9), .92)
        pecas[nome] = sangrar(im, 3)
    m = abrir("matinhos")
    lw, lh = m.width // 4, m.height // 3
    for i, nome in enumerate(MATINHOS):
        im = m.crop((i % 4 * lw, i // 4 * lh, (i % 4 + 1) * lw, (i // 4 + 1) * lh))
        im = im.crop(im.getbbox())
        k = min(1, (300 if nome == "caidas" else 230) / max(im.size))
        im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
        pecas[nome] = sangrar(tom(im, (1.03, .95, .86)), 3)
    atlas, lugar = embalar(pecas)
    arte = {
        "ipe": b64("ipe", ipe, 84), "piso": b64("piso", sangrar(piso), 84), "pedra": b64("pedra", pedra, 84),
        "grama": b64("grama", grama, 80), "atlas": b64("atlas", atlas, 86),
        "tam": atlas.size, "q": {n: [*lugar[n], *pecas[n].size] for n in lugar},
    }
    (AQUI / "pagina" / "arte_ipe.js").write_text("const IPE = " + json.dumps(arte, separators=(",", ":")) + ";\n")
    # folha para conferir com os olhos
    v = Image.new("RGB", (1536, 1500), (120, 150, 190))
    v.paste(atlas, (0, 0), atlas)
    v.paste(pedra.resize((1536, 168)), (0, 900))
    g = grama.resize((420, 420))
    v.paste(g, (0, 1080)); v.paste(g, (420, 1080))
    t = ipe.resize((420, 420)); v.paste(t, (900, 1080), t)
    v.save("/tmp/w/novo/v4.jpg", quality=88)


if __name__ == "__main__":
    main()
