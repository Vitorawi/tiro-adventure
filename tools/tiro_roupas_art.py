#!/usr/bin/env python3
"""Roupas do Tiro ilustrado da home (Dentinhos): cada peça é UM desenho, preso à cabeça, ao pescoço ou ao peito em cada quadro.

Entrada: tools/art/tiro/home/<fase>/fonte/roupas/acessorios.webp (16 peças, grade 4x4) e corpo.webp (ele vestido com cinco roupas e,
         na última célula, sem nada: a roupa é o que mudou), mais as folhas já geradas por `tiro_home_art.py`.
Saída:   game/assets/sprites/dogs/tiro/<fase>/wear/<peça>.png, over_<folha>.png e game/data/dog_wear_<fase>.json (GERADOS).
Uso:     python3 tools/tiro_roupas_art.py [fase] [--conferir pasta]   (depois de tiro_home_art.py); depois `--import`.

A peça só anda e gira com a parte do corpo dela: nunca estica. `over_*` diz o que passa por cima da roupa em cada quadro
(queixo, focinho, língua, pata na boca). Medidas no quadro virtual da home (1016x857).
"""
import json, math, sys
from pathlib import Path
import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd
import tiro_home_art as home

ROOT, PHASE, CANVAS = home.ROOT, home.PHASE, home.CANVAS
SRC = ROOT / f"tools/art/tiro/home/{PHASE}/fonte/roupas"
OUT = ROOT / f"game/assets/sprites/dogs/tiro/{PHASE}/wear"
K = home.TALL / 520                                   # px do vídeo 480x640 -> quadro virtual
v = lambda x, y: (507 + (x - 239.5) * K, 734 + (y - 598) * K)
HEAD, NECK, BODY = (507, 185), (507, 486), (507, 560)     # onde cada parte segura a peça, com ele parado
# peça: (célula, parte, largura, x e y do meio dela no quadro, ponto da peça que fica ali: 0 = em cima, 1 = embaixo)
ITEMS = {
    "explorer_hat": (0, "head", 262, 507, 224, 1), "week_chef_hat": (1, "head", 205, 507, 218, 1),
    "feather_hat": (2, "head", 250, 512, 222, 1), "sponge_hat": (3, "head", 192, 507, 214, 1),
    "plaid_bow": (4, "head", 118, 507, 190, .5), "yellow_bow": (5, "head", 104, 588, 198, .5),
    "topknot_bow": (6, "head", 104, 507, 186, .5), "flower_crown": (7, "head", 232, 507, 218, .55),
    "flower_clip": (8, "head", 214, 507, 304, .5), "star_glasses": (9, "head", 226, 507, 300, .5),
    "bow_tie": (10, "neck", 148, 507, 500, .5), "sailor_scarf": (11, "neck", 226, 507, 428, 0),
    "glow_collar": (12, "neck", 226, 507, 462, .5), "red_scarf": (13, "neck", 228, 507, 432, 0),
    "blue_collar": (14, "neck", 226, 507, 432, 0), "shell_collar": (15, "neck", 240, 507, 424, 0),
}
RECOLOR = {"community_ribbon": ("red_scarf", 170), "friends_scarf": ("red_scarf", 100)}     # matiz em graus
SUITS = {"rain_coat": 0, "knit_sweater": 1, "golden_cape": 2, "sponge_uniform": 3, "explorer_backpack": 4}
CHIN = [v(x, y) for x, y in [(20, 235), (60, 255), (95, 280), (117, 288), (143, 302), (170, 317), (193, 327), (225, 333), (257, 327),
                             (280, 317), (303, 300), (333, 293), (360, 278), (395, 250), (440, 235)]]
# Lambendo a pata: (meio da pata, cotovelo) em cada quadro, até o próximo.
PAW = {7: ((555, 640), (565, 590)), 8: ((540, 592), (600, 560)), 9: ((545, 547), (608, 575)), 10: ((552, 526), (600, 580)),
       30: ((550, 556), (600, 565)), 31: ((556, 612), (605, 565)), 32: ((568, 650), (578, 590)), 33: None}
