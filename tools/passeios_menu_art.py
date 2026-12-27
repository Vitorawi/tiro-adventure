"""Cenas do menu de passeios (`ui/walks/scene_<rota>.webp`): cada caminho vira um rolo horizontal sem emenda,
mais o pedaço do cartão (`card_<rota>.webp`).

Uso: python3 tools/passeios_menu_art.py   (depois: Godot --import e tools/web_lossy_imports.py)
Fontes: tools/art/passeios_menu/fonte/ (Scenario) e tools/art/praca_e_mata/fonte/P7_*_far.jpg.
"""
from pathlib import Path

from PIL import Image

from praca_mata_art import seamless

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game/assets/sprites/ui/walks"
NEW = ROOT / "tools/art/passeios_menu/fonte"
OLD = ROOT / "tools/art/praca_e_mata/fonte"
SIZE = (1200, 440)
THUMB = (310, 202)
THUMB_LEFT: dict[str, int] = {}

# rota: (arquivo, topo do recorte, altura do recorte). O caminho por onde eles andam fica no pé do recorte.
SCENES = {
    "park_loop": (OLD / "P7_praca_far.jpg", 180, 540),
    "flower_street": (OLD / "P7_flores_far.jpg", 180, 540),
    "forest_trail": (OLD / "P7_bosque_far.jpg", 180, 540),
    "sunset_walk": (OLD / "P7_porsol_far.jpg", 180, 540),
    "park_lookout": (OLD / "P7_mirante_far.jpg", 180, 540),
    "village_fair": (NEW / "feirinha.jpg", 130, 540),
    "creek_walk": (NEW / "prado.jpg", 115, 540),
    "bird_clearing": (NEW / "clareira.jpg", 130, 540),
    "hill_view": (NEW / "morro.jpg", 180, 540),
}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for route, (source, top, height) in SCENES.items():
        image = seamless(Image.open(source).convert("RGB"))
        image = image.crop((0, top, image.width, top + height)).resize(SIZE, Image.LANCZOS)
        image.save(OUT / f"scene_{route}.webp", quality=86, method=6)
        # O cartão da grade usa um pedaço pequeno: abrir o menu não carrega as nove cenas inteiras.
        left = THUMB_LEFT.get(route, 120)
        image.crop((left, 0, left + 620, SIZE[1])).resize(THUMB, Image.LANCZOS).save(OUT / f"card_{route}.webp", quality=86, method=6)


if __name__ == "__main__":
    main()
