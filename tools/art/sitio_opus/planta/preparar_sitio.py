#!/usr/bin/env python3
"""Arte do Sítio (casa da vovó, horta, jardim, quintal do Tiro e rio): recorta as folhas para a página.

Lê `../fonte/` (Scenario), as folhas da praça que o sítio aproveita (grama, terra,
matinhos, árvores) e as plantas da horta que já estão no jogo. Grava
`pagina/arte_sitio.js`, com tudo em base64 e o lugar de cada peça no atlas.

Uso: python3 tools/art/sitio_opus/planta/preparar_sitio.py [folha_de_conferencia.jpg]
"""
import json
import pathlib
import sys

from PIL import Image, ImageChops, ImageDraw

AQUI = pathlib.Path(__file__).resolve().parent
RAIZ = AQUI.parents[3]
PRACA = RAIZ / "tools/art/praca_opus"
SPRITES = RAIZ / "game/assets/sprites"
sys.path.insert(0, str(PRACA / "planta"))
import preparar_ipe as ipe  # noqa: E402
import preparar_jardim as jardim  # noqa: E402

ipe.LARGURA = 2048

# nome: (caixa na folha, lado maior no atlas em pixels)
CANTEIRO = {
    "seco": ((30, 170, 492, 498), 462), "molhado": ((535, 170, 996, 498), 461), "lote": ((1030, 128, 1522, 523), 470),
    "poste": ((125, 583, 450, 986), 300), "tabuinha": ((580, 638, 972, 928), 230), "gota": ((1180, 663, 1360, 928), 110),
    "botao": ((22, 1170, 154, 1360), 64), "meia": ((177, 1145, 298, 1360), 70), "flor": ((320, 1097, 478, 1360), 84),
    "pousado": ((517, 1162, 732, 1360), 90), "voando": ((787, 1133, 993, 1360), 96),
    "regador": ((1027, 1155, 1310, 1360), 190), "cesto": ((1314, 1143, 1514, 1372), 170),
}
SOLTAS = {
    "poco": ((40, 16, 380, 384), 350), "balde": ((515, 135, 680, 362), 90), "espantalho": ((808, 22, 1112, 397), 350),
    "cadeira": ((1178, 22, 1505, 388), 190), "florida": ((45, 407, 352, 778), 150), "sino": ((514, 393, 645, 742), 110),
    "galo": ((810, 430, 1112, 742), 150), "gato_dorme": ((1168, 478, 1500, 708), 130), "gato": ((68, 780, 350, 1118), 130),
    "carrinho": ((398, 782, 793, 1116), 300), "correio": ((852, 762, 1058, 1132), 210),
}
VOLTA = {
    "banca": ((46, 22, 802, 686), 430), "seta": ((1234, 710, 1498, 1130), 230), "banco": ((754, 754, 1166, 1138), 250),
    "barril": ((358, 794, 698, 1110), 210), "girassois": ((678, 1082, 1018, 1486), 300),
    "florzinhas": ((46, 1186, 626, 1470), 290), "pedras": ((1122, 1242, 1470, 1474), 180),
}
FLORES = {
    "arco": ((818, 18, 1406, 686), 430), "roda": ((138, 186, 746, 546), 340), "r_lavanda": ((22, 626, 290, 978), 210),
    "r_tulipa": ((322, 658, 598, 978), 190), "r_margarida": ((614, 662, 898, 974), 190),
    "r_calendula": ((918, 662, 1202, 990), 190), "r_hortensia": ((1218, 682, 1522, 994), 190),
    "colmeia": ((510, 990, 890, 1498), 290), "bebedouro": ((62, 994, 422, 1474), 290),
    "vasinhos": ((954, 1070, 1510, 1486), 280),
}
QUINTAL = {
    "palco": ((774, 26, 1466, 830), 540), "casinha": ((74, 122, 678, 750), 430), "argola": ((294, 798, 530, 1106), 230),
    "cone": ((550, 890, 706, 1070), 90), "tigela": ((1294, 902, 1490, 1066), 100), "bolas": ((54, 906, 262, 1078), 130),
    "bolinha": ((722, 918, 830, 1030), 64), "osso": ((1082, 918, 1278, 1070), 90), "disco": ((866, 926, 1062, 1054), 90),
    "balanco": ((658, 1086, 926, 1458), 300), "banquinho": ((102, 1142, 570, 1482), 210),
    "flamula0": ((998, 1226, 1140, 1366), 60), "flamula1": ((1140, 1226, 1282, 1366), 60), "flamula2": ((1284, 1226, 1422, 1366), 60),
}
RIO = {
    "pier": ((874, 154, 1490, 682), 460), "barco": ((50, 742, 434, 1110), 320), "pata_volta": ((718, 886, 874, 1058), 96),
    "peixe": ((1330, 890, 1490, 1070), 100), "pata": ((462, 894, 642, 1062), 104), "patinho_volta": ((1146, 926, 1266, 1062), 76),
    "patinho": ((930, 930, 1066, 1054), 80), "taboa": ((702, 1114, 930, 1446), 230), "iris": ((934, 1146, 1122, 1446), 200),
    "pedra0": ((46, 1250, 278, 1446), 150), "pedra1": ((318, 1290, 510, 1434), 130), "pedra2": ((554, 1310, 690, 1434), 90),
    "ninfeia": ((1326, 1294, 1490, 1430), 130), "folha": ((1146, 1310, 1306, 1426), 120),
}
# o corrimão da frente da ponte, em pixels do recorte: quem atravessa passa atrás dele
CORRIMAO = [
    [(285, 448), (320, 415), (360, 378), (400, 348), (450, 315), (500, 288), (550, 266), (600, 250), (662, 237), (662, 272),
     (600, 286), (550, 306), (500, 330), (450, 362), (400, 395), (345, 442), (288, 495)],
    [(204, 498), (218, 478), (290, 478), (313, 500), (313, 570), (300, 606), (290, 656), (213, 656), (204, 540)],
    [(664, 224), (690, 214), (742, 214), (764, 226), (764, 392), (690, 392), (668, 300), (660, 244)],
    [(313, 460), (346, 430), (346, 518), (328, 526), (313, 520)], [(376, 405), (409, 380), (409, 462), (390, 471), (376, 466)],
    [(445, 355), (478, 335), (478, 415), (460, 423), (445, 418)], [(514, 315), (548, 298), (548, 376), (530, 384), (514, 380)],
    [(582, 290), (616, 278), (616, 347), (598, 355), (582, 351)], [(647, 270), (682, 262), (682, 330), (664, 337), (647, 332)],
]
BICHINHOS = {"azul0": "ball/butterfly_0", "azul1": "ball/butterfly_1", "abelha0": "rain/bee_0", "abelha1": "rain/bee_1"}
CULTURAS = ["carrot", "potato", "strawberry", "corn", "pumpkin", "wheat"]
ARVORES = ["arv1", "arv2", "arv3", "moi1", "moi2", "moi3"]


