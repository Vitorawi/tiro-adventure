"""Arte do Caminho do quintal: recorta tools/art/caminho_quintal/fonte/ em game/assets/sprites/ui/path/.
py -X utf8 tools/caminho_quintal_art.py  (depois: godot --headless --path game --import, duas vezes na primeira)
Trecho novo: ponha a pintura (1024x2048) como trechoN.webp na fonte e as posições em YardPath.PARTS."""
from collections import deque
from pathlib import Path
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/art/caminho_quintal/fonte"
OUT = ROOT / "game/assets/sprites/ui/path"
K = 1536 / 900.0
ROWS = [(30, 218), (225, 440), (455, 655), (660, 860)]
# nome: (linha, coluna, lado maior em px, limiar do que é fundo; menor = o brilho em volta também some aos poucos)
PIECES = {
    "node": (0, 0, 216, 238), "node_now": (0, 1, 236, 120), "node_lock": (0, 2, 216, 238), "ball": (0, 3, 160, 238),
    "treats": (1, 0, 180, 246), "star": (1, 1, 180, 238), "star_empty": (1, 2, 120, 238), "chest": (1, 3, 220, 238),
    "chest_open": (2, 0, 240, 120), "gate_leaf": (2, 1, 260, 238), "btn_green": (2, 2, 330, 238), "btn_orange": (2, 3, 330, 238),
    "sign": (3, 0, 320, 238), "icon_path": (3, 1, 200, 238), "icon_toys": (3, 2, 200, 238), "balloon": (3, 3, 320, 238),
}
# Bichos do Sítio (atlas do mapa), em células de 96 px: 6 por linha.
LIFE = ["azul0", "azul1", "rosa0", "rosa1", "abelha0", "abelha1", "coelho0", "coelho1", "coelho2", "coelho3", "coelho4", "patinho",
        "sapo0", "sapo1", "sapo2", "folha0", "folha1", "folha2"]


def flood(seed: np.ndarray) -> np.ndarray:
    """Tudo o que é fundo e encosta na borda da célula."""
    high, wide = seed.shape
    seen = np.zeros_like(seed)
    line = deque((y, x) for y in range(high) for x in range(wide) if (y in (0, high - 1) or x in (0, wide - 1)) and seed[y, x])
    for at in line:
        seen[at] = True
    while line:
        y, x = line.popleft()
        for b, a in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= b < high and 0 <= a < wide and seed[b, a] and not seen[b, a]:
                seen[b, a] = True
                line.append((b, a))
    return seen


def cut(sheet: Image.Image, row: int, col: int, limit: int) -> Image.Image:
    box = [int(v * K) for v in (col * 225, ROWS[row][0], (col + 1) * 225, ROWS[row][1])]
    rgb = np.asarray(sheet.crop(box)).astype(np.float32)
    low = rgb.min(axis=2)
    out = flood(low >= limit)
    near = np.asarray(Image.fromarray((out * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))) > 0
    alpha = np.ones_like(low)
    fade = np.clip((248.0 - low) / 248.0, 0, 1)
    alpha[out] = fade[out] * (1.15 if limit < 200 else 0.0)
    rim = near & ~out
    alpha[rim] = np.clip((250.0 - low[rim]) / 110.0, 0.0, 1.0)
    alpha = np.clip(alpha, 0, 1)
    alpha[alpha < 0.03] = 0
    safe = np.maximum(alpha, 0.05)[..., None]
    clean = np.clip((rgb - 253.0 * (1 - safe)) / safe, 0, 255)
    rgb = np.where((alpha < 0.999)[..., None], clean, rgb)
    im = Image.fromarray(np.dstack([rgb, alpha * 255]).astype(np.uint8), "RGBA")
    return im.crop(im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox())


def bare_lock(im: Image.Image) -> Image.Image:
    """Tira o cadeado pintado: no jogo ele é o `Padlock`, que balança e cai."""
    wide, high = im.size
    face = Image.new("L", im.size, 0)
    ImageDraw.Draw(face).rounded_rectangle((wide * 0.31, high * 0.0, wide * 0.68, high * 0.70), 14, fill=255)
    ImageDraw.Draw(face).rectangle((0, 0, wide, high * 0.20), fill=0)
    flat = Image.new("RGBA", im.size, (226, 219, 203, 255))
    return Image.composite(flat, im, face.filter(ImageFilter.GaussianBlur(3)))


def alone(im: Image.Image) -> Image.Image:
    """Só a estrela, sem os brilhinhos em volta (viram sujeira no tamanho do jogo)."""
    pixels = np.asarray(im).copy()
    solid = pixels[..., 3] > 60
    keep = np.zeros_like(solid)
    line = deque([(solid.shape[0] // 2, solid.shape[1] // 2)])
    while line:
        y, x = line.popleft()
        if 0 <= y < solid.shape[0] and 0 <= x < solid.shape[1] and solid[y, x] and not keep[y, x]:
            keep[y, x] = True
            line.extend(((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)))
    keep = np.asarray(Image.fromarray((keep * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))) > 0
    pixels[~keep] = 0
    one = Image.fromarray(pixels, "RGBA")
    return one.crop(one.getchannel("A").getbbox())


def fit(im: Image.Image, side: int) -> Image.Image:
    im = im.copy()
    im.thumbnail((side, side), Image.LANCZOS)
    return im


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    sheet = Image.open(SRC / "pecas.webp").convert("RGB")
    for name, (row, col, side, limit) in PIECES.items():
        one = cut(sheet, row, col, limit)
        if name == "node_lock":
            one = bare_lock(one)
        if name == "star":
            one = alone(one)
        one = fit(one, side)
        one.save(OUT / f"{name}.png")
        print(name, one.size)
    for part in sorted(SRC.glob("trecho*.webp")):
        Image.open(part).convert("RGB").save(OUT / part.name, quality=90)
    life = json.loads((ROOT / "game/data/farm_life.json").read_text(encoding="utf-8"))["parts"]
    atlas = Image.open(ROOT / "game/assets/sprites/areas/farm/sitio/vivo.webp").convert("RGBA")
    page = Image.new("RGBA", (96 * 6, 96 * 3))
    for i, name in enumerate(LIFE):
        x, y, w, h = life[name]
        one = fit(atlas.crop((x, y, x + w, y + h)), 92)
        page.alpha_composite(one, (i % 6 * 96 + (96 - one.width) // 2, i // 6 * 96 + 94 - one.height))
    page.save(OUT / "bichos.png")


if __name__ == "__main__":
    main()
