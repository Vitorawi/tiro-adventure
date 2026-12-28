"""Arte do Sítio novo: transforma a prévia aprovada (tools/art/sitio_opus/planta/) nos arquivos leves do jogo.

  NODE_PATH=$(npm root -g) node tools/art/sitio_opus/planta/exportar.js <dados>   (monta a prévia e grava tudo que há nela)
  python3 -I tools/sitio_art.py --dados <dados>      (esta arte + tools/art/sitio_opus/planta/sitio_pecas.json)
  python3 -I tools/build_farm.py                     (posições: rooms/farm.json e data/farm_life.json)
  godot --headless --path game --import

Medidas: 1 unidade da sala = 2 da prévia. As peças saem a 1,4 pixel por unidade da prévia (2,8 por unidade da sala), a
nitidez de um celular na abertura; o chão pintado é macio e sai a 0,75 pixel por unidade da sala, com as sombras de tudo que
fica parado já dentro dele. O capim e a terra de perto são duas texturas que se repetem (ver farm_ground.gdshader).
"""
from __future__ import annotations

import argparse
import json
import math
from collections import defaultdict
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game/assets/sprites/areas/farm/sitio"
DATA = ROOT / "tools/art/sitio_opus/planta/sitio_pecas.json"
GRASS = ROOT / "tools/art/sitio_opus/planta/sitio_capim.json"

