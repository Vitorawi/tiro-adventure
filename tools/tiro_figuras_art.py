#!/usr/bin/env python3
"""Figuras soltas do Tiro numa fase (Dentinhos em diante): rostinho do Caderno, carinhas do paladar, o leitor e a tela do crescer.
Entrada: tools/art/tiro/figuras/<corpo>/{rostos,leitor,sentado}.webp. Saída: game/assets/sprites/dogs/tiro/<corpo>/ui/.
Uso: python3 tools/tiro_figuras_art.py dentinhos; depois --import e tools/web_lossy_imports.py."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from crescer_lugares_art import a_lapis
from tiro_clipe_cortar import cut

ROOT = Path(__file__).resolve().parent.parent


def clean(im: Image.Image) -> Image.Image:
    """Só o desenho: o gerador deixa um halo fraco em volta."""
    a = np.array(im.convert("RGBA"))
    lab, n = nd.label(a[..., 3] > 60)
    big = 1 + int(np.argmax(nd.sum(a[..., 3] > 60, lab, range(1, n + 1))))
    a[..., 3] = np.where(nd.binary_dilation(lab == big, iterations=2), a[..., 3], 0)
    return Image.fromarray(a)


def fit(im: Image.Image, w: int, h: int, pad: int = 2) -> Image.Image:
    im = im.crop(im.getbbox())
    k = min((w - pad * 2) / im.width, (h - pad * 2) / im.height)
    im = im.convert("RGBa").resize((round(im.width * k), round(im.height * k)), Image.LANCZOS).convert("RGBA")
    out = Image.new("RGBA", (w, h))
    out.paste(im, ((w - im.width) // 2, (h - im.height) // 2))
    return out


def main() -> None:
    body = sys.argv[1]
    src, out = ROOT / f"tools/art/tiro/figuras/{body}", ROOT / f"game/assets/sprites/dogs/tiro/{body}/ui"
    out.mkdir(parents=True, exist_ok=True)
    faces = Image.open(src / "rostos.webp").convert("RGBA")
    half = faces.width // 2
    for i, (name, w, h) in enumerate([("face", 180, 136), ("taste_liked", 192, 192), ("taste_odd", 192, 192), ("taste_grimace", 192, 192)]):
        x, y = i % 2 * half, i // 2 * half
        fit(clean(faces.crop((x, y, x + half, y + half))), w, h, 1).save(out / f"{name}.png", optimize=True)
    # O leitor: oito bustos na mesma linha da mesa e no meio do cachecol, na fita do Caderno (330 x 273 cada).
    sheet = Image.open(src / "leitor.webp").convert("RGBA")
    cw, ch = sheet.width // 4, sheet.height // 2
    cells = [clean(sheet.crop((i % 4 * cw, i // 4 * ch, i % 4 * cw + cw, i // 4 * ch + ch))) for i in range(8)]
    k = 236 / (cells[0].getbbox()[3] - cells[0].getbbox()[1])
    strip = Image.new("RGBA", (330 * 8, 273))
    for i, cell in enumerate(cells):
        a = np.array(cell)
        scarf = (a[..., 3] > 200) & (a[..., 0] > 190) & (a[..., 1] > 130) & (a[..., 2] < 70)   # amarelo do cachecol
        rows = np.nonzero(scarf.sum(axis=1) > 60)[0]
        xs = np.nonzero(scarf[rows.min():rows.min() + 40].any(axis=0))[0]
        middle, bottom = (xs.min() + xs.max()) / 2, cell.getbbox()[3]
        small = cell.convert("RGBa").resize((round(cell.width * k), round(cell.height * k)), Image.LANCZOS).convert("RGBA")
        page = Image.new("RGBA", (330, 273))
        left, right = small.getbbox()[0], small.getbbox()[2]
        x = min(max(round(165 - middle * k), 1 - left), 329 - right)
        page.paste(small, (x, round(271 - bottom * k)))
        strip.paste(page, (i * 330, 0))
    strip.save(out / "reader.png", optimize=True)
    # Sentado, do tamanho dos outros da tela do crescer, e o mesmo a lápis.
    photo = Image.open(src / "sentado.webp").convert("RGB")
    dog = clean(cut(photo))
    a = np.array(dog)     # o recorte fura o brilho cinza do pelo: volta a cor de dentro
    inside = nd.binary_erosion(nd.binary_fill_holes(nd.binary_closing(a[..., 3] > 128, iterations=4)), iterations=2)
    a[inside] = np.dstack([np.array(photo), np.full(inside.shape, 255, "uint8")])[inside]
    dog = Image.fromarray(a)
    dog = dog.crop(dog.getbbox())
    dog = dog.convert("RGBa").resize((round(dog.width * 480 / dog.height), 480), Image.LANCZOS).convert("RGBA")
    page = Image.new("RGBA", (400, 488), (120, 72, 40, 0))
    page.alpha_composite(dog, ((400 - dog.width) // 2, 5))
    page.save(out / "growth.png", optimize=True)
    a_lapis(page).save(out / "growth_pencil.png", optimize=True)


if __name__ == "__main__":
    main()
