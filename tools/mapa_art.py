# -*- coding: utf-8 -*-
"""Recorta a arte do mapa vivo (botão do mundo e mapa).

    py -X utf8 -I tools/mapa_art.py                      # peças do jogo
    py -X utf8 -I tools/mapa_art.py --prototipo <pasta>  # peças do protótipo (webp)

Fontes em tools/art/mapa/fonte/ (Scenario): a paisagem com cinco clareiras, a folha
com os lugares mais as pás do moinho, o sobrado da Casa e a folha de nuvens.
"""
import argparse
import json
import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTE = os.path.join(RAIZ, "tools", "art", "mapa", "fonte")
JOGO = os.path.join(RAIZ, "game", "assets", "sprites", "ui", "map")
TIRINHO = os.path.join(RAIZ, "game", "assets", "sprites", "dogs", "tiro", "puppy", "map")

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


def contorno(im, margem, aneis):
    """Adesivo: o desenho com anéis de cor em volta (o de fora primeiro)."""
    out = Image.new("RGBA", (im.width + margem * 2, im.height + margem * 2), (0, 0, 0, 0))
    alfa = Image.new("L", out.size, 0)
    alfa.paste(im.getchannel("A"), (margem, margem))
    for raio, cor in aneis:
        anel = alfa.copy()
        for a in range(32):
            t = a / 32 * math.tau
            anel = ImageChops.lighter(anel, ImageChops.offset(
                alfa, round(math.cos(t) * raio), round(math.sin(t) * raio)))
        folha = Image.new("RGBA", out.size, cor)
        folha.putalpha(anel)
        out.alpha_composite(folha)
    out.alpha_composite(im, (margem, margem))
    return out


# peças lisas da interface: desenhadas a 4x e reduzidas; E pontos por unidade de tela
E = 3
MARROM = (107, 58, 24, 255)
CREME = (255, 248, 234, 255)


def _degrade(tam, cima, baixo):
    fita = Image.new("RGBA", (1, tam[1]))
    for y in range(tam[1]):
        t = y / max(1, tam[1] - 1)
        fita.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(cima, baixo)) + (255,))
    return fita.resize(tam)


def _forma(tam, desenha):
    """Máscara lisa: `desenha(d, k)` recebe o pincel e quantos pontos há por unidade."""
    m = Image.new("L", (tam[0] * 4, tam[1] * 4), 0)
    desenha(ImageDraw.Draw(m), E * 4)
    return m.resize(tam, Image.LANCZOS)


def _pinta(tela, cor, desenha):
    if isinstance(cor, Image.Image):
        folha = cor.copy()
    else:
        folha = Image.new("RGBA", tela.size, cor)
    m = _forma(tela.size, desenha)
    folha.putalpha(ImageChops.multiply(m, folha.getchannel("A")))
    tela.alpha_composite(folha)


def _pilula(x, y, w, h, r):
    return lambda d, k: d.rounded_rectangle([x * k, y * k, (x + w) * k - 1, (y + h) * k - 1], r * k, fill=255)


def etiqueta(cima, baixo):
    """Etiqueta do nome: 60 x 32 unidades, a pílula com 25 de altura no meio."""
    t = Image.new("RGBA", (60 * E, 32 * E), (0, 0, 0, 0))
    _pinta(t, (60, 34, 14, 72), _pilula(2.05, 5, 55.9, 26.9, 13.45))
    _pinta(t, MARROM, _pilula(2.05, 2.55, 55.9, 26.9, 13.45))
    _pinta(t, _degrade(t.size, cima, baixo), _pilula(3.95, 4.45, 52.1, 23.1, 11.55))
    return t


def aviso(meia, alto, cima, baixo):
    """Balão do aviso, com o bico embaixo. Centro em (meia + 6, alto * 2 - 22 + 6)."""
    ar = 22
    w, h = meia * 2 + 12, alto * 2 + 34
    cx, cy = w / 2, alto * 2 - ar + 6
    topo = cy + ar - alto * 2
    t = Image.new("RGBA", (round(w * E), round(h * E)), (0, 0, 0, 0))

    def corpo(r, dy=0.0):
        return _pilula(cx - meia - r, topo - r + dy, (meia + r) * 2, (alto + r) * 2, alto + r)

    def bico(r):
        pts = [(cx - 9 - r, cy + ar), (cx, cy + ar + 20 + r * 1.5), (cx + 9 + r, cy + ar)]
        return lambda d, k: d.polygon([(x * k, y * k) for x, y in pts], fill=255)

    _pinta(t, (50, 30, 12, 82), corpo(2, 3))
    _pinta(t, MARROM, bico(2))
    _pinta(t, MARROM, corpo(2))
    _pinta(t, baixo + (255,), bico(0))
    _pinta(t, _degrade(t.size, cima, baixo), corpo(0))
    _pinta(t, CREME, corpo(-3.6))
    return t


