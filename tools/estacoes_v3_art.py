"""Recorta a arte das cenas das estações e da carroça (fontes do Scenario em tools/art/estacoes_v3/fonte/).

Saída em game/assets/sprites/ui/stage/:
  scene_<id>.png        fundo da cena (recorte largo 2,27:1, 1020x450)
  scene_<id>_front.png  só o balcão da frente (transparente acima da borda do balcão), mesmo tamanho: cobre a cintura do personagem
  char_<npc>.png        personagem da cintura para cima (fundo transparente, brilho limpo)
  prop_<nome>.png       toco, prato com toalhinha, bilhete com alfinete, moedas, lascas, caixote

Rodar: py -X utf8 -I tools/estacoes_v3_art.py   (depois godot --headless --import e ligar mipmaps nos .import)
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/art/estacoes_v3/fonte"
OUT = ROOT / "game/assets/sprites/ui/stage"
OUT_W, OUT_H = 1020, 450
CROP_H = round(1536 * OUT_H / OUT_W)  # 678 px da fonte

# cena: (arquivo, y da borda de trás do balcão na fonte, fração da altura do recorte onde ela cai)
SCENES = {
    "workbench": ("cena_oficina.png", 668, 0.70),
    "mill": ("cena_moinho.png", 668, 0.70),
    "dairy": ("cena_queijaria.png", 668, 0.70),
    "sewing": ("cena_costura.png", 668, 0.70),
    "atelier": ("cena_atelie.png", 668, 0.70),
    "blender": ("cena_cozinha.png", 662, 0.70),
    "cart": ("cena_carroca.png", 690, 0.76),
    "farm_stall": ("cena_banca.png", 758, 0.76),
}
CHARS = ["bloblo", "merchant", "lais", "artisan", "nina"]
PROPS = ["stump", "plate", "ticket", "coins", "shavings", "crate"]


def clean(im: Image.Image, cut: int = 70) -> Image.Image:
    """Tira o brilho fraco em volta (alfa baixo) e recorta no que sobrou."""
    im = im.convert("RGBA")
    a = im.getchannel("A").point(lambda v: 0 if v < cut else min(255, int((v - cut) * 255 / (230 - cut))) if v < 230 else 255)
    im.putalpha(a)
    box = a.getbbox()
    return im.crop(box) if box else im


def scenes() -> None:
    for sid, (name, edge, frac) in SCENES.items():
        src = Image.open(SRC / name).convert("RGBA")
        top = max(0, min(src.height - CROP_H, round(edge - frac * CROP_H)))
        crop = src.crop((0, top, src.width, top + CROP_H)).resize((OUT_W, OUT_H), Image.LANCZOS)
        crop.save(OUT / f"scene_{sid}.png")
        line = round((edge - top) * OUT_H / CROP_H)
        front = crop.copy()
        alpha = front.getchannel("A")
        mask = Image.new("L", front.size, 0)
        mask.paste(255, (0, line, OUT_W, OUT_H))
        front.putalpha(Image.composite(alpha, mask, mask))
        front.save(OUT / f"scene_{sid}_front.png")
        print(sid, "topo", top, "borda do balcão em", line, "px de", OUT_H)


def split_row(im: Image.Image, count: int) -> list[Image.Image]:
    """Separa objetos lado a lado pelas colunas vazias (alfa ~0)."""
    a = im.getchannel("A")
    w, h = im.size
    cols = [any(a.getpixel((x, y)) > 70 for y in range(0, h, 3)) for x in range(w)]
    runs, start = [], None
    for x, filled in enumerate(cols + [False]):
        if filled and start is None:
            start = x
        elif not filled and start is not None:
            if x - start > 40:
                runs.append((start, x))
            start = None
    if len(runs) != count:
        raise SystemExit(f"esperava {count} objetos, achei {len(runs)}: {runs}")
    return [im.crop((x0, 0, x1, h)) for x0, x1 in runs]


CHAR_CUTS = [0, 327, 645, 939, 1252, 1536]  # colunas mais vazias entre os personagens (eles se encostam na folha)


def largest_part(im: Image.Image) -> Image.Image:
    """Fica só com o maior pedaço opaco (tira a pontinha do vizinho que entrou no corte)."""
    from PIL import ImageFilter
    a = im.getchannel("A")
    w, h = im.size
    px = a.load()
    seen = bytearray(w * h)
    best: list[int] = []
    for start in range(w * h):
        if seen[start] or px[start % w, start // w] <= 128:
            continue
        stack, part = [start], []
        seen[start] = 1
        while stack:
            i = stack.pop()
            part.append(i)
            x, y = i % w, i // w
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < w and 0 <= ny < h:
                    j = ny * w + nx
                    if not seen[j] and px[nx, ny] > 128:
                        seen[j] = 1
                        stack.append(j)
        if len(part) > len(best):
            best = part
    mask = Image.new("L", im.size, 0)
    mpx = mask.load()
    for i in best:
        mpx[i % w, i // w] = 255
    mask = mask.filter(ImageFilter.MaxFilter(5))
    out = im.copy()
    out.putalpha(Image.composite(a, Image.new("L", im.size, 0), mask))
    return out


def characters() -> None:
    sheet = Image.open(SRC / "personagens.png").convert("RGBA")
    for i, npc in enumerate(CHARS):
        part = sheet.crop((CHAR_CUTS[i], 0, CHAR_CUTS[i + 1], sheet.height))
        part = clean(largest_part(part))
        part = part.resize((round(part.width * 480 / part.height), 480), Image.LANCZOS)
        part.save(OUT / f"char_{npc}.png")
        print("char", npc, part.size)


def props() -> None:
    sheet = Image.open(SRC / "pecas.png").convert("RGBA")
    cw, ch = sheet.width // 3, sheet.height // 2
    for i, name in enumerate(PROPS):
        cell = sheet.crop(((i % 3) * cw, (i // 3) * ch, (i % 3 + 1) * cw, (i // 3 + 1) * ch))
        part = clean(largest_part(cell)) if name not in ("shavings", "coins") else clean(cell)
        scale = min(1.0, 360 / max(part.size))
        part = part.resize((round(part.width * scale), round(part.height * scale)), Image.LANCZOS)
        part.save(OUT / f"prop_{name}.png")
        print("prop", name, part.size)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    scenes()
    characters()
    props()
