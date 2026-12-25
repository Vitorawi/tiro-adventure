"""Peças da tela Dia e noite (e as patinhas da tela Crescimento).

Lê tools/art/crescer_dia_noite/fonte (Scenario; prompts no README de lá) e grava em game/assets/sprites/ui/day:
  day.webp, night.webp   a MESMA varanda de dia e de noite, ponto a ponto (o jogo mistura as duas com um shader)
  sun, moon, stars       recortes com folga de 2 px
  paw_gold/night/empty   a patinha inteira, a azul e a vazia, no mesmo quadro (o jogo mostra metade de cada)
Uso: py -X utf8 -I tools/crescer_art.py ; depois Godot --headless --path game --import, tools/web_lossy_imports.py e --import.
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/art/crescer_dia_noite/fonte"
OUT = ROOT / "game/assets/sprites/ui/day"
SCENE = 1200
PIECES = {"sun": (0, 0, 240), "moon": (1, 0, 240), "stars": (2, 0, 200),
          "paw_gold": (0, 1, 288), "paw_night": (1, 1, 288), "paw_empty": (2, 1, 288)}


def clean(image: Image.Image) -> Image.Image:
    """Tira a poeira quase transparente em volta do recorte."""
    alpha = image.getchannel("A").point(lambda a: 0 if a < 10 else a)
    image.putalpha(alpha)
    return image


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for source, name in (("dia_1", "day"), ("noite_1", "night")):
        image = Image.open(SRC / f"{source}.png").convert("RGB").resize((SCENE, SCENE), Image.LANCZOS)
        image.save(OUT / f"{name}.webp", quality=92, method=6)
    sheet = clean(Image.open(SRC / "pecas_1.png").convert("RGBA"))
    cell_w, cell_h = sheet.width // 3, sheet.height // 2
    for name, (col, row, side) in PIECES.items():
        cell = sheet.crop((col * cell_w, row * cell_h, (col + 1) * cell_w, (row + 1) * cell_h))
        cell = cell.crop(cell.getbbox())
        inner = side - 8
        k = min(inner / cell.width, inner / cell.height)
        cell = cell.resize((round(cell.width * k), round(cell.height * k)), Image.LANCZOS)
        frame = Image.new("RGBA", (side, side))
        frame.paste(cell, ((side - cell.width) // 2, (side - cell.height) // 2))
        frame.save(OUT / f"{name}.png")
        print(name, cell.size)


main()
