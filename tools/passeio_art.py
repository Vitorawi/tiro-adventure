# Arte do passeio de plataforma (docs/plans/passeio_plataforma/03_ARTE.md). Só Pillow.
# Fontes: tools/art/passeio_plataforma/fonte/  ->  game/assets/sprites/ui/leash/course/
# e game/data/leash_course_art.json (tamanhos e âncoras em pixels de cada imagem, arte em 3x).
# Rodar: py -X utf8 tools/passeio_art.py
# Depois: Godot --headless --path game --import, mipmaps/generate=true nos .import novos, --import de novo.
import json
import math
import random
import re
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "art" / "passeio_plataforma" / "fonte"
OUT = ROOT / "game" / "assets" / "sprites" / "ui" / "leash" / "course"
META = ROOT / "game" / "data" / "leash_course_art.json"

K = 3                    # pixels de arte por unidade da tela 360x780
ALPHA_MIN = 10
meta: dict = {}


# ---------------------------------------------------------------- base

def load(name: str) -> Image.Image:
    img = Image.open(SRC / name).convert("RGBA")
    img.putalpha(img.getchannel("A").point(lambda v: 0 if v < ALPHA_MIN else v))
    return img


def resize(img: Image.Image, scale: float) -> Image.Image:
    """Redução com alfa pré-multiplicado (sem halo nas bordas)."""
    size = (max(1, round(img.width * scale)), max(1, round(img.height * scale)))
    out = img.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")
    out.putalpha(out.getchannel("A").point(lambda v: 0 if v < 6 else v))
    return out


def bbox(img: Image.Image, thr: int = 24):
    return img.getchannel("A").point(lambda v: 255 if v > thr else 0).getbbox()


def components(mask: Image.Image) -> list[dict]:
    """Componentes ligados (8 vizinhos) por corridas de linha: area, caixa, centro e corridas."""
    w, h = mask.size
    data = mask.tobytes()
    parent: list[int] = []
    runs: list[tuple[int, int, int]] = []

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    prev: list[int] = []
    for y in range(h):
        row = data[y * w:(y + 1) * w]
        cur = []
        j = 0
        for m in re.finditer(rb"[^\x00]+", row):
            a, b = m.start(), m.end()
            idx = len(runs)
            runs.append((y, a, b))
            parent.append(idx)
            while j < len(prev) and runs[prev[j]][2] < a:
                j += 1
            k = j
            while k < len(prev) and runs[prev[k]][1] <= b:
                ra, rb = find(prev[k]), find(idx)
                if ra != rb:
                    parent[rb] = ra
                k += 1
            cur.append(idx)
        prev = cur
    groups: dict[int, list] = {}
    for i, run in enumerate(runs):
        groups.setdefault(find(i), []).append(run)
    out = []
    for rs in groups.values():
        area = sum(b - a for _, a, b in rs)
        out.append({
            "area": area,
            "box": (min(a for _, a, _ in rs), rs[0][0], max(b for _, _, b in rs), max(r[0] for r in rs) + 1),
            "cx": sum((a + b - 1) / 2 * (b - a) for _, a, b in rs) / area,
            "cy": sum(y * (b - a) for y, a, b in rs) / area,
            "runs": rs,
        })
    return out


def paint(size, comps) -> Image.Image:
    m = Image.new("L", size, 0)
    d = ImageDraw.Draw(m)
    for c in comps:
        for y, a, b in c["runs"]:
            d.line([(a, y), (b - 1, y)], fill=255)
    return m


def cut_parts(img: Image.Image, keys: list, min_area: int = 14) -> list[dict]:
    """Uma peça por chave: cada componente vai para a célula onde cai o seu centro.
    keys = lista de caixas (x0, y0, x1, y1). Devolve imagem recortada, origem e a caixa do maior componente."""
    alpha = img.getchannel("A")
    comps = [c for c in components(alpha.point(lambda v: 255 if v > 0 else 0)) if c["area"] >= min_area]
    owned: list[list] = [[] for _ in keys]
    for c in comps:
        for i, (x0, y0, x1, y1) in enumerate(keys):
            if x0 <= c["cx"] < x1 and y0 <= c["cy"] < y1:
                owned[i].append(c)
                bx0, by0, bx1, by1 = c["box"]
                if c["area"] > 3000 and ((bx1 - bx0) > (x1 - x0) * 1.35 or (by1 - by0) > (y1 - y0) * 1.35):
                    print("AVISO: componente atravessa celulas", keys[i], c["box"])
                break
    out = []
    for i, cs in enumerate(owned):
        if not cs:
            raise SystemExit(f"celula vazia {keys[i]}")
        mask = paint(img.size, cs)
        part = img.copy()
        part.putalpha(ImageChops.multiply(alpha, mask))
        box = part.getchannel("A").getbbox()
        main = max(cs, key=lambda c: c["area"])["box"]
        out.append({"img": part.crop(box), "origin": (box[0], box[1]), "main": main,
                    "box": box})
    return out


def grid(w, h, cols, rows):
    cw, ch = w / cols, h / rows
    return [(c * cw, r * ch, (c + 1) * cw, (r + 1) * ch) for r in range(rows) for c in range(cols)]


def save(name: str, img: Image.Image, **anchors) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    if img.mode != "P":
        img = img.convert("RGBa").convert("RGBA")  # zera o RGB do que é transparente
    img.save(OUT / f"{name}.png", optimize=True)
    entry = {"size": [img.width, img.height]}
    for key, value in anchors.items():
        if isinstance(value, (tuple, list)):
            entry[key] = [round(v) for v in value]
        else:
            entry[key] = round(value) if isinstance(value, float) else value
    meta[name] = entry


# ---------------------------------------------------------------- âncoras

