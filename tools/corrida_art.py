# Arte da Corrida do quintal (docs/plans/corrida/01_JOGO.md).
# Fontes: tools/art/corrida/fonte/  ->  game/assets/sprites/ui/yard/run/ e game/data/yard_run_art.json
# Cada peça leva `w`, a largura dela em unidades do jogo (1 u = 1 px de tela de 360, na distância do Tiro).
# O Tiro não está aqui: as poses de costas saem de tools/tiro_jogo_art.py (folha run_back2).
# Rodar: python3 tools/corrida_art.py ; depois --import com mipmaps/generate=true nos .import novos.
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/art/corrida/fonte"
OUT = ROOT / "game/assets/sprites/ui/yard/run"
DATA = ROOT / "game/data/yard_run_art.json"
M = 2
# nome: (célula na grade 4x3, largura em u, px por u)
OBST = {"log": (0, 100, 3), "fence": (1, 98, 3), "roll": (2, 92, 3), "barrel": (3, 76, 3),
        "barrow": (4, 78, 3), "gate": (5, 108, 3), "line": (6, 112, 3), "crates": (7, 86, 3),
        "puddle": (8, 100, 3), "ramp": (9, 96, 3), "bale": (10, 100, 3), "scare": (11, 110, 3)}
SIDE = {"apple": (0, 190, 2.2), "sunflower": (1, 96, 2.5), "corn": (2, 110, 2.5), "bush": (3, 104, 2.5),
        "barn": (4, 250, 2), "mill": (5, 170, 2.2), "picket": (6, 130, 2.5), "orange": (7, 190, 2.2),
        "hive": (8, 84, 2.5), "sign": (9, 84, 2.5), "pumpkins": (10, 104, 2.5), "grass": (11, 84, 2.5)}
images: dict = {}


def cells(name: str, table: dict) -> None:
    rgba = np.array(Image.open(SRC / f"{name}.webp").convert("RGBA"))
    lab, n = nd.label(rgba[..., 3] > 30)
    h, w = lab.shape
    mid = nd.center_of_mass(lab > 0, lab, range(1, n + 1))
    area = nd.sum(lab > 0, lab, range(1, n + 1))
    home = [int(y // (h / 3)) * 4 + int(x // (w / 4)) for y, x in mid]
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
    loop(Image.open(SRC / "chao.webp"), 256).resize((1024, 1024), Image.LANCZOS).save(OUT / "ground.png")
    back = Image.open(SRC / "fundo.webp").convert("RGB")
    back.resize((1440, round(1440 * back.height / back.width)), Image.LANCZOS).save(OUT / "back.png")
    # palha lisa para o alto dos fardos: miolo do fardo comprido, espelhado para repetir
    bale = Image.open(OUT / "bale.png").convert("RGB")
    w, h = bale.size
    straw = bale.crop((round(w * .31), round(h * .30), round(w * .62), round(h * .80)))
    tile = Image.new("RGB", (straw.width * 2, straw.height * 2))
    flip = straw.transpose(Image.FLIP_LEFT_RIGHT)
    tile.paste(straw, (0, 0)); tile.paste(flip, (straw.width, 0))
    tile.paste(straw.transpose(Image.FLIP_TOP_BOTTOM), (0, straw.height))
    tile.paste(flip.transpose(Image.FLIP_TOP_BOTTOM), (straw.width, straw.height))
    tile.resize((256, 256), Image.LANCZOS).save(OUT / "straw.png")
    # a figura da corrida nas fases do caminho do quintal: a cerquinha de pular
    fence = Image.open(OUT / "fence.png").convert("RGBA")
    fence.thumbnail((160, 160), Image.LANCZOS)
    icon = Image.new("RGBA", (160, 160)); icon.paste(fence, ((160 - fence.width) // 2, (160 - fence.height) // 2))
    icon.save(OUT.parents[1] / "path" / "run.png")
    lines = ",\n    ".join(f'"{k}": {json.dumps(v)}' for k, v in images.items())
    DATA.write_text('{\n  "_": "Gerado por tools/corrida_art.py. w e h em unidades do jogo.",\n'
                    f'  "dir": "res://assets/sprites/ui/yard/run/",\n  "images": {{\n    {lines}\n  }}\n}}\n')


main()
