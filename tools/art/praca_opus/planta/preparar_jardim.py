#!/usr/bin/env python3
"""Etapas 3 a 5 da praça e a trilha: portão, muro, banco, postes, flores, árvores, rua, portal do bosque e o Tiro quadro a quadro.

As folhas do Scenario já vieram recortadas. Aqui cada peça vai para um atlas só, no tamanho em
que aparece com a câmera mais perto, e o Tiro bebê do jogo é reduzido com os dados que a página usa.
Grava `pagina/arte_jardim.js` e `pagina/arte_tiro.js`.

Uso: python3 planta/preparar_jardim.py
"""
import json

from PIL import Image, ImageChops, ImageDraw, ImageFilter

import preparar_ipe
from preparar_ipe import AQUI, FONTE, abrir, b64, embalar, emendar, sangrar, tom

preparar_ipe.LARGURA = 2048
# nome: (folha, caixa, lado maior em pontos)
PECAS = {
    "pilar": ("portao", (58, 64, 288, 786), 500), "arco": ("portao", (450, 196, 1405, 488), 500), "folha": ("portao", (320, 532, 678, 934), 270),
    "muro": ("portao", (708, 748, 1492, 944), 470), "cachoA": ("portao", (52, 1012, 248, 1398), 280), "cachoB": ("portao", (282, 1036, 462, 1364), 240),
    "cipo": ("portao", (498, 1014, 636, 1518), 360), "tufo": ("portao", (668, 1090, 828, 1296), 150), "guirlanda": ("portao", (850, 1042, 1262, 1260), 330),
    "vaso": ("portao", (1268, 1116, 1508, 1406), 190),
    "banco": ("moveis", (60, 106, 756, 752), 400), "poste": ("moveis", (840, 28, 984, 758), 500),
    "canteiroA": ("moveis", (16, 758, 542, 1150), 350), "canteiroB": ("moveis", (490, 770, 990, 1150), 350),
    "roseira": ("moveis", (988, 844, 1274, 1146), 190), "lavanda": ("moveis", (1298, 850, 1520, 1140), 170),
    "tulipas": ("moveis", (36, 1198, 206, 1492), 170), "margaridas": ("moveis", (230, 1214, 412, 1492), 160), "amarelas": ("moveis", (410, 1190, 598, 1492), 170),
    "raminhos": ("moveis", (614, 1192, 782, 1492), 170), "rosa": ("moveis", (808, 1226, 982, 1492), 160), "buxo": ("moveis", (1006, 1234, 1270, 1498), 180),
    "pote": ("moveis", (1288, 1308, 1518, 1488), 140),
    "oliveira": ("arvores", (12, 190, 508, 826), 560), "branca": ("arvores", (526, 186, 1006, 826), 560), "cerejeira": ("arvores", (1028, 192, 1522, 826), 560),
    "moita": ("arvores", (20, 952, 498, 1346), 290), "moitaLaranja": ("arvores", (530, 946, 1002, 1346), 290), "moitaRosa": ("arvores", (1032, 948, 1508, 1346), 290),
    # a trilha
    "portal": ("trilha", (20, 20, 760, 770), 700), "carvalho": ("trilha", (752, 20, 1480, 850), 620), "pinheiros": ("trilha", (1462, 40, 2046, 745), 540),
    "redonda": ("trilha", (20, 745, 540, 1296), 480), "betula": ("trilha", (545, 690, 925, 1296), 480), "tronco": ("trilha", (940, 850, 1580, 1296), 400),
    "placa": ("trilha", (1620, 752, 1980, 1296), 300), "pedra": ("trilha", (10, 1296, 378, 1616), 230), "pedras": ("trilha", (380, 1335, 668, 1612), 170),
    "samambaia": ("trilha", (664, 1296, 1034, 1638), 210), "samambaia2": ("trilha", (1040, 1355, 1275, 1600), 160),
    "cogumelos": ("trilha", (1285, 1340, 1505, 1600), 130), "cogumelos2": ("trilha", (1515, 1355, 1730, 1590), 120), "mirtilo": ("trilha", (1735, 1355, 2046, 1605), 180),
    "toco": ("trilha", (30, 1610, 420, 2020), 270), "campainhas": ("trilha", (490, 1645, 830, 2010), 200), "capinzal": ("trilha", (900, 1605, 1365, 2020), 260),
}
TERRA = (1604, 1642, 1844, 1882)  # o chão de terra batida, dentro da folha da trilha
MANCHAS = [(58, 52, 36), (0, 112, 30), (208, 152, 36), (28, 176, 26), (18, 200, 26), (226, 90, 22), (222, 20, 26), (0, 176, 24)]  # folha, pedra e raiz que se repetiriam (x, y, raio)
JOGO = AQUI.parents[3] / "game"
REDUZ = .8  # o Tiro do jogo tem 168 pontos de altura; aqui bastam uns 134