def red_points(part: Image.Image, r_min=145, g_max=56, b_max=70, keep=0.18) -> list[tuple[int, int]]:
    """Pixels do vermelho da coleira/guia (a língua é rosada e fica de fora)."""
    r, g, b, a = part.split()
    m = ImageChops.multiply(r.point(lambda v: 255 if v >= r_min else 0), g.point(lambda v: 255 if v <= g_max else 0))
    m = ImageChops.multiply(m, b.point(lambda v: 255 if v <= b_max else 0))
    m = ImageChops.multiply(m, a.point(lambda v: 255 if v > 200 else 0))
    comps = [c for c in components(m) if c["area"] >= 12]
    if not comps:
        return []
    big = max(c["area"] for c in comps)
    return [(x, y) for c in comps if c["area"] >= big * keep for y, a0, b0 in c["runs"] for x in range(a0, b0)]


def mean(points):
    return (sum(p[0] for p in points) / len(points), sum(p[1] for p in points) / len(points))


def match_offset(ref: Image.Image, img: Image.Image, box, reach=(110, 50)) -> tuple[int, int]:
    """Onde a região `box` de `ref` (a cabeça) reaparece em `img` (pixels da fonte)."""
    f = 4

    def small(im):
        bg = Image.new("RGBA", im.size, (128, 128, 128, 255))
        bg.alpha_composite(im)
        return bg.convert("RGB").resize((im.width // f, im.height // f), Image.BOX)

    a, b = small(ref), small(img)
    tb = tuple(v // f for v in box)
    tpl = a.crop(tb)
    pad = 60
    canvas = Image.new("RGB", (b.width + 2 * pad, b.height + 2 * pad), (128, 128, 128))
    canvas.paste(b, (pad, pad))
    best = None
    rx, ry = reach[0] // f, reach[1] // f
    for dy in range(-ry, ry + 1):
        for dx in range(-rx, rx + 1):
            win = canvas.crop((tb[0] + dx + pad, tb[1] + dy + pad, tb[2] + dx + pad, tb[3] + dy + pad))
            hist = ImageChops.difference(tpl, win).convert("L").histogram()
            score = sum(i * n for i, n in enumerate(hist))
            if best is None or score < best[0]:
                best = (score, dx * f, dy * f)
    return best[1], best[2]


def shared_palette(images: list[Image.Image]) -> list[Image.Image]:
    """PNG de paleta (RGB pontilhado + alfa por entrada): uma paleta para o conjunto, sem piscar entre quadros."""
    levels = [(8, 80, 44), (80, 150, 115), (150, 215, 182), (215, 248, 232)]   # de, até, alfa gravado
    solid_n, edge_n = 204, 12
    strip = Image.new("RGBA", (max(i.width for i in images), sum(i.height for i in images)), (0, 0, 0, 0))
    y = 0
    for i in images:
        strip.paste(i, (0, y))
        y += i.height
    rgb, alpha = strip.convert("RGB"), strip.getchannel("A")
    data, al = rgb.tobytes(), alpha.tobytes()

    def palette_of(lo, hi, n):
        px = b"".join(data[k * 3:k * 3 + 3] for k, a in enumerate(al) if lo <= a < hi) or b"\0\0\0"
        sample = Image.frombytes("RGB", (len(px) // 3, 1), px)
        q = sample.quantize(n, method=Image.MEDIANCUT, kmeans=2)
        pal = (q.getpalette() + [0] * 768)[:n * 3]
        holder = Image.new("P", (1, 1))
        holder.putpalette(pal + pal[:3] * (256 - n))
        return holder, pal

    groups = [(248, 256, 255, solid_n)] + [(lo, hi, value, edge_n) for lo, hi, value in levels]
    rgba = [0, 0, 0, 0]                                        # índice 0 = transparente
    plan = []
    for lo, hi, value, n in groups:
        holder, pal = palette_of(lo, hi, n)
        plan.append((lo, hi, holder, len(rgba) // 4, n))
        for k in range(n):
            rgba += pal[k * 3:k * 3 + 3] + [value]
    out = []
    for img in images:
        index = Image.new("L", img.size, 0)
        a = img.getchannel("A")
        for lo, hi, holder, first, n in plan:
            q = img.convert("RGB").quantize(palette=holder, dither=Image.FLOYDSTEINBERG if lo >= 248 else Image.NONE)
            values = Image.frombytes("L", img.size, q.tobytes()).point(lambda v, f=first, c=n: f + (v if v < c else 0))
            index.paste(values, (0, 0), a.point(lambda v, l=lo, h=hi: 255 if l <= v < h else 0))
        p = Image.frombytes("P", img.size, index.tobytes())
        p.putpalette(bytes(rgba), "RGBA")
        out.append(p)
    return out


def save_set(entries: list[tuple]) -> None:
    """entries = [(nome, imagem, âncoras)] de um mesmo personagem."""
    for (name, _img, anchors), pal in zip(entries, shared_palette([e[1] for e in entries])):
        save(name, pal, **anchors)


def place_all(frames: list[dict], margin: int = 3) -> tuple[tuple[int, int], tuple[int, int], list]:
    """frames = [{img, anchor(px da própria img)}] -> tela única onde a âncora cai sempre no mesmo ponto."""
    left = max(f["anchor"][0] for f in frames)
    up = max(f["anchor"][1] for f in frames)
    right = max(f["img"].width - f["anchor"][0] for f in frames)
    down = max(f["img"].height - f["anchor"][1] for f in frames)
    w = math.ceil(left + right) + margin * 2
    h = math.ceil(up + down) + margin * 2
    pivot = (round(left) + margin, round(up) + margin)
    out = []
    for f in frames:
        canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        off = (pivot[0] - round(f["anchor"][0]), pivot[1] - round(f["anchor"][1]))
        canvas.alpha_composite(f["img"], (max(0, off[0]), max(0, off[1])))
        out.append((canvas, off))
    return (w, h), pivot, out


# ---------------------------------------------------------------- Tiro

RUN_SCALE = 180.0 / 286.0          # em pé (galope, quadro 2) = 60 u
ACT_RATIO = 1.10                   # a folha de ações foi desenhada ~10% menor (olho/focinho)
ACTIONS = ["takeoff", "rise", "apex", "fall", "land", "flip_0", "flip_1", "flip_2",
           "crawl_0", "crawl_1", "slide", "hurt", "wet", "fly", "sniff", "dig"]


def tiro() -> None:
    run_sheet = load("tiro_galope.png")
    act_sheet = load("tiro_acoes.png")
    runs = cut_parts(run_sheet, grid(*run_sheet.size, 4, 2))
    acts = cut_parts(act_sheet, grid(*act_sheet.size, 4, 4))
    ground = [max(p["main"][3] for p in runs[r * 4:r * 4 + 4]) for r in range(2)]
    info = []
    lag = []
    for p in runs:
        red = red_points(p["img"], keep=0.3)    # só a faixa da coleira (a boca fica de fora)
        c = mean(red)
        lag.append(c[0] - p["img"].width / 2)
        info.append((red, c))
    trunk = sum(lag) / len(lag)    # distância da coleira ao meio do tronco (px do galope)

    def ring(red):
        key = sorted(red, key=lambda q: q[0] + q[1])
        tip = key[int(len(key) * 0.88):]
        x, y = mean(tip)
        return (x, y + 5)

    frames = []
    for i, p in enumerate(runs):
        red, c = info[i]
        anchor = (c[0] - trunk, ground[i // 4] - p["origin"][1])
        frames.append({"name": f"tiro_run_{i}", "part": p, "scale": RUN_SCALE, "anchor": anchor, "collar": ring(red)})
    for i, p in enumerate(acts):
        name = ACTIONS[i]
        img = p["img"]
        red = red_points(img, keep=0.3)
        bottom = p["main"][3] - p["origin"][1]
        extra = {}
        if name.startswith("flip"):
            # a bola: meio da caixa do corpo (o rabo do flip_2 sai por cima)
            top = p["main"][1] - p["origin"][1]
            side = p["main"][2] - p["main"][0]
            cy = bottom - side * 0.5 if bottom - top > side * 1.08 else (top + bottom) / 2
            center = (img.width / 2, cy)
            anchor = (center[0], center[1] + 92 / (RUN_SCALE * ACT_RATIO))
            extra["center"] = center
            collar = mean(red) if red else center
        else:
            if name in ("crawl_0", "crawl_1", "slide", "sniff", "dig", "wet", "hurt", "land"):
                x = img.width / 2
            else:
                x = mean(red)[0] - trunk / ACT_RATIO
            anchor = (x, bottom)
            if name == "slide" or len(red) < 120:
                collar = (img.width * 0.62, bottom - 40)
            elif name in ("wet",):
                collar = mean(red)
            else:
                collar = ring(red)
        frames.append({"name": f"tiro_{name}", "part": p, "scale": RUN_SCALE * ACT_RATIO, "anchor": anchor,
                       "collar": collar, **extra})
    scaled = []
    for f in frames:
        img = resize(f["part"]["img"], f["scale"])
        sx = img.width / f["part"]["img"].width
        sy = img.height / f["part"]["img"].height
        g = {"name": f["name"], "img": img, "anchor": (f["anchor"][0] * sx, f["anchor"][1] * sy),
             "collar": (f["collar"][0] * sx, f["collar"][1] * sy)}
        if "center" in f:
            g["center"] = (f["center"][0] * sx, f["center"][1] * sy)
        scaled.append(g)
    _, pivot, canvases = place_all(scaled)
    entries = []
    for g, (canvas, off) in zip(scaled, canvases):
        anchors = {"foot": pivot, "collar": (g["collar"][0] + off[0], g["collar"][1] + off[1])}
        if "center" in g:
            anchors["center"] = (g["center"][0] + off[0], g["center"][1] + off[1])
        entries.append((g["name"], canvas, anchors))
    save_set(entries)


# ---------------------------------------------------------------- Laís e amigos

LAIS_SCALE = 312.0 / 425.0
LAIS = [f"run_{i}" for i in range(8)] + ["jump", "fall", "pull", "cheer"]


def lais() -> None:
    sheet = load("lais.png")
    cells = grid(*sheet.size, 4, 3)
    parts = cut_parts(sheet, cells)
    ground = [max(p["main"][3] for p in parts[r * 4:r * 4 + 4]) for r in range(3)]

    def cell(i):
        c = Image.new("RGBA", (384, 512), (0, 0, 0, 0))
        p = parts[i]
        c.alpha_composite(p["img"], (int(p["origin"][0] - cells[i][0]), max(0, int(p["origin"][1] - cells[i][1]))))
        return c

    ref = cell(0)
    hip_x = 222                     # meio do quadril no quadro 0 (px da célula)
    frames = []
    for i, p in enumerate(parts):
        dx, _ = match_offset(ref, cell(i), (190, 100, 340, 225))
        x = hip_x + dx + cells[i][0] - p["origin"][0]
        if LAIS[i] in ("jump", "fall", "pull", "cheer"):
            y = p["main"][3] - p["origin"][1]
            if LAIS[i] == "pull":
                x = p["img"].width * 0.5
        else:
            y = ground[i // 4] - p["origin"][1]
        red = red_points(p["img"], 140, 50, 55)
        xmax = max(q[0] for q in red)
        hand = mean([q for q in red if q[0] > xmax - 46])
        img = resize(p["img"], LAIS_SCALE)
        frames.append({"name": f"lais_{LAIS[i]}", "img": img, "anchor": (x * LAIS_SCALE, y * LAIS_SCALE),
                       "hand": (hand[0] * LAIS_SCALE, hand[1] * LAIS_SCALE)})
    _, pivot, canvases = place_all(frames)
    save_set([(f["name"], canvas, {"foot": pivot, "hand": (f["hand"][0] + off[0], f["hand"][1] + off[1])})
              for f, (canvas, off) in zip(frames, canvases)])


FRIENDS = [("pipoca", 60), ("fred", 62), ("mel", 62), ("bolota", 58), ("pacoca", 48), ("nuvem", 66)]


def friends() -> None:
    sheet = load("amigos.png")
    cells = grid(*sheet.size, 4, 6)
    parts = cut_parts(sheet, cells)
    for row, (name, units) in enumerate(FRIENDS):
        four = parts[row * 4:row * 4 + 4]
        scale = units * K / (four[1]["main"][3] - four[1]["main"][1])
        ground = max(p["main"][3] for p in four)

        def cell(i):
            c = Image.new("RGBA", (320, 300), (0, 0, 0, 0))
            p = four[i]
            c.alpha_composite(p["img"], (int(p["origin"][0] - i * 320), max(0, int(p["origin"][1] - cells[row * 4][1] + 20))))
            return c

        ref = cell(1)
        rb = bbox(ref)
        w, h = rb[2] - rb[0], rb[3] - rb[1]
        head = (int(rb[0] + w * 0.55), rb[1], rb[2], int(rb[1] + h * 0.6))
        middle = (rb[0] + rb[2]) / 2 + 320    # meio do corpo no quadro de referência
        frames = []
        for i, p in enumerate(four):
            dx, _ = match_offset(ref, cell(i), head, (90, 40))
            x = middle + (i - 1) * 320 + dx - p["origin"][0]
            img = resize(p["img"], scale)
            frames.append({"name": f"friend_{name}_run_{i}", "img": img,
                           "anchor": (x * scale, (ground - p["origin"][1]) * scale)})
        _, pivot, canvases = place_all(frames)
        save_set([(f["name"], canvas, {"foot": pivot}) for f, (canvas, _off) in zip(frames, canvases)])


# ---------------------------------------------------------------- emendas

def seam_blend(a: Image.Image, c: Image.Image, feather: float = 2.0) -> Image.Image:
    """Costura de menor diferença: começa igual a `a` (esquerda) e termina igual a `c` (direita)."""
    w, h = a.size
    diff = ImageChops.difference(a.convert("RGBa"), c.convert("RGBa"))
    bands = diff.split()
    total = ImageChops.add(ImageChops.add(bands[0], bands[1], 2), ImageChops.add(bands[2], bands[3], 2), 2)
    cost = total.tobytes()
    acc = [float(v) for v in cost[:w]]
    for x in (0, 1, w - 2, w - 1):
        acc[x] += 2000
    back = []
    for y in range(1, h):
        row, bk = [0.0] * w, [0] * w
        for x in range(w):
            lo, hi = max(0, x - 1), min(w, x + 2)
            j = min(range(lo, hi), key=acc.__getitem__)
            edge = 2000 if x < 2 or x > w - 3 else 0
            row[x] = acc[j] + cost[y * w + x] + edge
            bk[x] = j
        acc = row
        back.append(bk)
    x = min(range(w), key=acc.__getitem__)
    path = [x]
    for bk in reversed(back):
        x = bk[x]
        path.append(x)
    path.reverse()
    mask = bytearray(w * h)
    for y, s in enumerate(path):
        for x in range(w):
            t = min(1.0, max(0.0, (x - s + feather) / (2 * feather)))
            mask[y * w + x] = int(t * 255)
    m = Image.frombytes("L", (w, h), bytes(mask))
    return Image.composite(c.convert("RGBa"), a.convert("RGBa"), m).convert("RGBA")


def tile_x(strip: Image.Image, x0: int, width: int, blend: int, feather: float = 2.0) -> Image.Image:
    """Ladrilho de `width` que repete em x. Usa strip[x0 : x0+width+blend]; o ladrilho começa em strip[x0+width]."""
    h = strip.height
    out = strip.crop((x0, 0, x0 + width, h))
    cont = strip.crop((x0 + width, 0, x0 + width + blend, h))
    out.paste(seam_blend(cont, strip.crop((x0, 0, x0 + blend, h)), feather), (0, 0))
    return out


OVERLAP = 32          # o mid continua por baixo da peça direita, que entra esfumada


def feather_left(img: Image.Image, width: int = OVERLAP) -> Image.Image:
    ramp = Image.new("L", (img.width, 1), 255)
    ramp.putdata([int(255 * min(1.0, (x + 1) / width)) for x in range(img.width)])
    out = img.copy()
    out.putalpha(ImageChops.multiply(img.getchannel("A"), ramp.resize(img.size)))
    return out


def three(strip: Image.Image, x0: int, width: int, cap: int, blend: int):
    """left/mid/right que emendam: left termina onde mid começa e right começa onde mid acaba."""
    h = strip.height
    mid = tile_x(strip, x0, width, blend)
    j = x0 + width
    left = strip.crop((0, 0, cap, h))
    left.paste(seam_blend(strip.crop((cap - blend, 0, cap, h)), strip.crop((j - blend, 0, j, h))), (cap - blend, 0))
    end = strip.width
    right = strip.crop((end - cap, 0, end, h))
    right.paste(seam_blend(strip.crop((j, 0, j + blend, h)), strip.crop((end - cap, 0, end - cap + blend, h))), (0, 0))
    return left, mid, feather_left(right)


# ---------------------------------------------------------------- terreno

STONES = [(100, 447, 36), (212, 418, 39), (333, 473, 47), (504, 432, 46), (635, 473, 45), (705, 406, 32),
          (773, 492, 34), (882, 420, 43), (1063, 468, 50), (1158, 413, 36), (1246, 482, 38), (1414, 431, 44),
          (1520, 506, 36), (1608, 458, 48), (1740, 413, 37), (1856, 486, 47), (415, 396, 20), (415, 516, 27),
          (263, 529, 23), (1335, 397, 21), (1329, 517, 26), (940, 514, 31), (1711, 527, 29)]
SOIL_W, SOIL_H = 512, 512
GSCALE = 84.0 / 106.0          # franja da grama = 28 u
WALL_W, WALL_EDGE, WALL_INSET = 72, 16, 8


def stamp_wrap(tile: Image.Image, patch: Image.Image, x: int, y: int) -> None:
    for ox in (-tile.width, 0, tile.width):
        for oy in (-tile.height, 0, tile.height):
            tile.paste(patch, (x + ox, y + oy), patch)


def soil_tile(src: Image.Image, stones_on: bool = True) -> Image.Image:
    rnd = random.Random(7)
    rgb = src.convert("RGB")
    # fundo: remendos de terra sem pedra grande
    spots = []
    while len(spots) < 60:
        x, y = rnd.randint(70, 1940), rnd.randint(395, 525)
        if all(math.hypot(x - sx, y - sy) > r + 17 for sx, sy, r in STONES):
            spots.append((x, y))
    base = rgb.crop((spots[0][0] - 12, spots[0][1] - 12, spots[0][0] + 12, spots[0][1] + 12)).resize((1, 1), Image.BOX).getpixel((0, 0))
    tile = Image.new("RGB", (SOIL_W, SOIL_H), (166, 103, 50) if base[0] < 100 else base)
    soft = Image.new("L", (32, 32), 0)
    ImageDraw.Draw(soft).ellipse([5, 5, 26, 26], fill=255)
    soft = soft.filter(ImageFilter.GaussianBlur(4))
    for gy in range(0, SOIL_H, 14):
        for gx in range(0, SOIL_W, 14):
            x, y = rnd.choice(spots)
            patch = rgb.crop((x - 16, y - 16, x + 16, y + 16)).convert("RGBA")
            if rnd.random() < 0.5:
                patch = patch.transpose(Image.FLIP_LEFT_RIGHT)
            patch.putalpha(soft)
            stamp_wrap(tile, patch, gx + rnd.randint(-5, 5) - 16, gy + rnd.randint(-5, 5) - 16)
    # pedras redondas em posições que não se sobrepõem (também através das bordas)
    stones = []
    for sx, sy, r in STONES:
        patch = rgb.crop((sx - r, sy - r, sx + r, sy + r)).convert("RGBA")
        m = Image.new("L", (r * 8, r * 8), 0)
        ImageDraw.Draw(m).ellipse([4, 4, r * 8 - 5, r * 8 - 5], fill=255)
        patch.putalpha(m.resize((r * 2, r * 2), Image.LANCZOS))
        stones.append(resize(patch, GSCALE))
    placed = []

    def free(x, y, r, gap):
        for px, py, pr in placed:
            dx = min(abs(x - px), SOIL_W - abs(x - px))
            dy = min(abs(y - py), SOIL_H - abs(y - py))
            if math.hypot(dx, dy) < r + pr + gap:
                return False
        return True

    big = sorted(stones, key=lambda s: -s.width)
    wanted = [big[i % 9] for i in range(11)] + [big[9 + i % 8] for i in range(11)] + big[-6:] * 4
    for s in (wanted if stones_on else []):
        r = s.width / 2
        for _ in range(400):
            x, y = rnd.uniform(0, SOIL_W), rnd.uniform(0, SOIL_H)
            if free(x, y, r, 12):
                placed.append((x, y, r))
                stamp_wrap(tile, s, round(x - r), round(y - r))
                break
    return tile.convert("RGBA")


def tiled(tile: Image.Image, w: int, h: int, px: int = 0, py: int = 0) -> Image.Image:
    """Janela w x h do ladrilho começando na fase (px, py)."""
    out = Image.new("RGBA", (w, h))
    for x in range(-(px % tile.width), w, tile.width):
        for y in range(-(py % tile.height), h, tile.height):
            out.paste(tile, (x, y))
    return out


def wall(soil: Image.Image, width: int, edge: int, height: int, py: int) -> Image.Image:
    """Faixa da beirada ESQUERDA: terra com contorno ondulado, periódica em SOIL_H."""
    ss = 3
    body = tiled(soil, width, height, -edge, py)

    def x_at(y):
        t = 2 * math.pi * ((y + py) % SOIL_H) / SOIL_H
        return edge + 3.2 * math.sin(t * 4) + 1.8 * math.sin(t * 9 + 1.3)

    pts = [(x_at(y / ss) * ss, y) for y in range(-12, height * ss + 13)]
    mask = Image.new("L", (width * ss, height * ss), 0)
    ImageDraw.Draw(mask).polygon(pts + [(width * ss, height * ss + 12), (width * ss, -12)], fill=255)
    shade = Image.new("RGBA", (width * ss, height * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(shade)
    d.line([(x + 11 * ss, y) for x, y in pts], fill=(70, 34, 12, 80), width=16 * ss)
    d.line([(x + 6 * ss, y) for x, y in pts], fill=(214, 150, 84, 130), width=3 * ss)
    d.line([(x + 2 * ss, y) for x, y in pts], fill=(58, 27, 10, 255), width=6 * ss)
    body.alpha_composite(shade.resize((width, height), Image.LANCZOS))
    body.putalpha(mask.resize((width, height), Image.LANCZOS))
    return body


def terrain() -> None:
    src = load("terreno.png")
    soil = soil_tile(src)
    top_src, surf_src, fringe_src = 222, 272, 368
    band = resize(src.crop((0, top_src, src.width, 420)), GSCALE)
    bw, bh = band.size
    surface = round((surf_src - top_src) * GSCALE)
    fringe = round((fringe_src - top_src) * GSCALE)
    height = fringe + 60
    # fundo de cada coluna da grama (último verde), com o contorno/sombra logo abaixo
    px = band.load()
    bottom = []
    for x in range(bw):
        low = surface + 20
        for y in range(min(bh - 1, fringe + 16), surface, -1):
            r, g, b, a = px[x, y]
            if a > 200 and g > r * 1.04 and g > 70:
                low = y
                break
        bottom.append(low)
    mask = Image.new("L", (bw, height), 0)
    d = ImageDraw.Draw(mask)
    for x in range(bw):
        cut = max(bottom[max(0, x - 2):x + 3]) + 8
        d.line([(x, 0), (x, cut)], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(1.6))
    grass = Image.new("RGBA", (bw, height), (0, 0, 0, 0))
    grass.paste(band.crop((0, 0, bw, min(bh, height))), (0, 0))
    grass.putalpha(ImageChops.multiply(grass.getchannel("A"), mask))
    # sombra suave da franja sobre a terra
    shadow = Image.new("RGBA", grass.size, (60, 26, 6, 0))
    off = Image.new("L", grass.size, 0)
    off.paste(grass.getchannel("A").crop((0, 0, bw, height - 9)), (0, 9))
    shadow.putalpha(off.filter(ImageFilter.GaussianBlur(5)).point(lambda v: int(v * 0.5)))
    x0 = round(215 * GSCALE)
    mid_w, blend, cap = 768, 84, 264
    end = bbox(band)[2] + 1
    start = bbox(band)[0] - 1
    strip = grass.crop((start, 0, end, height))
    shade_strip = shadow.crop((start, 0, end, height))
    # as três peças nascem da mesma tira (grama e sombra separadas, para a terra ficar contínua)
    gl, gm, gr = three(strip, x0 - start, mid_w, cap, blend)
    sl, sm, sr = three(shade_strip, x0 - start, mid_w, cap, blend)
    edge = round(28 * GSCALE) - start          # parede de terra, um pouco para dentro da grama
    side_w = 96
    soil_top = surface + 40                    # a terra (soil) entra daqui para baixo, atrás da grama
    right_edge = cap - (end - round(2016 * GSCALE))

    # as peças são só a grama e a sua sombra: a terra é um preenchimento contínuo por trás (sem emenda de fase)
    def compose(fg, sh, name, **anchors):
        piece = sh.copy()
        below = Image.new("L", piece.size, 0)
        lo = anchors.get("edge", 0) + 6 if name == "ground_left" else 0
        hi = anchors.get("edge", 0) - 6 if name == "ground_right" else piece.width
        below.paste(255, (lo, soil_top, hi, piece.height))
        piece.putalpha(ImageChops.multiply(piece.getchannel("A"), below))
        piece.alpha_composite(fg)
        piece = piece.crop((0, 0, piece.width, fringe + 34))
        save(name, piece, surface=surface, soil_top=soil_top, **anchors)

    compose(gl, sl, "ground_left", edge=edge)
    compose(gm, sm, "ground_mid")
    compose(gr, sr, "ground_right", edge=right_edge, overlap=OVERLAP)
    save_set([("soil", soil, {})])
    # beiradas: contorno + terra lisa (sem pedras) que some para dentro; o preenchimento pode ter qualquer fase
    plain = soil_tile(src, stones_on=False)
    for name, mirror in (("soil_left", False), ("soil_right", True)):
        strip = side_edge(plain, WALL_W, WALL_EDGE)
        if mirror:
            strip = strip.transpose(Image.FLIP_LEFT_RIGHT)
        save(name, strip, edge=WALL_W - WALL_EDGE if mirror else WALL_EDGE, fill_inset=WALL_INSET)


def side_edge(plain: Image.Image, width: int, edge: int) -> Image.Image:
    strip = wall(plain, width, edge, plain.height, 0)
    ramp = Image.new("L", (width, 1))
    solid = edge + 20
    ramp.putdata([255 if x <= solid else int(255 * max(0.0, 1 - (x - solid) / (width - 1 - solid))) for x in range(width)])
    strip.putalpha(ImageChops.multiply(strip.getchannel("A"), ramp.resize(strip.size)))
    return strip


# ---------------------------------------------------------------- plataformas

def platforms() -> None:
    src = load("plataformas.png")
    keys = {"plank": (0, 100, 940, 380), "bench": (940, 150, 1536, 380), "leaf": (0, 440, 1190, 820),
            "trunk": (1190, 380, 1536, 840), "awning": (0, 850, 560, 1150), "awning_down": (560, 870, 1100, 1150),
            "lily": (1100, 920, 1536, 1150), "raft": (0, 1220, 600, 1480), "seesaw_board": (600, 1230, 1290, 1400),
            "seesaw_base": (1290, 1230, 1536, 1460)}
    parts = dict(zip(keys, cut_parts(src, list(keys.values()), 60)))

    def esticavel(name, scale, surf_src, cap_src, blend, mid_from=None, mid_w=None):
        p = parts[name]
        img = resize(p["img"], scale)
        cap = round(cap_src * scale)
        x0 = cap if mid_from is None else round(mid_from * scale)
        width = mid_w or (img.width - cap - blend - x0)
        left, mid, right = three(img, x0, width, cap, blend)
        surf = (surf_src - p["origin"][1]) * scale
        for suffix, piece in (("left", left), ("mid", mid), ("right", right)):
            extra = {"overlap": OVERLAP} if suffix == "right" else {}
            save(f"{name}_{suffix}", piece, surface=surf, **extra)

    esticavel("plank", 0.49, 209, 185, 24, 200)
    esticavel("bench", 0.70, 209, 130, 20, 130)
    esticavel("leaf", 0.62, 556, 215, 60, 190)

    def inteira(name, scale, surf_src, extra=None):
        p = parts[name]
        img = resize(p["img"], scale)
        anchors = {"surface": (surf_src - p["origin"][1]) * scale,
                   "foot": (img.width / 2, img.height)}
        if extra:
            anchors.update({k: ((v[0] - p["origin"][0]) * scale, (v[1] - p["origin"][1]) * scale) for k, v in extra.items()})
        save(name, img, **anchors)

    inteira("awning", 0.555, 903)
    inteira("awning_down", 0.555, 978)
    inteira("lily", 0.56, 1022)
    inteira("raft", 0.57, 1290)
    inteira("seesaw_board", 0.42, 1313)
    inteira("seesaw_base", 0.42, 1270, {"pivot": (1395, 1294)})

    # tronco: miolo que repete em y + pé alargado, que casa embaixo
    p = parts["trunk"]
    img = resize(p["img"], 0.75)
    turned = img.transpose(Image.ROTATE_90)        # y vira x (topo -> esquerda)
    y0, h, blend = 18, 168, 36
    mid = tile_x(turned, y0, h, blend, 3).transpose(Image.ROTATE_270)
    save("trunk", mid)
    j = y0 + h
    base = turned.crop((j, 0, turned.width, turned.height))
    save("trunk_base", base.transpose(Image.ROTATE_270), foot=(img.width / 2, turned.width - j))


# ---------------------------------------------------------------- objetos e coletáveis

def objects() -> None:
    src = load("objetos.png")
    names = ["pot", "hedgehog_0", "hedgehog_1", "ball", "bunting", "branch", "hive", "pigeon_0",
             "pigeon_1", "mound", "hole", "sign_up", "sign_down", "flag", "flowers", "lamp"]
    parts = dict(zip(names, cut_parts(src, grid(*src.size, 4, 4), 20)))

    def size_of(n, axis):
        b = parts[n]["box"]
        return (b[2] - b[0]) if axis == "w" else (b[3] - b[1])

    def scale_for(n, axis, units):
        return units * K / size_of(n, axis)

    scales = {"pot": scale_for("pot", "h", 40), "ball": scale_for("ball", "h", 32),
              "bunting": scale_for("bunting", "w", 96), "branch": scale_for("branch", "h", 90),
              "hive": scale_for("hive", "h", 80), "mound": scale_for("mound", "h", 26),
              "hole": scale_for("hole", "h", 18), "sign_up": scale_for("sign_up", "h", 62),
              "sign_down": scale_for("sign_down", "h", 62), "flag": scale_for("flag", "h", 120),
              "flowers": scale_for("flowers", "h", 40), "lamp": scale_for("lamp", "h", 170)}
    for n, s in scales.items():
        img = resize(parts[n]["img"], s)
        w, h = img.size
        foot = (w / 2, h - 1)
        if n == "flag":
            low = img.crop((0, h - 12, w, h)).getchannel("A").point(lambda v: 255 if v > 100 else 0).getbbox()
            foot = ((low[0] + low[2]) / 2, h - 1)
        anchors = {"foot": foot}
        if n in ("branch", "hive", "bunting"):
            anchors = {"top": (w / 2, 0), "foot": foot}
        if n == "hive":
            anchors["top"] = ((965 - parts[n]["origin"][0]) * s, 0)
        if n == "bunting":
            anchors["rope"] = (w / 2, (548 - parts[n]["origin"][1]) * s)
        # 2 px transparentes em volta: sem borda reta nem sangria do filtro
        padded = Image.new("RGBA", (w + 4, h + 4), (0, 0, 0, 0))
        padded.paste(img, (2, 2))
        save(n, padded, **{k: (v[0] + 2, v[1] + 2) for k, v in anchors.items()})

    # pares de animação na mesma tela
    s = scale_for("hedgehog_0", "h", 30)
    frames = []
    for n in ("hedgehog_0", "hedgehog_1"):
        img = resize(parts[n]["img"], s)
        frames.append({"name": n, "img": img, "anchor": (img.width / 2, img.height - 1)})
    _, pivot, canvases = place_all(frames)
    for f, (canvas, _o) in zip(frames, canvases):
        save(f["name"], canvas, foot=pivot)
    s = scale_for("pigeon_0", "w", 40)
    eyes = {"pigeon_0": (1257, 566), "pigeon_1": (129, 886)}
    frames = []
    for n in ("pigeon_0", "pigeon_1"):
        img = resize(parts[n]["img"], s)
        o = parts[n]["origin"]
        frames.append({"name": n, "img": img, "anchor": ((eyes[n][0] - o[0]) * s, (eyes[n][1] - o[1]) * s)})
    size, pivot, canvases = place_all(frames)
    for f, (canvas, _o) in zip(frames, canvases):
        save(f["name"], canvas, center=(size[0] / 2, size[1] / 2), eye=pivot)


def pickups() -> None:
    src = load("coletaveis.png")
    names = ["treat_0", "treat_1", "bone", "bone_slot", "puff", "power_magnet", "power_bandana", "power_turbo",
             "bubble", "splash", "dust", "star"]
    parts = dict(zip(names, cut_parts(src, grid(*src.size, 4, 3), 14)))

    def solid(n):
        b = bbox(parts[n]["img"], 210)
        return b[2] - b[0], b[3] - b[1]

    groups = [(["treat_0", "treat_1"], "treat_0", 26, "h"), (["bone", "bone_slot"], "bone", 40, "max"),
              (["puff"], "puff", 34, "max"), (["power_magnet"], "power_magnet", 40, "max"),
              (["power_bandana"], "power_bandana", 40, "max"), (["power_turbo"], "power_turbo", 40, "max"),
              (["bubble"], "bubble", 84, "max"), (["splash"], "splash", 60, "max"), (["dust"], "dust", 26, "h"),
              (["star"], "star", 24, "h")]
    for members, ref, units, axis in groups:
        if ref == "bone_slot":
            continue
        w, h = solid(ref)
        s = units * K / (h if axis == "h" else max(w, h))
        for n in members:
            img = resize(parts[n]["img"], s)
            # centro pelo desenho sólido (o brilho em volta não é simétrico)
            b = bbox(img, 200) or bbox(img, 24)
            cx, cy = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
            if n == "bone_slot":
                cx, cy = img.width / 2, img.height / 2
            half_w, half_h = math.ceil(max(cx, img.width - cx)), math.ceil(max(cy, img.height - cy))
            canvas = Image.new("RGBA", (half_w * 2, half_h * 2), (0, 0, 0, 0))
            canvas.alpha_composite(img, (round(half_w - cx), round(half_h - cy)))
            save(n, canvas, center=(half_w, half_h))


# ---------------------------------------------------------------- apoios (balões das jangadas e estaca de píer)

def supports() -> None:
    src = load("apoios.png")
    core = src.getchannel("A").point(lambda v: 255 if v >= 200 else 0)
    big = sorted((c for c in components(core) if c["area"] > 3000), key=lambda c: c["box"][0])
    solid = src.copy()
    solid.putalpha(ImageChops.multiply(src.getchannel("A"), paint(src.size, big[:2]).filter(ImageFilter.MaxFilter(5))))

    def part(c):
        x0, y0, x1, y1 = c["box"]
        return solid.crop((x0 - 3, y0 - 3, x1 + 3, y1 + 3)), (x0 - 3, y0 - 3)

    img, origin = part(big[0])
    s = 0.28
    save("balloons", resize(img, s), knot=((281 - origin[0]) * s, (785 - origin[1]) * s))
    img, origin = part(big[1])
    s = 42 / img.width
    post = resize(img, s)
    save("post", post, top=(post.width / 2, (165 - origin[1]) * s))
    # miolo liso que repete na vertical (mesma largura da estaca)
    wood = post.crop((0, round((540 - origin[1]) * s), post.width, round((830 - origin[1]) * s)))
    turned = wood.transpose(Image.ROTATE_90)
    mid = tile_x(turned, 2, turned.width - 22, 18, 3).transpose(Image.ROTATE_270)
    save("post_mid", mid)


# ---------------------------------------------------------------- água e fundos

def water() -> None:
    src = load("agua.png")
    scale = 0.6
    band = resize(src.crop((0, 96, src.width, src.height)), scale)
    width, blend = round(163.5 * 7 * scale), 90
    tile = tile_x(band, 40, width, blend, 6)
    # a superfície não leva o véu claro de cima
    a = tile.getchannel("A")
    fade = Image.new("L", tile.size, 255)
    d = ImageDraw.Draw(fade)
    cut = round((126 - 96) * scale)
    for y in range(cut):
        d.line([(0, y), (tile.width, y)], fill=int(255 * max(0, (y - cut + 8) / 8)))
    tile.putalpha(ImageChops.multiply(a, fade))
    box = tile.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
    tile = tile.crop((0, box[1], tile.width, tile.height))
    # fundo mais alto: o pé espelhado, sumindo na cor funda
    deep = tile.crop((0, tile.height - 2, tile.width, tile.height)).convert("RGB").resize((1, 1), Image.BOX).getpixel((0, 0))
    more = 140
    mirror = tile.crop((0, tile.height - more, tile.width, tile.height)).transpose(Image.FLIP_TOP_BOTTOM)
    ramp = Image.new("L", (1, more))
    ramp.putdata([int(255 * y / (more - 1)) for y in range(more)])
    mirror = Image.composite(Image.new("RGBA", mirror.size, deep + (255,)), mirror, ramp.resize(mirror.size))
    tall = Image.new("RGBA", (tile.width, tile.height + more), (0, 0, 0, 0))
    tall.paste(tile, (0, 0))
    tall.paste(mirror, (0, tile.height))
    tile = tall
    bottom = tile.crop((0, tile.height - 1, tile.width, tile.height)).convert("RGB").resize((1, 1), Image.BOX).getpixel((0, 0))
    save("water", tile, surface=round((138 - 96) * scale) - box[1], deep="#%02x%02x%02x" % bottom)


def backgrounds() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    sky = Image.open(SRC / "fundo_longe.png").convert("RGBA")
    s = 1400 / sky.height
    sky = sky.resize((round(sky.width * s), 1400), Image.LANCZOS)
    blend = 280
    tile = tile_x(sky, 0, sky.width - blend, blend, 28).convert("RGB")
    tile.save(OUT / "sky.webp", quality=86, method=6)
    top = tile.crop((0, 0, tile.width, 4)).resize((1, 1), Image.BOX).getpixel((0, 0))
    meta["sky"] = {"size": list(tile.size), "file": "sky.webp", "top_color": "#%02x%02x%02x" % top}
    mid = load("fundo_meio.png")
    mid = mid.crop((0, 340, mid.width, 944))       # 944 = linha de baixo das moitas
    mid = resize(mid, 0.75)
    # o período faz o poste da direita cair em cima do da esquerda (fonte: x 225 e 1800)
    tile = tile_x(mid, round(100 * 0.75), round(1575 * 0.75), 188, 3)
    alpha = tile.getchannel("A")
    crumbs = [c for c in components(alpha.point(lambda v: 255 if v > 30 else 0)) if c["area"] < 2500]
    tile.putalpha(ImageChops.multiply(alpha, ImageChops.invert(paint(tile.size, crumbs).filter(ImageFilter.MaxFilter(7)))))
    b = tile.getchannel("A").getbbox()
    tile = tile.crop((0, b[1], tile.width, tile.height))
    tile.convert("RGBa").convert("RGBA").save(OUT / "mid.webp", quality=88, method=6)
    meta["mid"] = {"size": list(tile.size), "file": "mid.webp", "foot": [tile.width // 2, tile.height], "px_per_unit": 2}


# Peças gravadas por outro script no mesmo JSON (tools/passeio_flores_art.py): este não as apaga.
def foreign(key: str) -> bool:
    return key.startswith(("flores/", "mata/", "cracked_", "bee_"))


def write_meta(owned=lambda key: not foreign(key)) -> None:
    """Grava `meta` mantendo as entradas do arquivo que não são deste script (`owned(chave)` falso)."""
    old = json.loads(META.read_text(encoding="utf-8"))["images"] if META.exists() else {}
    merged = {k: v for k, v in old.items() if not owned(k)}
    merged.update(meta)
    head = ('{\n  "_": "Gerado por tools/passeio_art.py, passeio_flores_art.py e passeio_mata_art.py. Pixels de cada imagem; '
            '3 px = 1 unidade (mid: 2).",\n  "scale": 3,\n  "dir": "res://assets/sprites/ui/leash/course/",\n  "images": {\n')
    body = ",\n".join(f"    {json.dumps(k)}: {json.dumps(merged[k], ensure_ascii=False)}" for k in sorted(merged))
    META.write_text(head + body + "\n  }\n}\n", encoding="utf-8", newline="\n")


def main() -> None:
    for step in (tiro, lais, friends, terrain, platforms, objects, pickups, supports, water, backgrounds):
        step()
        print(step.__name__, "ok", flush=True)
    write_meta()
    total = sum(p.stat().st_size for p in OUT.iterdir() if p.suffix in (".png", ".webp"))
    print(f"{len(meta)} imagens, {total / 1024 / 1024:.2f} MB")


if __name__ == "__main__":
    main()