def balao():
    """Balão do lugar trancado: 80 x 86 unidades, para esticar nos dois sentidos."""
    t = Image.new("RGBA", (80 * E, 86 * E), (0, 0, 0, 0))
    _pinta(t, (50, 30, 12, 77), _pilula(1, 5, 78, 80, 21))
    _pinta(t, MARROM, _pilula(1, 1, 78, 80, 21))
    _pinta(t, _degrade(t.size, (255, 253, 248), (253, 235, 208)), _pilula(3.2, 3.2, 73.6, 75.6, 18.8))
    return t


def bico():
    t = Image.new("RGBA", (28 * E, 18 * E), (0, 0, 0, 0))
    fora = [(0.6, 18), (14, 1), (27.4, 18)]
    dentro = [(3.6, 18), (14, 4.6), (24.4, 18)]
    _pinta(t, MARROM, lambda d, k: d.polygon([(x * k, y * k) for x, y in fora], fill=255))
    _pinta(t, (255, 253, 248, 255), lambda d, k: d.polygon([(x * k, y * k) for x, y in dentro], fill=255))
    return t


def luz():
    """Luz redonda branca que some na borda: sombra, névoa, sol e brilho usam a mesma."""
    n = 128
    im = Image.new("L", (n, n), 0)
    px = im.load()
    for y in range(n):
        for x in range(n):
            r = math.hypot(x - n / 2 + .5, y - n / 2 + .5) / (n / 2)
            a = 1 - r * .4 / .6 if r < .6 else max(0.0, .6 * (1 - (r - .6) / .4))
            px[x, y] = round(a * 255)
    t = Image.new("RGBA", (n, n), (255, 255, 255, 255))
    t.putalpha(im)
    return t


def tirinho():
    """O Tirinho das trilhas e do mapa: abanando (0, 1), contente (2) e andando (3 a 8), todos no mesmo recorte.
    Sai dos quadros do Tiro que anda no mapa (tools/iso_pet_art.py): mudou lá, rode este aqui de novo."""
    with open(os.path.join(RAIZ, "game/data/iso_pet.json"), encoding="utf-8") as f:
        corpo = json.load(f)["bodies"]["puppy"]
    folha = Image.open(os.path.join(TIRINHO, "tiro_bebe_quadros.png")).convert("RGBA")
    abana, late, anda = corpo["clips"]["wag"]["frames"], corpo["clips"]["bark"]["frames"], corpo["views"]["e"]["walk"]
    quadros = [abana[6], abana[2], late[11]] + [anda[round(i * len(anda) / 6)] for i in range(6)]
    telas = []
    for q in quadros:
        x, y, w, h = q["rect"]
        tela = Image.new("RGBA", (240, 240))
        tela.paste(folha.crop((x, y, x + w, y + h)), (120 + round(q["at"][0]), 200 + round(q["at"][1])))
        telas.append(tela)
    caixas = [t.getbbox() for t in telas]
    caixa = (min(c[0] for c in caixas), min(c[1] for c in caixas), max(c[2] for c in caixas), max(c[3] for c in caixas))
    return {"tirinho_%d" % i: contorno(t.crop(caixa), 10, [(9, MARROM), (5.5, (255, 246, 226, 255))]) for i, t in enumerate(telas)}


def pecas_do_jogo(base):
    """O que só o jogo usa: adesivos do botão, o Tirinho e os balões."""
    out = {}
    for lugar in ["house"] + list(LUGARES):
        im = reduz(base["lugar_" + lugar], 252)
        out["adesivo_" + lugar] = contorno(im, 10, [(9, MARROM), (6, (255, 246, 226, 255))])
    vivo = os.path.join(FONTE, "vivo")          # recortes de arte que já é do jogo
    out.update(tirinho())
    out["borboleta"] = Image.open(os.path.join(vivo, "bfly0.webp")).convert("RGBA")
    out["coleira"] = Image.open(os.path.join(vivo, "leash.webp")).convert("RGBA")
    out["etiqueta"] = etiqueta((255, 250, 240), (251, 231, 201))
    out["etiqueta_aqui"] = etiqueta((255, 240, 176), (255, 201, 74))
    for n in (1, 2, 3):
        out["aviso_pronto_%d" % n] = aviso(22 + (n - 1) * 15.5, 22, (111, 207, 90), (43, 153, 70))
    out["aviso_chama"] = aviso(25, 25, (255, 224, 122), (255, 176, 31))
    out["balao"] = balao()
    out["balao_bico"] = bico()
    out["luz"] = luz()
    return out


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--prototipo")
    a = p.parse_args()
    dest = a.prototipo or JOGO
    os.makedirs(dest, exist_ok=True)
    desenhos = pecas()
    if not a.prototipo:
        desenhos.update(pecas_do_jogo(desenhos))
    for nome, im in desenhos.items():
        if a.prototipo:
            im.save(os.path.join(dest, nome + ".webp"), quality=88, method=4)
        else:
            # O Tirinho é desenho do cachorro: mora com os outros dele (data/dogs.json).
            im.save(os.path.join(TIRINHO if nome.startswith("tirinho_") else dest, nome + ".png"))
        print(nome, im.size)
    ter = Image.open(os.path.join(FONTE, "terreno_1.png")).convert("RGB")
    ter.save(os.path.join(dest, "terreno.webp"), quality=86, method=4)
    print("terreno", ter.size)


if __name__ == "__main__":
    main()
