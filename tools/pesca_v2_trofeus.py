"""Trofeus das lendas na parede da Casa: placa de madeira (ui/lake/plaque.png) + o peixe calmo, inclinados como a parede.

Saida em 4x (o objeto da sala usa "scale": 0.25): game/assets/sprites/areas/house/trophy_<lenda>.png.
py -3 -I tools/pesca_v2_trofeus.py ; depois --import no Godot.
"""
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
LAKE = ROOT / "game/assets/sprites/ui/lake"
OUT = ROOT / "game/assets/sprites/areas/house"
IDS = ["legend_barriguda", "legend_relampago", "legend_vovo"]
SCALE = 4
CANVAS = (42 * SCALE, 48 * SCALE)  # tamanho na sala x4
SHIELD = (32 * SCALE, 39 * SCALE)
FISH_WIDTH = 39 * SCALE
SLOPE = 0.40  # a parede esquerda sobe para a direita
TILT = 22.0


def shear(image: Image.Image, slope: float) -> Image.Image:
    """Cada coluna sobe conforme anda para a direita (desenho colado na parede)."""
    rise = round(image.width * slope)
    return image.transform((image.width, image.height + rise), Image.AFFINE,
                           (1, 0, 0, slope, 1, -rise), Image.BICUBIC)


def shadow(image: Image.Image, alpha: float) -> Image.Image:
    mask = image.getchannel("A").point(lambda v: round(v * alpha))
    out = Image.new("RGBA", image.size, (70, 28, 10, 0))
    out.putalpha(mask)
    return out.filter(ImageFilter.GaussianBlur(SCALE * 0.8))


def outline(image: Image.Image) -> Image.Image:
    """Borda creme com fio escuro, como um adesivo: o peixe se destaca da madeira e do azulejo."""
    pad = SCALE * 3
    big = Image.new("RGBA", (image.width + pad * 2, image.height + pad * 2))
    big.alpha_composite(image, (pad, pad))
    alpha = big.getchannel("A").point(lambda v: 255 if v > 60 else 0)
    out = Image.new("RGBA", big.size)
    for grow, color in ((SCALE * 2 - 1, (74, 36, 18)), (SCALE + 1, (255, 240, 205))):
        ring = Image.new("RGBA", big.size, color + (0,))
        ring.putalpha(alpha.filter(ImageFilter.MaxFilter(grow | 1)).filter(ImageFilter.GaussianBlur(0.8)))
        out.alpha_composite(ring)
    out.alpha_composite(big)
    return out


def build(legend: str, plaque: Image.Image) -> Image.Image:
    canvas = Image.new("RGBA", CANVAS)
    board = shear(plaque.resize(SHIELD, Image.LANCZOS), SLOPE)
    fish = Image.open(LAKE / f"fish_{legend}.png").convert("RGBA")
    fish = fish.crop(fish.getbbox())
    fish = fish.resize((FISH_WIDTH, round(fish.height * FISH_WIDTH / fish.width)), Image.LANCZOS)
    fish = outline(fish).rotate(TILT, Image.BICUBIC, expand=True)
    fish = fish.crop(fish.getbbox())

    def put(layer: Image.Image, dx: int, dy: int) -> None:
        x = (CANVAS[0] - layer.width) // 2 + dx
        y = (CANVAS[1] - layer.height) // 2 + dy
        full = Image.new("RGBA", CANVAS)
        full.paste(layer, (x, y))
        canvas.alpha_composite(full)

    put(shadow(board, 0.45), SCALE * 2, SCALE * 2)
    put(board, 0, 0)
    put(shadow(fish, 0.55), SCALE, SCALE * 2)
    put(fish, 0, 0)
    return canvas


def main() -> None:
    plaque = Image.open(LAKE / "plaque.png").convert("RGBA")
    plaque = plaque.crop(plaque.getbbox())
    for legend in IDS:
        build(legend, plaque).save(OUT / f"trophy_{legend}.png", optimize=True)
        print(legend)


if __name__ == "__main__":
    main()