# Barriga para cima: à mão, nos px do vídeo `belly` (quadro: cabeça x, y, ângulo; pescoço x, y, ângulo). Entre eles, interpolado.
ROLLING = {10: (343, 53, 0, 343, 285, 0), 12: (343, 60, 0, 343, 290, 0), 15: (311, 117, -4, 320, 345, -2), 16: (255, 145, -16, 318, 365, -9),
           17: (165, 215, -42, 310, 385, -38), 19: (95, 270, -62, 296, 345, -62), 20: (75, 290, -70, 290, 326, -70),
           22: (75, 290, -74, 276, 318, -74), 72: (75, 290, -72, 272, 322, -74), 74: (85, 275, -66, 290, 342, -68),
           75: (105, 255, -55, 300, 368, -58), 77: (160, 215, -38, 310, 385, -38), 79: (254, 117, -16, 325, 350, -10),
           83: (343, 53, 0, 343, 285, 0), 95: (343, 53, 0, 343, 285, 0)}
NO_SUIT = (13, 82)          # rolando, a roupa de corpo sai entre estes quadros (foi desenhada só para ele sentado)
OVER = (300, 330, 720, 740)  # parte do quadro virtual que as máscaras cobrem
OVER_K = .5

home.adjust(globals(), "roupas")


def grab():
    sheet = Image.open(SRC / "acessorios.webp").convert("RGBA")
    a = np.array(sheet)
    lab, n = nd.label(a[..., 3] > 40)
    area = nd.sum(lab > 0, lab, range(1, n + 1))
    mid = nd.center_of_mass(lab > 0, lab, range(1, n + 1))
    step = sheet.width / 4
    for name, (cell, part, wide, x, y, hold) in ITEMS.items():
        mine = [i + 1 for i in range(n) if area[i] > 300 and int(mid[i][0] // step) * 4 + int(mid[i][1] // step) == cell]
        one = a.copy()
        one[..., 3] = np.where(nd.binary_dilation(np.isin(lab, mine), iterations=3), a[..., 3], 0)
        im = Image.fromarray(one)
        yield name, im.crop(im.getchannel("A").point(lambda t: 255 * (t > 16)).getbbox()), part, wide, x, y, hold


def suits():
    """Roupa de corpo: a diferença entre ele vestido e ele sem nada (o mesmo desenho nas seis células)."""
    sheet = Image.open(SRC / "corpo.webp").convert("RGBA")
    cells = [sheet.crop((i % 3 * 768, i // 3 * 1024, i % 3 * 768 + 768, i // 3 * 1024 + 1024)) for i in range(6)]
    def flat(im):
        back = Image.new("RGBA", im.size, (128, 128, 128, 255))
        back.alpha_composite(im)
        return np.asarray(back.convert("RGB")).astype(np.float32)
    gray = lambda rgb: cv2.GaussianBlur(cv2.cvtColor(rgb / 255, cv2.COLOR_RGB2GRAY), (0, 0), 2)
    bare = flat(cells[5])
    where = np.zeros(bare.shape[:2], np.uint8)
    where[30:420, 60:720] = 255
    b = home.box(cells[5])
    k = home.TALL / (b[3] - b[1])
    for name, cell in SUITS.items():
        _, move = cv2.findTransformECC(gray(bare), gray(flat(cells[cell])), np.eye(2, 3, dtype=np.float32), cv2.MOTION_EUCLIDEAN,
                                       (3, 200, 1e-6), where, 5)
        a = np.asarray(cells[cell]).astype(np.float32)
        a[..., :3] *= a[..., 3:] / 255
        a = cv2.warpAffine(a, move, (768, 1024), flags=cv2.INTER_LANCZOS4 | cv2.WARP_INVERSE_MAP)
        alpha = a[..., 3:].clip(0, 255)
        rgb = np.where(alpha > 0, a[..., :3] * 255 / np.maximum(alpha, 1), 0).clip(0, 255)
        diff = np.abs(a[..., :3] + 128 * (1 - alpha / 255) - bare).max(2)
        on = diff > 32
        on[:285] = False
        core = nd.binary_opening(on, iterations=4)
        core = nd.binary_closing(np.pad(core, 40), iterations=9 if cell != 4 else 7)[40:-40, 40:-40]
        lab, n = nd.label(core)
        area = nd.sum(core, lab, range(1, n + 1))
        core = nd.binary_fill_holes(np.isin(lab, [i + 1 for i in range(n) if area[i] > .12 * area.max()]))
        core |= nd.binary_dilation(core, iterations=5) & (diff > 25)
        core = nd.binary_opening(core, iterations=2)
        soft = np.clip(nd.gaussian_filter(core.astype(float), 1.1) * 2 - .7, 0, 1) * alpha[..., 0]
        im = Image.fromarray(np.dstack([rgb, soft]).astype("uint8"), "RGBA")
        c = im.getbbox()
        x, y = 507 + (c[0] - (b[0] + b[2]) / 2) * k, 734 + (c[1] - b[3]) * k
        yield name, im.crop(c), "body", (c[2] - c[0]) * k, x + (c[2] - c[0]) * k / 2, y, 0


def frames_of(clip, sheets):
    """Os quadros da folha, no quadro virtual em tamanho natural."""
    if clip["sheet"] not in sheets:
        sheets[clip["sheet"]] = Image.open(ROOT / f"game/assets/sprites/dogs/tiro/{PHASE}/home/{clip['sheet']}.png").convert("RGBA")
    sheet, (w, h), k = sheets[clip["sheet"]], clip["cell"], CANVAS[0] / clip["canvas"][0]
    out = []
    for j in range(max(clip["order"]) + 1):
        x, y = j % clip["columns"] * w, j // clip["columns"] * h
        cell = np.asarray(sheet.crop((x, y, x + w, y + h)).convert("RGBa")).astype(np.float32)
        at = np.float32([[k, 0, clip["at"][0] * k], [0, k, clip["at"][1] * k]])
        out.append(cv2.warpAffine(cell, at, CANVAS, flags=cv2.INTER_LINEAR))
    return out


def gray(frame):
    """Em meia medida: basta para seguir a cabeça e é bem mais rápido."""
    frame = cv2.resize(frame, None, fx=.5, fy=.5, interpolation=cv2.INTER_AREA)
    return cv2.GaussianBlur(cv2.cvtColor((frame[..., :3] + 200 * (1 - frame[..., 3:] / 255)) / 255, cv2.COLOR_RGB2GRAY), (0, 0), 1.4)


def follow(base, frames, area):
    mask = np.zeros(base.shape, np.uint8)
    x0, y0, x1, y1 = [t // 2 for t in area]
    mask[y0:y1, x0:x1] = 255
    move, out = np.eye(2, 3, dtype=np.float32), []
    for g in frames:
        try:
            score, found = cv2.findTransformECC(base, g, move.copy(), cv2.MOTION_EUCLIDEAN, (3, 120, 1e-5), mask, 5)
            move = found if score > .55 else move
        except cv2.error:
            pass        # tapado (a pata na frente): fica onde estava
        out.append(move * np.float32([[1, 1, 2], [1, 1, 2]]))
    return out


def at(move, p):
    return (float(move[0, 0] * p[0] + move[0, 1] * p[1] + move[0, 2]), float(move[1, 0] * p[0] + move[1, 1] * p[1] + move[1, 2]))


def turn(move):
    return math.degrees(math.atan2(move[1, 0], move[0, 0]))


def capsule(draw, a, b, r):
    draw.line((*a, *b), fill=255, width=int(r * 2))
    for p in (a, b):
        draw.ellipse((p[0] - r, p[1] - r, p[0] + r, p[1] + r), fill=255)


def over(frame, head, paw):
    """O que fica na frente da roupa: a cabeça até o queixo (o pelo dourado e a língua que passam dele também) e a pata erguida."""
    line = [at(head, p) for p in CHIN]
    a_side, b_side = line[0], line[-1]
    def above(shift):
        m = Image.new("L", CANVAS)
        ImageDraw.Draw(m).polygon([(x, y + shift) for x, y in line] + [(b_side[0] + 200, 0), (a_side[0] - 200, 0)], fill=255)
        return np.asarray(m) > 0
    gold = (frame[..., 0] - frame[..., 2] > 70) & above(8)
    m = above(-6) | nd.binary_opening(gold, iterations=1)
    if paw:
        extra = Image.new("L", CANVAS)
        capsule(ImageDraw.Draw(extra), *paw, 43)
        m |= np.asarray(extra) > 0
    return Image.fromarray((m * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(1.6))


def rolling(i, rest):
    keys = sorted(ROLLING)
    a = max(k for k in keys if k <= i)
    b = min(k for k in keys if k >= i)
    t = 0 if a == b else (i - a) / (b - a)
    row = [p + (q - p) * t for p, q in zip(ROLLING[a], ROLLING[b])]
    k = home.TALL / rest[0] * home.lying(i)
    spot = lambda x, y: (home.CENTER_X + (x - rest[2]) * k, home.FOOT_Y + (y - rest[1]) * k)
    hx, hy = spot(row[0], row[1])
    nx, ny = spot(row[3], row[4])
    return {"head": [hx, hy, row[2], home.lying(i)], "neck": [nx, ny, row[5], home.lying(i)],
            "body": None if NO_SUIT[0] <= i <= NO_SUIT[1] else [*BODY, 0, 1]}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    items = {}
    pieces = [*grab(), *suits()]
    cone = Image.open(ROOT / "game/assets/sprites/ui/trick/play/hat_party.png").convert("RGBA")     # o Dia do Tiro
    pieces.append(("party_hat", cone.crop(cone.getbbox()), "head", 120, 507, 216, 1))
    for name, (base, hue) in RECOLOR.items():
        _, im, *rest = next(p for p in pieces if p[0] == base)
        hsv = np.array(im.convert("RGB").convert("HSV"))
        hsv[..., 0] = round(hue / 360 * 255)
        hsv[..., 1] = (hsv[..., 1] * .82).astype("uint8")
        new = Image.fromarray(hsv, "HSV").convert("RGB")
        new.putalpha(im.getchannel("A"))
        pieces.append((name, new, *rest))
    for name, im, part, wide, x, y, hold in pieces:
        density = min(1, 1.15 * wide / im.width)      # px do arquivo por px do quadro virtual
        size = (round(im.width * density) + 4, round(im.height * density) + 4)
        canvas = Image.new("RGBA", size)
        canvas.paste(im.convert("RGBa").resize((size[0] - 4, size[1] - 4), Image.LANCZOS).convert("RGBA"), (2, 2))
        canvas.save(OUT / f"{name}.png", optimize=True)
        k = wide / (size[0] - 4)
        hub = {"head": HEAD, "neck": NECK, "body": BODY}[part]
        # `hub`: onde a parte do corpo segura a peça, em px do arquivo
        items[name] = {"part": part, "k": round(k, 4), "hub": [round(size[0] / 2 + (hub[0] - x) / k, 1),
                                                               round(2 + (size[1] - 4) * hold + (hub[1] - y) / k, 1)]}
    data = json.loads((ROOT / f"game/data/dog_home_{PHASE}.json").read_text())
    sheets, clips = {}, {}
    first = gray(frames_of(data["clips"]["idle_breathe"], sheets)[0])
    belly = home.matte(ROOT / f"tools/art/tiro/home/{PHASE}/fonte/belly.mp4", True)[0]
    b = home.box(belly)
    rest = (b[3] - b[1], b[3], (b[0] + b[2]) / 2)
    for name, clip in data["clips"].items():
        if name in home.EXTRA:
            clips[name] = {"same": home.EXTRA[name][0]}
            continue
        drawn = frames_of(clip, sheets)
        rows = []
        if name in home.PARTS:
            start = home.PARTS[name][2]
            rows = [rolling(start + i, rest) for i in range(len(drawn))]
            clips[name] = {"points": rows}      # deitado nada passa na frente
        else:
            grays = [gray(f) for f in drawn]
            heads, necks = follow(first, grays, (345, 190, 670, 400)), follow(first, grays, (395, 520, 500 if name == "lick_paw" else 620, 640))
            paw, masks = None, []
            for i, (f, h, n) in enumerate(zip(drawn, heads, necks)):
                if name == "lick_paw" and i in PAW:
                    paw = PAW[i]
                body = [*at(n, BODY), turn(n), 1]
                neck = [*at(n, NECK), turn(n), 1]
                rows.append({"head": [*at(h, HEAD), turn(h), 1], "neck": neck, "body": body})
                masks.append(over(f, h, paw).crop(OVER).resize((round((OVER[2] - OVER[0]) * OVER_K), round((OVER[3] - OVER[1]) * OVER_K)), Image.BILINEAR))
            w, h = masks[0].size
            columns = 8
            sheet = Image.new("L", (w * columns, h * -(-len(masks) // columns)))
            for i, m in enumerate(masks):
                sheet.paste(m, (i % columns * w, i // columns * h))
            sheet.save(OUT / f"over_{clip['sheet']}.png", optimize=True)
            clips[name] = {"points": rows, "over": f"over_{clip['sheet']}", "columns": columns, "rows": -(-len(masks) // columns)}
        for r in rows:
            for key, p in r.items():
                if p:
                    r[key] = [round(p[0], 1), round(p[1], 1), round(p[2], 2), round(p[3], 3)]
        print(name, "cabeça", min(r["head"][1] for r in rows), max(r["head"][1] for r in rows), "giro", min(r["head"][2] for r in rows), max(r["head"][2] for r in rows),
              "peito", min(r["neck"][1] for r in rows), max(r["neck"][1] for r in rows))
        if "--conferir" in sys.argv:
            check(name, drawn, rows, items, Path(sys.argv[sys.argv.index("--conferir") + 1]))
    lines = ",\n    ".join(f'"{k}": {json.dumps(c)}' for k, c in clips.items())
    wear = ",\n    ".join(f'"{k}": {json.dumps(c)}' for k, c in items.items())
    (ROOT / f"game/data/dog_wear_{PHASE}.json").write_text(
        '{\n  "_leia": "GERADO por tools/tiro_roupas_art.py. Medidas no quadro virtual da home.",\n'
        f'  "dir": "res://assets/sprites/dogs/tiro/{PHASE}/wear/", "canvas": {list(CANVAS)}, "over_area": {list(OVER)},\n'
        f'  "items": {{\n    {wear}\n  }},\n  "clips": {{\n    {lines}\n  }}\n}}\n')


def dress(frame, row, mask, names, items):
    """O mesmo que o jogo faz, para conferir."""
    base = Image.fromarray(frame.clip(0, 255).astype("uint8"), "RGBa").convert("RGBA")
    for n in names:
        info = items[n]
        p = row[info["part"]]
        if not p:
            continue
        im = np.asarray(Image.open(OUT / f"{n}.png").convert("RGBa")).astype(np.float32)
        r, k = math.radians(p[2]), info["k"] * p[3]
        c, s, (hx, hy) = math.cos(r) * k, math.sin(r) * k, info["hub"]
        a = cv2.warpAffine(im, np.float32([[c, -s, p[0] - c * hx + s * hy], [s, c, p[1] - s * hx - c * hy]]), CANVAS, flags=cv2.INTER_AREA)
        if mask is not None and info["part"] != "head":
            a *= 1 - mask[..., None] / 255
        base.alpha_composite(Image.fromarray(a.clip(0, 255).astype("uint8"), "RGBa").convert("RGBA"))
    return base


def check(name, drawn, rows, items, to):
    to.mkdir(parents=True, exist_ok=True)
    sets = [["explorer_hat", "red_scarf"], ["star_glasses", "sailor_scarf"], ["yellow_bow", "knit_sweater"], ["flower_crown", "rain_coat", "blue_collar"]]
    picks = sorted({round(i * (len(drawn) - 1) / 7) for i in range(8)})
    sheet = Image.new("RGB", (len(picks) * 250, len(sets) * 250), (200, 225, 190))
    for col, i in enumerate(picks):
        paw = None
        if name == "lick_paw":
            paw = PAW.get(max([k for k in PAW if k <= i], default=-1))
        mask = None
        if name not in home.PARTS:
            mask = np.asarray(over(drawn[i], _head_of(rows[i]), paw)).astype(np.float32)
        for line, names in enumerate(sets):
            im = dress(drawn[i], rows[i], mask, names, items).crop((210, 90, 830, 750))
            im.thumbnail((250, 250))
            sheet.paste(im, (col * 250, line * 250), im)
    sheet.save(to / f"{name}.jpg", quality=90)


def _head_of(row):
    x, y, a, _ = row["head"]
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    return np.float32([[c, -s, x - c * HEAD[0] + s * HEAD[1]], [s, c, y - s * HEAD[0] - c * HEAD[1]]])


if __name__ == "__main__":
    main()
