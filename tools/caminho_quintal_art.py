"""Arte do Caminho do quintal: recorta tools/art/caminho_quintal/fonte/ em game/assets/sprites/ui/path/.
py -X utf8 tools/caminho_quintal_art.py  (depois: godot --headless --path game --import, duas vezes na primeira)
Trecho novo: ponha a pintura (1024x2048) como trechoN.webp na fonte e as posições em YardPath.PARTS."""
from collections import deque
from pathlib import Path
import json
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/art/caminho_quintal/fonte"
OUT = ROOT / "game/assets/sprites/ui/path"
K = 1536 / 900.0
ROWS = [(32, 216), (238, 434), (436, 652), (656, 858)]
# nome: (linha, coluna, lado maior em px, limiar do que é fundo; menor = o brilho em volta também some aos poucos)
PIECES = {
    "ball": (0, 3, 160, 238),
    "treats": (1, 0, 180, 238), "star": (1, 1, 180, 238), "star_empty": (1, 2, 120, 238), "chest": (1, 3, 220, 238),
    "chest_open": (2, 0, 240, 238), "gate_leaf": (2, 1, 260, 238), "btn_green": (2, 2, 330, 238),
    "sign": (3, 0, 320, 238), "balloon": (3, 3, 320, 238),
}
# Folha de fazenda (pecas2.webp, 3 x 3, já sem fundo): os tocos das fases e os ícones da barra e dos cantos.
FARM = ["node", "node_now", "node_lock", "icon_path", "icon_stars", "place_yard", "place_garden", "place_river", "place_orchard"]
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


def fit(im: Image.Image, side: int) -> Image.Image:
    im = im.copy()
    im.thumbnail((side, side), Image.LANCZOS)
    return im


def scenes() -> None:
    """Cenários próprios das fases 3 (lagoa), 5 (noite) e 4 (pomar de outono), no molde dos campos da Bolinha e da Chuva."""
    for source, folder, look in (("cena_lagoa", "ball", "pond"), ("cena_feira", "ball", "fair"), ("cena_pomar", "rain", "autumn"),
            ("cena_morangos", "rain", "berry"), ("cena_bosque", "ball", "forest"), ("cena_noite", "rain", "night"),
            ("cena_trem", "ball", "station"), ("cena_arcoiris", "rain", "rainbow")):
        out = ROOT / "game/assets/sprites/ui/yard" / folder
        img = Image.open(SRC / f"{source}.webp").convert("RGB")
        w, h = img.size
        if folder == "ball":
            img.save(out / f"field_{look}.webp", quality=90, method=6)
        else:
            for i in range(4):
                img.crop((0, 640 * i, w, 640 * (i + 1))).save(out / f"field_{look}_{i}.webp", quality=90, method=6)
        # Telas mais altas que 800: o topo espelhado, sumindo na cor do céu.
        band = 250
        sky = img.crop((w // 2 - 140, 0, w // 2 + 140, 24)).resize((1, 1), Image.BOX).getpixel((0, 0))
        strip = img.crop((0, 0, w, band)).transpose(Image.FLIP_TOP_BOTTOM)
        ramp = Image.new("L", (1, band))
        ramp.putdata([int(255 * max(0.0, min(1.0, 1.0 - (y - 40) / (band - 40.0)))) for y in range(band)][::-1])
        top = Image.new("RGB", (w, 640), sky)
        top.paste(Image.composite(strip, Image.new("RGB", strip.size, sky), ramp.resize(strip.size)), (0, 640 - band))
        top.save(out / f"field_top_{look}.webp", quality=90, method=6)


def main() -> None:
    scenes()
    OUT.mkdir(parents=True, exist_ok=True)
    sheet = Image.open(SRC / "pecas.webp").convert("RGB")
    for name, (row, col, side, limit) in PIECES.items():
        one = cut(sheet, row, col, limit)
        if name == "gate_leaf":  # o mourão já está na pintura
            one = one.crop((int(one.width * 0.235), 0, one.width, one.height))
        one = fit(one, side)
        one.save(OUT / f"{name}.png")
        print(name, one.size)
    farm = Image.open(SRC / "pecas2.webp").convert("RGBA")
    for i, name in enumerate(FARM):
        if name == "place_garden":
            continue  # o Jardim usa garden_flowers.png (o mesmo arbusto da tela do crescer)
        cuts = (0, 460, 980, 1536)
        one = farm.crop((i % 3 * 512, cuts[i // 3], i % 3 * 512 + 512, cuts[i // 3 + 1]))
        one = one.crop(one.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())
        # Os três tocos na mesma escala (o dourado é mais largo por causa das flores).
        one = one.resize((round(one.width * 0.56), round(one.height * 0.56)), Image.LANCZOS) if i < 3 else fit(one, 190)
        one.save(OUT / f"{name}.png")
        print(name, one.size)
    Image.open(SRC / "moldura.webp").convert("RGBA").save(OUT / "frame.png")
    # Os cantos do outono e da noite usam a árvore e o lampião da Corrida (tools/corrida_art.py), no tamanho dos outros.
    for name, piece in (("place_autumn", "maple"), ("place_night", "lantern"), ("leaf_0", "fall_0"), ("leaf_1", "fall_1")):
        icon = Image.open(OUT.parent / "yard" / "run" / (piece + ".png")).convert("RGBA")
        icon = icon.crop(icon.getbbox())
        icon.thumbnail((48, 48) if name.startswith("leaf") else (190, 180), Image.LANCZOS)
        icon.save(OUT / (name + ".png"), optimize=True)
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