def menor(im, lado):
    k = min(1, lado / max(im.size))
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)


def folha(nome):
    im = Image.open(AQUI.parent / "fonte" / f"{nome}.webp").convert("RGBA")
    im.putalpha(im.getchannel("A").point(lambda a: 0 if a < 20 else a))
    return im


def grade(casa):
    """O guarda-corpo da varanda sozinho: a cadeira balança atrás dele e na frente da casa."""
    im = casa.crop((0, 485, 262, 745))
    m = Image.new("L", (im.width * 4, im.height * 4))
    d = ImageDraw.Draw(m)
    for forma in ([(5, 0), (48, 0), (48, 128), (5, 124)], [(214, 114), (257, 114), (257, 245), (214, 240)],
                  [(40, 42), (220, 150), (220, 176), (40, 68)], [(60, 60), (77, 70), (77, 144), (60, 136)],
                  [(101, 84), (119, 94), (119, 168), (101, 160)], [(147, 110), (165, 120), (165, 194), (147, 186)],
                  [(187, 134), (204, 144), (204, 216), (187, 208)]):
        d.polygon([(x * 4, y * 4) for x, y in forma], fill=255)
    m = m.resize(im.size, Image.LANCZOS)
    im.putalpha(ImageChops.multiply(m, im.getchannel("A")))
    return ipe.sangrar(im, 3)


def volta(im, pecas):
    """O que precisa ser partido: a cerca vira módulos que se repetem, e a lanterna balança solta do poste."""
    cerca = im.crop((912, 172, 1462, 650))
    for nome, x0, x1, eixo in (("cerca", 162, 320, 200), ("cerca_fim", 473, 546, 512)):
        m = Image.new("RGBA", (x1 - x0, 300))
        for x in range(x0, x1):  # a folha desce a 27 graus; o sítio desce a 30
            m.paste(cerca.crop((x, 0, x + 1, 478)), (x - x0, round((x - eixo) * .077) - (56 if nome == "cerca" else 214)))
        pecas[nome] = ipe.sangrar(m, 3)
    poste = im.crop((74, 654, 296, 1118))
    luz = poste.crop((126, 100, 222, 254))
    poste.paste((0, 0, 0, 0), (120, 98, 222, 260))
    pecas["lampiao"] = ipe.sangrar(menor(poste, 330), 3)
    pecas["lanterna"] = ipe.sangrar(luz.resize((round(96 * 330 / 464), round(154 * 330 / 464)), Image.LANCZOS), 3)


