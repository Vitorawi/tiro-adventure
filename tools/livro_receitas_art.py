#!/usr/bin/env python3
"""Arte do Livro de receitas (docs/plans/livro_receitas/README.md): o livro aberto, a folha que vira, a tábua da prateleira,
a medalha e as cinco tigelas de cada tipo de prato, da simples à do mestre.

Fontes do Scenario em tools/art/livro_receitas/fonte/; grava em game/assets/sprites/ui/recipe_book/. Depois rode
`godot --headless --path game --import` e `python3 tools/web_lossy_imports.py`. Uso: python3 tools/livro_receitas_art.py
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "tools/art/livro_receitas/fonte"
UI = ROOT / "game/assets/sprites/ui"
OUT = UI / "recipe_book"
KINDS = ("papinha", "petisco", "sopinha", "biscoito", "mingau")
BOWL = (420, 360)  # moldura de recorte: toda tigela apoiada na mesma linha
BOWL_OUT = (210, 180)


def tight(image):
    image = image.convert("RGBA")
    return image.crop(image.getchannel("A").point(lambda a: 255 if a > 20 else 0).getbbox())


def save(image, name):
    image.save(OUT / f"{name}.png")
    print(name, image.size)


def book():
    sheet = Image.open(SOURCE / "livro.webp").convert("RGBA")
    save(sheet.crop((18, 0, 1520, 860)).resize((1086, 622), Image.LANCZOS), "book")  # 3x: a tela estica só o miolo (210 a 340)
    save(sheet.crop((772, 168, 1392, 702)).resize((440, 380), Image.LANCZOS), "leaf")


def bowls():
    sheet = Image.open(SOURCE / "tigelas_mestre.webp").convert("RGBA")
    rows, columns = (0, 410, 785, 1165, 1555, 2000), (0, 365, 795, 1200, 1600)
    for r, kind in enumerate(KINDS):
        plain = tight(Image.open(OUT / f"rb_bowl_{kind}.png"))
        steps = [plain.resize((315, round(plain.height * 315 / plain.width)), Image.LANCZOS)]
        steps += [tight(sheet.crop((columns[c], rows[r], columns[c + 1], rows[r + 1]))) for c in range(4)]
        for s, image in enumerate(steps):
            frame = Image.new("RGBA", BOWL)
            image.thumbnail(BOWL, Image.LANCZOS)
            frame.alpha_composite(image, ((BOWL[0] - image.width) // 2, BOWL[1] - image.height))
            save(frame.resize(BOWL_OUT, Image.LANCZOS), f"title_{kind}_{s + 1}")


def main():
    book()
    bowls()
    save(Image.open(UI / "bag/shelf_silo.png").convert("RGBA").crop((120, 24, 552, 110)), "rack")


main()
