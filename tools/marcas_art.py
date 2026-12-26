#!/usr/bin/env python3
"""Recorta as folhas das marcas (novidade, alfinete, farejar) para game/assets/sprites/ui/marks/.

Fontes do Scenario em tools/art/marcas/fonte/ (grade 3x3, menos `terra_1` e `mapa`, uma fileira só; fundo transparente). Cada peça sai do tamanho
em que é usada, com 3 px de folga; `python3 tools/marcas_art.py` e depois `--import` no Godot.
"""
from pathlib import Path
from PIL import Image
import numpy as np
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/art/marcas/fonte"
OUT = ROOT / "game/assets/sprites/ui/marks"

# nome: (folha, coluna, linha, maior lado em px)
PIECES = {
    "bloom": ("marcas_1", 0, 0, 176),
    "bloom_violet": ("marcas_1", 1, 0, 176),
    "button": ("marcas_1", 2, 0, 112),
    "pin": ("marcas_1", 0, 1, 240),
    "pin_blue": ("marcas_1", 1, 1, 240),
    "bud": ("marcas_1", 2, 1, 160),
    "petal": ("marcas_1", 0, 2, 72),
    "paw": ("marcas_1", 2, 2, 120),
    "mound": ("terra_1", 0, 0, 200),
    "mound_half": ("terra_1", 1, 0, 200),
    "hole": ("terra_1", 2, 0, 200),
    "clod": ("farejar_1", 0, 1, 72),
    "clod_small": ("farejar_1", 1, 1, 48),
    "scent": ("farejar_1", 0, 2, 200),
    "paw_print": ("farejar_1", 1, 2, 96),
    "nose": ("farejar_1", 2, 2, 144),
    "map_1": ("mapa", 0, 0, 168),
    "map_2": ("mapa", 1, 0, 168),
    "map_3": ("mapa", 2, 0, 168),
    "map_4": ("mapa", 3, 0, 168),
}
# Só o maior pedaço da célula (as três pedrinhas de terra viram uma).
ONE = {"clod_small", "scent", "paw_print"}
# Linhas e colunas das folhas que não são 3x3 (a terra e os pedaços do mapa são uma fileira só).
ROWS = {"terra_1": 1, "mapa": 1}
COLS = {"mapa": 4}


def cell(sheet: np.ndarray, col: int, row: int, rows: int = 3, cols: int = 3) -> np.ndarray:
    """A célula inteira, com os pedaços cujo centro cai nela (o desenho pode passar um pouco da linha)."""
    h, w = sheet.shape[:2]
    labels, count = ndimage.label(sheet[..., 3] > 24)
    out = np.zeros_like(sheet)
    if count == 0:
        return out
    centers = ndimage.center_of_mass(np.ones_like(labels), labels, range(1, count + 1))
    keep = [i + 1 for i, (y, x) in enumerate(centers) if int(x * cols / w) == col and int(y * rows / h) == row]
    mask = np.isin(labels, keep)
    grown = ndimage.binary_dilation(mask, iterations=6)
    others = ndimage.binary_dilation((labels > 0) & ~mask, iterations=1)
    grown &= ~others
    out[grown] = sheet[grown]
    return out


def biggest(piece: np.ndarray) -> np.ndarray:
    labels, count = ndimage.label(piece[..., 3] > 24)
    sizes = ndimage.sum(np.ones_like(labels), labels, range(1, count + 1))
    mask = ndimage.binary_dilation(labels == int(np.argmax(sizes)) + 1, iterations=4)
    out = np.zeros_like(piece)
    out[mask] = piece[mask]
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    sheets = {n: np.array(Image.open(SRC / f"{n}.png").convert("RGBA")) for n in {p[0] for p in PIECES.values()}}
    for name, (sheet, col, row, px) in PIECES.items():
        piece = cell(sheets[sheet], col, row, ROWS.get(sheet, 3), COLS.get(sheet, 3))
        if name in ONE:
            piece = biggest(piece)
        solid = piece[..., 3] > 24
        ys, xs = np.where(solid)
        box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
        image = Image.fromarray(piece).crop(box)
        # Reduz com a cor multiplicada pelo alfa (sem franja escura na borda).
        data = np.array(image).astype(np.float32)
        data[..., :3] *= data[..., 3:] / 255.0
        ratio = px / max(image.size)
        size = (max(1, round(image.width * ratio)), max(1, round(image.height * ratio)))
        planes = [Image.fromarray(data[..., i]).resize(size, Image.LANCZOS) for i in range(4)]
        small = np.stack([np.array(p) for p in planes], -1)
        alpha = np.clip(small[..., 3:], 0, 255)
        small[..., :3] = np.where(alpha > 0.5, small[..., :3] * 255.0 / np.maximum(alpha, 0.5), 0)
        small[..., 3:] = alpha
        canvas = Image.new("RGBA", (size[0] + 6, size[1] + 6))
        canvas.paste(Image.fromarray(np.clip(small, 0, 255).astype(np.uint8)), (3, 3))
        canvas.save(OUT / f"{name}.png", optimize=True)
        print(name, canvas.size)


if __name__ == "__main__":
    main()
