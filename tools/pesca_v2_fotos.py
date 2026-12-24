"""Recorta as quatro ilustracoes das lendas (tools/art/pesca_v2/fonte/fotos.png, 2x2) para o Album.

py -3 -I tools/pesca_v2_fotos.py ; depois --import no Godot.
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "tools/art/pesca_v2/fonte/fotos.png"
OUT = ROOT / "game/assets/sprites/ui/album/illustrated"
BORDER = 6
SIZE = 768
# Ordem dos quadrantes: cima-esquerda, cima-direita, baixo-esquerda, baixo-direita.
IDS = ["s_golden_fish", "a_legend_barriguda", "a_legend_relampago", "a_legend_vovo"]


def main() -> None:
    sheet = Image.open(SOURCE).convert("RGB")
    half_w, half_h = sheet.width // 2, sheet.height // 2
    for index, photo_id in enumerate(IDS):
        left, top = (index % 2) * half_w, (index // 2) * half_h
        box = (left + BORDER, top + BORDER, left + half_w - BORDER, top + half_h - BORDER)
        sheet.crop(box).resize((SIZE, SIZE), Image.LANCZOS).save(OUT / f"{photo_id}.png", optimize=True)
        print(photo_id, box)


if __name__ == "__main__":
    main()
