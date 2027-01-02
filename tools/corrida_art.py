# Arte da Corrida do quintal (docs/plans/corrida/01_JOGO.md).
# Fontes: tools/art/corrida/fonte/  ->  game/assets/sprites/ui/yard/run/ e game/data/yard_run_art.json
# Cada peça leva `w`, a largura dela em unidades do jogo (1 u = 1 px de tela de 360, na distância do Tiro).
# O Tiro não está aqui: as poses de costas saem de tools/tiro_jogo_art.py (folha run_back2).
# Rodar: python3 tools/corrida_art.py ; depois --import com mipmaps/generate=true nos .import novos.
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/art/corrida/fonte"
OUT = ROOT / "game/assets/sprites/ui/yard/run"
DATA = ROOT / "game/data/yard_run_art.json"
M = 2
# nome: (célula na grade 4x3, largura em u, px por u)
OBST = {"log": (0, 100, 3), "fence": (1, 98, 3), "roll": (2, 92, 3), "barrel": (3, 76, 3),
        "barrow": (4, 78, 3), "crates": (7, 86, 3),
        "puddle": (8, 100, 3), "ramp": (9, 96, 3), "bale": (10, 100, 3), "scare": (11, 110, 3)}
SIDE = {"apple": (0, 190, 2.2), "sunflower": (1, 96, 2.5), "corn": (2, 110, 2.5), "bush": (3, 104, 2.5),
        "barn": (4, 250, 2), "mill": (5, 170, 2.2), "picket": (6, 130, 2.5), "orange": (7, 190, 2.2),
        "hive": (8, 84, 2.5), "sign": (9, 84, 2.5), "pumpkins": (10, 104, 2.5), "grass": (11, 84, 2.5)}
# Obstáculos altos (passar por baixo) e a beira de longe. O pano termina a uns 70 u do chão: o Tiro abaixado tem 55, em pé 115.
TALL = {"gate": (0, 126, 3), "line": (1, 126, 3), "arrow": (2, 52, 3), "oak": (3, 250, 2), "poplar": (4, 92, 2.2),
        "house": (5, 330, 2), "silo": (6, 310, 2), "tractor": (7, 170, 2.2), "cow": (8, 120, 2.2), "sheep": (9, 92, 2.2),
        "glass": (10, 210, 2), "hay": (11, 150, 2.2)}
# Beiras dos cantos novos do caminho: rio (linha 1), outono (linha 2) e noite de festa (linha 3).
SIDE2 = {"willow": (0, 230, 2), "reeds": (1, 92, 2.5), "boat": (2, 150, 2.2), "rocks": (3, 112, 2.5),
         "maple": (4, 200, 2.2), "maple_red": (5, 200, 2.2), "pine": (6, 130, 2.2), "mushrooms": (7, 84, 2.5),
         "leaves": (8, 104, 2.5), "stump": (9, 84, 2.5), "lantern": (10, 64, 2.5), "stall": (11, 210, 2.2)}
# Poderes desenhados para outros joguinhos: a cópia mora aqui porque a pasta do passeio é outro pacote.
BORROWED = {"bubble": "ui/leash/course/bubble.png", "turbo": "ui/leash/course/power_turbo.png", "letter": "ui/yard/letter_t.png"}
# As três pistas iguais viram uma peça só, de ponta a ponta da estrada (315 u).
WIDE = {"gate_wide": (0, 334, 2.4), "line_wide": (1, 334, 2.4), "log_wide": (2, 312, 2.4), "fence_wide": (3, 312, 2.4),
        "puddle_wide": (4, 316, 2.4)}   # sobram na folha os fardos em fila
# Cerca corrida e plantações: repetem de lado sem emenda. (nome, altura em u, px por u); None = faixa da folha que não se usa:
# a sebe e o muro, vistos de quina, viram um risco.
BANDS = [("rail", 50, 2.5), (None, 0, 0), (None, 0, 0), ("cabbage", 42, 2.5), ("wheat", 54, 2.5), ("tulip", 50, 2.5)]
images: dict = {}


