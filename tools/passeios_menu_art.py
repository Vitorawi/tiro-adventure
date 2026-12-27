"""Cenas do menu de passeios (`ui/walks/scene_<rota>.webp`): cada caminho vira um rolo horizontal sem emenda,
mais a versão pequena do cartão (`card_<rota>.webp`, metade do tamanho e também sem emenda).
Volta na praça e Rua das Flores usam o cenário da corrida (`ui/leash/course/`): o céu vira a cena, e o fundo do meio
(`mid_<rota>.webp`) e o chão (`floor_<rota>.webp`) são camadas soltas, que passam em velocidades diferentes.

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
THUMB = (600, 220)
COURSE = ROOT / "game/assets/sprites/ui/leash/course"
MID_TALL = 262    # altura do fundo do meio, nos pontos da cena
FLOOR_ZOOM = 0.66

# rota: (arquivo, topo do recorte, altura do recorte). O caminho por onde eles andam fica no pé do recorte.
SCENES = {
    "forest_trail": (OLD / "P7_bosque_far.jpg", 180, 540),
    "sunset_walk": (OLD / "P7_porsol_far.jpg", 180, 540),
    "park_lookout": (OLD / "P7_mirante_far.jpg", 180, 540),
    "village_fair": (NEW / "feirinha.jpg", 130, 540),
    "creek_walk": (NEW / "prado.jpg", 115, 540),
    "bird_clearing": (NEW / "clareira.jpg", 130, 540),
    "hill_view": (NEW / "morro.jpg", 180, 540),
}

# rota da corrida: (pasta do cenário, topo do recorte do céu)
LAYERED = {"park_loop": (COURSE, 385), "flower_street": (COURSE / "flores", 330)}


def save(image: Image.Image, name: str) -> None:
    image.save(OUT / f"{name}.webp", quality=86, method=6)


def layers(route: str, folder: Path, top: int) -> Image.Image:
    """Grava o fundo do meio e o chão da corrida e devolve o céu no tamanho da cena."""
    mid = Image.open(folder / "mid.webp").convert("RGBA")
    mid = mid.crop((0, 3, mid.width, mid.height - 2))
    save(mid.resize((round(mid.width * MID_TALL / mid.height), MID_TALL), Image.LANCZOS), f"mid_{route}")
    floor = Image.open(folder / "ground_mid.png").convert("RGBA")
    save(floor.resize((round(floor.width * FLOOR_ZOOM), round(floor.height * FLOOR_ZOOM)), Image.LANCZOS), f"floor_{route}")
    sky = Image.open(folder / "sky.webp").convert("RGB")
    return sky.crop((0, top, sky.width, top + round(sky.width * SIZE[1] / SIZE[0]))).resize(SIZE, Image.LANCZOS)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for route, (folder, top) in LAYERED.items():
        image = layers(route, folder, top)
        save(image, f"scene_{route}")
        save(image.resize(THUMB, Image.LANCZOS), f"card_{route}")
    for route, (source, top, height) in SCENES.items():
        image = seamless(Image.open(source).convert("RGB"))
        image = image.crop((0, top, image.width, top + height)).resize(SIZE, Image.LANCZOS)
        save(image, f"scene_{route}")
        save(image.resize(THUMB, Image.LANCZOS), f"card_{route}")  # abrir o menu não carrega as nove cenas inteiras


if __name__ == "__main__":
    main()
