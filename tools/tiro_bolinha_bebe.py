#!/usr/bin/env python3
"""Bolinha do bebê na home: do vídeo do Scenario às duas folhas `play_ball_0/1.png`.

    python3 tools/tiro_bolinha_bebe.py [--conferir pasta]

A folha antiga virava outro cachorro (orelha em pé) no meio do clipe. Esta nasce do primeiro
quadro da respiração aprovada, posto em 4:3 (`inicio_4x3.webp`), então a aparência é a dele.
Depois: `godot --headless --path game --import`.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
opts, sys.argv = sys.argv[1:], sys.argv[:1]
sys.path.insert(0, str(ROOT / "tools"))
from tiro_home_art import matte  # noqa: E402

SRC = ROOT / "tools/art/tiro/home/puppy/fonte/play_ball.mp4"
OUT = ROOT / "game/assets/sprites/dogs/tiro/puppy/home"
WIDE, TOP = 1016, 60            # largura do quadro virtual da home e onde o vídeo começa nele
CROP = (0, 197, 1016, 784)      # o pedaço do quadro virtual que vai para a folha
CELL = (675, 390)
FRAMES = [round(v) for v in np.linspace(0, 43, 36)]



def smooth(cell: Image.Image) -> Image.Image:
    """O recorte do vídeo sai em degraus de 1 px; a borda é alisada sem comer o desenho."""
    a = np.asarray(cell.getchannel("A").filter(ImageFilter.GaussianBlur(1.5)), float) / 255
    a = np.clip((a - 0.28) / 0.44, 0, 1)
    rgb = np.asarray(cell.convert("RGB"), float)
    hard = np.asarray(cell.getchannel("A"), float)[..., None] / 255
    hard = np.where(hard > 0.9, 1.0, 0.0)
    num = np.stack([np.asarray(Image.fromarray((rgb[..., c] * hard[..., 0]).astype("uint8")).filter(ImageFilter.GaussianBlur(2)), float) for c in range(3)], -1)
    den = np.asarray(Image.fromarray((hard[..., 0] * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(2)), float)[..., None] / 255
    rgb = np.where(hard > 0, rgb, num / np.maximum(den, 0.02))
    return Image.fromarray(np.dstack([rgb.clip(0, 255), a * 255]).astype("uint8"), "RGBA")


frames = matte(SRC, prop="ball")
k = WIDE / frames[0].width
cells = []
for i in FRAMES:
    f = frames[i]
    pad = Image.new("RGBA", (f.width, f.height + 40))
    pad.paste(f, (0, 0))
    at = (CROP[0] / k, (CROP[1] - TOP) / k, CROP[2] / k, (CROP[3] - TOP) / k)
    cells.append(smooth(pad.resize(CELL, Image.LANCZOS, box=at)))
for page in range(2):
    sheet = Image.new("RGBA", (CELL[0] * 3, CELL[1] * 6))
    for j, c in enumerate(cells[page * 18:page * 18 + 18]):
        sheet.paste(c, (j % 3 * CELL[0], j // 3 * CELL[1]))
    sheet.save(OUT / f"play_ball_{page}.png")
if "--conferir" in opts:
    to = Path(opts[opts.index("--conferir") + 1])
    to.mkdir(parents=True, exist_ok=True)
    board = Image.new("RGB", (4 * 480, 5 * 265), (200, 225, 190))
    for j, c in enumerate(cells[::2][:20]):
        c = c.resize((480, 265))
        board.paste(c, (j % 4 * 480, j // 4 * 265), c)
    board.save(to / "bola_bebe.jpg")