U0, U1, V0, V1 = -1900, 2050, -1050, 1750  # o pedaço da prévia que vira a sala
ROOM = ((U1 - U0) // 2, (V1 - V0) // 2)
# O que se desenha passa da sala: o campo em volta, na mesma conta (esquerda, topo, direita, base, em unidades da sala).
# Dali para baixo quem aparece é a pintura do campo da frente (tools/sitio_vale_art.py).
FIELD = (-170, -90, 2150, 1390)
R2, FLAT, TALL = math.sqrt(0.5), 0.40825, 0.8165
PX = 1.4  # pixels por unidade da prévia
GROUND_PX = 0.66  # pixels do chão por unidade da sala
WATER_DROP = 8  # quanto a água fica abaixo da beirada, em unidades da sala (igual ao da FarmLand)
WATER_TILE = 160  # lado de cada pedaço de sombra na água, em pixels da pintura
STEP = 15  # altura do degrau em volta do sítio, em unidades da sala
SHADE = (0.29, 0.15, 0.13)
PAD = 4
ATLAS_W = 2048

# Quem só aparece depois. A ordem importa: vale o primeiro que servir. (dono, x de, x até, z de, z até, só estes desenhos)
OWNERS = [
    ("week_yard", -1100, -600, -330, 60, {"casinha", "argola", "tigela", "osso", "disco", "cone", "bolinha", "bolas"}),
    ("week_yard", -1100, -600, -700, 60, {"bolas"}),
    ("week_training", -1100, -600, -700, 0, None),
    ("chicken_coop", -520, 40, -1900, -1470, None),
    ("cow_barn", -1330, -640, -1960, -1470, None),
    ("workbench", -1660, -1200, -420, -100, None),
    ("dairy", -2080, -1661, -420, -100, None),
    ("mill", -2470, -2081, -420, -100, None),
    ("silo", 100, 300, 1330, 1580, {"silo", "fardo", "barril"}),
    ("warehouse", -400, -90, 1290, 1590, {"armazem", "barril", "sacos", "caixote_maca"}),
    ("greenhouse", 1000, 1290, -620, -480, {"estufa", "vasinhos"}),
    ("orchard", 880, 1200, -330, -180, {"macieira", "bananeira", "caixote_maca"}),
    ("week_cart", 960, 1400, -1450, -1250, None),
]
# Desenhos que o jogo monta como objeto da sala (toque, compra e balão): cada um vira um arquivo próprio.
OBJECTS = {"casa": "home", "banca": "market", "palco": "week_training", "casinha": "week_yard", "carroca": "week_cart",
           "bancada": "workbench", "queijaria": "dairy", "moinho": "mill", "galinheiro": "chicken_coop", "estabulo": "cow_barn",
           "silo": "silo", "armazem": "warehouse", "estufa": "greenhouse", "macieira": "orchard"}
# O que o jogo já desenha do jeito dele (canteiros, bichos do abrigo, vovó, Tiro) ou que é só da prévia.
SKIP_GROUPS = {"horta", "tiro"}
KEEP_FROM_BEDS = {"balde", "carrinho", "cesto", "correio", "espantalho", "poco"}
SKIP = {"vovo0", "placa_terreno", "p300", "moeda", "onda", "vaca0", "vaca0_solto", "pvaca0", "pvaca0_solto", "bezerro", "choca",
        "egg_white", "nest", "nest_front", "pintinho0", "pintinho1", ""}
# Vivos: não são peças paradas; quem os move é o FarmLife. Só o desenho vai para o atlas.
# O que o FarmWild e a FarmHerd movem quadro a quadro: desenho -> (tamanho na prévia, pé contado do topo; None = quase na base).
POSES = {"coelho0": (.37, -6), "coelho1": (.37, -6), "coelho2": (.37, -6), "coelho3": (.37, -6), "coelho4": (.37, -6),
         "sapo0": (.34, 78), "sapo1": (.34, 78), "sapo2": (.34, 84), "esquilo0": (.34, 129), "esquilo1": (.32, 84), "esquilo2": (.32, 128),
         "ourico0": (.30, 95), "ourico1": (.30, 95), "voando": (.27, -4), "pousado": (.25, -4), "gato": (.37, -4), "gato_dorme": (.37, -4),
         "chama0": (.44, -4), "chama1": (.44, -4), "chama2": (.44, -4), "pata": (.52, -12), "pata_volta": (.52, -12), "patinho": (.40, -12),
         "patinho_volta": (.40, -12), "onda": (.60, 40), "folha0": (.40, 18), "folha1": (.40, 18), "folha2": (.40, 18), "bolinha": (.40, 32),
         "coracao": (.30, 37), "feather": (.30, 17), "lasca": (.24, 28), "feirante0": (.40, 318), "feirante1": (.40, 318), "feirante2": (.40, 318),
         "feirante3": (.40, 318), "pintinho0": (.25, -4), "pintinho1": (.25, -4), "bezerro": (.50, 140), "ovelha0": (.50, -14), "ovelha1": (.50, -14),
         "ovelha2": (.50, -14), "vaca_deita": (.57, 124), "vaca_dorme": (.57, 128), "pvaca_deita": (.57, 124), "pvaca_dorme": (.57, 128),
         "azul0": (.24, 60), "azul1": (.24, 60), "rosa0": (.24, 60), "rosa1": (.24, 60), "amarela0": (.24, 60), "amarela1": (.24, 60),
         "abelha0": (.17, 56), "abelha1": (.17, 56), "libelula0": (.40, 30), "libelula1": (.40, 30)}
POSE_X = {"feirante1": .58, "feirante2": .555, "feirante3": .62, "vaca_deita": .48, "vaca_dorme": .48, "pvaca_deita": .48, "pvaca_dorme": .48}
# Corpo com rabo solto: (tamanho, do pé ao pino do rabo).
TAILED = {**{f"{c}vaca{i}": (.57, 97, 110) for c in ("", "p") for i in range(5)}, **{f"burro{i}": (.43, 88, 109) for i in range(3)}}
MOVED = {*POSES, *(name + end for name in TAILED for end in ("", "_solto"))}
HEN = .44 * 2 / 3  # a galinha é montada em peças (as mesmas do galinheiro)
ALIVE = {"abelha0", "abelha1", "amarela0", "amarela1", "azul0", "azul1", "rosa0", "rosa1", "libelula0", "libelula1", "peixe",
         "patinho_volta", "pata", "rotor", "cata_roda", "chama0", "coelho0", "coelho1", "esquilo0", "sapo0", "ourico1", "gato_dorme",
         "barco", "ninfeia", "folha", "porteira_solto", "burro0_solto", "fio", "flamula0", "flamula1", "flamula2", "pousado",
         "feirante0", "burro0", "galo", "balanco", "lanterna", "lencol", "avental", "bandana", "pl_martelo", "pl_queijo", "pl_trigo"}


def screen(x: float, z: float) -> tuple[float, float]:
    """Chão da prévia (x para a direita e para baixo, z para a esquerda e para baixo) na sala do jogo."""
    return ((x - z) * R2 - U0) / 2, (V1 + (x + z) * FLAT) / 2


def resized(image: Image.Image, width: float, height: float) -> Image.Image:
    """Reduz sem franja: a cor é multiplicada pela transparência antes e dividida depois."""
    size = (max(1, round(width)), max(1, round(height)))
    if image.size == size:
        return image
    return image.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


def owner(piece: dict) -> str:
    for name, x0, x1, z0, z1, only in OWNERS:
        if x0 <= piece["x"] <= x1 and z0 <= piece["z"] <= z1 and (only is None or piece["n"] in only):
            return name
    return ""


class Source:
    def __init__(self, folder: Path) -> None:
        self.data = json.loads((folder / "sitio.json").read_text())
        self.folder = folder
        self.atlas = Image.open(folder / "atlas.webp").convert("RGBA")
        self.house = Image.open(folder / "casa.webp").convert("RGBA")
        self.blades = Image.open(folder / "tufos.webp").convert("RGBA")

    def cut(self, name: str) -> Image.Image:
        x, y, w, h = self.data["q"][name]
        return self.atlas.crop((round(x), round(y), round(x + w), round(y + h)))


def shape(piece: dict, size: tuple[int, int]) -> dict:
    """As contas de uma peça da prévia: escala, pé e espelho."""
    o = piece["o"]
    w, h = size
    k = o.get("k") or 0.4
    ax = o.get("ax")
    ay = o.get("ay")
    return {"kx": k * (o.get("sx") or 1), "ky": k * (o.get("sy") or 1), "k": k, "ax": (0.5 if ax is None else ax) * w,
            "ay": h - 4 if ay is None else ay, "flip": bool(o.get("vira")), "w": w, "h": h}


def project(paint: Image.Image, side: dict, scale: float) -> Image.Image:
    """O quadrado do chão da prévia, deitado no ângulo da sala. `scale` = unidades da prévia por pixel."""
    k = paint.width / side["t"]
    r2, q = math.sqrt(2), 1 / FLAT
    left, top = U0 + 2 * FIELD[0], V1 - 2 * FIELD[1]
    size = (round(2 * (FIELD[2] - FIELD[0]) / scale), round(2 * (FIELD[3] - FIELD[1]) / scale))
    line = scale * r2 / 2 * k, scale * q / 2 * k
    return paint.transform(size, Image.AFFINE, (
        line[0], line[1], ((-top * q + left * r2) / 2 - side["x0"]) * k,
        -line[0], line[1], ((-top * q - left * r2) / 2 - side["z0"]) * k), Image.BICUBIC)


def lay_shadow(canvas: Image.Image, ink: Image.Image, piece: dict, scale: float, origin=FIELD) -> None:
    """Deita a silhueta da peça no chão, como o sol da tarde: ponto (X, altura) vira (X*0,9 + altura*0,67, -altura*0,5)."""
    o = piece["o"]
    s = shape(piece, ink.size)
    strength = min(0.62, piece["o"].get("a", 0.3) * 1.75)  # sol baixo: sombra que se vê
    if strength <= 0.01:
        return
    turn = -1 if s["flip"] else 1
    lean = (o.get("desce") or 0) if o.get("desce") else 0.0
    x, y = screen(piece["x"], piece["z"])
    # canto do desenho (coluna, linha) -> pixel do chão
    def spot(col: float, row: float) -> tuple[float, float]:
        lx = (col - s["ax"]) * s["k"]
        across, up = (col - s["ax"]) * s["kx"] * turn, (s["ay"] - row) * s["ky"]
        foot = lx * lean
        tall = max(0.0, up + foot)
        u = across * 0.9 + tall * 0.67
        v = min(0.0, up + foot) - foot - tall * 0.5
        return (x + u / 2 - origin[0]) * scale, (y - v / 2 - origin[1]) * scale
    top_l, top_r = spot(0, 0), spot(s["w"], 0)
    foot_row = min(s["ay"], s["h"])
    low_l, low_r = spot(0, foot_row), spot(s["w"], foot_row)
    xs, ys = [p[0] for p in (top_l, top_r, low_l, low_r)], [p[1] for p in (top_l, top_r, low_l, low_r)]
    left, top = math.floor(min(xs)) - 2, math.floor(min(ys)) - 2
    width, height = math.ceil(max(xs)) + 3 - left, math.ceil(max(ys)) + 3 - top
    if left > canvas.width or top > canvas.height or left + width < 0 or top + height < 0:
        return
    # inverso da transformação (três cantos bastam: é um paralelogramo)
    a = np.array([[top_r[0] - top_l[0], low_l[0] - top_l[0]], [top_r[1] - top_l[1], low_l[1] - top_l[1]]])
    if abs(np.linalg.det(a)) < 1e-6:
        return
    shrink = max(1.0, s["w"] / max(4.0, np.hypot(*a[:, 0])))
    alpha = ink.getchannel("A").crop((0, 0, ink.width, max(1, round(foot_row))))
    small = alpha.resize((max(2, round(alpha.width / shrink)), max(2, round(alpha.height / shrink))), Image.BOX)
    inv = np.linalg.inv(a) * np.array([[small.width], [small.height]])
    off = -inv @ np.array([top_l[0] - left, top_l[1] - top])
    cast = small.transform((width, height), Image.AFFINE, (inv[0, 0], inv[0, 1], off[0], inv[1, 0], inv[1, 1], off[1]), Image.BILINEAR)
    cast = cast.point(lambda v: round(v * strength))
    box = (left, top, left + width, top + height)
    canvas.paste(ImageChops.screen(canvas.crop(box), cast), box)


def on_water(bed: list[dict], shade: Image.Image) -> dict[str, Image.Image]:
    """A sombra do que não tem dono (ponte, píer, árvores e pedras da beira) em cima da água, que cobre a pintura do chão.
    Vai em pedaços, para não guardar o rio inteiro vazio."""
    shores: list[list] = [[], []]
    for p in bed:
        for line, sign in zip(shores, (-1, 1)):
            x, y = screen(p["x"] - p["dz"] * sign * p["w"], p["z"] + p["dx"] * sign * p["w"])
            line.append(((x - FIELD[0]) * GROUND_PX, (y - FIELD[1]) * GROUND_PX))
    river = Image.new("L", shade.size, 0)
    ImageDraw.Draw(river).polygon([*shores[0], *reversed(shores[1])], fill=255)
    river = ImageChops.darker(river, ImageChops.offset(river, 0, round(WATER_DROP * GROUND_PX)))  # embaixo do barranco
    seen = ImageChops.multiply(shade, river)
    parts = {}
    for top in range(0, shade.height, WATER_TILE):
        for left in range(0, shade.width, WATER_TILE):
            box = (left, top, min(left + WATER_TILE, shade.width), min(top + WATER_TILE, shade.height))
            if seen.crop(box).getextrema()[1] > 24:
                part = Image.new("L", shade.size, 0)
                part.paste(seen.crop(box), box)
                parts[f"agua{left // WATER_TILE}_{top // WATER_TILE}"] = part
    return parts


def ground(source: Source, shade: Image.Image) -> Image.Image:
    """RGB = cor pintada com as sombras; A = quanto falta para a terra (128 = beirada, claro = terra)."""
    scale = 2 / GROUND_PX
    paint = Image.open(source.folder / "chao.png").convert("RGB")
    side = source.data["LADO"]
    near = np.asarray(project(paint, side, scale), np.float32) / 255
    # quanto é terra: no quadro grande, antes de reduzir, para a beirada sair no lugar certo
    red, green, _blue = paint.split()
    bare = ImageChops.subtract(red, green).point(lambda v: min(255, max(0, round((v / 255 - 0.055) / 0.065 * 255))))
    bare = project(bare.filter(ImageFilter.GaussianBlur(1.5)), side, scale)
    near, bare = step(source, near, bare)
    dark = np.asarray(shade, np.float32)[..., None] / 255
    out = near * (1 - dark) + np.array(SHADE, np.float32) * dark
    image = Image.fromarray(np.uint8(np.clip(out * 255 + 0.5, 0, 255)))
    # o alfa nunca chega a zero: ali o WebP e a importação jogariam fora a cor (o shader desfaz esta conta)
    image.putalpha(bare.point(lambda v: 64 + round(v * 191 / 255)))
    return image


def step(source: Source, paint: np.ndarray, bare: Image.Image) -> tuple[np.ndarray, Image.Image]:
    """O sítio fica um degrau acima do campo: na beirada de baixo aparece a terra do barranco, com a sombra dele no campo."""
    size, tall = bare.size, STEP * GROUND_PX
    top = Image.new("L", size)
    ImageDraw.Draw(top).polygon([tuple((v - o) * GROUND_PX for v, o in zip(screen(x, z), FIELD)) for x, z in source.data["VOLTA"]], fill=255)
    ways = Image.new("L", size)  # estradas e rio passam sem degrau
    pen = ImageDraw.Draw(ways)
    for bed in source.data["LEITO"]:
        x, y = ((v - o) * GROUND_PX for v, o in zip(screen(bed["x"], bed["z"]), FIELD))
        w = (bed["w"] + 30) * 0.5 * GROUND_PX
        pen.ellipse((x - w, y - w * 0.6, x + w, y + w * 0.6), fill=255)
    ways = ImageChops.lighter(ways, bare.filter(ImageFilter.MaxFilter(21)))
    open_ = 1 - np.asarray(ways.filter(ImageFilter.GaussianBlur(4)), np.float32) / 255
    def under(down: float, right: float, blur: float) -> np.ndarray:
        moved = ImageChops.subtract(ImageChops.offset(top, round(right), round(down)), top)
        return np.asarray(moved.filter(ImageFilter.GaussianBlur(blur)), np.float32) / 255 * open_
    # perto do campo da frente o terreno vai se igualando: o barranco afina até sumir na grama
    left = np.clip((1285 - (np.arange(size[1]) / GROUND_PX + FIELD[1])) / 130, 0, 1)[:, None]
    wall, cast = np.zeros_like(open_), under(tall * 3.2, tall * 0.3, 5) * left
    for part in (0.25, 0.5, 0.75, 1.0):
        wall = np.where(left > part - 0.25, under(tall * part, 0, 0.7) * np.clip((left - part + 0.25) * 8, 0, 1), wall)
    lip = np.asarray(ImageChops.subtract(top, ImageChops.offset(top, 0, -round(tall * 1.4))).filter(ImageFilter.GaussianBlur(3)), np.float32) / 255 * open_
    out = paint * (1 - cast[..., None] * 0.62) + np.array(SHADE, np.float32) * cast[..., None] * 0.62
    out = out * (1 + (lip * left)[..., None] * 0.16)
    out = out * (1 - wall[..., None]) + np.array((0.60, 0.40, 0.24), np.float32) * wall[..., None]
    soil = np.maximum(np.asarray(bare, np.float32), wall * 255)
    return out, Image.fromarray(np.uint8(np.clip(soil, 0, 255)))


def loop(image: Image.Image, size: int) -> Image.Image:
    """Reduz uma textura que se repete sem marcar a emenda."""
    w, h = image.size
    wide = Image.new("RGB", (w * 2, h * 2))
    for x, y in ((0, 0), (w, 0), (0, h), (w, h)):
        wide.paste(image, (x, y))
    half = ImageChops.offset(wide, w // 2, h // 2).resize((size * 2, size * 2), Image.LANCZOS)
    return ImageChops.offset(half.crop((size // 2, size // 2, size // 2 + size, size // 2 + size)), 0, 0)


class House:
    """A casa da vovó: um desenho só, com as coisas que mexem presas nele (as contas são as de casa.js)."""
    FOOT = ((0, 630), (560, 1010), (1100, 735))
    PARTS = {  # nome: (coluna, linha, tamanho, pé do desenho, ordem)
        "cadeira": (142, 606, 0.9, 184, 0.1), "grade": (131, 745, 1.0, 260, 0.3), "sino": (312, 612, 0.95, 5, 0.4),
        "florida": (512, 706, 0.86, 6, 0.4), "galo": (432, 296, 0.62, 145, 0.4)}
    WINDOWS = ((240, 480, 58), (428, 415, 40), (730, 705, 62), (915, 585, 62))
    CHIMNEY = (842, 108)

    def __init__(self, source: Source) -> None:
        self.cx, self.cy, self.e = source.data["casaCorte"]
        self.k = 0.5935 / self.e * 0.5469
        self.size = source.house.size
        x, z = -200, -215
        self.u0, self.v0 = (x - z) * R2, TALL * 150 - (x + z) * FLAT

    def at(self, column: float, row: float) -> tuple[float, float]:
        u = self.u0 + (0.5935 * (self.cx + column / self.e) + 61.5 - 512) * 0.5469
        v = self.v0 + (512 - 0.5935 * (self.cy + row / self.e) - 150) * 0.5469
        return (u - U0) / 2, (V1 - v) / 2

    def entry(self) -> dict:
        x, y = self.at(*self.FOOT[1])
        left, top = self.at(0, 0)
        return {"id": "home", "art": "casa", "at": [round(x, 1), round(y, 1)], "of": "", "group": "casa", "flip": False, "wind": 0, "turn": 0,
                "box": [round(left - x, 1), round(top - y, 1), round(self.size[0] * self.k / 2, 1), round(self.size[1] * self.k / 2, 1)],
                "foot": [[round(v, 1) for v in self.at(*spot)] for spot in self.FOOT]}

    def parts(self, cut) -> list[dict]:
        base = self.entry()["at"][1]
        out = []
        for name, (column, row, k, ay, order) in self.PARTS.items():
            w, h = cut(name).size
            k *= self.k
            x, y = self.at(column, row)
            out.append({"art": name, "at": [round(x, 1), round(base + order, 1)], "of": "", "group": "casa", "flip": False, "wind": 0, "turn": 0,
                        "box": [round(-w * k / 4, 1), round(y - base - order - ay * k / 2, 1), round(w * k / 2, 1), round(h * k / 2, 1)],
                        "pivot": round(y - base - order, 1), "k": k})
        return out


def blades(source: Source) -> tuple[dict[str, Image.Image], list[list[float]], list[str]]:
    """O capim: os desenhos no tamanho em que aparecem e, por tufo, [desenho, x, y, largura, altura, espelho, fase, balanço, luz, mato]."""
    tufts, table = source.data["tufos"], source.data["chaoQ"]
    names = sorted(table)
    by_corner = {tuple(round(v) for v in table[name][:2]): name for name in names}
    rows, most = [], defaultdict(float)
    for i in range(len(tufts["iLugar"]) // 2):
        qx, qy, qw, qh = tufts["iQ"][i * 4:i * 4 + 4]
        k, turn, phase, sway = tufts["iJeito"][i * 4:i * 4 + 4]
        x, y = screen(*tufts["iLugar"][i * 2:i * 2 + 2])
        if not (FIELD[0] - 30 < x < FIELD[2] + 30 and -60 < y < FIELD[3] + 20):
            continue
        if not (-60 < x < ROOM[0] + 60 and y < ROOM[1] + 60) and (i * 2654435761 >> 7) % 100 < 45:  # longe do sítio o capim é mais ralo
            continue
        name = by_corner[(round(qx), round(qy))]
        most[name] = max(most[name], min(k, 1.6 * tufts["iJeito"][i * 4]))
        rows.append([names.index(name), round(x, 1), round(y, 1), round(qw * k / 2, 1), round(qh * k / 2, 1), 0 if turn > 0 else 1,
                     round(phase % math.tau / math.tau, 2), round(sway, 2), round(sum(tufts["iCor"][i * 3:i * 3 + 3]) / 3, 2), int(tufts["iMato"][i] > 0.5)])
    rows.sort(key=lambda row: row[2])
    art = {}
    for name in names:
        x, y, w, h = table[name]
        if most[name]:
            art["capim_" + name] = resized(source.blades.crop((round(x), round(y), round(x + w), round(y + h))), w * most[name] * PX, h * most[name] * PX)
    return art, rows, ["capim_" + name for name in names]


def pack(pieces: dict[str, Image.Image]) -> tuple[Image.Image, dict[str, list[int]]]:
    """Prateleiras por altura, da mais alta para a mais baixa."""
    x = y = row = 0
    where = {}
    for name in sorted(pieces, key=lambda n: (-pieces[n].height, n)):
        w, h = pieces[name].size
        if x + w + 2 * PAD > ATLAS_W:
            x, y, row = 0, y + row, 0
        where[name] = [x + PAD, y + PAD, w, h]
        x += w + 2 * PAD
        row = max(row, h + 2 * PAD)
    atlas = Image.new("RGBA", (ATLAS_W, (y + row + 3) // 4 * 4))
    for name, (px, py, _w, _h) in where.items():
        atlas.paste(pieces[name], (px, py))
    return atlas, where


def tinted(image: Image.Image, color: list[float]) -> Image.Image:
    bands = image.split()
    return Image.merge("RGBA", (*[b.point(lambda v, c=c: min(255, round(v * c))) for b, c in zip(bands, color)], bands[3]))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dados", type=Path, required=True)
    source = Source(parser.parse_args().dados)
    data = source.data
    OUT.mkdir(parents=True, exist_ok=True)

    cuts: dict[str, Image.Image] = {}
    def cut(name: str) -> Image.Image:
        if name not in cuts:
            cuts[name] = source.house if name == "casa" else source.cut(name)
        return cuts[name]

    shade_px = GROUND_PX
    shade = Image.new("L", (round((FIELD[2] - FIELD[0]) * shade_px), round((FIELD[3] - FIELD[1]) * shade_px)), 0)
    late: dict[str, Image.Image] = {}
    pieces, objects, alive, largest = [], [], [], defaultdict(float)
    for one in data["pecas"]:
        o, name = one.get("o") or {}, one.get("n")
        group = one.get("mod", "")
        if not name or name in SKIP or name.startswith("g_") or group in SKIP_GROUPS and name not in KEEP_FROM_BEDS:
            continue
        if name not in data["q"]:
            continue
        x, y = screen(one["x"], one["z"])
        if not (FIELD[0] - 90 < x < FIELD[2] + 90 and -20 < y < FIELD[3] + 60):
            continue
        whose = owner(one)
        if o.get("sombra"):
            if name in MOVED:
                continue
            if name in ALIVE and name not in {"burro0", "feirante0", "coelho0", "coelho1", "gato_dorme"}:
                continue
            if whose:
                late.setdefault(whose, Image.new("L", shade.size, 0))
            lay_shadow(late[whose] if whose else shade, cut(name), one, shade_px)
            continue
        if one.get("deitada") or name in MOVED:
            continue
        s = shape(one, cut(name).size) if not one.get("plana") else {"kx": one["k"], "ky": one["k"], "k": one["k"], "ax": cut(name).width / 2,
            "ay": cut(name).height / 2, "flip": False, "w": cut(name).width, "h": cut(name).height}
        order = (o.get("ord") or 0) * FLAT / 2
        lift = ((o.get("y") or one.get("y") or 0) * TALL + (o.get("dy") or 0)) / 2
        color = o.get("cor")
        art = name if not color or name not in ("arv1", "arv2", "arv3") else name + "_" + "".join(f"{round(c * 100):03d}" for c in color)
        if art not in cuts:
            cuts[art] = tinted(cut(name), color)
        entry = {"art": art, "at": [round(x + (o.get("dx") or 0) / 2, 1), round(y + order, 1)],
                 "box": [round(-(s["w"] - s["ax"] if s["flip"] else s["ax"]) * s["kx"] / 2, 1), round(-order - lift - s["ay"] * s["ky"] / 2, 1),
                         round(s["w"] * s["kx"] / 2, 1), round(s["h"] * s["ky"] / 2, 1)],
                 "flip": s["flip"], "wind": o.get("vento") or 0, "turn": round(o.get("giro") or one.get("giro") or 0, 3), "of": whose, "group": group}
        if name in OBJECTS and name != "casa":
            objects.append(entry | {"id": OBJECTS[name]})
        else:
            (alive if name in ALIVE else pieces).append(entry)
            largest[art] = max(largest[art], abs(s["kx"]), abs(s["ky"]))

    # a casa não passa pela lista de peças comuns da prévia: tem quadro próprio
    house = House(source)
    objects.append(house.entry())
    for one in house.parts(cut):
        largest[one["art"]] = max(largest[one["art"]], one.pop("k"))
        alive.append(one)

    # construções: um arquivo cada, na nitidez das peças
    for one in objects:
        name = one["art"]
        w, h = one["box"][2] * 2 * PX, one["box"][3] * 2 * PX
        art = resized(cut(name), w, h)
        art.save(OUT / f"{one['id']}.webp", quality=93, method=5)
        one["size"] = list(art.size)

    # atlas: cada desenho na maior escala em que aparece
    regions = {name: resized(cuts[name], cuts[name].width * k * PX, cuts[name].height * k * PX) for name, k in largest.items()}
    poses, tails = {}, {}
    def pose(name: str, k: float, ax: float, ay: float) -> None:
        image = cut(name)
        regions[name] = resized(image, image.width * k * PX, image.height * k * PX)
        poses[name] = [round(ax * k / 2, 2), round(ay * k / 2, 2)]
    for name, (k, foot) in POSES.items():
        pose(name, k, cut(name).width * POSE_X.get(name, .5), foot if foot > 0 else cut(name).height + foot)
    for name, (k, gx, gy) in TAILED.items():
        pin = data["pinos"][name.removeprefix("p")]
        pose(name, k, pin[0] - gx, pin[1] + gy)
        pose(name + "_solto", k, pin[2], pin[3])
        tails[name] = [round(gx * k / 2, 2), round(-gy * k / 2, 2)]
    for color in ("white", "brown", "black"):
        for part in ("body", "head", "head_happy", "wing", "leg"):
            pose(f"g_{color}_{part}", HEN, 0, 0)
    grass, tufts, grass_names = blades(source)
    regions |= grass
    print(len(pieces), "peças,", len(alive), "vivos,", len(objects), "construções,", len(tufts), "tufos")
    late |= on_water(data["LEITO"], shade)
    for whose, mask in late.items():
        box = mask.getbbox()
        if box:
            soft = mask.crop((max(0, box[0] - 2), max(0, box[1] - 2), box[2] + 2, box[3] + 2))
            tint = Image.new("RGBA", soft.size, tuple(round(c * 255) for c in SHADE) + (0,))
            tint.putalpha(soft)
            regions["sombra_" + whose] = tint
            pieces.append({"art": "sombra_" + whose, "shadow": True, "of": "" if whose.startswith("agua") else whose, "at": [0, 0],
                           "box": [round(max(0, box[0] - 2) / shade_px + FIELD[0], 1), round(max(0, box[1] - 2) / shade_px + FIELD[1], 1),
                                   round(soft.width / shade_px, 1), round(soft.height / shade_px, 1)]})
    atlas, where = pack(regions)
    print("atlas", atlas.size, len(where))
    atlas.save(OUT / "vivo.webp", quality=93, method=5)
    ground(source, shade).save(OUT / "chao.webp", quality=93, method=5)
    for name in ("grama", "terra"):
        loop(Image.open(source.folder / f"{name}.webp").convert("RGB"), 576).save(OUT / f"{name}.webp", quality=90, method=5)

    glows = [[*[round(v, 1) for v in house.at(x, y)], round(r * house.k * 0.4, 1)] for x, y, r in house.WINDOWS]
    DATA.write_text(json.dumps({"atlas_size": list(atlas.size), "atlas": where, "pieces": pieces, "alive": alive, "objects": objects,
        "poses": poses, "tails": tails, "windows": glows, "chimney": [round(v, 1) for v in house.at(*house.CHIMNEY)],
        "river": [[round(p[k], 3) for k in ("x", "z", "dx", "dz", "w")] for p in data["LEITO"]]}, separators=(",", ":")))
    GRASS.write_text(json.dumps({"names": grass_names, "tufts": tufts}, separators=(",", ":")))


if __name__ == "__main__":
    main()