def cells(name: str, table: dict, cols: int = 4) -> None:
    rgba = np.array(Image.open(SRC / f"{name}.webp").convert("RGBA"))
    lab, n = nd.label(rgba[..., 3] > 30)
    h, w = lab.shape
    mid = nd.center_of_mass(lab > 0, lab, range(1, n + 1))
    area = nd.sum(lab > 0, lab, range(1, n + 1))
    home = [int(y // (h / 3)) * cols + int(x // (w / cols)) for y, x in mid]
    for piece, (cell, wide, density) in table.items():
        mine = [i + 1 for i in range(n) if home[i] == cell and area[i] > 120]
        mask = nd.binary_dilation(np.isin(lab, mine), iterations=2)
        part = rgba.copy()
        part[..., 3] = np.where(mask, part[..., 3], 0)
        save(piece, Image.fromarray(part), wide, density)


def save(piece: str, img: Image.Image, wide: float, density: float) -> None:
    img = img.crop(img.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox())
    size = (round(wide * density), round(wide * density * img.height / img.width))
    canvas = Image.new("RGBA", (size[0] + 2 * M, size[1] + 2 * M))
    canvas.paste(img.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA"), (M, M))
    canvas.save(OUT / f"{piece}.png", optimize=True)
    images[piece] = {"w": round(canvas.width / density, 1), "h": round(canvas.height / density, 1)}


def birds() -> None:
    """A gralha de frente: quatro quadros na mesma caixa, com o corpo sempre no mesmo lugar."""
    img = Image.open(SRC / "gralha.webp").convert("RGBA")
    for i, x in enumerate((187, 575, 963, 1347)):
        box = img.crop((x - 215, 80, x + 215, 420)).convert("RGBa").resize((430, 340), Image.LANCZOS).convert("RGBA")
        box.save(OUT / f"bird_{i}.png", optimize=True)
        images[f"bird_{i}"] = {"w": 150, "h": 118.6}


def double_disc() -> None:
    """O disco "2x": a mesma moeda do turbo, com o meio liso e o número."""
    img = Image.open(OUT.parents[2] / "ui/leash/course/power_turbo.png").convert("RGBA")
    w, h = img.size
    a = np.array(img).astype(float)
    y, x = np.mgrid[0:h, 0:w]
    r = np.hypot((x - w / 2) / (w / 2), (y - h / 2) / (h / 2))
    edge = np.clip((.84 - r) / .03, 0, 1)[..., None]
    gold = np.array([255, 205, 70]) * (1.06 - .16 * (y / h))[..., None]
    a[..., :3] = a[..., :3] * (1 - edge) + gold.clip(0, 255) * edge
    img = Image.fromarray(a.clip(0, 255).astype("uint8"))
    font = ImageFont.truetype(str(next((ROOT / "game/assets/fonts").glob("Fredoka*.ttf"))), round(h * .50))
    try:
        font.set_variation_by_axes([700, 100])
    except (OSError, ValueError):
        pass
    ImageDraw.Draw(img).text((w / 2, h * .49), "2x", font=font, anchor="mm", fill=(255, 250, 232), stroke_width=round(h * .055), stroke_fill=(122, 66, 20))
    img.save(OUT / "double.png", optimize=True)


def autumn_leaves() -> None:
    """A folha que cai no outono: a do quintal com a cor virada."""
    leaf = np.array(Image.open(OUT.parents[1] / "yard/rain/leaf_0.png").convert("RGBA")).astype(float)
    lum = leaf[..., :3].max(2, keepdims=True) / 255
    for name, tone in (("fall_0", (250, 176, 44)), ("fall_1", (222, 84, 40))):
        out = leaf.copy()
        out[..., :3] = lum ** .8 * np.array(tone) * 1.15
        Image.fromarray(out.clip(0, 255).astype("uint8")).save(OUT / f"{name}.png", optimize=True)


def grow(piece: str, top: float, low: float, extra: float, density: float) -> None:
    """Encomprida os postes (a madeira lisa entre `top` e `low`, em fração da altura) para o vão livre ficar maior."""
    img = Image.open(OUT / f"{piece}.png")
    a, b, more = round(img.height * top), round(img.height * low), round(extra * density)
    out = Image.new("RGBA", (img.width, img.height + more))
    out.paste(img.crop((0, 0, img.width, a)), (0, 0))
    mid = img.crop((0, a, img.width, b)).convert("RGBa")
    out.paste(mid.resize((img.width, b - a + more), Image.LANCZOS).convert("RGBA"), (0, a))
    out.paste(img.crop((0, b, img.width, img.height)), (0, b + more))
    out.save(OUT / f"{piece}.png", optimize=True)
    images[piece]["h"] = round(out.height / density, 1)


def bands(name: str) -> None:
    """Corta cada faixa, acha a volta em que o desenho se repete melhor e dissolve só a emenda."""
    img = np.array(Image.open(SRC / f"{name}.webp").convert("RGBA"))
    rows = (img[..., 3] > 40).sum(1) > 20
    lab, n = nd.label(rows)
    parts = [s[0] for s in nd.find_objects(lab) if s[0].stop - s[0].start > 40]
    for (piece, tall, density), part in zip(BANDS, parts):
        if piece is None:
            continue
        a = img[part].astype(float)
        a[..., :3] *= a[..., 3:] / 255
        band, x0, w = 64, 12, a.shape[1]
        best = min(range(round(w * .6), w - band - 24), key=lambda s: np.abs(a[:, x0:x0 + band] - a[:, x0 + s:x0 + s + band]).mean())
        out = a[:, x0:x0 + best].copy()
        t = np.linspace(0, 1, band)[None, :, None]
        out[:, :band] = a[:, x0 + best:x0 + best + band] * (1 - t) + out[:, :band] * t
        out[..., :3] /= np.maximum(out[..., 3:], 1) / 255
        strip = Image.fromarray(out.clip(0, 255).astype("uint8"), "RGBA")
        size = (round(tall * density * best / a.shape[0]), round(tall * density))
        # em volta (repetindo) para o filtro não marcar a emenda
        wide = Image.new("RGBa", (best + 2 * band, a.shape[0]))
        for x in (-best, 0, best):
            wide.paste(strip.convert("RGBa"), (x + band, 0))
        wide.resize(size, Image.LANCZOS, box=(band, 0, band + best, a.shape[0])).convert("RGBA").save(OUT / f"{piece}.png", optimize=True)
        images[piece] = {"w": round(size[0] / density, 1), "h": tall}


def loop(img: Image.Image, band: int) -> Image.Image:
    """Emenda o chão: o fim se dissolve no começo, para repetir sem risco nenhum."""
    a = np.asarray(img.convert("RGB")).astype(float)
    h = a.shape[0] - band
    t = np.linspace(0, 1, band)[:, None, None]
    t = t * t * (3 - 2 * t)
    out = a[:h].copy()
    out[:band] = a[h:] * (1 - t) + a[:band] * t
    return Image.fromarray(out.clip(0, 255).astype("uint8"))


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    cells("obst", OBST)
    cells("beira", SIDE)
    cells("altas", TALL)
    cells("lados2", SIDE2)
    cells("largas", WIDE, 2)
    birds()
    double_disc()
    autumn_leaves()
    grow("line", .70, .88, 32, 3)
    grow("gate", .66, .88, 6, 3)
    grow("line_wide", .76, .84, 32, 2.4)
    grow("gate_wide", .72, .84, 8, 2.4)
    for piece, k in (("fence_wide", .82), ("log_wide", .90)):   # baixos como os de uma pista: é pular
        img = Image.open(OUT / f"{piece}.png")
        img.convert("RGBa").resize((img.width, round(img.height * k)), Image.LANCZOS).convert("RGBA").save(OUT / f"{piece}.png", optimize=True)
        images[piece]["h"] = round(images[piece]["h"] * k, 1)
    bands("faixas")
    # cerca branca corrida: um vão da cerca comprida, cortado entre duas estacas (repete sozinho)
    img = Image.open(OUT / "fence_wide.png")
    k = img.width / images["fence_wide"]["w"]
    picket = img.crop((round(123.5 * k), 0, round(185.5 * k), img.height))
    one = Image.new("RGBA", (picket.width * 4, img.height))
    for i in range(4):
        one.paste(picket, (picket.width * i, 0))
    one = one.crop(one.getbbox())
    one.save(OUT / "picket.png", optimize=True)
    images["picket"] = {"w": round(one.width / k, 1), "h": round(one.height / k, 1)}
    loop(Image.open(SRC / "chao.webp"), 256).resize((1024, 1024), Image.LANCZOS).save(OUT / "ground.png")
    back = Image.open(SRC / "fundo.webp").convert("RGB")
    back.resize((1440, round(1440 * back.height / back.width)), Image.LANCZOS).save(OUT / "back.png")
    for place in ("rio", "outono", "noite"):
        Image.open(SRC / f"fundo_{place}.webp").convert("RGB").resize((1440, 630), Image.LANCZOS).save(OUT / f"back_{place}.png")
    for piece, origin in BORROWED.items():
        Image.open(OUT.parents[2] / origin).save(OUT / f"{piece}.png", optimize=True)
    # o alto e o lado dos fardos: a frente de um fardo da fila, deitada, com a corda atravessada e a junta no fim
    face = Image.open(SRC / "largas.webp").convert("RGB").crop((1722, 1322, 1998, 1438)).transpose(Image.ROTATE_90)
    tile = Image.new("RGB", (face.width * 2, face.height))
    tile.paste(face, (0, 0)); tile.paste(face.transpose(Image.FLIP_LEFT_RIGHT), (face.width, 0))
    a = np.array(tile.resize((256, 256), Image.LANCZOS)).astype(float)
    edge = np.minimum(np.arange(256), 255 - np.arange(256))
    a *= 1.22 * (1 - .45 * np.exp(-edge / 5.0))[:, None, None]
    Image.fromarray(a.clip(0, 255).astype("uint8")).save(OUT / "straw.png")
    # a figura da corrida nas fases do caminho do quintal: a cerquinha de pular
    fence = Image.open(OUT / "fence.png").convert("RGBA")
    fence.thumbnail((160, 160), Image.LANCZOS)
    icon = Image.new("RGBA", (160, 160)); icon.paste(fence, ((160 - fence.width) // 2, (160 - fence.height) // 2))
    icon.save(OUT.parents[1] / "path" / "run.png")
    lines = ",\n    ".join(f'"{k}": {json.dumps(v)}' for k, v in images.items())
    DATA.write_text('{\n  "_": "Gerado por tools/corrida_art.py. w e h em unidades do jogo.",\n'
                    f'  "dir": "res://assets/sprites/ui/yard/run/",\n  "images": {{\n    {lines}\n  }}\n}}\n')


main()
