"""Ícones simples da barra das telas cheias que não vêm de nenhuma folha: virar a página do Álbum.
Uso: python3 tools/barra_icones_art.py  (depois, --import)"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageOps

OUT = Path(__file__).resolve().parents[1] / "game/assets/sprites/ui/album/book"
S = 4
INK, PAPER, SHADE, GOLD, LIGHT = "#6a3214", "#fff3dc", "#ecd2a4", "#f2a02c", "#ffd271"


def leaf() -> Image.Image:
    im = Image.new("RGBA", (192 * S, 192 * S))
    d = ImageDraw.Draw(im)
    b = lambda *v: [x * S for x in v]
    d.rounded_rectangle(b(26, 22, 140, 176), 18 * S, SHADE, INK, 8 * S)
    d.rounded_rectangle(b(38, 14, 152, 168), 18 * S, PAPER, INK, 8 * S)
    for y in (44, 62):
        d.rounded_rectangle(b(58, y, 118 if y == 44 else 98, y + 7), 3 * S, "#d9b98a")
    arrow = [(66, 98), (116, 98), (116, 74), (176, 114), (116, 154), (116, 130), (66, 130)]
    pts = [(x * S, y * S) for x, y in arrow]
    d.line(pts + pts[:2], INK, 20 * S, "curve")
    for p in pts:
        d.ellipse([p[0] - 10 * S, p[1] - 10 * S, p[0] + 10 * S, p[1] + 10 * S], INK)
    d.polygon(pts, GOLD)
    d.line([(72 * S, 105 * S), (122 * S, 105 * S)], LIGHT, 6 * S)
    return im.resize((192, 192), Image.LANCZOS)


one = leaf()
one.save(OUT / "leaf_next.png")
ImageOps.mirror(one).save(OUT / "leaf_back.png")
