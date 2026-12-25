"""Arte do galinheiro novo (tela `PenScreen`): recorta as folhas de tools/art/galinheiro/fonte/ e grava em
game/assets/sprites/ui/pen/. As galinhas saem em PEÇAS (corpo, cabeças, asas, perna) nas três cores; quem monta e anima
é `scripts/ui/pen/pen_hen.gd`. Uma unidade da tela (px lógico, galinha em escala 1) = 3 px do arquivo.

    py -X utf8 tools/galinheiro_art.py            # grava as peças
    py -X utf8 tools/galinheiro_art.py --previa   # monta uma galinha de cada cor em build/galinheiro/previa.png
"""
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools", "art", "galinheiro", "fonte")
OUT = os.path.join(ROOT, "game", "assets", "sprites", "ui", "pen")
PX = 3.0            # px do arquivo por unidade
UNIT = 0.36         # px da galinha montada da folha → unidade (galinha com 100 de largura)

# peça: (caixa na folha, escala da peça em relação à galinha montada)
HEN = {
    "body": ((350, 40, 700, 350), 0.92),
    "head": ((715, 40, 1010, 352), 0.62),
    "head_happy": ((40, 360, 300, 655), 0.62),
    "head_open": ((385, 360, 640, 655), 0.62),
    "wing": ((715, 420, 1010, 640), 0.59),
    "wing_up": ((20, 655, 320, 985), 0.59),
    "leg": ((395, 710, 620, 960), 0.43),
}
INK, CREAM = (92, 50, 20), (252, 246, 236)   # contorno e pena mais clara da folha
EYES = {"head": (0.386, 0.357), "head_open": (0.385, 0.335)}   # o brilho do olho não muda de cor
# Penas: contorno, sombra funda, sombra, meio, claro. None = a cor da folha.
FEATHERS = {
    "white": None,
    "brown": [(0.0, (74, 34, 14)), (0.55, (120, 58, 26)), (0.78, (170, 92, 44)), (0.90, (205, 121, 62)), (1.0, (233, 156, 92))],
    "black": [(0.0, (30, 20, 22)), (0.55, (32, 30, 40)), (0.78, (50, 48, 62)), (0.90, (72, 70, 88)), (1.0, (112, 112, 134))],
}
OBJECTS = {  # objeto: (caixa, largura final em unidades)
    "nest": ((20, 60, 335, 300), 104.0),
    "egg_white": ((760, 60, 955, 305), 24.0),
    "egg_brown": ((75, 375, 285, 640), 24.0),
    "bucket": ((380, 365, 650, 645), 46.0),
    "corn": ((705, 425, 990, 610), 42.0),
    "sign": ((40, 670, 315, 970), 70.0),
    "feather": ((375, 715, 620, 930), 26.0),
}


def tight(img):
    box = img.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    return img.crop(box)


def resize(img, w, h):
    """Reduz com a cor pré-multiplicada (sem franja escura nas bordas)."""
    return img.convert("RGBa").resize((w, h), Image.LANCZOS).convert("RGBA")


def smooth(x, lo, hi):
    t = min(1.0, max(0.0, (x - lo) / (hi - lo)))
    return t * t * (3 - 2 * t)


def ramp_at(ramp, t):
    for (s0, c0), (s1, c1) in zip(ramp, ramp[1:]):
        if t <= s1:
            k = (t - s0) / (s1 - s0)
            return [c0[i] + (c1[i] - c0[i]) * k for i in range(3)]
    return ramp[-1][1]


def paint(img, ramp, name):
    """Troca a cor das penas sem tocar em crista, bico, pernas, olho e unhas. Pena, sombra e contorno ficam numa mesma linha
    de cor (do marrom ao creme): cada ponto dessa linha vai para o mesmo ponto da cor nova, então a borda continua lisa."""
    if ramp is None:
        return img
    w, h = img.size
    axis = [f - o for o, f in zip(INK, CREAM)]
    size = sum(v * v for v in axis)
    eye = EYES.get(name)
    out = []
    for i, (r, g, b, a) in enumerate(img.getdata()):
        x, y = i % w, i // w
        kept = name == "leg" and y > h * 0.62
        if eye and ((x / w - eye[0]) ** 2 + ((y / h - eye[1]) * h / w) ** 2) ** 0.5 < 0.085:
            kept = True
        if a and not kept:
            t = sum((v - o) * k for v, o, k in zip((r, g, b), INK, axis)) / size
            away = sum((v - o - t * k) ** 2 for v, o, k in zip((r, g, b), INK, axis)) ** 0.5
            weight = 1 - smooth(away, 26, 50)
            if weight > 0:
                c = ramp_at(ramp, min(1.0, max(0.0, t)))
                r, g, b = (round(o + (n - o) * weight) for o, n in zip((r, g, b), c))
        out.append((r, g, b, a))
    result = Image.new("RGBA", img.size)
    result.putdata(out)
    return result


