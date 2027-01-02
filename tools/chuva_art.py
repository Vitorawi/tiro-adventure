# Arte da Chuva de petiscos v3 "A torre do Tiro" (docs/plans/chuva/01_JOGO.md). Só Pillow.
# Fontes: tools/art/chuva_v3/fonte/  ->  game/assets/sprites/ui/yard/rain/
# e game/data/yard_rain_art.json (tamanhos e âncoras em pixels de cada imagem; 3 px = 1 u, campo: 3,2).
# Rodar: py -X utf8 tools/chuva_art.py
# Depois: Godot --headless --path game --import, mipmaps/generate=true nos .import novos, --import de novo.
import json
import sys

sys.dont_write_bytecode = True

from PIL import Image, ImageChops, ImageDraw, ImageFilter

import passeio_art as pa          # só as funções; nada é gravado por importar
from tiro_cena import drop_dog

ROOT = pa.ROOT
SRC = ROOT / "tools" / "art" / "chuva_v3" / "fonte"
OUT = ROOT / "game" / "assets" / "sprites" / "ui" / "yard" / "rain"
META = ROOT / "game" / "data" / "yard_rain_art.json"
K = 3
M = 2                             # margem transparente
meta: dict = {}


# ---------------------------------------------------------------- base

def sheet(name: str) -> Image.Image:
    """As folhas vêm com um brilho quase invisível em volta e o miolo em alfa ~250: limpa e fecha."""
    img = Image.open(SRC / name).convert("RGBA")
    img.putalpha(img.getchannel("A").point(lambda v: max(0, min(255, round((v - 40) * 255 / (236 - 40))))))
    return img


def parts_of(img: Image.Image, min_area: int = 40) -> list:
    alpha = img.getchannel("A")
    return [c for c in pa.components(alpha.point(lambda v: 255 if v > 0 else 0)) if c["area"] >= min_area]


def only(img: Image.Image, comps: list) -> Image.Image:
    """A folha inteira só com esses componentes (mesmas coordenadas da fonte)."""
    out = img.copy()
    out.putalpha(ImageChops.multiply(img.getchannel("A"), pa.paint(img.size, comps)))
    return out


def in_box(comps: list, box, min_area: int = 40) -> list:
    x0, y0, x1, y1 = box
    return [c for c in comps if x0 <= c["cx"] < x1 and y0 <= c["cy"] < y1 and c["area"] >= min_area]


def bounds(img: Image.Image):
    return img.getchannel("A").point(lambda v: 255 if v > 6 else 0).getbbox()


class Part:
    """Peça recortada e reduzida; `at` leva um ponto da fonte para os pixels da peça."""

    def __init__(self, img: Image.Image, scale: float):
        self.box = bounds(img)
        self.img = pa.resize(img.crop(self.box), scale)
        self.sx = self.img.width / (self.box[2] - self.box[0])
        self.sy = self.img.height / (self.box[3] - self.box[1])

    def at(self, x: float, y: float):
        return ((x - self.box[0]) * self.sx, (y - self.box[1]) * self.sy)


def pad(img: Image.Image) -> Image.Image:
    out = Image.new("RGBA", (img.width + M * 2, img.height + M * 2), (0, 0, 0, 0))
    out.paste(img, (M, M))
    return out


def shift(v):
    return (v[0] + M, v[1] + M) if isinstance(v, (tuple, list)) else v


def record(name: str, size, anchors: dict) -> None:
    entry = {"size": list(size)}
    for key, value in anchors.items():
        if isinstance(value, (tuple, list)):
            entry[key] = [round(v) for v in value]
        else:
            entry[key] = round(value) if isinstance(value, float) else value
    meta[name] = entry


def write_png(name: str, img: Image.Image) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    img.convert("RGBa").convert("RGBA").save(OUT / f"{name}.png", optimize=True)


def save(name: str, img: Image.Image, **anchors) -> None:
    """Grava com M px em volta; as âncoras entram em pixels da imagem SEM a margem."""
    img = pad(img)
    write_png(name, img)
    record(name, img.size, {k: shift(v) for k, v in anchors.items()})


def middle(img):
    return (img.width / 2, img.height / 2)


def pack(frames: list) -> None:
    """Uma tela só por conjunto: a âncora principal cai sempre no mesmo pixel."""
    size, _pivot, canvases = pa.place_all(frames, M)
    for f, (canvas, off) in zip(frames, canvases):
        write_png(f["name"], canvas)
        record(f["name"], size, {k: (v[0] + off[0], v[1] + off[1]) for k, v in f["points"].items()})