def so_a_peca(im):
    """Tira do recorte os pedacinhos das peças vizinhas: tudo que encosta na borda e não é a mancha maior."""
    pequena = im.getchannel("A").resize((im.width // 4 or 1, im.height // 4 or 1), Image.BOX).point(lambda v: 255 if v > 12 else 0)
    larg, alt = pequena.size
    cheio = pequena.load()
    dono, manchas = {}, []
    for x0 in range(larg):
        for y0 in range(alt):
            if not cheio[x0, y0] or (x0, y0) in dono:
                continue
            pilha, mancha = [(x0, y0)], []
            dono[x0, y0] = len(manchas)
            while pilha:
                x, y = pilha.pop()
                mancha.append((x, y))
                for a, b in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= a < larg and 0 <= b < alt and cheio[a, b] and (a, b) not in dono:
                        dono[a, b] = len(manchas)
                        pilha.append((a, b))
            manchas.append(mancha)
    maior = max(manchas, key=len)
    fora = Image.new("L", pequena.size, 255)
    for mancha in manchas:
        if mancha is not maior and any(x in (0, larg - 1) or y in (0, alt - 1) for x, y in mancha):
            for x, y in mancha:
                for a in range(x - 1, x + 2):
                    for b in range(y - 1, y + 2):
                        if 0 <= a < larg and 0 <= b < alt and dono.get((a, b)) != manchas.index(maior):
                            fora.putpixel((a, b), 0)
    im = im.copy()
    im.putalpha(ImageChops.multiply(im.getchannel("A"), fora.resize(im.size, Image.NEAREST)))
    return im.crop(im.getchannel("A").point(lambda v: 255 if v > 12 else 0).getbbox())


def terra_limpa(folha):
    """A amostra de terra sem folha nem pedra: cada mancha vira um pedaço limpo do meio, com a beirada macia."""
    im = folha.crop(TERRA)
    base = im.copy()
    for i, (x, y, r) in enumerate(MANCHAS):
        de = (122 + i % 3 * 8, 105 + i * 13 % 60)
        molde = Image.new("L", (r * 2, r * 2), 0)
        ImageDraw.Draw(molde).ellipse((5, 5, r * 2 - 6, r * 2 - 6), fill=255)
        im.paste(base.crop((de[0] - r, de[1] - r, de[0] + r, de[1] + r)), (x - r, y - r), molde.filter(ImageFilter.GaussianBlur(4)))
    return im


def tiro():
    """Reduz a folha do Tiro bebê e guarda só o que a página usa: andar, girar, sentar, deitar e cheirar."""
    corpo = json.loads((JOGO / "data" / "iso_pet.json").read_text())["bodies"]["puppy"]
    im = Image.open(JOGO / "assets/sprites/dogs/tiro/puppy/map/tiro_bebe_quadros.png").convert("RGBA")
    im = im.resize((round(im.width * REDUZ), round(im.height * REDUZ)), Image.LANCZOS)
    f = lambda c: [round(v * REDUZ, 2) for v in (*c["rect"], *c["at"])]
    vistas = {n: {"ang": v["yaw"], "fase": v["offset"], "para": f(v["stand"]), "anda": [f(c) for c in v["walk"]]} for n, v in corpo["views"].items()}
    cenas = {n: {"fps": c["fps"], "laco": c["loop"], "q": [f(q) for q in c["frames"]], "entra": [f(q) for q in c.get("enter", [])], "fpsEntra": c.get("enter_fps", 12)} for n, c in corpo["clips"].items()}
    dados = {"img": b64("tiro", im, 80), "tam": im.size, "alto": corpo["height_px"] * REDUZ, "passo": corpo["stride"], "vistas": vistas,
             "giro": [[t["yaw"], f(t)] for t in corpo["turn"]], "cenas": cenas}
    (AQUI / "pagina" / "arte_tiro.js").write_text("const TIRO = " + json.dumps(dados, separators=(",", ":")) + ";\n")


def main():
    folhas, pecas = {}, {}
    for nome, (folha, caixa, lado) in PECAS.items():
        if folha not in folhas:
            folhas[folha] = abrir(folha)
        im = so_a_peca(folhas[folha].crop(caixa))
        k = min(1, lado / max(im.size))
        im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
        if folha == "arvores" or folha == "trilha" and nome not in ("portal", "tronco", "toco", "placa"):  # puxa o verde para o fim de tarde, como a grama
            im = tom(im, (1.04, .97, .86))
        pecas[nome] = sangrar(im, 3)
    atlas, lugar = embalar(pecas)
    rua = emendar(tom(Image.open(FONTE / "rua.webp").convert("RGBA"), (1.0, .93, .84))).resize((640, 640), Image.LANCZOS)
    # a terra da trilha: sem as folhas da borda da amostra e repetível nos dois sentidos
    terra = emendar(tom(terra_limpa(folhas["trilha"]), (1.1, 1.02, .9)).resize((512, 512), Image.LANCZOS), 100)
    arte = {"terra": b64("terra", terra, 80), "atlas": b64("atlas", atlas, 86), "rua": b64("rua", rua, 78), "tam": atlas.size, "q": {n: [*lugar[n], *pecas[n].size] for n in lugar}}
    (AQUI / "pagina" / "arte_jardim.js").write_text("const JARDIM = " + json.dumps(arte, separators=(",", ":")) + ";\n")
    tiro()


if __name__ == "__main__":
    main()
