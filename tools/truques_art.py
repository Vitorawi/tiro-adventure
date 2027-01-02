# Arte dos truques v3 "Passe o dedo e ele faz" (docs/plans/truques/01_JOGO.md). Só Pillow.
# Fontes: tools/art/truques_v3/fonte/  ->  game/assets/sprites/ui/trick/play/
# e game/data/trick_play_art.json (tamanhos e âncoras em pixels de cada imagem).
# Rodar: py -X utf8 tools/truques_art.py   (pranchas de conferência em build/truques_art/)
# Depois: Godot --headless --path game --import, rode este script de novo (ajusta os .import) e --import outra vez.
import json
import math
import sys

sys.dont_write_bytecode = True

from PIL import Image, ImageChops, ImageDraw, ImageFilter

import passeio_art as pa          # só as funções; nada é gravado por importar
from tiro_cena import drop_dog

ROOT = pa.ROOT
SRC = ROOT / "tools" / "art" / "truques_v3" / "fonte"
OUT = ROOT / "game" / "assets" / "sprites" / "ui" / "trick" / "play"
META = ROOT / "game" / "data" / "trick_play_art.json"
CHECK = ROOT / "build" / "truques_art"
M = 2                             # margem transparente
SKIP = ("paw_6", "paw_other")     # sem arquivo próprio
STAND_U = 190.0                   # altura do Tiro em pé (sit_0) em u
CELL = 512
images: dict = {}


def sheet(name: str) -> Image.Image:
    """Tira o brilho quase invisível em volta e fecha o miolo (alfa ~253)."""
    img = Image.open(SRC / name).convert("RGBA")
    img.putalpha(img.getchannel("A").point(lambda v: max(0, min(255, round((v - 40) * 255 / (236 - 40))))))
    return img


def bounds(img: Image.Image, thr: int = 6):
    return img.getchannel("A").point(lambda v: 255 if v > thr else 0).getbbox()


def clean(img: Image.Image) -> Image.Image:
    img = img.convert("RGBa").convert("RGBA")
    alpha = img.getchannel("A").point(lambda v: 255 if v >= 252 else v)     # o miolo não fica translúcido
    specks = [c for c in pa.components(alpha.point(lambda v: 255 if v > 0 else 0)) if c["area"] < 40]
    if specks:
        alpha = ImageChops.multiply(alpha, ImageChops.invert(pa.paint(img.size, specks)))
    img.putalpha(alpha)
    return img


def write_png(name: str, img: Image.Image) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    clean(img).save(OUT / f"{name}.png", optimize=True)


def trim(img: Image.Image, *points) -> tuple:
    """Recorta justo ao desenho (+M) e leva os pontos (px de `img`) para o recorte."""
    big = Image.new("RGBA", (img.width + M * 2, img.height + M * 2), (0, 0, 0, 0))
    big.paste(img, (M, M))
    big = clean(big)
    b = bounds(big, 0)
    box = (b[0] - M, b[1] - M, b[2] + M, b[3] + M)
    return big.crop(box), [(x + M - box[0], y + M - box[1]) for x, y in points]


def pad(img: Image.Image) -> Image.Image:
    out = Image.new("RGBA", (img.width + M * 2, img.height + M * 2), (0, 0, 0, 0))
    out.paste(img, (M, M))
    return out


def save(name: str, img: Image.Image, **extra) -> None:
    """Recorta no desenho, põe a margem e grava; âncoras em `extra` já contam a margem."""
    img = pad(img)
    write_png(name, img)
    images[name] = {"size": [img.width, img.height], **extra}


# ---------------------------------------------------------------- Tiro

# Escala por folha: olhos, focinho, orelhas e altura sentado medidos em poses de frente
# (a folha 3 é a menor; nenhuma é ampliada).
SCALE = {1: 0.93, 2: 0.96, 3: 1.0, 4: 0.98}
# distância (px da fonte) do meio dos olhos até onde o chapéu encosta
HAT_D = {1: 100, 2: 100, 3: 92, 4: 94}

