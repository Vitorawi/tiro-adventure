"""Botão redondo do Livro de receitas (`cv_book.png`): a mesma bolinha de madeira do X (`cv_close.png`), sem o X gravado,
com o livro ilustrado de `home_notebook.png` recortado por cima.

  py -X utf8 -I tools/cook_book_icon_art.py   (depois: --import no Godot, mipmaps/generate=true)
Mesmo tamanho e mesmo alfa da `cv_close.png`: usa as mesmas medidas no CookV2.CORE.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
UI = ROOT / "game/assets/sprites/ui"

# --- bolinha lisa: apaga o X (pixels escuros do meio) puxando o veio horizontal dos dois lados ---
disc = Image.open(UI / "cook_v2/cv_close.png").convert("RGBA")
w, h = disc.size
cx, cy = w / 2.0 - 0.5, h / 2.0 - 1.0
glyph = Image.new("L", disc.size, 0)
px = disc.load()
gp = glyph.load()
for y in range(h):
    for x in range(w):
        r, g, b, a = px[x, y]
        if (x - cx) ** 2 + (y - cy) ** 2 <= (w * 0.34) ** 2 and r * 0.3 + g * 0.59 + b * 0.11 < 125:
            gp[x, y] = 255
glyph = glyph.filter(ImageFilter.MaxFilter(9))
gp = glyph.load()
src = disc.copy().load()
for y in range(h):
    x = 0
    while x < w:
        if not gp[x, y]:
            x += 1
            continue
        start = x
        while x < w and gp[x, y]:
            x += 1
        left, right = src[start - 2, y], src[x + 1, y]
        for i in range(start, x):
            t = (i - start + 1) / float(x - start + 1)
            px[i, y] = tuple(int(left[k] * (1 - t) + right[k] * t) for k in range(3)) + (px[i, y][3],)
soft = disc.filter(ImageFilter.GaussianBlur(2.2))
disc.paste(soft, (0, 0), glyph.filter(ImageFilter.GaussianBlur(1.5)))
disc.putalpha(Image.open(UI / "cook_v2/cv_close.png").convert("RGBA").getchannel("A"))

# --- o livro, recortado pelo contorno escuro (coordenadas em 5x da arte) ---
note = Image.open(UI / "home/home_notebook.png").convert("RGBA")
big = note.resize((note.width * 5, note.height * 5), Image.LANCZOS)
outline = [(266, 130), (290, 108), (332, 97), (630, 97), (660, 115), (669, 158), (684, 174), (688, 214), (710, 230), (715, 265),
           (674, 562), (657, 601), (628, 615), (300, 611), (252, 590), (220, 545), (220, 488), (259, 190)]
mask = Image.new("L", big.size, 0)
ImageDraw.Draw(mask).polygon(outline, fill=255)
big.putalpha(mask.filter(ImageFilter.GaussianBlur(1.5)))
book = big.crop(mask.getbbox())
height = int(round(h * 0.66))
book = book.resize((int(round(book.width * height / book.height)), height), Image.LANCZOS)
disc.alpha_composite(book, (int(round(cx - book.width / 2.0)), int(round(cy - book.height / 2.0))))
out = UI / "cook_v2/cv_book.png"
disc.save(out)
a = disc.getchannel("A").point(lambda v: 255 if v > 200 else 0)
print(out.name, disc.size, "borda", a.getbbox())
