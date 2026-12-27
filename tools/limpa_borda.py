#!/usr/bin/env python3
"""Tira o resto de papel que ficou em volta de um botão recortado (o risco claro e serrilhado fora do contorno escuro).

    python3 tools/limpa_borda.py game/assets/sprites/ui/home/mission_go.png

Tudo que está do lado de fora e é mais claro que o contorno vira transparente, com a beira suave; o arquivo sai no mesmo
tamanho. Rodar de novo num botão já limpo não muda nada de visível.
"""
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

PAPER = (250, 213, 170)  # o cartão creme de onde o botão saiu


def clean(image: Image.Image) -> Image.Image:
    size = image.size
    image = image.convert("RGBA")
    canvas = Image.new("RGBA", (size[0] + 4, size[1] + 4), (*PAPER, 255))
    canvas.alpha_composite(image, (2, 2))
    light = canvas.convert("L")
    dark, paper = 30, Image.new("RGB", (1, 1), PAPER).convert("L").getpixel((0, 0))
    ramp = light.point(lambda v: max(0, min(255, (paper - 14 - v) * 255 // (paper - 14 - dark))))  # 0 = papel, 255 = contorno
    flood = ramp.point(lambda v: min(v, 200))
    ImageDraw.floodfill(flood, (0, 0), 255, thresh=170)
    outside = flood.point(lambda v: 255 if v == 255 else 0)
    near = ImageChops.invert(outside).filter(ImageFilter.MaxFilter(5))  # só a beira do contorno: o risco solto lá fora some
    alpha = Image.composite(ImageChops.darker(ramp, near), Image.new("L", canvas.size, 255), outside)
    ink = Image.new("RGB", canvas.size, (38, 6, 2))
    rgb = Image.composite(ink, canvas.convert("RGB"), outside)
    result = Image.merge("RGBA", (*rgb.split(), alpha))
    box = alpha.point(lambda v: 255 if v > 24 else 0).getbbox()
    return _smooth(result.crop(box).resize(size, Image.LANCZOS), ink.getpixel((0, 0)))


def _smooth(image: Image.Image, ink: tuple) -> Image.Image:
    """Refaz a beira com uma curva lisa: o contorno que saiu dentado da tesoura fica redondo, sem fiapos."""
    size, big = image.size, (image.width * 4, image.height * 4)
    shape = Image.new("L", (big[0] + 80, big[1] + 80), 0)
    shape.paste(image.getchannel("A").resize(big, Image.BICUBIC), (40, 40))
    shape = shape.filter(ImageFilter.GaussianBlur(9)).point(lambda v: max(0, min(255, (v - 118) * 12)))
    shape = shape.crop((40, 40, 40 + big[0], 40 + big[1])).resize(size, Image.LANCZOS)
    under = Image.new("RGBA", size, (*ink, 255))
    under.alpha_composite(image)
    under.putalpha(shape)
    return under


if __name__ == "__main__":
    for path in sys.argv[1:]:
        clean(Image.open(path)).save(path)
        print(path)