def frame(name: str, part: Part, pivot, **points) -> dict:
    """pivot e pontos em coordenadas da fonte."""
    anchor = part.at(*pivot)
    anchor = (round(anchor[0]), round(anchor[1]))
    return {"name": name, "img": part.img, "anchor": anchor,
            "points": {k: part.at(*v) for k, v in points.items()}}


# ---------------------------------------------------------------- fundo e galho

FENCE_BASE_PX = 1440              # base da cerca e dos arbustos na fonte


def field() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    img = Image.open(SRC / "fundo.png").convert("RGB")
    w, h = img.size
    # quatro faixas: uma imagem inteira de 1152x2560 trava um quadro inteiro na Web ao carregar
    for i in range(4):
        img.crop((0, 640 * i, w, 640 * (i + 1))).save(OUT / f"field_{i}.webp", quality=90, method=6)
        record(f"field_{i}", (w, 640), {"bottom": (w / 2, 640)})
        meta[f"field_{i}"].update(file=f"field_{i}.webp")
    # continuação para cima (telas mais altas): a faixa do topo espelhada, sumindo na cor do céu
    ext_h, band = 640, 250
    sky = img.crop((w // 2 - 140, 0, w // 2 + 140, 24)).resize((1, 1), Image.BOX).getpixel((0, 0))
    strip = img.crop((0, 0, w, band)).transpose(Image.FLIP_TOP_BOTTOM)
    ramp = Image.new("L", (1, band))
    ramp.putdata([int(255 * max(0.0, min(1.0, 1.0 - (y - 40) / (band - 40.0)))) for y in range(band)])
    mirror = Image.new("RGB", (w, ext_h), sky)
    mirror.paste(Image.composite(Image.new("RGB", strip.size, sky), strip, ramp.resize(strip.size)), (0, ext_h - band))
    mirror.save(OUT / "field_top.webp", quality=90, method=6)
    hexa = "#%02x%02x%02x" % sky
    record("field", img.size, {"bottom": (w / 2, h), "fence_base": (w / 2, FENCE_BASE_PX)})
    meta["field"].update(strips=4, px_per_unit=3.2, top_color=hexa, extend="field_top",
                         fence_y_780=round(780 - (h - FENCE_BASE_PX) / 3.2))
    record("field_top", (w, ext_h), {"bottom": (w / 2, ext_h)})
    meta["field_top"].update(file="field_top.webp", px_per_unit=3.2, top_color=hexa)


def bark_top(img: Image.Image) -> list:
    """Topo da madeira em cada coluna (px), ignorando as folhas pela cor marrom."""
    w, h = img.size
    px = img.load()
    tops = []
    for x in range(w):
        start, run, found = None, 0, None
        for y in range(h):
            r, g, b, a = px[x, y]
            brown = a > 200 and r > g * 1.18 and g >= b * 0.9 and r > 45
            if brown:
                if start is None:
                    start = y
                run += 1
                if run >= 26:
                    found = start
                    break
            else:
                # veios claros e o contorno não quebram a corrida
                if start is not None and a > 200 and r >= g:
                    continue
                start, run = None, 0
        tops.append(found)
    return tops


def branch() -> None:
    img = sheet("galho.png")
    scale = 372 * K / img.width
    small = pa.resize(img.crop((0, bounds(img)[1], img.width, bounds(img)[3])), scale)
    tops = bark_top(small)
    center = small.width / 2
    xs = list(range(-150, 151, 12))
    raw = []
    for u in xs:
        c = round(center + u * K)
        vals = sorted(t for t in tops[max(0, c - 14):c + 15] if t is not None)
        raw.append(vals[len(vals) // 2] if vals else None)
    # onde as folhas tampam a madeira: os pontos abaixo cobrem o buraco pelas vizinhas
    for i, v in enumerate(raw):
        near = [t for t in raw[max(0, i - 2):i + 3] if t is not None]
        med = sorted(near)[len(near) // 2]
        if v is None or abs(v - med) > 16:
            raw[i] = med
    # na ponta direita as folhas tampam a madeira: medido na própria imagem (u -> px)
    for u, y in ((126, 190), (138, 179), (150, 168)):
        raw[xs.index(u)] = y
    smooth = []
    for i in range(len(raw)):
        a, b, c = raw[max(0, i - 1)], raw[i], raw[min(len(raw) - 1, i + 1)]
        smooth.append(round((a + 2 * b + c) / 4 / K, 1))
    write_png("branch", small)
    record("branch", small.size, {"top": (small.width / 2, 0)})
    meta["branch"].update(line=smooth, line_x0=-150, line_step=12)


# ---------------------------------------------------------------- Tiro

CELL = 512
TIRO_NAMES = [f"tiro_run_{i}" for i in range(8)] + \
    ["tiro_idle_0", "tiro_idle_1", "tiro_open", "tiro_turn", "tiro_pour", "tiro_ouch", "tiro_dizzy", "tiro_joy"]
TIRO_STAND_SRC = 376.0            # cabeça -> chão em pé, na fonte
RUN_HEAD = (362, 100)             # alto do crânio no quadro 0
RUN_MOUTH = (400, 249)
RUN_FACE = (290, 150, 460, 290)
# quadros de frente: x do crânio e a boca (fonte)
FRONT = {8: (300, (300, 1247)), 9: (791, (791, 1247)), 10: (1275, (1275, 1254)), 12: (398, (341, 1790)),
         13: (808, (808, 1728)), 14: (1285, (1285, 1740)), 15: (1810, (1809, 1718))}


def cells(img: Image.Image, cols: int, rows: int) -> list:
    parts = pa.cut_parts(img, pa.grid(*img.size, cols, rows), 400)
    out = []
    for i, p in enumerate(parts):
        full = Image.new("RGBA", img.size, (0, 0, 0, 0))
        full.paste(p["img"], p["origin"])
        out.append(full)
    return out


def cell_crop(img: Image.Image, i: int, cols: int) -> Image.Image:
    x, y = (i % cols) * CELL, (i // cols) * CELL
    return img.crop((x, y, x + CELL, y + CELL))


def top_at(img: Image.Image, x: float, half: int = 22) -> int:
    a = img.getchannel("A").crop((round(x) - half, 0, round(x) + half, img.height))
    return a.point(lambda v: 255 if v > 128 else 0).getbbox()[1]


def body_x(img: Image.Image) -> float:
    b = bounds(img)
    low = img.getchannel("A").crop((0, round(b[1] + (b[3] - b[1]) * 0.6), img.width, b[3]))
    row = low.resize((img.width, 1), Image.BOX).tobytes()
    return sum(i * v for i, v in enumerate(row)) / sum(row) + 0.5


def stretch_legs(img: Image.Image, cut: int, ground: int) -> Image.Image:
    """Abaixo da barriga, estica (ou encolhe) as pernas até a pata mais baixa pousar em `ground`."""
    bottom = bounds(img)[3]
    if abs(bottom - ground) < 1:
        return img
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste(img.crop((0, 0, img.width, cut)), (0, 0))
    legs = img.crop((0, cut, img.width, bottom)).convert("RGBa")
    legs = legs.resize((img.width, ground - cut), Image.LANCZOS).convert("RGBA")
    out.paste(legs, (0, cut))
    return out


def tiro() -> None:
    src = sheet("tiro.png")
    frames = cells(src, 4, 4)
    scale = 92 * K / TIRO_STAND_SRC
    face_ref = cell_crop(frames[0], 0, 4)
    offs = {}
    for i in list(range(8)) + [11]:
        dx, dy = (0, 0) if i == 0 else pa.match_offset(face_ref, cell_crop(frames[i], i, 4), RUN_FACE)
        offs[i] = (dx + (i % 4) * CELL, dy + (i // 4) * CELL)
    heads = {}
    for i, (dx, dy) in offs.items():
        x = RUN_HEAD[0] + dx
        heads[i] = (x, top_at(frames[i], x))
    ground_row = [max(bounds(frames[r * 4 + c])[3] for c in range(4)) for r in range(4)]
    run_h = sorted(ground_row[i // 4] - heads[i][1] for i in range(8))
    run_h = (run_h[3] + run_h[4]) // 2
    out = []
    for i, name in enumerate(TIRO_NAMES):
        img = frames[i]
        if i < 8:
            head = heads[i]
            ground = head[1] + run_h
            img = stretch_legs(img, head[1] + round(run_h * 0.70), ground)
            mouth = (RUN_MOUTH[0] + offs[i][0], RUN_MOUTH[1] + offs[i][1])
        elif i == 11:
            head = heads[i]
            ground = ground_row[2]
            mouth = (RUN_MOUTH[0] + offs[i][0], RUN_MOUTH[1] + offs[i][1])
        else:
            x, mouth = FRONT[i]
            head = (x, top_at(img, x))
            ground = ground_row[i // 4]
        part = Part(img, scale)
        out.append(frame(name, part, (head[0], ground), head=head, foot=(head[0], ground),
                         mouth=mouth, body=(body_x(img), ground)))
    pack(out)


# ---------------------------------------------------------------- esquilo

SQUIRREL_NAMES = ["squirrel_ready", "squirrel_drop", "squirrel_laugh", "squirrel_wave", "squirrel_scared",
                  "squirrel_cheer"]
SQ_SCALE = 62 * K / 394.0         # em pé, sem braços: 62 u
SQ_RUN_RATIO = 1.085              # a folha da corrida foi desenhada menor (olhos/focinho)
# corrida (esquilo_corrida.png, 4x2, já na ordem do ciclo): pupila esquerda em cada quadro (x da célula)
SQ_RUN_EYE = [355, 355, 356, 357, 356, 355, 355, 357]
SQ_RUN_FOOT_DX = -34              # da pupila ao meio do corpo
SQ_RUN_HANDS = (25, -333)         # do `foot` ao meio das mãos: igual nos 8 (a coisa carregada não treme)
# quadros parados: x do meio do corpo e meio das mãos (fonte)
SQ_STILL = {6: (1297, (1297, 596)), 7: (1788, (1827, 898)), 8: (302, (290, 1292)), 9: (810, (930, 1140)),
            10: (1285, (1292, 1200)), 11: (1822, (1832, 1122))}


def squirrel() -> None:
    run_src = sheet("esquilo_corrida.png")
    runs = cells(run_src, 4, 2)
    ground_row = [max(bounds(runs[r * 4 + c])[3] for c in range(4)) for r in range(2)]
    out = []
    for i, img in enumerate(runs):
        foot = ((i % 4) * CELL + SQ_RUN_EYE[i] + SQ_RUN_FOOT_DX, ground_row[i // 4])
        hands = (foot[0] + SQ_RUN_HANDS[0], foot[1] + SQ_RUN_HANDS[1])
        out.append(frame(f"squirrel_run_{i}", Part(img, SQ_SCALE * SQ_RUN_RATIO), foot, foot=foot, hands=hands))
    src = sheet("esquilo.png")
    frames = cells(src, 4, 3)      # os riscos do susto ficam abaixo da área mínima e somem
    ground_row = [max(bounds(frames[r * 4 + c])[3] for c in range(4)) for r in range(3)]
    for i, name in enumerate(SQUIRREL_NAMES, start=6):
        x, hands = SQ_STILL[i]
        foot = (x, ground_row[i // 4])
        out.append(frame(name, Part(frames[i], SQ_SCALE), foot, foot=foot, hands=hands))
    pack(out)
    for i in range(1, len(runs)):  # o arredondamento não pode tremer 1 px
        meta[f"squirrel_run_{i}"]["hands"] = list(meta["squirrel_run_0"]["hands"])


# ---------------------------------------------------------------- gralha, abelha, ajudas e folhas

MAGPIE_EYE = {"magpie_fly_0": (462, 325), "magpie_fly_1": (958, 326), "magpie_fly_2": (1452, 328),
              "magpie_fly_3": (1966, 326), "magpie_dive": (462, 870), "magpie_laugh": (857, 720),
              "magpie_shock": (1328, 720)}
MAGPIE_BEAK = {"magpie_fly_0": (528, 342), "magpie_fly_1": (1022, 342), "magpie_fly_2": (1518, 346),
               "magpie_fly_3": (2030, 346), "magpie_dive": (530, 912), "magpie_laugh": (936, 726),
               "magpie_shock": (1392, 718)}
MAGPIE_FEET = {"magpie_dive": (182, 858), "magpie_laugh": (822, 945), "magpie_shock": (1334, 955)}
FLY_FEET = (-165, 165)            # das garras ao olho: o mesmo nos quatro quadros (a bota não treme)


def one(comps, src, box):
    return only(src, in_box(comps, box, 2000))


def air() -> None:
    src = sheet("ar.png")
    comps = parts_of(src)
    boxes = {"magpie_fly_0": (0, 0, 540, 560), "magpie_fly_1": (540, 0, 1045, 560),
             "magpie_fly_2": (1045, 0, 1545, 560), "magpie_fly_3": (1545, 0, 2048, 560),
             "magpie_dive": (0, 560, 570, 1040), "magpie_laugh": (570, 560, 1030, 1040),
             "magpie_shock": (1030, 560, 1590, 1040)}
    scale = 62 * K / 500.0
    out = []
    for name, box in boxes.items():
        img = only(src, in_box(comps, box, 800))
        eye = MAGPIE_EYE[name]
        feet = MAGPIE_FEET.get(name, (eye[0] + FLY_FEET[0], eye[1] + FLY_FEET[1]))
        out.append(frame(name, Part(img, scale), eye, eye=eye, feet=feet, beak=MAGPIE_BEAK[name]))
    pack(out)

    bees = {"bee_0": ((1560, 560, 2048, 1040), (1911, 824)), "bee_1": ((0, 1060, 520, 1536), (340, 1264))}
    out = []
    for name, (box, eye) in bees.items():
        img = one(comps, src, box)
        part = Part(img, 34 * K / 344.0)
        b = part.box
        out.append(frame(name, part, eye, eye=eye, center=((b[0] + b[2]) / 2, (b[1] + b[3]) / 2)))
    pack(out)

    magnet = only(src, [max(in_box(comps, (540, 1060, 1000, 1536), 2000), key=lambda c: c["area"])])
    box = bounds(magnet)
    part = Part(magnet, 32 * K / max(box[2] - box[0], box[3] - box[1]))
    save("magnet", part.img, center=middle(part.img))

    umbrella = one(comps, src, (1000, 1030, 1550, 1536))
    box = bounds(umbrella)
    part = Part(umbrella, 96 * K / (box[2] - box[0]))
    mid = (box[0] + box[2]) / 2
    save("umbrella", part.img, center=middle(part.img), canopy=part.at(mid, box[1] + 200), handle=part.at(1308, 1425))

    leaves = sorted(in_box(comps, (1550, 1060, 2048, 1536)), key=lambda c: -c["area"])[:3]
    leaves.sort(key=lambda c: c["cy"])
    for i, (c, units) in enumerate(zip(leaves, (16, 12, 14))):
        img = only(src, [c])
        box = bounds(img)
        part = Part(img, units * K / max(box[2] - box[0], box[3] - box[1]))
        save(f"leaf_{i}", part.img, center=middle(part.img))


# ---------------------------------------------------------------- cestos

# nome: (boca externa: esquerda, direita), (abertura: cx, cy, rx, ry), tudo na fonte
BASKETS = {
    "wicker": ((59, 455), (259, 232, 158, 27)),
    "straw": ((552, 996), (772, 231, 160, 38)),
    "pan": ((1115, 1466), (1291, 211, 164, 35)),
    "bucket": ((1629, 1961), (1794, 187, 148, 37)),
    "flower": ((61, 456), (259, 667, 174, 36)),
    "drum": ((579, 961), (770, 673, 168, 38)),
    "crown": ((1095, 1455), (1275, 700, 170, 40)),
    "galaxy": ((1594, 1980), (1785, 678, 177, 37)),
}
CROWN_EDGE = [(80, 290), (170, 330), (182, 440), (218, 540), (268, 572), (300, 505), (290, 420), (335, 330),
              (380, 312), (440, 335), (472, 410), (440, 505), (485, 585), (560, 642), (640, 642), (715, 595),
              (765, 530), (822, 508), (880, 530), (960, 610), (1055, 648), (1145, 622), (1228, 520), (1195, 415),
              (1225, 335), (1280, 310), (1345, 335), (1372, 415), (1340, 510), (1395, 570), (1442, 545),
              (1490, 440), (1475, 330), (1530, 300)]   # x4, origem (1070, 590)


def front_mask(name: str, size, opening) -> Image.Image:
    """Branco = parte da frente: da borda da frente da abertura para baixo (4x, para sair lisa)."""
    w, h = size
    cx, cy, rx, ry = opening
    if name == "crown":
        edge = [(1070 + x / 4, 590 + y / 4) for x, y in CROWN_EDGE]
        edge = [(edge[0][0] - 40, edge[0][1])] + edge + [(edge[-1][0] + 40, edge[-1][1])]
    else:
        edge = [(0, cy)]
        for i in range(61):
            t = -1 + i / 30.0
            edge.append((cx + rx * t, cy + ry * max(0.0, 1 - t * t) ** 0.5))
        edge.append((w, cy))
    poly = edge + [(edge[-1][0], h), (edge[0][0], h)]
    f = 4
    crop_x, crop_y = max(0, int(cx - 300)), max(0, int(cy - 200))
    tile = Image.new("L", (600 * f, 520 * f), 0)
    ImageDraw.Draw(tile).polygon([((x - crop_x) * f, (y - crop_y) * f) for x, y in poly], fill=255)
    mask = Image.new("L", size, 0)
    mask.paste(tile.resize((600, 520), Image.LANCZOS), (crop_x, crop_y))
    return mask


def baskets() -> None:
    src = sheet("cestos.png")
    frames = cells(src, 4, 2)
    for (name, (outer, opening)), img in zip(BASKETS.items(), frames):
        scale = 52 * K / (outer[1] - outer[0])
        part = Part(img, scale)
        box = part.box
        cx, cy = opening[0], opening[1]
        anchors = {"bottom": part.at(cx, box[3] - 3), "mouth": part.at(cx, cy),
                   "mouth_rx": opening[2] * part.sx, "mouth_ry": opening[3] * part.sy}
        front = img.copy()
        front.putalpha(ImageChops.multiply(img.getchannel("A"), front_mask(name, img.size, opening)))
        small = pa.resize(front.crop(box), scale)
        save(f"basket_{name}", part.img, **anchors)
        save(f"basket_{name}_front", small, **anchors)


# ---------------------------------------------------------------- pote, carrinho e coisas

def fill_outside(passable: Image.Image) -> Image.Image:
    """Branco = tudo o que se alcança a partir da borda andando só por `passable` (L 0/255)."""
    big = Image.new("L", (passable.width + 2, passable.height + 2), 255)
    big.paste(passable, (1, 1))
    ImageDraw.floodfill(big, (0, 0), 128)
    return big.point(lambda v: 255 if v == 128 else 0).crop((1, 1, passable.width + 1, passable.height + 1))


def strip_glow(img: Image.Image) -> Image.Image:
    """Tira o brilho creme de fora: fica o que está dentro do contorno escuro."""
    r, g, b, a = img.split()
    light = ImageChops.multiply(r.point(lambda v: 255 if v > 165 else 0), g.point(lambda v: 255 if v > 125 else 0))
    passable = ImageChops.lighter(light, a.point(lambda v: 255 if v < 200 else 0))
    solid = ImageChops.invert(fill_outside(passable))
    solid = solid.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MaxFilter(5))   # tira farpas
    comps = pa.components(solid)
    main = max(comps, key=lambda c: c["area"])
    solid = pa.paint(img.size, [main]).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    out = img.copy()
    out.putalpha(ImageChops.multiply(solid, a.point(lambda v: 255 if v > 200 else v)))
    return out


def rim(img: Image.Image, width: float = 1.5, color=(255, 243, 212)) -> Image.Image:
    """Contorno claro fino e liso por fora."""
    f = 4
    base = Image.new("RGBA", (img.width + 6, img.height + 6), (0, 0, 0, 0))
    base.paste(img, (3, 3))
    a = base.getchannel("A").resize((base.width * f, base.height * f), Image.BICUBIC)
    a = a.point(lambda v: 255 if v > 127 else 0)
    r = round(width * f)
    grown = a.filter(ImageFilter.GaussianBlur(r * 0.6)).point(lambda v: 255 if v > 12 else 0)
    grown = ImageChops.lighter(a.filter(ImageFilter.MaxFilter(3)), ImageChops.multiply(grown, a.filter(ImageFilter.MaxFilter(2 * r + 1))))
    under = Image.new("RGBA", base.size, color + (0,))
    under.putalpha(grown.resize(base.size, Image.LANCZOS))
    under.alpha_composite(base)
    return under.crop(bounds(under))


def things() -> None:
    src = sheet("pecas.png")
    boxes = {"treat_bone": (0, 660, 520, 1070), "treat_apple": (520, 660, 1030, 1070),
             "treat_carrot": (1030, 660, 1560, 1070), "treat_cheese": (1560, 660, 2048, 1070),
             "treat_strawberry": (0, 1075, 500, 1536), "treat_gold": (500, 1075, 1030, 1536),
             "bad_pinecone": (1030, 1075, 1530, 1536), "bad_boot": (1530, 1075, 2048, 1536)}
    parts = dict(zip(boxes, pa.cut_parts(src, list(boxes.values()), 400)))
    for name, p in parts.items():
        clean = strip_glow(padded(p["img"], 8))
        clean = clean.crop(bounds(clean))
        units = 34 if name.startswith("bad_") else 30
        img = rim(pa.resize(clean, (units * K - 3) / max(clean.size)))
        save(name, img, center=middle(img))


def padded(img: Image.Image, n: int) -> Image.Image:
    out = Image.new("RGBA", (img.width + n * 2, img.height + n * 2), (0, 0, 0, 0))
    out.paste(img, (n, n))
    return out


def jar_and_wagon() -> None:
    src = sheet("pecas.png")
    comps = parts_of(src)
    jar = only(src, in_box(comps, (0, 100, 525, 640), 2000))
    box = bounds(jar)
    part = Part(jar, 86 * K / (box[3] - box[1]))
    anchors = {"mouth": part.at(276, 164), "bottom": part.at(276, box[3] - 4)}
    x0, y0 = part.at(98, 262)
    x1, y1 = part.at(455, 556)
    save("jar", part.img, **anchors)
    meta["jar"]["inside"] = [round(x0) + M, round(y0) + M, round(x1 - x0), round(y1 - y0)]
    save("jar_front", jar_glass(part), **anchors)
    meta["jar_front"]["inside"] = meta["jar"]["inside"]

    wagon = only(src, in_box(comps, (525, 200, 1200, 640), 2000))
    box = bounds(wagon)
    scale = 118 * K / (box[2] - box[0])
    part = Part(wagon, scale)
    wheel_r = 13 * K
    axle_y = 552
    anchors = {"axle_l": part.at(645, axle_y), "axle_r": part.at(1035, axle_y), "seat": part.at(815, 446)}
    anchors["ground"] = (part.img.width / 2, anchors["axle_l"][1] + wheel_r)
    save("wagon", part.img, **anchors)
    mask = Image.new("L", wagon.size, 0)
    d = ImageDraw.Draw(mask)
    d.polygon([(520, 408), (1062, 408), (1150, 369), (1150, 640), (520, 640)], fill=255)
    d.polygon([(1068, 215), (1195, 215), (1195, 320), (1140, 320), (1092, 565), (1035, 565), (1035, 500), (1095, 295),
               (1068, 285)], fill=255)
    front = wagon.copy()
    front.putalpha(ImageChops.multiply(wagon.getchannel("A"), mask.filter(ImageFilter.GaussianBlur(0.7))))
    save("wagon_front", pa.resize(front.crop(box), scale), **anchors)

    wheel = only(src, in_box(comps, (1200, 200, 1590, 650), 2000))
    img = wheel.crop(bounds(wheel)).convert("RGBa").resize((26 * K, 26 * K), Image.LANCZOS).convert("RGBA")
    circle = Image.new("L", (26 * K * 4, 26 * K * 4), 0)
    ImageDraw.Draw(circle).ellipse((0, 0, circle.width - 1, circle.height - 1), fill=255)
    img.putalpha(ImageChops.multiply(img.getchannel("A"), circle.resize(img.size, Image.LANCZOS)))
    save("wheel", img, center=middle(img))

    label = only(src, in_box(comps, (1590, 260, 2048, 640), 2000))
    box = bounds(label)
    img = pa.resize(label.crop(box), 34 * K / (box[2] - box[0]))
    save("label", img, center=middle(img))


def jar_glass(part: Part) -> Image.Image:
    """Só a frente do vidro: tom bem leve, a borda, a boca e os brilhos."""
    img = part.img
    w, h = img.size
    a = img.getchannel("A")
    solid = a.point(lambda v: 255 if v > 128 else 0)
    inner = solid.filter(ImageFilter.MinFilter(15)).filter(ImageFilter.GaussianBlur(3))
    edge = ImageChops.invert(inner)                                   # faixa da borda
    r, g, b = img.convert("RGB").split()
    white = ImageChops.darker(ImageChops.darker(r, g), b).point(lambda v: max(0, min(170, (v - 243) * 22)))
    dark = img.convert("L").point(lambda v: max(0, min(200, (215 - v) * 4)))
    alpha = Image.new("L", img.size, 26)                              # tom do vidro
    alpha = ImageChops.lighter(alpha, white)
    alpha = ImageChops.lighter(alpha, dark)
    alpha = ImageChops.lighter(alpha, edge.point(lambda v: v * 235 // 255))
    neck = round(part.at(0, 245)[1])                                  # a boca e a rosca ficam na frente
    top = Image.new("L", img.size, 0)
    ImageDraw.Draw(top).rectangle((0, 0, w, neck), fill=165)
    alpha = ImageChops.lighter(alpha, top.filter(ImageFilter.GaussianBlur(2)))
    out = img.copy()
    out.putalpha(ImageChops.multiply(a, alpha))
    return out


# ---------------------------------------------------------------- efeitos feitos aqui

def star_shape(size: int, color, points: int = 4, pinch: float = 0.22) -> Image.Image:
    import math
    f = 4
    s = size * f
    img = Image.new("RGBA", (s, s), color + (0,))
    mask = Image.new("L", (s, s), 0)
    pts = []
    for i in range(points * 2):
        ang = -math.pi / 2 + i * math.pi / points
        r = s * 0.48 * (1.0 if i % 2 == 0 else pinch)
        pts.append((s / 2 + math.cos(ang) * r, s / 2 + math.sin(ang) * r))
    ImageDraw.Draw(mask).polygon(pts, fill=255)
    img.putalpha(mask)
    return img.resize((size, size), Image.LANCZOS)


def effects() -> None:
    n = 16 * K
    glow = Image.new("L", (n, n), 0)
    ImageDraw.Draw(glow).ellipse((n * 0.28, n * 0.28, n * 0.72, n * 0.72), fill=190)
    spark = Image.new("RGBA", (n, n), (255, 214, 90, 0))
    spark.putalpha(glow.filter(ImageFilter.GaussianBlur(n * 0.1)))
    spark.alpha_composite(star_shape(n, (255, 221, 96)))
    inner = star_shape(round(n * 0.62), (255, 253, 232))
    spark.alpha_composite(inner, ((n - inner.width) // 2, (n - inner.height) // 2))
    save("spark", spark, center=middle(spark))

    n = 6 * K
    big = Image.new("RGBA", (n * 4, n * 4), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    shape = [(0.1, 0.45), (0.3, 0.12), (0.7, 0.1), (0.92, 0.42), (0.8, 0.82), (0.42, 0.92), (0.14, 0.75)]
    d.polygon([(x * n * 4, y * n * 4) for x, y in shape], fill=(226, 160, 76, 255), outline=(140, 82, 32, 255), width=5)
    d.ellipse((n * 1.0, n * 0.8, n * 2.0, n * 1.6), fill=(248, 201, 122, 255))
    crumb = big.resize((n, n), Image.LANCZOS)
    save("crumb", crumb, center=middle(crumb))

    w, h = 64 * K, 18 * K
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).ellipse((8 * K, 4 * K, w - 8 * K, h - 4 * K), fill=105)
    shadow = Image.new("RGBA", (w, h), (52, 74, 16, 0))
    shadow.putalpha(mask.filter(ImageFilter.GaussianBlur(2.6 * K)))
    save("shadow", shadow, center=middle(shadow))


def write_meta() -> None:
    drop_dog("rain", meta, OUT)   # as poses dele são do conjunto único
    head = ('{\n  "_": "Gerado por tools/chuva_art.py. Pixels de cada imagem; px_per_unit 3 (field: 3.2). '
            'Tiro, esquilo, gralha e abelha olham para a direita; branch.line em u a partir do topo da imagem.",\n'
            '  "px_per_unit": 3,\n  "dir": "res://assets/sprites/ui/yard/rain/",\n  "images": {\n')
    body = ",\n".join(f"    {json.dumps(k)}: {json.dumps(meta[k], ensure_ascii=False)}" for k in sorted(meta))
    META.write_text(head + body + "\n  }\n}\n", encoding="utf-8", newline="\n")


def main() -> None:
    for step in (field, branch, tiro, squirrel, air, baskets, things, jar_and_wagon, effects):
        step()
        print(step.__name__, "ok", flush=True)
    write_meta()
    keep = {f"{n}.png" for n in meta} | {meta[n]["file"] for n in meta if "file" in meta[n]}
    for p in OUT.iterdir():
        if p.name.removesuffix(".import") not in keep:
            p.unlink()
    total = sum(p.stat().st_size for p in OUT.iterdir() if p.suffix in (".png", ".webp"))
    print(f"{len(meta)} imagens, {total / 1024 / 1024:.2f} MB")


if __name__ == "__main__":
    main()
