#!/usr/bin/env python3
"""Guia cinza e borrado das poses dos joguinhos, para desenhar a mesma folha em outra fase do Tiro.
O gerador copia dele só a pose, a posição e a altura: sem o cinza e o borrão ele copia também a cara do bebê.
Uso: python3 tools/tiro_jogo_pranchas.py SAIDA folha [folha ...]
     (até três folhas de tools/art/tiro/jogo/fonte/ por guia; saem empilhadas: blocos A, B e C)
Como usar o guia: docs/plans/sprites_tiro/FASE_NOVA.md, passo 4."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

SRC = Path(__file__).resolve().parent.parent / "tools/art/tiro/jogo/fonte"
W, H, TOP = 1100, 733, 28


def main(out: Path, names: list) -> None:
    guide = Image.new("RGB", (W, (H + TOP) * len(names)), "white")
    pen = ImageDraw.Draw(guide)
    for n, name in enumerate(names):
        sheet = Image.open(SRC / f"{name}.webp").convert("RGBA").resize((W, H), Image.LANCZOS)
        flat = Image.new("RGBA", (W, H), "white")
        flat.alpha_composite(sheet)
        top = n * (H + TOP)
        guide.paste(flat.convert("L").filter(ImageFilter.GaussianBlur(5)).convert("RGB"), (0, top + TOP))
        pen.text((8, top + 6), "ABC"[n], fill="black")
        pen.line((0, top, W, top), fill="black", width=2)
    out.parent.mkdir(parents=True, exist_ok=True)
    guide.save(out)


if __name__ == "__main__":
    if not 3 <= len(sys.argv) <= 5:
        sys.exit(__doc__)
    main(Path(sys.argv[1]), sys.argv[2:])
