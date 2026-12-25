#!/usr/bin/env python3
"""Recorta a arte dos menus de brincar e de truques (game/assets/sprites/ui/play/).

Fontes em tools/art/menu_brincar/fonte/ (Scenario):
  praca.png     fundo da Praça, na mesma composição do quintal da aula
  nina.png      a Nina de corpo inteiro em quatro poses (o filhotinho da esquerda sobra e sai)
  caixote.png   o caixote de brinquedos: vira a parte de trás e a da frente

Uso: python3 tools/menu_brincar_art.py ; depois `godot --headless --path game --import`.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/art/menu_brincar/fonte"
OUT = ROOT / "game/assets/sprites/ui/play"
NINA_TALL = 520  # altura da pose mais alta, em pixels do arquivo
NINA_COLUMNS = [(16, 453), (453, 820), (820, 1163), (1163, 1536)]
PUPPY = (216, 520)  # o filhotinho que sobrou: tudo à esquerda e abaixo disto
CRATE_WIDE = 1080
RIM_Y = 113  # linha de cima da tábua da frente do caixote, na fonte
RIM_X = (153, 1131)  # entre os dois postes da frente


def shrink(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    """Reduz com a cor multiplicada pelo alfa, senão a borda escurece."""
    a = np.asarray(image.convert("RGBA")).astype(np.float32) / 255.0
    a[..., :3] *= a[..., 3:4]
    planes = [np.asarray(Image.fromarray(a[..., i]).resize(size, Image.LANCZOS)) for i in range(4)]
    out = np.stack(planes, -1)
    alpha = np.clip(out[..., 3:4], 0, 1)
    rgb = np.where(alpha > 0.002, out[..., :3] / np.maximum(alpha, 0.002), 0)
    return Image.fromarray((np.clip(np.concatenate([rgb, alpha], -1), 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


def nina() -> dict:
    pixels = np.asarray(Image.open(SRC / "nina.png").convert("RGBA")).copy()
    pixels[PUPPY[1] :, : PUPPY[0], 3] = 0
    solid = pixels[..., 3] > 24
    boxes = []
    for left, right in NINA_COLUMNS:
        ys, xs = np.where(solid[:, left:right])
        boxes.append((left + int(xs.min()) - 2, int(ys.min()) - 2, left + int(xs.max()) + 3, int(ys.max()) + 3))
    scale = NINA_TALL / max(b[3] - b[1] for b in boxes)
    info = {}
    for index, box in enumerate(boxes):
        cut = Image.fromarray(pixels, "RGBA").crop(box)
        size = (round(cut.width * scale), round(cut.height * scale))
        shrink(cut, size).save(OUT / f"nina_{index}.png")
        # O pé: meio do que toca o chão, para as poses trocarem sem escorregar.
        low = np.where(solid[box[3] - 40 : box[3], box[0] : box[2]])[1]
        info[f"nina_{index}"] = {"size": list(size), "foot": [round((int(low.min()) + int(low.max())) / 2 * scale), size[1] - 2]}
    return info


def crate() -> dict:
    image = Image.open(SRC / "caixote.png").convert("RGBA")
    box = image.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
    scale = CRATE_WIDE / (box[2] - box[0])
    whole = image.crop(box)
    size = (CRATE_WIDE, round(whole.height * scale))
    front = np.asarray(image).copy()
    front[: RIM_Y, RIM_X[0] : RIM_X[1], 3] = 0
    rim = round((RIM_Y - box[1]) * scale)
    back = shrink(whole, size).crop((0, 0, CRATE_WIDE, rim + 30))
    back.save(OUT / "crate_back.png")
    shrink(Image.fromarray(front, "RGBA").crop(box), size).save(OUT / "crate_front.png")
    return {"crate": {"size": list(size), "rim": rim, "inner": [round((x - box[0]) * scale) for x in RIM_X]}}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    data = nina() | crate()
    Image.open(SRC / "praca.png").convert("RGB").save(OUT / "praca.webp", quality=90, method=6)
    print(json.dumps(data, indent=1))


if __name__ == "__main__":
    main()
