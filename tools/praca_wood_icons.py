"""Ícones provisórios de 32 px dos itens de madeira da etapa 06 do plano "Praça e mata".

Desenhados em código (pixel art simples, fundo transparente) até a etapa de arte (E10, folha P6).
Gera game/assets/sprites/ui/icons/item_<id>.png. Rodar:  py -X utf8 -I tools/praca_wood_icons.py
Depois: godot --headless --path game --import
"""
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "game" / "assets" / "sprites" / "ui" / "icons"

LINE = (62, 38, 20, 255)
WOOD = (196, 138, 76, 255)
WOOD_LIGHT = (222, 170, 104, 255)
WOOD_DARK = (140, 92, 48, 255)
ROOF = (178, 70, 56, 255)
ROOF_DARK = (132, 48, 40, 255)
THREAD = (238, 232, 214, 255)
THREAD_SHADE = (196, 188, 164, 255)
GREEN = (96, 160, 80, 255)


def canvas() -> tuple[Image.Image, ImageDraw.ImageDraw]:
    image = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    return image, ImageDraw.Draw(image)


def box(draw: ImageDraw.ImageDraw, rect: tuple[int, int, int, int], fill, outline=LINE) -> None:
    draw.rectangle(rect, fill=fill, outline=outline)


def crate() -> Image.Image:
    image, d = canvas()
    box(d, (3, 8, 28, 27), WOOD)
    for y in (13, 18, 23):
        d.line((4, y, 27, y), fill=WOOD_DARK)
    box(d, (3, 8, 28, 12), WOOD_LIGHT)
    d.line((4, 9, 27, 9), fill=WOOD)
    # tábuas em X na frente
    d.line((6, 14, 25, 26), fill=LINE)
    d.line((25, 14, 6, 26), fill=LINE)
    for x, y in ((5, 10), (26, 10), (5, 25), (26, 25)):
        d.point((x, y), fill=LINE)
    return image


def stool() -> Image.Image:
    image, d = canvas()
    box(d, (5, 8, 26, 14), WOOD_LIGHT)
    d.line((6, 9, 25, 9), fill=(240, 200, 140, 255))
    d.line((6, 13, 25, 13), fill=WOOD_DARK)
    for x0 in (7, 22):
        box(d, (x0, 14, x0 + 3, 27), WOOD)
    box(d, (14, 14, 17, 25), WOOD_DARK)
    d.line((8, 21, 23, 21), fill=LINE)
    return image


def birdhouse() -> Image.Image:
    image, d = canvas()
    box(d, (8, 12, 24, 28), WOOD)
    d.line((9, 16, 23, 16), fill=WOOD_DARK)
    d.line((9, 22, 23, 22), fill=WOOD_DARK)
    d.polygon([(4, 13), (16, 3), (28, 13)], fill=ROOF, outline=LINE)
    d.line((9, 11, 23, 11), fill=ROOF_DARK)
    d.ellipse((13, 15, 19, 21), fill=LINE)
    d.rectangle((14, 24, 18, 25), fill=WOOD_LIGHT, outline=LINE)
    return image


def garden_fence() -> Image.Image:
    image, d = canvas()
    for i in range(5):
        x = 3 + i * 5
        d.polygon([(x, 8), (x + 2, 5), (x + 4, 8), (x + 4, 27), (x, 27)], fill=WOOD_LIGHT, outline=LINE)
        d.line((x + 1, 9, x + 1, 26), fill=WOOD)
    for y in (12, 21):
        d.rectangle((2, y, 29, y + 2), fill=WOOD_DARK, outline=LINE)
    d.rectangle((0, 27, 31, 29), fill=GREEN, outline=None)
    return image


def fishing_line() -> Image.Image:
    image, d = canvas()
    box(d, (6, 6, 25, 9), WOOD_DARK)
    box(d, (6, 22, 25, 25), WOOD_DARK)
    box(d, (9, 9, 22, 22), THREAD)
    for y in range(11, 22, 3):
        d.line((10, y, 21, y), fill=THREAD_SHADE)
    d.line((9, 9, 9, 22), fill=LINE)
    d.line((22, 9, 22, 22), fill=LINE)
    d.line((22, 18, 28, 24), fill=THREAD_SHADE)
    d.line((28, 24, 28, 28), fill=THREAD_SHADE)
    return image


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, make in (("crate", crate), ("stool", stool), ("birdhouse", birdhouse),
                       ("garden_fence", garden_fence), ("fishing_line", fishing_line)):
        path = OUT / f"item_{name}.png"
        make().save(path)
        print("gravado", path)


if __name__ == "__main__":
    main()
