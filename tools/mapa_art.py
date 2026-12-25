# -*- coding: utf-8 -*-
"""Recorta a arte do mapa vivo (botão do mundo e mapa).

    py -X utf8 -I tools/mapa_art.py                      # peças do jogo
    py -X utf8 -I tools/mapa_art.py --prototipo <pasta>  # peças do protótipo (webp)

Fontes em tools/art/mapa/fonte/ (Scenario): a paisagem com cinco clareiras, a folha
com os lugares mais as pás do moinho, o sobrado da Casa e a folha de nuvens.
"""
import argparse
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTE = os.path.join(RAIZ, "tools", "art", "mapa", "fonte")
JOGO = os.path.join(RAIZ, "game", "assets", "sprites", "ui", "map")

# caixa de cada desenho na folha (contorno medido, com 2 px de folga)
LUGARES = {
    "farm": (510, 51, 1013, 486),
    "park": (1041, 70, 1528, 496),
    "nature": (9, 506, 501, 954),
    "village": (523, 526, 1055, 947),
}
# a Casa tem folha própria: o sobrado de esquina, com as casinhas vizinhas
SOBRADO = (30, 38, 993, 969)
SOBRADO_LARGURA = 402
ROTOR = (1119, 581, 1456, 912)
NUVENS = [
    (606, 129, 1045, 424),
    (1105, 181, 1502, 412),
    (26, 224, 557, 396),
    (28, 623, 544, 873),
    (600, 637, 1091, 881),
    (1249, 665, 1392, 769),
    (1346, 769, 1491, 875),
    (1160, 787, 1275, 872),
]


def limpa(im):
    """O fundo vem com sujeira de alfa 1 a 5 e o corpo com 247 a 253."""
    a = im.getchannel("A").point(lambda v: max(0, min(255, round((v - 10) * 255 / 235))))
    im.putalpha(a)
    return im


def boca_do_riacho(folha):
    """O riacho da Natureza termina num corte reto na borda da grama. A beirada
    do outro lado da clareira, espelhada, fecha a borda por cima da água."""
    eixo = 257                                   # meio da clareira na folha
    x0, x1, y0, y1 = 84, 186, 860, 952           # onde o corte aparece
    outro = folha.crop((2 * eixo - x1, y0, 2 * eixo - x0, y1)).transpose(Image.FLIP_LEFT_RIGHT)
    corpo = outro.getchannel("A").point(lambda v: 255 if v > 128 else 0)
    # só a faixa de folhas da beirada: o corpo menos ele mesmo subido
    dentro = Image.new("L", corpo.size, 0)
    dentro.paste(corpo, (4, -24))
    faixa = ImageChops.subtract(corpo, dentro).filter(ImageFilter.GaussianBlur(2.2))
    ponta = Image.new("L", corpo.size, 0)
    ImageDraw.Draw(ponta).rectangle((10, 0, corpo.width - 14, corpo.height), fill=255)
    faixa = ImageChops.multiply(faixa, ponta.filter(ImageFilter.GaussianBlur(5)))
    faixa = ImageChops.multiply(faixa, outro.getchannel("A"))
    outro.putalpha(faixa)
    folha.alpha_composite(outro, (x0, y0))
    return folha


def reduz(im, largura):
    return im.resize((largura, round(im.height * largura / im.width)), Image.LANCZOS)


def pecas():
    lug = limpa(Image.open(os.path.join(FONTE, "lugares_1.png")).convert("RGBA"))
    lug = boca_do_riacho(lug)
    nuv = limpa(Image.open(os.path.join(FONTE, "nuvens_1.png")).convert("RGBA"))
    out = {"lugar_" + k: lug.crop(c) for k, c in LUGARES.items()}
    # todos na mesma escala: 0,9 da folha dá 3 pontos por unidade de tela
    out = {k: reduz(v, round(v.width * 0.9)) for k, v in out.items()}
    sob = limpa(Image.open(os.path.join(FONTE, "sobrado_1.png")).convert("RGBA"))
    out["lugar_house"] = reduz(sob.crop(SOBRADO), SOBRADO_LARGURA)
    out["rotor"] = reduz(lug.crop(ROTOR), 170)
    for i, c in enumerate(NUVENS):
        n = nuv.crop(c)
        out["nuvem_%d" % i] = reduz(n, round(n.width * 0.62))
    return out


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--prototipo")
    a = p.parse_args()
    dest = a.prototipo or JOGO
    os.makedirs(dest, exist_ok=True)
    for nome, im in pecas().items():
        if a.prototipo:
            im.save(os.path.join(dest, nome + ".webp"), quality=88, method=4)
        else:
            im.save(os.path.join(dest, nome + ".png"))
        print(nome, im.size)
    ter = Image.open(os.path.join(FONTE, "terreno_1.png")).convert("RGB")
    ter.save(os.path.join(dest, "terreno.webp"), quality=86, method=4)
    print("terreno", ter.size)


if __name__ == "__main__":
    main()