# Por quadro, em px da célula 512x512: (x do centro do corpo, (olho esq), (olho dir), (boca), extras)
# extras: hat=(x, y) e angle quando os olhos não servem; dy corrige o chapéu; hide; scale.
F = {
    1: [
        (285, (240, 200), (332, 199), (285, 275), {}),
        (281, (238, 190), (334, 188), (284, 265), {}),
        (282, (240, 199), (332, 198), (283, 275), {}),
        (288, (242, 206), (334, 202), (289, 279), {}),
        (288, (240, 210), (338, 208), (288, 296), {}),
        (287, (238, 179), (334, 177), (288, 260), {}),
        (286, (231, 185), (338, 183), (284, 268), {}),
        (287, (240, 181), (336, 178), (290, 261), {}),
        (285, (236, 165), (330, 163), (282, 248), {}),
        (285, (248, 158), (346, 178), (281, 250), {}),
        (292, (244, 163), (344, 171), (288, 250), {}),
        (289, (246, 154), (346, 163), (284, 243), {}),
        (288, (254, 105), (352, 115), (296, 194), {}),
        (289, (260, 110), (360, 124), (298, 198), {}),
        (282, (231, 122), (341, 132), (276, 210), {}),
        (289, (242, 118), (344, 124), (288, 204), {}),
    ],
    2: [
        (290, (241, 225), (337, 212), (297, 298), {}),
        (296, (258, 255), (354, 243), (314, 326), {}),
        (288, (274, 345), (370, 326), (341, 415), {}),
        (275, (251, 368), (341, 356), (302, 432), {}),
        (270, (232, 306), (334, 302), (288, 383), {}),
        (290, (248, 341), (352, 334), (300, 378), {}),
        (282, (251, 260), (346, 238), (316, 336), {}),
        (285, (252, 180), (348, 170), (312, 258), {}),
        (288, (236, 140), (336, 128), (295, 215), {}),
        (290, (252, 103), (350, 100), (309, 145), {}),
        (288, (238, 127), (334, 111), (304, 195), {}),
        (290, (248, 108), (345, 102), (294, 190), {"dy": 24}),
        (288, (245, 93), (341, 83), (301, 168), {}),
        (290, (296, 54), (376, 28), (358, 128), {"dy": 18}),
        (284, (241, 96), (334, 86), (288, 178), {}),
        (282, (230, 81), (326, 78), (282, 158), {}),
    ],
    3: [
        (272, (233, 242), (322, 233), (286, 315), {}),
        (275, (308, 268), (390, 312), (313, 355), {}),
        (280, (336, 318), (400, 374), (321, 405), {}),
        (268, None, None, (266, 330), {"hat": (268, 440), "angle": 180, "hide": True}),
        (262, None, None, (274, 288), {"hat": (210, 385), "angle": 215, "hide": True}),
        (255, (130, 354), (200, 294), (213, 376), {}),
        (272, (228, 260), (326, 273), (266, 340), {}),
        (262, (221, 226), (314, 215), (277, 293), {}),
        (276, (233, 135), (324, 131), (282, 208), {}),
        (268, (334, 146), (408, 115), (398, 198), {"hat": (338, 62), "angle": -12}),
        (262, None, None, (431, 198), {"hat": (326, 58), "angle": -6}),
        (265, None, None, (330, 190), {"hat": (312, 56), "angle": 4}),
        (266, None, None, (262, 140), {"hat": (260, -4), "angle": 0}),
        (265, None, None, (223, 140), {"hat": (222, -2), "angle": -4}),
        (275, None, None, (91, 138), {"hat": (192, 8), "angle": 8}),
        (262, (139, 70), (212, 94), (149, 146), {}),
    ],
    4: [
        (268, (268, 243), (355, 232), (320, 312), {}),
        (283, (246, 386), (339, 378), (296, 452), {}),
        (268, (271, 198), (359, 175), (326, 268), {}),
        (278, (220, 191), (321, 178), (279, 268), {}),
        (285, (258, 223), (360, 230), (300, 293), {}),
        (295, (248, 264), (346, 264), (296, 346), {}),
        (283, (238, 366), (338, 365), (288, 438), {}),
        (278, (230, 161), (326, 145), (292, 216), {}),
        (287, (237, 188), (338, 188), (290, 250), {"dy": -6}),
        (287, (232, 182), (330, 182), (278, 245), {"dy": -6}),
        (287, None, None, (273, 190), {"hat": (196, 138), "angle": -40}),
        (267, (219, 188), (321, 195), (269, 232), {}),
        (278, (240, 130), (328, 178), (245, 210), {}),
        (285, (273, 144), (356, 113), (328, 178), {}),
        (272, (218, 148), (314, 130), (281, 216), {}),
        (265, (205, 290), (310, 290), (262, 366), {}),
    ],
}