def fade_neck(img):
    """A base do pescoço some aos poucos em cima do corpo: sem o contorno das pontas, a emenda não aparece."""
    w, h = img.size
    out = img.copy()
    px = out.load()
    for y in range(round(h * 0.5), h):
        for x in range(w):
            edge = 0.80 - 0.10 * x / w  # a frente do peito (esquerda) desce mais que as costas
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, round(a * (1 - smooth(y / h, edge - 0.10, edge + 0.07))))
    return out


def hen_pieces():
    sheet = Image.open(os.path.join(SRC, "galinha_branca.png")).convert("RGBA")
    result = {}
    for name, (box, rel) in HEN.items():
        piece = tight(sheet.crop(box))
        k = rel * UNIT * PX
        piece = resize(piece, round(piece.width * k), round(piece.height * k))
        if name.startswith("head"):
            piece = fade_neck(piece)
        result[name] = piece
    return result


def nest_layers(nest):
    """Ninho inteiro (atrás) e só a beirada da frente (por cima da galinha)."""
    w, h = nest.size
    mask = Image.new("L", (w * 4, h * 4), 0)
    pen = ImageDraw.Draw(mask)
    # curva da borda da frente do buraco, medida na folha (frações da peça)
    curve = [(0.0, 0.36), (0.10, 0.37), (0.17, 0.42), (0.24, 0.48), (0.33, 0.535), (0.42, 0.565), (0.5, 0.575), (0.58, 0.565),
             (0.68, 0.53), (0.77, 0.47), (0.84, 0.41), (0.90, 0.365), (1.0, 0.36)]
    pen.polygon([(x * w * 4, y * h * 4) for x, y in curve] + [(w * 4, h * 4), (0, h * 4)], fill=255)
    mask = mask.resize((w, h), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.8))
    out = nest.copy()
    out.putalpha(ImageChops.multiply(nest.getchannel("A"), mask))
    return out


def soft_shadow():
    img = Image.new("L", (300, 120), 0)
    ImageDraw.Draw(img).ellipse((30, 24, 270, 96), fill=255)
    img = img.filter(ImageFilter.GaussianBlur(11))
    out = Image.new("RGBA", img.size, (74, 36, 10, 0))
    out.putalpha(img)
    return out.resize((150, 60), Image.LANCZOS)


def kernel(sheet):
    """Um grão solto, tirado do montinho."""
    return tight(sheet.crop((745, 445, 808, 505)))


def empty_bucket(full):
    """O mesmo balde sem milho: a borda de trás aparece inteira e o fundo fica escuro."""
    k = 4
    big = full.resize((full.width * k, full.height * k), Image.LANCZOS)
    w, h = big.size
    outer, inner = (6, 50, 546, 262), (48, 74, 504, 238)
    keep = Image.new("L", (w, h), 0)     # o que fica da arte: abaixo da curva de trás
    pen = ImageDraw.Draw(keep)
    pen.ellipse(outer, fill=255)
    pen.rectangle((0, 156, w, h), fill=255)
    big.putalpha(ImageChops.multiply(big.getchannel("A"), keep))
    art = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    pen = ImageDraw.Draw(art)
    pen.pieslice(outer, 203, 337, fill=(193, 122, 66, 255), outline=(84, 42, 16, 255), width=6)
    for x0, x1 in ((140, 156), (232, 240), (324, 318), (414, 400)):   # emendas das tábuas
        pen.line((x0, 40, x1, 120), fill=(120, 66, 30, 255), width=5)
    band = Image.new("L", (w, h), 0)
    ImageDraw.Draw(band).pieslice(outer, 203, 337, fill=255)
    art.putalpha(ImageChops.multiply(art.getchannel("A"), band))
    big.alpha_composite(art)
    pen = ImageDraw.Draw(big)
    pen.ellipse(inner, fill=(104, 58, 28, 255), outline=(84, 42, 16, 255), width=5)
    floor = Image.new("L", (w, h), 0)
    ImageDraw.Draw(floor).ellipse((70, 118, 482, 300), fill=170)
    hole = Image.new("L", (w, h), 0)
    ImageDraw.Draw(hole).ellipse((53, 79, 499, 233), fill=255)
    big.paste((62, 32, 16, 255), (0, 0), ImageChops.multiply(floor.filter(ImageFilter.GaussianBlur(14)), hole))
    return resize(big, full.width, full.height)


