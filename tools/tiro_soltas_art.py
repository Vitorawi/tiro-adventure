"""Figuras soltas do Tiro e ícones das roupas, todos tirados do desenho oficial (nada desenhado só para uma tela).

  python3 tools/tiro_soltas_art.py

- ui/missions/open_rola.png: o quadro de barriga para cima do conjunto dos joguinhos.
- ui/kitchen/skill_sniff.png: tools/art/tiro/figuras/soltas/faro_cozinha.png (Scenario, 4 créditos).
- ui/icons/outfit_*.png: a peça que ele veste na home; as que na home mostram só a frente usam o desenho do Caderno.
- web/loading/farm.webp: a abertura de Dentinhos em diante (o resto da abertura sai de prepare_loading_art.py).
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
UI = ROOT / "game/assets/sprites/ui"
WEAR = ROOT / "game/assets/sprites/dogs/tiro/dentinhos/wear"
WHOLE = ("explorer_backpack", "golden_cape", "knit_sweater", "rain_coat")


def fit(src: Path, size: int, to: Path, margin: int = 0) -> None:
    im = Image.open(src).convert("RGBA")
    im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 12 else 0).getbbox()).convert("RGBa")
    k = (size - 2 * margin) / max(im.size)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS).convert("RGBA")
    page = Image.new("RGBA", (size, size))
    page.paste(im, ((size - im.width) // 2, (size - im.height) // 2))
    page.save(to)


def main() -> None:
    fit(ROOT / "game/assets/sprites/dogs/tiro/puppy/game/belly_6.png", Image.open(UI / "missions/open_rola.png").width, UI / "missions/open_rola.png", 4)
    fit(ROOT / "tools/art/tiro/figuras/soltas/faro_cozinha.png", 224, UI / "kitchen/skill_sniff.png", 2)
    for old in sorted((UI / "icons").glob("outfit_*.png")):
        name = old.stem.removeprefix("outfit_")
        fit(UI / f"notebook/wear_{name}.png" if name in WHOLE else WEAR / f"{name}.png", 64, old, 2)
    fit(UI / "market/accessory_set.png", 64, UI / "icons/item_accessory_set.png", 2)
    for name in ("community_ribbon", "friends_scarf"):    # o Caderno mostrava outra peça, não a que ele veste
        book = UI / f"notebook/wear_{name}.png"
        fit(WEAR / f"{name}.png", max(Image.open(book).size), book, 4)
    farm = Image.open(ROOT / "tools/art/loading/tiro_carrot_chase_v3_shiny.png").convert("RGB").resize((941, 1672), Image.LANCZOS)
    farm.save(ROOT / "game/web/loading/farm.webp", quality=90, method=6)


if __name__ == "__main__":
    main()