def ponte(im, pecas):
    """A ponte inteira e, por cima, só o corrimão da frente."""
    im = im.crop((66, 74, 830, 730))
    m = Image.new("L", (im.width * 2, im.height * 2))
    d = ImageDraw.Draw(m)
    for forma in CORRIMAO:
        d.polygon([(x * 2, y * 2) for x, y in forma], fill=255)
    for x, y in ((253, 447), (715, 195)):  # as bolas dos dois postes da frente
        d.ellipse(((x - 36) * 2, (y - 34) * 2, (x + 36) * 2, (y + 34) * 2), fill=255)
    frente = im.copy()
    frente.putalpha(ImageChops.multiply(m.resize(im.size, Image.LANCZOS), im.getchannel("A")))
    for nome, p in (("ponte", im), ("ponte_frente", frente)):
        pecas[nome] = ipe.sangrar(menor(p, 520), 3)


def miudezas(pecas):
    """O que não precisa de desenho: a onda redonda em volta do que boia e o fio das bandeirinhas."""
    onda = Image.new("L", (560, 324))
    d = ImageDraw.Draw(onda)
    d.ellipse((30, 18, 530, 306), outline=255, width=20)
    onda = onda.resize((140, 81), Image.LANCZOS)
    pecas["onda"] = Image.merge("RGBA", [Image.new("L", onda.size, 255)] * 3 + [onda])
    pecas["fio"] = Image.new("RGBA", (24, 6), (122, 78, 44, 255))
    for i, abre in enumerate((0, 14)):  # a libélula, com a asa em cima e embaixo
        im = Image.new("RGBA", (640, 480), (255, 255, 255, 0))
        d = ImageDraw.Draw(im, "RGBA")
        for x, y, cor in ((270, 60 + abre * 8, 150), (400, 40 + abre * 10, 190), (300, 330 - abre * 4, 190), (430, 350 - abre * 6, 150)):
            asa = Image.new("RGBA", (260, 90), (255, 255, 255, 0))
            ImageDraw.Draw(asa).ellipse((3, 3, 257, 87), fill=(226, 250, 252, cor), outline=(98, 160, 176, 255), width=9)
            asa = asa.rotate(-62 if y < 220 else 62, expand=True)
            im.alpha_composite(asa, (x - 60, max(0, y)))
        d.line((60, 330, 420, 225), fill=(38, 96, 128, 255), width=44)
        d.line((60, 330, 420, 225), fill=(63, 168, 190, 255), width=26)
        d.ellipse((350, 180, 470, 280), fill=(63, 168, 190, 255), outline=(38, 96, 128, 255), width=10)
        d.ellipse((450, 160, 535, 245), fill=(63, 168, 190, 255), outline=(38, 96, 128, 255), width=10)
        d.ellipse((490, 175, 520, 205), fill=(30, 44, 58, 255))
        pecas[f"libelula{i}"] = im.resize((96, 72), Image.LANCZOS)


