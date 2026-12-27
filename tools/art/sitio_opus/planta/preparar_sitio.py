#!/usr/bin/env python3
"""Arte do Sítio (casa da vovó, horta, jardim, quintal do Tiro, rio, animais e portão): recorta as folhas para a página.

Lê `../fonte/` (Scenario), as folhas da praça que o sítio aproveita (matinhos e
árvores; a grama e a terra saem do preparar_chao.py), as plantas da horta e as galinhas que já estão no jogo. Grava
`pagina/arte_sitio.js`, com tudo em base64 e o lugar de cada peça no atlas.

Uso: python3 tools/art/sitio_opus/planta/preparar_sitio.py [folha_de_conferencia.jpg]
"""
import json
import pathlib
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

AQUI = pathlib.Path(__file__).resolve().parent
RAIZ = AQUI.parents[3]
PRACA = RAIZ / "tools/art/praca_opus"
SPRITES = RAIZ / "game/assets/sprites"
sys.path.insert(0, str(PRACA / "planta"))
import preparar_ipe as ipe  # noqa: E402
import preparar_jardim as jardim  # noqa: E402

ipe.LARGURA = 3072

# nome: (caixa na folha, lado maior no atlas em pixels)
CANTEIRO = {
    "gota": ((1180, 663, 1360, 928), 110),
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
ANIMAIS = {
    "galinheiro": ((18, 0, 535, 565), 470), "estabulo": ((548, 0, 1166, 618), 520), "cocho": ((1180, 18, 1510, 270), 210),
    "bebedouro_bicho": ((1186, 212, 1506, 476), 200), "fardos": ((1180, 440, 1470, 712), 200), "fardo": ((1195, 696, 1415, 894), 140),
    "carroca": ((18, 560, 590, 1220), 520), "latao": ((1150, 866, 1290, 1070), 120), "cesto_ovos": ((1340, 898, 1492, 1072), 110),
    "caixote_maca": ((1094, 1078, 1295, 1278), 140), "sacos": ((1296, 1084, 1512, 1284), 150),
    "tapete": ((1136, 1262, 1497, 1500), 230), "pintinho0": ((100, 1314, 245, 1470), 84), "pintinho1": ((296, 1334, 446, 1470), 80),
    "sal": ((528, 1228, 650, 1480), 150),
}
BICHOS = {
    "vaca_dorme": ((40, 428, 390, 672), 226), "vaca_deita": ((802, 433, 1158, 672), 230), "bezerro": ((1220, 440, 1480, 684), 164),
    "ovelha0": ((45, 1185, 355, 1464), 190), "ovelha1": ((415, 1185, 738, 1464), 198), "ovelha2": ((803, 1202, 1118, 1464), 193),
    "choca": ((1202, 1203, 1494, 1466), 170),
    "feirante0": ((45, 705, 312, 1164), 330), "feirante1": ((395, 705, 712, 1164), 330), "feirante2": ((790, 705, 1088, 1164), 330),
    "feirante3": ((1145, 705, 1488, 1164), 330),
}
# o que balança preso num pino: (folha, caixa, escala, contorno do pedaço, pino), em pixels da folha
SOLTOS = {
    "vaca0": ("bichos", (25, 55, 382, 348), .68, [(327, 158), (350, 150), (380, 200), (380, 275), (352, 262), (333, 230), (331, 190), (328, 165)], (337, 162)),
    "vaca1": ("bichos", (390, 55, 752, 348), .68, [(699, 158), (715, 150), (750, 200), (750, 275), (715, 262), (702, 235), (700, 205), (699, 190)], (703, 162)),
    "vaca2": ("bichos", (755, 55, 1120, 348), .68, [(1064, 158), (1080, 150), (1115, 200), (1115, 275), (1085, 262), (1071, 240), (1069, 215), (1064, 200)], (1068, 162)),
    "vaca3": ("bichos", (1142, 80, 1508, 358), .68, [(1449, 155), (1465, 145), (1500, 190), (1500, 262), (1470, 258), (1455, 235), (1452, 205), (1449, 180)], (1452, 158)),
    "vaca4": ("bichos", (402, 363, 765, 672), .68, [(714, 470), (728, 462), (760, 510), (760, 590), (728, 585), (713, 562), (713, 520), (714, 495)], (717, 472)),
    "burro0": ("burrinho", (60, 45, 492, 540), .62, [(418, 338), (434, 330), (480, 380), (480, 465), (440, 462), (421, 435), (419, 380), (419, 350)], (424, 340)),
    "burro1": ("burrinho", (502, 138, 984, 540), .62, [(911, 338), (926, 330), (972, 380), (972, 465), (932, 462), (913, 435), (912, 350)], (916, 340)),
    "burro2": ("burrinho", (1012, 235, 1512, 560), .62, [(1422, 325), (1438, 315), (1500, 360), (1500, 445), (1440, 440), (1427, 400), (1423, 345)], (1427, 327)),
    "porteira": ("animais", (640, 590, 1090, 1205), .8, [(760, 757), (936, 860), (943, 975), (760, 975)], (848, 800)),
}
GALINHA = ["body", "head", "head_happy", "leg", "wing"]  # as peças da galinha do galinheiro do jogo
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


def terrenos(im, pecas):
    """Os terrenos da horta: a porteira de uma folha, a cerca de galho em módulos, a placa e o mato alto dos que ainda estão fechados."""
    for nome, (x0, y0, x1, y1), eixo, cai in (("porteira_folha", (60, 50, 496, 494), 92, .077), ("rustica", (1016, 80, 1211, 420), 1045, .15), ("rustica_fim", (1419, 240, 1486, 500), 1448, .15)):
        m = Image.new("RGBA", (x1 - x0, y1 - y0 + 60))
        for x in range(x0, x1):  # a folha desce mais devagar que o sítio, que desce a 30 graus
            m.paste(im.crop((x, y0, x + 1, y1)), (x - x0, 10 + round((x - eixo) * cai)))
        if nome == "porteira_folha":
            m = jardim.so_a_peca(m)
        pecas[nome] = ipe.sangrar(m.crop((0, *m.getbbox()[1::2][:1], m.width, m.getbbox()[3])), 3)
    for nome, caixa, lado in (("mourao", (646, 22, 852, 498), 330), ("placa_terreno", (20, 536, 480, 976), 330), ("mato_a", (506, 512, 996, 1000), 230), ("mato_b", (1004, 532, 1512, 1000), 230)):
        pecas[nome] = ipe.sangrar(menor(jardim.so_a_peca(im.crop(caixa)), lado), 3)


GUARDAR = {
    "silo": ((190, 14, 502, 510), 420), "armazem": ((578, 18, 1190, 578), 500), "estufa": ((90, 530, 634, 1002), 460),
    "laranjeira": ((1050, 570, 1394, 954), 310), "macieira": ((670, 586, 1006, 958), 310), "setas": ((1334, 946, 1498, 1250), 230),
    "varal_a": ((42, 970, 146, 1206), 220), "varal_b": ((230, 994, 342, 1230), 220), "correio_f": ((1142, 986, 1270, 1242), 190),
    "lencol": ((414, 1022, 606, 1238), 170), "avental": ((642, 1034, 758, 1238), 160), "bandana": ((778, 1050, 878, 1154), 84),
    "cesto_roupa": ((914, 1062, 1098, 1230), 140), "muda": ((1394, 1278, 1510, 1474), 150), "piquenique": ((6, 1282, 390, 1510), 300),
    "abobora": ((1122, 1290, 1390, 1490), 210), "fogueira": ((414, 1326, 602, 1462), 160), "toco": ((626, 1326, 790, 1470), 130),
}
DOCEARIA = {
    "docearia": ((82, 30, 822, 782), 500), "docinhos": ((842, 122, 1506, 826), 330), "forno": ((1286, 802, 1522, 1118), 220),
    "frutinhas": ((18, 850, 210, 1090), 160), "torta": ((494, 866, 666, 1086), 160), "bigorna": ((918, 874, 1094, 1094), 130),
    "tecidos": ((682, 878, 910, 1094), 150), "cachorrinho": ((1102, 902, 1278, 1094), 120), "potes": ((218, 918, 482, 1090), 170),
    "escada": ((690, 1170, 846, 1454), 210), "estaca": ((30, 1186, 150, 1446), 200), "lanterna_pedra": ((1086, 1186, 1226, 1462), 200),
    "carrinho_flor": ((1238, 1202, 1522, 1462), 230), "marco": ((162, 1218, 290, 1438), 160), "amora": ((478, 1218, 682, 1442), 180),
    "rolo": ((834, 1246, 1074, 1462), 180), "cogumelos": ((294, 1266, 474, 1446), 140),
}
OFICINAS = {
    "bancada": ((130, 0, 654, 522), 480), "queijaria": ((778, 22, 1306, 550), 480), "moinho": ((222, 510, 562, 1030), 500),
    "atelie": ((790, 530, 1322, 1050), 480), "rotor": ((14, 1010, 302, 1302), 280), "toras": ((318, 1070, 522, 1262), 190),
    "cavalete": ((1338, 1090, 1522, 1278), 170), "farinha": ((706, 1110, 910, 1274), 170), "tabuas": ((522, 1114, 694, 1266), 150),
    "latoes": ((922, 1122, 1054, 1274), 130), "cesto_la": ((1198, 1126, 1318, 1270), 120), "queijo": ((1070, 1170, 1190, 1270), 110),
    "pl_martelo": ((70, 1322, 218, 1510), 130), "pl_queijo": ((254, 1322, 402, 1510), 130), "pl_trigo": ((442, 1322, 594, 1510), 130),
    "pl_carretel": ((630, 1322, 782, 1510), 130), "pl_geleia": ((822, 1322, 970, 1506), 130), "espiga": ((1278, 1370, 1386, 1494), 90),
    "lasca": ((1122, 1394, 1202, 1474), 56),
}

VIDA = {  # folha "bichinhos": quem mora no sítio sem ser de ninguém, o fogo e o que faltava nos vãos
    "coelho0": ((46, 78, 306, 382), 150), "coelho1": ((378, 42, 606, 386), 166), "coelho2": ((640, 148, 898, 382), 126), "coelho3": ((908, 92, 1236, 358), 160),
    "coelho4": ((1268, 60, 1508, 394), 162), "sapo0": ((42, 476, 242, 670), 96), "sapo1": ((284, 472, 510, 670), 108), "sapo2": ((536, 444, 856, 658), 150),
    "ourico0": ((912, 468, 1186, 690), 128), "ourico1": ((1232, 468, 1498, 690), 125), "esquilo0": ((22, 726, 274, 998), 136), "esquilo1": ((286, 768, 634, 962), 174),
    "esquilo2": ((638, 728, 898, 1002), 136), "chama0": ((930, 824, 1062, 1018), 130), "chama1": ((1108, 776, 1286, 1018), 162), "chama2": ((1346, 812, 1494, 1018), 138),
    "bananeira": ((14, 1022, 378, 1474), 400), "casinha_ave": ((602, 1078, 778, 1474), 250), "bebedouro": ((778, 1162, 1030, 1474), 200),
    "folha0": ((1034, 1222, 1182, 1394), 40), "folha1": ((1194, 1222, 1362, 1402), 40), "folha2": ((1374, 1234, 1518, 1406), 40),
}

SULCOS = (("trilho_e", (190, 620), (610, 879)), ("trilho_d", (941, 879), (1352, 624)))  # o centro do sulco nas duas toras da frente
TERRA_C = [(176, 516), (742, 186), (806, 186), (1394, 528), (1360, 556), (838, 852), (808, 832), (742, 832), (706, 852), (172, 532)]


def canteiro_limpo(im, pecas):
    """O canteiro de toras: a terra seca e a molhada, o trilho que enche com a planta e a plaquinha de preço."""
    cx = (18, 42, 1518, 1042)
    m = Image.new("L", im.size)
    ImageDraw.Draw(m).polygon(TERRA_C, fill=255)
    h, _, v = im.convert("RGB").convert("HSV").split()
    escuro = v.point(lambda q: 255 if q < 172 else max(0, 255 - (q - 172) * 9))  # a tora é mel claro: fica de fora
    m = ImageChops.multiply(m.filter(ImageFilter.GaussianBlur(5)), escuro.filter(ImageFilter.GaussianBlur(1.5)))
    ouro = im.convert("RGB")
    for nome, tom_, cinza in (("seco", (1.20, 1.22, 1.22), .14), ("molhado", (.66, .62, .66), 0)):
        c = np.asarray(ouro).astype(np.float32)
        c = (c * (1 - cinza) + c.mean(2, keepdims=True) * cinza) * np.array(tom_, np.float32)
        t = Image.composite(Image.fromarray(c.clip(0, 255).astype(np.uint8)), ouro, m).convert("RGBA")
        t.putalpha(im.getchannel("A"))
        pecas[nome] = ipe.sangrar(menor(t.crop(cx), 520), 3)
    # o trilho: uma cápsula verde deitada no sulco, e a mesma dourada para quando está pronto
    k = 520 / (cx[2] - cx[0])
    for nome, a, b in SULCOS:
        x0, y0, x1, y1 = min(a[0], b[0]) - 36, min(a[1], b[1]) - 36, max(a[0], b[0]) + 36, max(a[1], b[1]) + 36
        for cor, tons in (("", ((52, 108, 26), (112, 204, 44), (164, 238, 82), (240, 255, 196))), ("_ouro", ((164, 88, 6), (255, 184, 20), (255, 222, 84), (255, 250, 214)))):
            t = Image.new("RGBA", ((x1 - x0) * 2, (y1 - y0) * 2), (*tons[1], 0))
            d = ImageDraw.Draw(t)
            for r, dy, c in ((29, 0, tons[0]), (23, 0, tons[1]), (15, -6, tons[2]), (5, -12, tons[3])):
                p, q = ((a[0] - x0) * 2, (a[1] - y0 + dy) * 2), ((b[0] - x0) * 2, (b[1] - y0 + dy) * 2)
                if r == 5:  # o brilho não vai até as pontas
                    p, q = [(u[0] + (w[0] - u[0]) * .06, u[1] + (w[1] - u[1]) * .06) for u, w in ((p, q), (q, p))]
                d.line((*p, *q), fill=(*c, 255), width=r * 4)
                for u in (p, q):
                    d.ellipse((u[0] - r * 2, u[1] - r * 2, u[0] + r * 2, u[1] + r * 2), fill=(*c, 255))
            pecas[nome + cor] = ipe.sangrar(t.resize((round((x1 - x0) * k), round((y1 - y0) * k)), Image.LANCZOS), 3)
        SULCO[nome] = [round((x0 - cx[0]) * k, 1), round((y0 - cx[1]) * k, 1), round((a[0] - x0) * k, 1), round((a[1] - y0) * k, 1), round((b[0] - x0) * k, 1), round((b[1] - y0) * k, 1)]
    # a tabuinha ganha um papel claro no meio, para o preço se ler de longe
    t = jardim.so_a_peca(im.crop((54, 1106, 430, 1474)))
    papel = Image.new("RGBA", (t.width * 2, t.height * 2), (255, 243, 214, 0))
    d = ImageDraw.Draw(papel)
    d.rounded_rectangle((150, 178, 612, 372), 60, fill=(150, 88, 34, 255))
    d.rounded_rectangle((156, 188, 606, 372), 54, fill=(255, 243, 214, 255))
    papel = papel.transform(papel.size, Image.AFFINE, (1, 0, 0, .165, 1, -.165 * 381), Image.BICUBIC).resize(t.size, Image.LANCZOS)
    t.alpha_composite(papel)
    pecas["preco"] = ipe.sangrar(menor(t, 240), 3)
    # o próximo canteiro: só o contorno tracejado, do tamanho do de verdade
    t = Image.new("RGBA", (1040, 640), (255, 246, 220, 0))
    d = ImageDraw.Draw(t)
    q, r = 330, 60  # um quadrado de cantos redondos, visto no ângulo do mapa
    cantos = [(q - r, q - r, 0), (r - q, q - r, 90), (r - q, r - q, 180), (q - r, r - q, 270)]
    linha = [(x + r * np.cos(np.radians(a0 + i * 6)), y + r * np.sin(np.radians(a0 + i * 6))) for x, y, a0 in cantos for i in range(16)]
    linha.append(linha[0])
    tela = [(520 + (x - y) * .7071, 320 + (x + y) * .40825) for x, y in linha]
    d.polygon(tela, fill=(255, 246, 220, 62))
    anda, traco, vao = 0., 56, 40
    for (xa, ya), (xb, yb) in zip(tela, tela[1:]):
        n = max(1, int(np.hypot(xb - xa, yb - ya) / 2))
        for i in range(n):
            if anda % (traco + vao) < traco:
                x, y = xa + (xb - xa) * i / n, ya + (yb - ya) * i / n
                d.ellipse((x - 9, y - 9, x + 9, y + 9), fill=(255, 246, 220, 255))
            anda += np.hypot(xb - xa, yb - ya) / n
    pecas["lote"] = ipe.sangrar(t.resize((520, 320), Image.LANCZOS), 3)
    pecas["broto"] = ipe.sangrar(menor(jardim.so_a_peca(im.crop((542, 1258, 806, 1474))), 130), 3)
    pecas["monte"] = ipe.sangrar(menor(jardim.so_a_peca(im.crop((882, 1274, 1254, 1482))), 170), 3)


SULCO = {}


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


def soltar(nome, folhas, pecas, pinos):
    """Parte o desenho em corpo e pedaço que balança (rabo, placa). O corpo guarda um toco embaixo do pino."""
    de, cx, k, forma, pino = SOLTOS[nome]
    im = folhas[de].crop(cx)
    if nome == "porteira":
        im.paste((0, 0, 0, 0), (240, 0, 360, 30))  # a pontinha do estábulo, que é o vizinho de cima
    caixa = im.getchannel("A").point(lambda v: 255 if v > 12 else 0).getbbox()
    ox, oy = cx[0] + caixa[0], cx[1] + caixa[1]
    im = im.crop(caixa)
    m = Image.new("L", (im.width * 4, im.height * 4))
    ImageDraw.Draw(m).polygon([((x - ox) * 4, (y - oy) * 4) for x, y in forma], fill=255)
    m = m.resize(im.size, Image.LANCZOS)
    pedaco, corpo = im.copy(), im.copy()
    pedaco.putalpha(ImageChops.multiply(m, im.getchannel("A")))
    if nome != "porteira":
        m.paste(0, (0, 0, m.width, pino[1] - oy + 9))
    corpo.putalpha(ImageChops.multiply(ImageChops.invert(m), im.getchannel("A")))
    if nome != "porteira":
        corpo = jardim.so_a_peca(corpo)
    cp = pedaco.getbbox()
    pedaco = pedaco.crop(cp)
    for n, p in ((nome, corpo), (nome + "_solto", pedaco)):
        pecas[n] = ipe.sangrar(p.resize((round(p.width * k), round(p.height * k)), Image.LANCZOS), 3)
    px, py = pino[0] - ox, pino[1] - oy
    pinos[nome] = [round(v, 1) for v in (px * k, py * k, (px - cp[0]) * k, (py - cp[1]) * k)]


def malhada_preta(im):
    """A mesma vaca com as manchas pretas: só o marrom muda, focinho, coleira e sino ficam."""
    h, s, v = (np.asarray(c).astype(np.int16) for c in im.convert("RGB").convert("HSV").split())
    marrom = np.clip((s - 78) / 34, 0, 1) * np.clip((192 - v) / 26, 0, 1) * ((h > 7) & (h < 24))
    rgb = np.asarray(im.convert("RGB")).astype(np.float32)
    cinza = rgb.mean(2, keepdims=True) * np.array([.62, .60, .66], np.float32)
    m = Image.fromarray((marrom * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(1))
    m = np.asarray(m).astype(np.float32)[..., None] / 255
    nova = Image.fromarray((rgb * (1 - m) + cinza * m).clip(0, 255).astype(np.uint8)).convert("RGBA")
    nova.putalpha(im.getchannel("A"))
    return nova


def animais(pecas):
    folhas = {n: folha(n) for n in ("animais", "bichos", "burrinho")}
    pinos = {}
    for nome in SOLTOS:
        soltar(nome, folhas, pecas, pinos)
    for n in [f"vaca{i}{r}" for i in range(5) for r in ("", "_solto")] + ["vaca_dorme", "vaca_deita"]:
        pecas["p" + n] = malhada_preta(pecas[n])
    pen = SPRITES / "ui/pen"
    for cor in ("white", "brown", "black"):
        for n in GALINHA:
            im = Image.open(pen / f"hen_{cor}_{n}.png").convert("RGBA")
            pecas[f"g_{cor}_{n}"] = ipe.sangrar(im.resize((im.width // 2, im.height // 2), Image.LANCZOS), 3)
    for n in ("nest", "nest_front", "egg_white", "egg_brown", "grain", "feather"):
        im = Image.open(pen / f"{n}.png").convert("RGBA")
        pecas[n] = ipe.sangrar(im.resize((im.width // 2, im.height // 2), Image.LANCZOS), 3)
    return pinos


def miudezas(pecas):
    """O que não precisa de desenho: a onda redonda em volta do que boia e o fio das bandeirinhas."""
    onda = Image.new("L", (560, 324))
    d = ImageDraw.Draw(onda)
    d.ellipse((30, 18, 530, 306), outline=255, width=20)
    onda = onda.resize((140, 81), Image.LANCZOS)
    pecas["onda"] = Image.merge("RGBA", [Image.new("L", onda.size, 255)] * 3 + [onda])
    pecas["fio"] = Image.new("RGBA", (24, 6), (122, 78, 44, 255))
    im = Image.new("RGBA", (400, 370), (232, 84, 96, 0))  # o coração de quem ganhou carinho
    d = ImageDraw.Draw(im)
    for cor, r in (((255, 246, 232, 255), 0), ((232, 84, 96, 255), 26)):
        d.ellipse((20 + r, 20 + r, 210 - r // 3, 210 - r), fill=cor)
        d.ellipse((190 + r // 3, 20 + r, 380 - r, 210 - r), fill=cor)
        d.polygon([(38 + r, 172 - r // 4), (200, 60 + r), (362 - r, 172 - r // 4), (200, 352 - r * 3 // 2)], fill=cor)
    d.ellipse((82, 78, 130, 118), fill=(255, 190, 190, 255))
    pecas["coracao"] = im.resize((80, 74), Image.LANCZOS)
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


def catavento(im, pecas):
    """A roda e o cabo separados, para a roda girar no lugar."""
    cx, cy, r = 485, 1206, 92
    roda = im.crop((cx - r, cy - r, cx + r, cy + r))
    cabo = im.crop((468, 1284, 498, 1424))
    m = Image.new("L", roda.size, 255)
    ImageDraw.Draw(m).rectangle((r - 24, r + 60, r + 22, 2 * r), fill=0)  # o pedaço de cabo que aparece embaixo
    roda.putalpha(ImageChops.multiply(roda.getchannel("A"), m))
    pecas["cata_roda"] = ipe.sangrar(menor(roda, 104), 3)
    pecas["cata_cabo"] = ipe.sangrar(cabo.resize((17, 122), Image.LANCZOS), 3)


def main():
    pecas = {}
    for nome, caixas in (("canteiro", CANTEIRO), ("soltas", SOLTAS), ("volta", VOLTA), ("jardim", FLORES),
                         ("quintal", QUINTAL), ("rio", RIO), ("animais", ANIMAIS), ("bichos", BICHOS),
                         ("guardar", GUARDAR), ("docearia", DOCEARIA), ("oficinas", OFICINAS),
                         ("bichinhos", VIDA)):
        im = folha(nome)
        for n, (cx, lado) in caixas.items():
            pecas[n] = ipe.sangrar(menor(jardim.so_a_peca(im.crop(cx)), lado), 3)
    canteiro_limpo(folha("canteiro2"), pecas)
    volta(folha("volta"), pecas)
    terrenos(folha("terreno"), pecas)
    ponte(folha("rio"), pecas)
    catavento(folha("bichinhos"), pecas)
    miudezas(pecas)
    pinos = animais(pecas)
    for n, arq in BICHINHOS.items():
        pecas[n] = ipe.sangrar(Image.open(SPRITES / f"ui/yard/{arq}.png").convert("RGBA"), 3)
    for i in "01":  # a mesma borboleta em mais duas cores
        for cor, giro in (("rosa", 85), ("amarela", 150)):
            b = pecas[f"azul{i}"]
            h, sat, v = b.convert("RGB").convert("HSV").split()
            c = Image.merge("HSV", (h.point(lambda q, g=giro: (q + g) % 256), sat, v)).convert("RGB").convert("RGBA")
            c.putalpha(b.getchannel("A"))
            pecas[f"{cor}{i}"] = c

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
    arte = {
        "casa": ipe.b64("casa", casa, 86), "casaTam": casa.size, "casaCorte": [*caixa[:2], k],
        "atlas": ipe.b64("atlas", atlas, 86),
        "tam": atlas.size, "q": {n: [*lugar[n], *pecas[n].size] for n in lugar}, "plantas": plantas, "pinos": pinos, "sulcos": SULCO,
    }
    (AQUI / "pagina/arte_sitio.js").write_text("const SITIO = " + json.dumps(arte, separators=(",", ":")) + ";\n")
    if len(sys.argv) > 1:
        v = Image.new("RGB", (atlas.width, atlas.height + 512), (110, 150, 120))
        v.paste(atlas, (0, 0), atlas)
        c = casa.resize((560, 560 * casa.height // casa.width))
        v.paste(c, (1100, atlas.height), c)
        v.resize((1536, v.height * 1536 // v.width)).save(sys.argv[1], quality=85)


if __name__ == "__main__":
    main()
