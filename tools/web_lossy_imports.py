"""Imagens ilustradas grandes entram no pacote como WebP com perda (qualidade 0,8).

No navegador o Godot mantém o .pck inteiro na memória; no iPhone isso derrubava
a página (pisca e recarrega). Sem perda, o álbum e os clipes do bebê somavam
~200 MB; com perda em qualidade alta ficam 4-5x menores, sem diferença visível.

Só muda os .import (as PNGs de origem ficam intactas). Idempotente.
Depois rode:  godot --headless --path game --import

Preservados sem perda: a respiração aprovada do bebê (regra da idle congelada)
e as referências de identidade (recortes exatos dos avatares).
Uso:  py -X utf8 -I tools/web_lossy_imports.py [--check]
"""
import re
import struct
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parent.parent / "game"
QUALITY = "0.8"
GLOBS = [
    "assets/sprites/ui/album/illustrated/*.png.import",
    "assets/sprites/ui/album/rarities/*/*.png.import",
    "assets/sprites/dogs/tiro/puppy/home/*.png.import",
    "assets/sprites/dogs/tiro/dentinhos/home/*.png.import",
]
# Ilustrações dos minijogos e das telas (24/12/2026: o pacote tinha voltado a 242 MB e o iPhone reiniciou no meio
# de um jogo). Pasta nova de arte ilustrada: acrescente aqui. Peça pequena (< 128x128) fica sem perda: não pesa.
ART = [
    "assets/sprites/ui/walks",
    "assets/sprites/ui/map", "assets/sprites/ui/play", "assets/sprites/ui/path",
    "assets/sprites/ui/leash", "assets/sprites/ui/stage", "assets/sprites/ui/trick", "assets/sprites/ui/yard",
    "assets/sprites/ui/lake", "assets/sprites/ui/cook_together", "assets/sprites/ui/cook_ui", "assets/sprites/ui/cook_v2",
    "assets/sprites/ui/ceremony", "assets/sprites/ui/intro", "assets/sprites/ui/recipe_book", "assets/sprites/ui/home",
    "assets/sprites/ui/album/frames", "assets/sprites/ui/album/book", "assets/sprites/ui/album/sketch", "assets/sprites/areas/farm", "assets/sprites/ui/horta", "assets/sprites/areas/house/apartment",
    "assets/sprites/dogs/tiro/puppy/map", "assets/sprites/dogs/tiro/puppy/game", "assets/sprites/dogs/tiro/dentinhos/game", "assets/sprites/dogs/tiro/dentinhos/ui", "assets/sprites/dogs/tiro/dentinhos/walk", "assets/sprites/characters/iso", "assets/sprites/areas/house/casa",
    "assets/sprites/ui/missions", "assets/sprites/ui/day", "assets/sprites/ui/market", "assets/sprites/ui/pen", "assets/sprites/ui/bag",
    "assets/sprites/ui/kitchen", "assets/sprites/ui/marks", "assets/sprites/ui/workshop",
    "assets/sprites/ui/growth", "assets/sprites/ui/notebook", "assets/sprites/ui/orchard", "assets/sprites/areas/park/praca",
]
ART_MIN = 128 * 128
KEEP_DIRS = ()
KEEP_LOSSLESS = {"idle_breathe.png.import", "reference.png.import",
                 "reference_front.png.import", "reference_head.png.import"}


def wanted(text: str) -> str:
    text = re.sub(r"compress/mode=\d", "compress/mode=1", text)
    return re.sub(r"compress/lossy_quality=[0-9.]+", "compress/lossy_quality=" + QUALITY, text)


def png_area(path: Path) -> int:
    """Largura x altura lidas do cabeçalho do PNG (0 se não for PNG)."""
    with open(path, "rb") as file:
        head = file.read(24)
    return struct.unpack(">I", head[16:20])[0] * struct.unpack(">I", head[20:24])[0] if head[1:4] == b"PNG" else 0


def art_imports() -> list:
    out = []
    for folder in ART:
        for path in sorted([*(GAME / folder).rglob("*.png.import"), *(GAME / folder).rglob("*.webp.import")]):
            source = path.with_suffix("")
            if any(keep in path.as_posix() for keep in KEEP_DIRS) or not source.exists():
                continue
            if source.suffix == ".webp" or png_area(source) >= ART_MIN:  # .webp aqui é sempre fundo grande
                out.append(path)
    return out


def main() -> int:
    check = "--check" in sys.argv
    changed = total = 0
    for group in [sorted(GAME.glob(pattern)) for pattern in GLOBS] + [art_imports()]:
        for path in group:
            if path.name in KEEP_LOSSLESS:
                continue
            total += 1
            text = path.read_text(encoding="utf-8")
            new = wanted(text)
            if new != text:
                changed += 1
                if not check:
                    path.write_text(new, encoding="utf-8", newline="\n")
    verb = "fora do padrão" if check else "alterados"
    print(f"WEB LOSSY: {total} imagens, {changed} {verb}")
    return 1 if check and changed else 0


if __name__ == "__main__":
    sys.exit(main())