SIGN_H = 60  # altura da plaquinha na tela


def back_sign():
    """A plaquinha "voltar para o Sítio" (Scenario): encurta o miolo vazio, com a emenda diluída no papel e na madeira."""
    art = Image.open(os.path.join(SRC, "placa_voltar.webp")).convert("RGBA")
    cut, blend = 0.115, 0.045
    left, gone, soft = round(art.width * 0.47), round(art.width * cut), round(art.width * blend)
    out = Image.new("RGBA", (art.width - gone, art.height))
    out.paste(art.crop((left + gone, 0, art.width, art.height)), (left, 0))
    out.paste(art.crop((0, 0, left, art.height)), (0, 0))
    a, b = art.crop((left, 0, left + soft, art.height)), art.crop((left + gone, 0, left + gone + soft, art.height))
    ramp = Image.linear_gradient("L").rotate(90).resize((soft, art.height))
    out.paste(Image.composite(b, a, ramp), (left, 0))
    return resize(out, round(out.width * SIGN_H * PX / out.height), round(SIGN_H * PX))


def main():
    os.makedirs(OUT, exist_ok=True)
    pieces = hen_pieces()
    for color, ramp in FEATHERS.items():
        for name, piece in pieces.items():
            paint(piece, ramp, name).save(os.path.join(OUT, f"hen_{color}_{name}.png"), optimize=True)
    sheet = Image.open(os.path.join(SRC, "objetos.png")).convert("RGBA")
    for name, (box, wide) in OBJECTS.items():
        piece = tight(sheet.crop(box))
        w = round(wide * PX)
        piece = resize(piece, w, round(piece.height * w / piece.width))
        piece.save(os.path.join(OUT, name + ".png"), optimize=True)
        if name == "nest":
            nest_layers(piece).save(os.path.join(OUT, "nest_front.png"), optimize=True)
        if name == "bucket":
            empty_bucket(piece).save(os.path.join(OUT, "bucket_empty.png"), optimize=True)
    grain = kernel(sheet)
    resize(grain, 27, round(27 * grain.height / grain.width)).save(os.path.join(OUT, "grain.png"), optimize=True)
    back_sign().save(os.path.join(OUT, "sign_back.png"), optimize=True)
    soft_shadow().save(os.path.join(OUT, "shadow.png"), optimize=True)
    yard = Image.open(os.path.join(SRC, "quintal.png")).convert("RGB")
    yard.save(os.path.join(OUT, "yard.webp"), quality=93, method=6)
    for file in sorted(os.listdir(OUT)):
        if file.endswith((".png", ".webp")):
            print(file, Image.open(os.path.join(OUT, file)).size, os.path.getsize(os.path.join(OUT, file)) // 1024, "KB")


# --- Prévia ------------------------------------------------------------------------------------

RIG = {  # canto de cima à esquerda, em unidades, com o pé no (0, 0)
    "leg_back": ("leg", -29.0, -33.5), "leg_front": ("leg", -8.0, -33.0), "body": ("body", -43.2, -91.0),
    "wing": ("wing", -14.4, -60.0), "head": ("head", -51.5, -110.9),
}


def preview():
    os.makedirs(os.path.join(ROOT, "build", "galinheiro"), exist_ok=True)
    z = 4
    board = Image.new("RGBA", (1500, 560), (226, 178, 110, 255))
    for i, color in enumerate(FEATHERS):
        for part in ("leg_back", "leg_front", "body", "wing", "head"):
            file, x, y = RIG[part]
            art = Image.open(os.path.join(OUT, f"hen_{color}_{file}.png"))
            art = art.resize((round(art.width * z / PX), round(art.height * z / PX)), Image.LANCZOS)
            board.alpha_composite(art, (250 + i * 480 + round(x * z), 500 + round(y * z)))
    board.convert("RGB").save(os.path.join(ROOT, "build", "galinheiro", "previa.png"))


if __name__ == "__main__":
    if "--previa" in sys.argv:
        preview()
    else:
        main()
        preview()