NAMES = {
    1: [f"sit_{i}" for i in range(8)] + ["paw_0", "paw_1", "paw_2", "paw_3", "paw_4", "paw_5", "paw_other", "paw_7"],
    2: [f"down_{i}" for i in range(8)] + [f"talk_{i}" for i in range(8)],
    3: [f"roll_{i}" for i in range(8)] + [f"spin_{i}" for i in range(8)],
    4: [f"jump_{i}" for i in range(8)] + ["stay_0", "stay_1", "stay_toss", "chew", "puzzled", "look_up", "clumsy",
                                           "bow"],
}


def tiro() -> float:
    frames = []
    ppu = 0.0
    for s in (1, 2, 3, 4):
        src = sheet(f"tiro_{s}.png")
        parts = pa.cut_parts(src, pa.grid(*src.size, 4, 4), 200)
        ground = [p["origin"][1] + bounds(p["img"], 128)[3] for p in parts]
        if s == 4:                                    # no pulo, os quadros no ar mantêm o chão da linha
            for row in (0, 1):
                g = max(ground[row * 4 + c] for c in range(4))
                ground[row * 4:row * 4 + 4] = [g] * 4
        for i, part in enumerate(parts):
            cx, cy = (i % 4) * CELL, (i // 4) * CELL
            x, eye_l, eye_r, mouth, extra = F[s][i]
            img = pa.resize(part["img"], SCALE[s])
            sx = img.width / part["img"].width
            sy = img.height / part["img"].height
            ox, oy = part["origin"]

            def at(px, py, cx=cx, cy=cy, ox=ox, oy=oy, sx=sx, sy=sy):
                return ((cx + px - ox) * sx, (cy + py - oy) * sy)

            if eye_l is not None and "hat" not in extra:
                angle = math.atan2(eye_r[1] - eye_l[1], eye_r[0] - eye_l[0])
                d = HAT_D[s]
                hat = ((eye_l[0] + eye_r[0]) / 2 + d * math.sin(angle),
                       (eye_l[1] + eye_r[1]) / 2 - d * math.cos(angle) + extra.get("dy", 0))
                angle = math.degrees(angle)
            else:
                hat, angle = extra["hat"], extra["angle"]
            foot = at(x, ground[i] - cy)
            frames.append({"name": NAMES[s][i], "img": img, "anchor": (round(foot[0]), round(foot[1])),
                           "mouth": at(*mouth), "hat": at(*hat), "angle": angle,
                           "scale": extra.get("scale", 1.0), "hide": extra.get("hide", False)})
            if NAMES[s][i] == "sit_0":
                b = bounds(img, 128)
                ppu = (b[3] - b[1]) / STAND_U
    for f in frames:
        if f["name"] in SKIP:
            continue
        mouth = (round(f["mouth"][0]), round(f["mouth"][1]))
        hat = (round(f["hat"][0]), round(f["hat"][1]))
        img, (foot, mouth, hat) = trim(f["img"], f["anchor"], mouth, hat)
        write_png(f["name"], img)
        images[f["name"]] = {
            "size": list(img.size), "foot": list(foot), "mouth": list(mouth),
            "hat": {"x": hat[0], "y": hat[1], "angle": round(f["angle"]), "scale": f["scale"], "hide": f["hide"]}}
    # paw_6 na fonte levanta a outra pata: usa o arquivo de paw_4
    images["paw_6"] = {**images["paw_4"], "file": "paw_4"}
    return ppu


# ---------------------------------------------------------------- plateia

PEOPLE_SCALE = 0.9
# Na folha a Laís olha para o lado certo (esquerda, para o palco) em todos os desenhos menos o primeiro.
LAIS_FLIP = (0,)
# Encaixe de cada desenho no primeiro da mesma pessoa (px), medido pelas pernas/cintura: sem isso o corpo pula de lado.
FIT = {"bloblo_1": (-2, 0), "bloblo_2": (-26, -4), "bloblo_3": (0, -4), "lais_1": (0, 0), "lais_2": (32, 0), "lais_3": (32, 4)}
LAIS_WAIST = (156, 325)           # botão da calça em lais_0
LAIS_CLAP = (115, 327)            # o mesmo botão em lais_1
LAIS_LEAN = 13 / 206              # lais_1 inclina a cabeça para trás: endireita para casar com lais_0
LAIS_HIP = 236                    # à direita daqui, na altura da cintura, é cabelo


def lais_clap(open_arms: Image.Image, closed: Image.Image) -> Image.Image:
    """Mãos juntas com as pernas de lais_0: na palma só mexem os braços e o rosto."""
    (wx, wy), (cx, cy) = LAIS_WAIST, LAIS_CLAP
    # saída (x, y) -> lais_1: a cintura coincide e a cabeça desentorta em volta dela
    top = closed.convert("RGBa").transform(open_arms.size, Image.AFFINE,
                                           (1, LAIS_LEAN, cx - wx - LAIS_LEAN * wy, 0, 1, cy - wy), Image.BICUBIC).convert("RGBA")
    legs = Image.new("L", open_arms.size, 255)
    draw = ImageDraw.Draw(legs)
    draw.rectangle((0, 0, legs.width, wy - 6), fill=0)
    draw.rectangle((LAIS_HIP, 0, legs.width, wy + 30), fill=0)
    legs = legs.filter(ImageFilter.GaussianBlur(1.5))
    return Image.composite(open_arms.convert("RGBa"), top.convert("RGBa"), legs).convert("RGBA")


def audience() -> None:
    src = sheet("plateia.png")
    parts = pa.cut_parts(src, pa.grid(*src.size, 4, 2), 200)
    for row, who in enumerate(("bloblo", "lais")):
        cut = []
        for i in range(4):
            img = pa.resize(parts[row * 4 + i]["img"], PEOPLE_SCALE)
            if who == "lais" and i in LAIS_FLIP:
                img = img.transpose(Image.FLIP_LEFT_RIGHT)
            img, = trim(img)[:1]
            cut.append(img)
        # chão = sola do primeiro desenho; o mesmo ponto do corpo em todos os outros
        b = bounds(cut[0], 128)
        shoes = bounds(cut[0].crop((0, b[3] - 70, cut[0].width, b[3])), 128)
        foot = ((shoes[0] + shoes[2]) / 2, b[3])
        if who == "lais":
            cut[1] = lais_clap(cut[0], cut[1])
        for i, img in enumerate(cut):
            dx, dy = FIT.get(f"{who}_{i}", (0, 0))
            img, (at,) = trim(img, (round(foot[0] - dx), round(foot[1] - dy)))
            write_png(f"{who}_{i}", img)
            images[f"{who}_{i}"] = {"size": list(img.size), "foot": list(at)}


# ---------------------------------------------------------------- peças

HATS = {"party": 58, "tophat": 66, "cowboy": 86, "sailor": 72, "jester": 84, "crown": 68, "wizard": 74}
HAT_ORDER = list(HATS)
# a base fica um pouco acima da borda de baixo (px da fonte): a boca do chapéu assenta no pelo
HAT_SINK = {"party": 24, "tophat": 34, "cowboy": 50, "sailor": 36, "jester": 36, "crown": 30,
            "wizard": 38}


# ---------------------------------------------------------------- bandana (pescoço) e jogadas rápidas

def neck_back(knot: Image.Image) -> Image.Image:
    """Faixa vista de costas com o nó no meio (âncora = centro da imagem)."""
    f = 4
    big = Image.new("RGBA", (200 * f, 200 * f), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    for width, color in ((26, (88, 24, 16, 255)), (20, (214, 32, 30, 255)), (5, (238, 70, 60, 255))):
        dots = [(100 + x, 100 + 14 * (1 - (x / 70) ** 2) - (4 if width == 5 else 0)) for x in range(-66, 67)]
        for x, y in dots:
            d.ellipse([(x - width / 2) * f, (y - width / 2) * f, (x + width / 2) * f, (y + width / 2) * f], fill=color)
    out = big.resize((200, 200), Image.LANCZOS)
    tails = knot.rotate(-90, Image.BICUBIC, expand=True)
    tails = tails.crop(bounds(tails))
    tails = pa.resize(tails, 52 / tails.width)
    out.alpha_composite(tails, (100 - tails.width // 2, 104))
    return out


def bandana() -> None:
    src = sheet("pecas2.png")
    cell = lambda c, r: src.crop((c * 512, r * 512, c * 512 + 512, r * 512 + 512))
    neck, head = cell(2, 1), cell(1, 1)
    neck, head = neck.crop(bounds(neck, 60)), head.crop(bounds(head, 60))
    shown = pa.resize(neck, 72 * 3 / neck.width)
    save("hat_bandana", shown, base=[shown.width // 2 + M, round(shown.height * 0.12) + M], width_u=72, px_per_unit=3, neck=True)
    back = neck_back(head.crop((round(head.width * 0.76), 0, head.width, head.height)))
    save("hat_bandana_back", back, base=[back.width // 2 + M, back.height // 2 + M], width_u=96, px_per_unit=3, neck=True)


# jogadas rápidas: altura em px (o dobro do tamanho na tela)
QUICK = {"cat_steal": (0, 0, 250), "cat_shock": (1, 0, 250), "palm": (2, 0, 230), "brush": (0, 1, 230)}


def quick() -> None:
    src = sheet("pecas2.png")
    for name, (c, r, height) in QUICK.items():
        part = src.crop((c * 512, r * 512, c * 512 + 512, r * 512 + 512))
        part = part.crop(bounds(part, 60))
        img = pa.resize(part, height / part.height)
        extra = {"foot": [img.width // 2 + M, img.height + M]} if name.startswith("cat") else {"center": [img.width // 2 + M, img.height // 2 + M]}
        save(name, img, **extra)


def cell_of(img: Image.Image, i: int) -> Image.Image:
    x, y = (i % 4) * 512, (i // 4) * 512
    return img.crop((x, y, x + 512, y + 512))


def pieces(ppu: float) -> None:
    src = sheet("pecas.png")
    parts = pa.cut_parts(src, pa.grid(*src.size, 4, 3), 200)
    for i, name in enumerate(HAT_ORDER, 1):       # a primeira célula é o lacinho antigo
        part = parts[i]["img"]
        part = part.crop(bounds(part))
        scale = min(1.0, HATS[name] * 3 / part.width)
        img = pa.resize(part, scale)
        base = [round(img.width / 2) + M, round(img.height - HAT_SINK[name] * scale) + M]
        save(f"hat_{name}", img, base=base, width_u=HATS[name], px_per_unit=3)

    # bolha: alfa da fonte (o miolo é translúcido de propósito)
    raw = Image.open(SRC / "pecas.png").convert("RGBA")
    raw.putalpha(raw.getchannel("A").point(lambda v: 0 if v < 20 else (255 if v >= 250 else v)))
    disc = pa.cut_parts(raw, pa.grid(*raw.size, 4, 3), 200)[8]["img"]     # passa um pouco da célula
    save("disc", disc, center=[disc.width // 2 + M, disc.height // 2 + M], radius=disc.width // 2)

    paw_button(cell_of(src, 9))

    for name, i, side in (("spark", 10, 150), ("flower", 11, 180)):
        part = parts[i]["img"]
        part = part.crop(bounds(part))
        img = pa.resize(part, side / max(part.size))
        save(name, img, center=[img.width // 2 + M, img.height // 2 + M])


def paw_button(cell: Image.Image) -> None:
    img = cell.crop(bounds(cell))
    w, h = img.size
    cx, cy = w / 2, h / 2
    px = img.load()
    # raio do miolo cinza: anda do centro para fora (vários ângulos) até sair do cinza/branco neutro
    radii = []
    for k in range(72):
        t = k * math.tau / 72
        for r in range(int(w * 0.28), int(w * 0.5)):
            cr, cg, cb, _ = px[int(cx + r * math.cos(t)), int(cy + r * math.sin(t))]
            if cr - cb > 14:              # borda creme / contorno marrom
                radii.append(r)
                break
    radius = sorted(radii)[len(radii) // 2]
    f = 4
    big = Image.new("L", (w * f, h * f), 0)
    ImageDraw.Draw(big).ellipse([(cx - radius) * f, (cy - radius) * f, (cx + radius) * f, (cy + radius) * f],
                                fill=255)
    inner = big.resize((w, h), Image.LANCZOS)
    lum = img.convert("L")
    hist = lum.crop((round(cx - radius), round(cy - radius), round(cx + radius), round(cy + radius))).histogram()
    gray = max(range(150, 232), key=lambda v: hist[v])
    lo = gray + 14
    paw = lum.point(lambda v: max(0, min(255, round((v - lo) * 255 / max(1, 250 - lo)))))
    paw = ImageChops.multiply(paw, inner)
    # miolo: branco com a sombra suave do cinza (tingido por multiplicação na tela)
    shade = lum.point(lambda v: min(255, round(v * 255 / gray)))
    base = Image.merge("RGBA", (shade, shade, shade, inner.point(lambda v: v)))
    rim_alpha = ImageChops.multiply(img.getchannel("A"), ImageChops.invert(inner))
    top = img.copy()
    top.putalpha(ImageChops.lighter(rim_alpha, paw))
    scale = 200 / w
    small_top = pa.resize(top, scale)
    small_base = pa.resize(base, scale)
    center = [small_top.width // 2 + M, small_top.height // 2 + M]
    save("paw_button_base", small_base, center=center)
    save("paw_button_top", small_top, center=center)


# ---------------------------------------------------------------- fundos

FIELDS = {
    "field_aula": {"source": "fundo_aula.png", "band": 250, "lines": {
        "mat_center": (576, 1162), "mat_top": (576, 1090), "mat_bottom": (576, 1234),
        "fence_base": (576, 925), "hedge_top": (576, 2400)}},
    "field_show": {"source": "fundo_show.png", "band": 170, "soft": (560, 2120), "lines": {
        "mat_center": (577, 1248), "mat_top": (577, 1212), "mat_bottom": (577, 1286),
        "stage_front": (576, 1340), "steps_bottom": (576, 1428), "fence_base": (576, 815)}},
}
LAMPS = [(61, 257), (186, 303), (305, 332), (434, 351), (573, 356), (716, 344), (848, 317), (979, 275),
         (1118, 209)]


def fields() -> dict:
    out = {}
    for name, spec in FIELDS.items():
        img = Image.open(SRC / spec["source"]).convert("RGB")
        w, h = img.size
        if "soft" in spec:   # o que esta longe (e a moita da frente) sai de foco: quem aparece e o palco
            far, near = spec["soft"]
            mask = Image.new("L", (1, h))
            mask.putdata([int(255 * max(min(1.0, max(0.0, (far - y) / 160.0)), min(1.0, max(0.0, (y - near) / 200.0))))
                          for y in range(h)])
            img = Image.composite(img.filter(ImageFilter.GaussianBlur(7)), img, mask.resize((w, h)))
        img.save(OUT / f"{name}.webp", quality=90, method=6)
        # continuação para cima (telas mais altas): a faixa do topo espelhada, sumindo na cor do céu
        ext_h, band = 640, spec["band"]
        sky = img.crop((w // 2 - 140, 0, w // 2 + 140, 24)).resize((1, 1), Image.BOX).getpixel((0, 0))
        strip = img.crop((0, 0, w, band)).transpose(Image.FLIP_TOP_BOTTOM)
        ramp = Image.new("L", (1, band))
        ramp.putdata([int(255 * max(0.0, min(1.0, 1.0 - (y - 30) / (band - 30.0)))) for y in range(band)])
        mirror = Image.new("RGB", (w, ext_h), sky)
        mirror.paste(Image.composite(Image.new("RGB", strip.size, sky), strip, ramp.resize(strip.size)),
                     (0, ext_h - band))
        mirror.save(OUT / f"{name}_top.webp", quality=90, method=6)
        entry = {"file": f"{name}.webp", "size": [w, h], "px_per_unit": 3.2, "top": f"{name}_top.webp",
                 "top_size": [w, ext_h], "top_color": "#%02x%02x%02x" % sky,
                 "lines": {k: round(v[1] / h, 4) for k, v in spec["lines"].items()},
                 "mat_center": [round(spec["lines"]["mat_center"][0] / w, 4),
                                round(spec["lines"]["mat_center"][1] / h, 4)]}
        if name == "field_show":
            entry["lamps"] = [[round(x / w, 4), round(y / h, 4)] for x, y in LAMPS]
        out[name] = entry
    return out


SHARED = {
    "butterfly": ["res://assets/sprites/ui/yard/ball/butterfly_%d.png" % i for i in range(2)],
    "hen_walk": ["res://assets/sprites/ui/yard/ball/hen_walk_%d.png" % i for i in range(6)],
    "hen_scare": ["res://assets/sprites/ui/yard/ball/hen_scare_%d.png" % i for i in range(2)],
    "hen_flee": ["res://assets/sprites/ui/yard/ball/hen_flee_%d.png" % i for i in range(2)],
    "hen_sit": ["res://assets/sprites/ui/yard/ball/hen_sit_%d.png" % i for i in range(2)],
    "squirrel_cheer": ["res://assets/sprites/ui/yard/rain/squirrel_cheer.png"],
    "squirrel_wave": ["res://assets/sprites/ui/yard/rain/squirrel_wave.png"],
    "cat_watch": ["res://assets/sprites/ui/yard/ball/cat_run_1.png"],
    "treat_bone": ["res://assets/sprites/ui/yard/rain/treat_bone.png"],
}


# ---------------------------------------------------------------- conferência

GREEN = (96, 160, 88, 255)
SEQS = ["sit", "paw", "down", "talk", "roll", "spin", "jump"]


def load(name: str) -> Image.Image:
    return Image.open(OUT / f"{images[name].get('file', name)}.png").convert("RGBA")


BOARD, FOOT = (560, 680), (280, 660)


def framed(name: str) -> Image.Image:
    """O quadro numa tela comum, com os pés sempre no mesmo ponto."""
    out = Image.new("RGBA", BOARD, (0, 0, 0, 0))
    foot = images[name]["foot"]
    out.paste(load(name), (FOOT[0] - foot[0], FOOT[1] - foot[1]))
    return out


def wearing(name: str, hat: str, ppu: float) -> Image.Image:
    """O quadro na tela comum, com o chapéu preso pela âncora."""
    out, info = framed(name), images[name]
    if hat == "bandana":
        layer = images[f"neck_{name}"]
        out.alpha_composite(load(f"neck_{name}"), (FOOT[0] - layer["at"][0], FOOT[1] - layer["at"][1]))
        return out
    a = info["hat"]
    if a["hide"]:
        return out
    h, hi = load(f"hat_{hat}"), images[f"hat_{hat}"]
    scale = hi["width_u"] * ppu * a["scale"] / (h.width - 2 * M)
    h = pa.resize(h, scale)
    bx, by = hi["base"][0] * scale, hi["base"][1] * scale
    side = int(max(h.size) * 3)
    layer = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    layer.alpha_composite(h, (round(side / 2 - bx), round(side / 2 - by)))
    layer = layer.rotate(-a["angle"], Image.BICUBIC, center=(side / 2, side / 2))
    x = a["x"] + FOOT[0] - info["foot"][0] - side // 2
    y = a["y"] + FOOT[1] - info["foot"][1] - side // 2
    full = Image.new("RGBA", BOARD, (0, 0, 0, 0))
    full.paste(layer, (x, y))
    out.alpha_composite(full)
    return out


def board(file: str, tiles: list, cols: int, tw: int) -> None:
    th = round(tw * tiles[0][1].height / tiles[0][1].width)
    rows = (len(tiles) + cols - 1) // cols
    out = Image.new("RGBA", (cols * tw, rows * th), GREEN)
    d = ImageDraw.Draw(out)
    for i, (name, img) in enumerate(tiles):
        x, y = (i % cols) * tw, (i // cols) * th
        out.alpha_composite(img.resize((tw, round(tw * img.height / img.width)), Image.LANCZOS), (x, y))
        d.text((x + 4, y + 4), name, fill=(255, 255, 255, 255))
    out.save(CHECK / file)


def lossy_imports() -> None:
    """Quadros do Tiro e da plateia: WebP 0,9 no pacote (peças e chapéus seguem sem perda)."""
    frames = [n for n, e in images.items() if ("foot" in e) and "file" not in e]
    for name in frames:
        path = OUT / f"{name}.png.import"
        if not path.exists():
            continue
        text = path.read_text(encoding="utf-8")
        new = text.replace("compress/mode=0", "compress/mode=1").replace(
            "compress/lossy_quality=0.7", "compress/lossy_quality=0.9").replace(
            "mipmaps/generate=false", "mipmaps/generate=true")
        if new != text:
            path.write_text(new, encoding="utf-8", newline="\n")


def write_meta(ppu: float, field: dict) -> None:
    drop_dog("trick", images, OUT)   # as poses dele são do conjunto único
    lines = ['{',
             '  "_": "Gerado por tools/truques_art.py. Pixels de cada imagem; `file` = arquivo a usar (sem ele, o próprio nome). Tiro: foot = pés (chão; no pulo os '
             'quadros no ar ficam acima), hat.angle em graus, positivo = sentido horário na tela.",',
             f'  "px_per_unit": {ppu:.3f},',
             '  "dir": "res://assets/sprites/ui/trick/play/",',
             '  "images": {']
    keys = sorted(images)
    lines += [f'    "{k}": {json.dumps(images[k])}{"," if k != keys[-1] else ""}' for k in keys]
    lines.append('  },')
    lines.append('  "fields": ' + json.dumps(field) + ',')
    lines.append('  "shared": ' + json.dumps(SHARED))
    lines.append('}')
    META.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def only_fields() -> None:
    """`--fundos`: refaz só os fundos e as medidas deles. O Tiro hoje mora em `dogs/` (tiro_jogo_art.py), e a rodada
    inteira recriaria aqui os desenhos antigos dele."""
    lines = META.read_text(encoding="utf-8").split("\n")
    at = next(i for i, line in enumerate(lines) if line.startswith('  "fields": '))
    lines[at] = '  "fields": ' + json.dumps(fields()) + ','
    META.write_text("\n".join(lines), encoding="utf-8", newline="\n")


def main() -> None:
    if "--fundos" in sys.argv:
        only_fields()
        return
    OUT.mkdir(parents=True, exist_ok=True)
    ppu = tiro()
    audience()
    pieces(ppu)
    bandana()
    quick()
    field = fields()
    write_meta(ppu, field)
    lossy_imports()
    for paths in SHARED.values():
        for p in paths:
            assert (ROOT / "game" / p.replace("res://", "")).exists(), p
    total = sum(p.stat().st_size for p in OUT.iterdir() if p.suffix in (".png", ".webp"))
    print(f"ppu {ppu:.3f}  imagens {len(images)}  {total / 1048576:.1f} MB")
    for k in ("sit_0", "bloblo_0", "lais_0", "disc", "paw_button_top", "spark", "flower"):
        print(k, images[k]["size"], images[k].get("foot"))


if __name__ == "__main__":
    main()
