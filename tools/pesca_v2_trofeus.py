"""Troféus das lendas no chão da Casa: recorta a folha `trofeus.png` (Barriguda, Relâmpago, Vovô) com o pedestal
no mesmo ponto nos três, em 4x (o objeto da sala usa "scale": 0.25).
py -X utf8 tools/pesca_v2_trofeus.py ; depois --import no Godot."""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SHEET = ROOT / "tools/art/pesca_v2/fonte/trofeus.png"
OUT = ROOT / "game/assets/sprites/areas/house"
IDS = ["legend_barriguda", "legend_relampago", "legend_vovo"]
HEIGHT = 62 * 4  # altura na sala x4


def main() -> None:
    sheet = Image.open(SHEET).convert("RGBA")
    alpha = sheet.getchannel("A").point(lambda v: 0 if v < 12 else v)
    sheet.putalpha(alpha)
    width = sheet.width / 3
    cells = []
    for i in range(3):
        cell = sheet.crop((round(i * width), 0, round((i + 1) * width), sheet.height))
        box = cell.getbbox()
        # Meio do pedestal: a faixa de baixo do desenho.
        foot = cell.crop((0, box[3] - 60, cell.width, box[3])).getbbox()
        cells.append((cell, box, (foot[0] + foot[2]) / 2))
    half = max(max(c - b[0], b[2] - c) for _, b, c in cells)
    top = min(b[1] - b[3] for _, b, _ in cells)
    scale = HEIGHT / -top
    for name, (cell, box, center) in zip(IDS, cells):
        canvas = Image.new("RGBA", (round(half * 2) + 8, -top + 4))
        canvas.alpha_composite(cell.crop(box), (round(half + 4 - (center - box[0])), canvas.height - (box[3] - box[1])))
        premul = canvas.convert("RGBa").resize((round(canvas.width * scale), round(canvas.height * scale)), Image.LANCZOS)
        premul.convert("RGBA").save(OUT / f"trophy_{name}.png")
        print(name, premul.size)


main()
