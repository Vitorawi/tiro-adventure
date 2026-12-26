#!/usr/bin/env python3
"""Recorta as folhas do Scenario e monta o pacote de arte da prévia.

Lê `fonte/*.webp` e os quadros do Tiro bebê, e grava em `previa/`:
  arte.js   texturas em base64 (a página roda isolada e não pode buscar arquivo)
            mais a posição de cada peça no atlas.

Uso: python3 preparar.py
"""
import base64
import io
import json
import pathlib

from PIL import Image

AQUI = pathlib.Path(__file__).resolve().parent
FONTE = AQUI / "fonte"
TIRO = AQUI.parent / "casa_iso" / "tiro_bebe"

# nome: (folha, caixa na folha, lado maior no atlas em pixels)
PECAS = {
    "poste": ("objetos", (132, 16, 344, 908), 620),
    "banco": ("objetos", (440, 396, 1188, 932), 440),
    "moita": ("objetos", (1240, 516, 2012, 924), 520),
    "canto_e": ("objetos", (28, 952, 1004, 1760), 760),
    "canto_d": ("objetos", (1156, 956, 2032, 1760), 700),
    "fonte": ("fonte", (30, 20, 1250, 990), 900),
    "cacho1": ("flores", (28, 48, 484, 536), 260),
    "cacho2": ("flores", (504, 92, 1068, 492), 290),
    "cacho3": ("flores", (1096, 132, 1392, 448), 170),
    "cacho4": ("flores", (1416, 60, 1768, 592), 290),
    "galho": ("flores", (28, 548, 1596, 1064), 900),
    "flor1": ("flores", (56, 1116, 372, 1420), 72),
    "flor2": ("flores", (440, 1128, 716, 1416), 68),
    "flor3": ("flores", (776, 1124, 976, 1436), 68),
    "flor4": ("flores", (1060, 1132, 1336, 1420), 68),
    "petala1": ("flores", (44, 1528, 188, 1700), 48),
    "petala2": ("flores", (248, 1536, 408, 1688), 48),
    "petala3": ("flores", (448, 1536, 552, 1700), 48),
    "petala4": ("flores", (600, 1556, 780, 1664), 48),
    "petala5": ("flores", (840, 1548, 980, 1696), 48),
    "petala6": ("flores", (996, 1536, 1148, 1696), 48),
    "folha1": ("flores", (1204, 1508, 1356, 1716), 56),
    "folha2": ("flores", (1416, 1504, 1552, 1720), 56),
    "folha3": ("flores", (1592, 1536, 1756, 1700), 56),
    "nuvem1": ("nuvens", (12, 48, 752, 488), 560),
    "nuvem2": ("nuvens", (776, 136, 1524, 516), 560),
    "nuvem3": ("nuvens", (16, 548, 796, 748), 480),
    "nuvem4": ("nuvens", (808, 556, 1524, 760), 440),
    "nuvem5": ("nuvens", (244, 820, 1296, 956), 600),
}
# As pombas saem com a mesma escala e o pé no mesmo ponto: (caixa, x do pé, y do pé).
POMBAS = {
    "parada": ((24, 88, 348, 364), 212, 356),
    "passo1": ((412, 92, 740, 360), 600, 352),
    "passo2": ((800, 84, 1092, 364), 980, 356),
    "bica": ((1188, 136, 1496, 372), 1296, 352),
    "salta": ((32, 412, 368, 708), 200, 702),
    "olha": ((412, 432, 692, 720), 580, 712),
    "dorme": ((808, 448, 1088, 724), 960, 712),
    "asa1": ((44, 724, 360, 1052), 205, 1010),
    "asa2": ((392, 852, 804, 1040), 598, 1010),
    "asa3": ((796, 860, 1112, 1088), 960, 1010),
    "plana": ((1176, 856, 1512, 1024), 1312, 1000),
}
POMBA_ESCALA = 0.36
FOLGA = 6
LARGURA = 2048


# Pontas de uma peça vizinha que entram na caixa de outra: (x0, y0, x1, y1) no recorte.
APAGAR = {"galho": (1360, 0, 1568, 60)}


def abrir(nome):
    """Abre uma folha e zera o pó quase transparente que sobra do recorte."""
    im = Image.open(FONTE / f"{nome}.webp").convert("RGBA")
    im.putalpha(im.getchannel("A").point(lambda a: 0 if a < 14 else a))
    return im


def reduzir(im, lado):
    k = min(1.0, lado / max(im.size))
    if k == 1.0:
        return im
    return im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)


def embalar(pecas):
    """Prateleiras simples, da peça mais alta para a mais baixa."""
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
    altura = -(-(y + alto + FOLGA) // 64) * 64
    atlas = Image.new("RGBA", (LARGURA, altura))
    for nome, onde in lugar.items():
        atlas.paste(pecas[nome], onde)
    return atlas, lugar


def b64(im, qualidade):
    saida = io.BytesIO()
    im.save(saida, "WEBP", quality=qualidade, method=6, alpha_quality=90)
    dados = saida.getvalue()
    return "data:image/webp;base64," + base64.b64encode(dados).decode(), len(dados)


def main():
    folhas = {}
    pecas, extra = {}, {}
    for nome, (folha, caixa, lado) in PECAS.items():
        if folha not in folhas:
            folhas[folha] = abrir(folha)
        im = folhas[folha].crop(caixa)
        if nome in APAGAR:
            im.paste((0, 0, 0, 0), APAGAR[nome])
        pecas[nome] = reduzir(im, lado)
    pombas = abrir("pombas")
    for nome, (caixa, px, py) in POMBAS.items():
        im = pombas.crop(caixa)
        im = im.resize([round(v * POMBA_ESCALA) for v in im.size], Image.LANCZOS)
        pecas["pomba_" + nome] = im
        extra["pomba_" + nome] = [
            round((caixa[0] - px) * POMBA_ESCALA, 1),
            round((caixa[1] - py) * POMBA_ESCALA, 1),
        ]
    atlas, lugar = embalar(pecas)
    mapa = {
        n: {"r": [*lugar[n], *pecas[n].size], **({"at": extra[n]} if n in extra else {})}
        for n in lugar
    }

    quadros = json.loads((TIRO / "quadros.json").read_text())
    texturas = {
        "fundo": (Image.open(FONTE / "fundo.webp").convert("RGB"), 86),
        "chao": (abrir("chao"), 86),
        "arvore": (abrir("arvore"), 86),
        "atlas": (atlas, 88),
        "tiro": (Image.open(TIRO / "quadros.webp").convert("RGBA"), 78),
    }
    partes = ["// Gerado por preparar.py. Não edite.\nwindow.ARTE = {\n"]
    for nome, (im, q) in texturas.items():
        texto, tam = b64(im, q)
        print(f"{nome:8} {im.size}  {tam // 1024} KB")
        partes.append(f"  {nome}: {json.dumps(texto)},\n")
    partes.append(f"  mapa: {json.dumps(mapa)},\n")
    partes.append(f"  quadros: {json.dumps(quadros)},\n")
    partes.append("};\n")
    destino = AQUI / "previa" / "arte.js"
    destino.write_text("".join(partes))
    print("arte.js", destino.stat().st_size // 1024, "KB; atlas", atlas.size)


if __name__ == "__main__":
    main()