def main():
    pecas = {}
    for nome, caixas in (("canteiro", CANTEIRO), ("soltas", SOLTAS), ("volta", VOLTA), ("jardim", FLORES),
                         ("quintal", QUINTAL), ("rio", RIO)):
        im = folha(nome)
        for n, (cx, lado) in caixas.items():
            pecas[n] = ipe.sangrar(menor(jardim.so_a_peca(im.crop(cx)), lado), 3)
    volta(folha("volta"), pecas)
    ponte(folha("rio"), pecas)
    miudezas(pecas)
    for n, arq in BICHINHOS.items():
        pecas[n] = ipe.sangrar(Image.open(SPRITES / f"ui/yard/{arq}.png").convert("RGBA"), 3)
    for i in "01":  # a mesma borboleta em mais duas cores
        for cor, giro in (("rosa", 85), ("amarela", 150)):
            b = pecas[f"azul{i}"]
            h, sat, v = b.convert("RGB").convert("HSV").split()
            c = Image.merge("HSV", (h.point(lambda q, g=giro: (q + g) % 256), sat, v)).convert("RGB").convert("RGBA")
            c.putalpha(b.getchannel("A"))
            pecas[f"{cor}{i}"] = c
    # o molhado entra com o mesmo tamanho do seco: um clareia sobre o outro
    pecas["molhado"] = pecas["molhado"].resize(pecas["seco"].size, Image.LANCZOS)

    m = ipe.abrir("matinhos")
    lw, lh = m.width // 4, m.height // 3
    for i, n in enumerate(ipe.MATINHOS):
        if n in ("musgo", "pedrinhas", "monte", "caidas"):
            continue
        im = m.crop((i % 4 * lw, i // 4 * lh, (i % 4 + 1) * lw, (i // 4 + 1) * lh))
        pecas[n] = ipe.sangrar(ipe.tom(menor(im.crop(im.getbbox()), 130), (1.03, .95, .86)), 3)
    a = ipe.abrir("arvores")
    lw, meio = a.width // 3, 880  # as raízes passam da metade da folha
    for i, n in enumerate(ARVORES):
        im = a.crop((i % 3 * lw, i // 3 * meio, (i % 3 + 1) * lw, a.height if i > 2 else meio))
        im = jardim.so_a_peca(im.crop(im.getbbox()))
        pecas[n] = ipe.sangrar(ipe.tom(menor(im, 420 if n < "b" else 250), (1.03, .95, .86)), 3)

    medidas = json.loads((RAIZ / "game/data/farm_art.json").read_text())["crops"]
    plantas = {}
    for c in CULTURAS:
        d = medidas[c]
        plantas[c] = {"k": d["scale"], "base": d["base"], "eixo": [e[2] for e in d["stages"]]}
        for i in range(1, 5):
            pecas[f"{c}{i}"] = ipe.sangrar(Image.open(SPRITES / f"areas/farm/horta/p_{c}_{i}.png").convert("RGBA"), 3)
        pecas[f"v_{c}"] = ipe.sangrar(menor(Image.open(SPRITES / f"ui/horta/v_{c}.png").convert("RGBA"), 110), 3)
    pecas["moeda"] = ipe.sangrar(menor(Image.open(SPRITES / "ui/home/step_coin.png").convert("RGBA"), 72), 3)
    pecas["monte"] = ipe.sangrar(Image.open(SPRITES / "areas/farm/horta/mound.png").convert("RGBA"), 3)
    for i in range(4):
        v = Image.open(SPRITES / f"ui/trick/play/bloblo_{i}.png").convert("RGBA")
        pecas[f"vovo{i}"] = ipe.sangrar(menor(v, 300), 3)

    casa = folha("casa")
    caixa = casa.getbbox()
    casa = casa.crop(caixa)
    k = 1100 / casa.width
    casa = ipe.sangrar(casa.resize((1100, round(casa.height * k)), Image.LANCZOS))
    pecas["grade"] = grade(casa)
    atlas, lugar = ipe.embalar(pecas)
    grama = ipe.emendar(ipe.tom(Image.open(PRACA / "fonte/grama.webp").convert("RGBA"), (1.04, .93, .80))).resize((896, 896), Image.LANCZOS)
    terra = ipe.emendar(ipe.tom(jardim.terra_limpa(ipe.abrir("trilha")), (1.1, 1.02, .9)).resize((512, 512), Image.LANCZOS), 100)
    arte = {
        "casa": ipe.b64("casa", casa, 86), "casaTam": casa.size, "casaCorte": [*caixa[:2], k],
        "grama": ipe.b64("grama", grama, 80), "terra": ipe.b64("terra", terra, 80), "atlas": ipe.b64("atlas", atlas, 86),
        "tam": atlas.size, "q": {n: [*lugar[n], *pecas[n].size] for n in lugar}, "plantas": plantas,
    }
    (AQUI / "pagina/arte_sitio.js").write_text("const SITIO = " + json.dumps(arte, separators=(",", ":")) + ";\n")
    if len(sys.argv) > 1:
        v = Image.new("RGB", (2048, atlas.height + 512), (110, 150, 120))
        v.paste(atlas, (0, 0), atlas)
        v.paste(grama.resize((512, 512)), (0, atlas.height))
        v.paste(terra, (512, atlas.height))
        c = casa.resize((560, 560 * casa.height // casa.width))
        v.paste(c, (1100, atlas.height), c)
        v.resize((1400, v.height * 1400 // 2048)).save(sys.argv[1], quality=85)


if __name__ == "__main__":
    main()
