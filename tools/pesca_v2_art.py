# Arte da pesca v2 "a lagoa viva" (docs/plans/pesca_v2). Só Pillow.
# Fontes: tools/art/pesca_v2/fonte/  ->  game/assets/sprites/ui/lake/ (+ ícones 64 px em ui/icons e
# peixes 96 px em ui/fishing) e game/data/lake_art.json (tamanhos e âncoras em pixels de cada peça;
# 3 px = 1 u, 360 u = largura da tela).
# Rodar: py -X utf8 tools/pesca_v2_art.py  (ou "... dicas": só os cartões do gesto, medalhões e selos; "... duelo": só a argola e a patinha da briga)      Pranchas: build/art/pesca_v2/prancha_*.png
# Depois: Godot --headless --path game --import, mipmaps/generate=true nos .import novos, --import de novo.
import json
import sys

sys.dont_write_bytecode = True

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

import passeio_art as pa          # só as funções; nada é gravado por importar

ROOT = pa.ROOT
SRC = ROOT / "tools" / "art" / "pesca_v2" / "fonte"
UI = ROOT / "game" / "assets" / "sprites" / "ui"
OUT = UI / "lake"
ICONS = UI / "icons"
FISHING = UI / "fishing"
META = ROOT / "game" / "data" / "lake_art.json"
BOARDS = ROOT / "build" / "art" / "pesca_v2"

M = 2                  # margem transparente das peças
FISH_M = 24            # margem dos peixes (o shader de nado ondula a cauda)
meta: dict = {}


# ---------------------------------------------------------------- base

def sheet(name: str) -> Image.Image:
    """As folhas vêm com um brilho fraco em volta e o miolo em alfa ~250: limpa e fecha."""
    img = Image.open(SRC / name).convert("RGBA")
    img.putalpha(img.getchannel("A").point(lambda v: max(0, min(255, round((v - 40) * 255 / (236 - 40))))))
    return img


def parts_of(img: Image.Image, min_area: int = 40) -> list:
    alpha = img.getchannel("A")
    return [c for c in pa.components(alpha.point(lambda v: 255 if v > 0 else 0)) if c["area"] >= min_area]


def in_box(comps: list, box) -> list:
    x0, y0, x1, y1 = box
    return [c for c in comps if x0 <= c["cx"] < x1 and y0 <= c["cy"] < y1]


def take(img: Image.Image, comps: list):
    """Recorte justo só com esses componentes. Devolve (imagem, origem na folha)."""
    if not comps:
        raise SystemExit("celula vazia")
    x0 = min(c["box"][0] for c in comps)
    y0 = min(c["box"][1] for c in comps)
    x1 = max(c["box"][2] for c in comps)
    y1 = max(c["box"][3] for c in comps)
    part = img.crop((x0, y0, x1, y1))
    mask = pa.paint(img.size, comps).crop((x0, y0, x1, y1))
    part.putalpha(ImageChops.multiply(part.getchannel("A"), mask))
    return part, (x0, y0)


def biggest(comps: list) -> list:
    return [max(comps, key=lambda c: c["area"])]


def pad(img: Image.Image, m: int) -> Image.Image:
    out = Image.new("RGBA", (img.width + 2 * m, img.height + 2 * m), (0, 0, 0, 0))
    out.paste(img, (m, m))
    return out


def clean(img: Image.Image) -> Image.Image:
    return img.convert("RGBa").convert("RGBA")   # zera o RGB do que é transparente


# Peças da pesca antiga que o jogo não usa mais (24/12/2026): não são gravadas. As poses `tiro_*` que dão origem às do
# laboratório (`tools/lab_briga/preparar.py`) ficaram em tools/art/pesca_v2/poses/.
RETIRED = {"arrow_fish", "arrow_go", "arrow_ok", "bucket", "chevron", "let_go", "lily_flower", "log_big", "medal_bad",
           "medal_idle", "medal_ok", "net_full", "otter", "plant_0", "plant_1", "plant_2", "tiro_alert", "tiro_curious",
           "tiro_drag", "tiro_joy", "tiro_pull_0", "tiro_pull_1", "tiro_pull_2", "tiro_pull_3", "tiro_reach_0", "tiro_reach_1",
           "tiro_sad", "tiro_super", "tiro_wag", "tiro_watch", "tiro_wet", "turtle", "want_drag_bottom", "want_fast_side",
           "want_flee", "want_hops", "want_near_top", "want_slow_rise", "want_still_bottom", "want_still_plants",
           "want_still_rock", "want_still_then_pull", "want_still_wood"}


def record(name: str, size, anchors: dict) -> None:
    if name in RETIRED:
        return
    entry = {"size": [int(size[0]), int(size[1])]}
    for key, value in anchors.items():
        if isinstance(value, (tuple, list)):
            entry[key] = [round(v) for v in value]
        elif isinstance(value, float):
            entry[key] = round(value)
        else:
            entry[key] = value
    meta[name] = entry


def write_png(name: str, img: Image.Image) -> None:
    if name in RETIRED:
        return
    OUT.mkdir(parents=True, exist_ok=True)
    clean(img).save(OUT / f"{name}.png", optimize=True)


def piece(name: str, part: Image.Image, origin, scale: float, m: int = M, **points) -> Image.Image:
    """Reduz, põe margem e grava. points vêm em coordenadas da folha-fonte."""
    small = pa.resize(part, scale)
    out = pad(small, m)
    write_png(name, out)
    anchors = {}
    for key, v in points.items():
        anchors[key] = ((v[0] - origin[0]) * scale + m, (v[1] - origin[1]) * scale + m)
    record(name, out.size, anchors)
    return out


def icon(part: Image.Image, size: int, fill: int, sharp: bool = True) -> Image.Image:
    """Desenho inteiro centrado num quadrado size x size, maior lado = fill."""
    part = part.crop(pa.bbox(part, 8))
    scale = fill / max(part.size)
    small = pa.resize(part, scale)
    if sharp:
        rgb = small.convert("RGB").filter(ImageFilter.UnsharpMask(radius=0.7, percent=60, threshold=2))
        rgb.putalpha(small.getchannel("A"))
        small = rgb
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(small, ((size - small.width) // 2, (size - small.height) // 2))
    return clean(out)


# ---------------------------------------------------------------- água e margem

def scenery() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    water = Image.open(SRC / "agua.png").convert("RGB")
    if water.width != 1024:
        water = water.resize((1024, round(water.height * 1024 / water.width)), Image.LANCZOS)
    water.save(OUT / "water.webp", quality=90, method=4)
    record("water", water.size, {"file": "water.webp", "screen_width_px": water.width})
    shore = Image.open(SRC / "margem.png").convert("RGB")
    shore.save(OUT / "shore.webp", quality=90, method=4)
    # linha em que a terra encontra a água (pedras/taboas -> superfície)
    record("shore", shore.size, {"file": "shore.webp", "water_y": 802})


# ---------------------------------------------------------------- peixes

# (folha, colunas (limites x), linhas (limites y), ids em ordem, comprimento alvo)
# Olho e ponta da boca (calmo, esforço) medidos na folha de cabeças, em px da folha-fonte.
FISH_SHEETS = {
    "raso": (330, ["lambari", "barrigudinho", "cara", "tilapia", "piau", "mandi"]),
    "meio": (390, ["carp", "pacu", "tambaqui", "curimbata", "matrinxa", "cascudo"]),
    "fundo": (450, ["traira", "tucunare", "pintado", "aruana", "pirarara", "poraque"]),
    "lendas": (640, ["golden", "legend_barriguda", "legend_relampago", "legend_vovo"]),
}
ROWS = {"raso": [0, 540, 1020, 1490, 2048], "meio": [0, 515, 1000, 1470, 2048],
        "fundo": [0, 550, 1040, 1500, 2048], "lendas": [0, 520, 1035, 1485, 2048]}
# posições (x, y) na folha de cabeças: célula de 500x500, escala 1,5 a partir de (x1-330, meio-165)
HEADS = {
    "raso": [[(393, 262, 486, 268), (905, 225, 988, 232), (1383, 238, 1486, 283)],
             [(381, 706, 482, 742), (893, 692, 975, 745), (1373, 714, 1470, 775)],
             [(376, 1218, 486, 1252), (880, 1231, 983, 1262), (1340, 1240, 1463, 1278)],
             [(366, 1698, 472, 1750), (879, 1692, 968, 1742), (1318, 1677, 1456, 1740)]],
    "meio": [[(378, 265, 488, 297), (893, 248, 985, 285), (1385, 245, 1485, 275)],
             [(360, 722, 468, 780), (877, 725, 972, 780), (1383, 720, 1473, 770)],
             [(386, 1245, 485, 1295), (892, 1245, 985, 1275), (1355, 1298, 1455, 1370)],
             [(372, 1728, 475, 1785), (878, 1733, 975, 1778), (1355, 1753, 1468, 1810)]],
    "fundo": [[(362, 212, 485, 235), (853, 220, 978, 245), (1320, 220, 1435, 235)],
              [(367, 715, 465, 775), (855, 712, 965, 770), (1295, 697, 1400, 760)],
              [(355, 1210, 477, 1176), (857, 1225, 985, 1255), (1388, 1198, 1490, 1225)],
              [(355, 1680, 462, 1690), (842, 1665, 955, 1718), (1378, 1628, 1455, 1690)]],
    "lendas": [[(388, 247, 482, 250), (848, 230, 962, 268)],
               [(362, 735, 472, 780), (826, 672, 942, 755)],
               [(335, 1237, 470, 1298), (826, 1213, 945, 1295)],
               [(265, 1692, 462, 1765), (702, 1603, 868, 1722)]],
}


def head_to_src(px: float, py: float, box, col: int, row: int):
    hx0 = box[2] - 330
    hy0 = (box[1] + box[3]) // 2 - 165
    return (hx0 + (px - col * 500) / 1.5, hy0 + (py - row * 500) / 1.5)


def column_run(alpha: Image.Image, x: int, around: int | None = None):
    """Trecho opaco da coluna x: o que contém `around`, ou o maior."""
    data = alpha.crop((x, 0, x + 1, alpha.height)).tobytes()
    runs, start = [], None
    for y, v in enumerate(data + b"\x00"):
        if v > 128 and start is None:
            start = y
        elif v <= 128 and start is not None:
            runs.append((start, y))
            start = None
    if not runs:
        return None
    if around is not None:
        for a, b in runs:
            if a <= around < b:
                return (a, b)
    return max(runs, key=lambda r: r[1] - r[0])


def tail_root(part: Image.Image, length: float):
    """Raiz da cauda: a coluna mais fina entre 8% e 36% do comprimento."""
    alpha = part.getchannel("A")
    best = None
    for x in range(int(length * 0.08), int(length * 0.36)):
        run = column_run(alpha, x)
        if run and (best is None or run[1] - run[0] < best[0]):
            best = (run[1] - run[0], x, (run[0] + run[1]) / 2)
    return (best[1], best[2])


# onde a coluna mais fina não é a raiz da cauda (nadadeiras contínuas ou cauda de véu): fração do comprimento
TAIL_AT = {"golden": 0.37, "aruana": 0.12}


def align(calm: Image.Image, pull: Image.Image, start):
    """Deslocamento (dx, dy) que leva um ponto do calmo ao mesmo ponto do esforço (compara a metade de trás)."""
    f = 2

    def small(im):
        bg = Image.new("RGBA", im.size, (128, 128, 128, 255))
        bg.alpha_composite(im)
        return bg.convert("L").resize((im.width // f, im.height // f), Image.BOX)

    a, b = small(calm), small(pull)
    tpl = a.crop((0, 0, int(a.width * 0.6), a.height))
    reach = 40
    canvas = Image.new("L", (b.width + 4 * reach + a.width, b.height + 4 * reach + a.height), 128)
    canvas.paste(b, (2 * reach, 2 * reach))
    sx, sy = round(start[0] / f), round(start[1] / f)
    best = None
    for step, span in ((4, 24), (1, 4)):
        cx, cy = (sx, sy) if best is None else (best[1], best[2])
        for dy in range(cy - span, cy + span + 1, step):
            for dx in range(cx - span, cx + span + 1, step):
                x, y = dx + 2 * reach, dy + 2 * reach
                if x < 0 or y < 0:
                    continue
                hist = ImageChops.difference(tpl, canvas.crop((x, y, x + tpl.width, y + tpl.height))).histogram()
                score = sum(i * n for i, n in enumerate(hist))
                if best is None or score < best[0]:
                    best = (score, dx, dy)
    return (best[1] * f, best[2] * f)


def fish() -> dict:
    calm_parts = {}
    for sheet_name, (target, ids) in FISH_SHEETS.items():
        img = sheet(f"peixes_{sheet_name}.png")
        comps = parts_of(img)
        rows = ROWS[sheet_name]
        legends = sheet_name == "lendas"
        cols = [0, 1052, 2048] if legends else [0, 682, 1365, 2048]
        for i, fid in enumerate(ids):
            if legends:
                cells = [(0, i), (1, i)]
            else:
                col, block = i % 3, i // 3
                cells = [(col, block * 2), (col, block * 2 + 1)]
            frames = []
            for col, row in cells:
                own = in_box(comps, (cols[col], rows[row], cols[col + 1], rows[row + 1]))
                box_all = [c for c in own if c["area"] >= 3000]
                if fid == "golden":                 # as estrelinhas são desenhadas pelo jogo
                    own = biggest(own)
                part, origin = take(img, own)
                big = take(img, box_all)[0]
                bx = (min(c["box"][0] for c in box_all), min(c["box"][1] for c in box_all),
                      max(c["box"][2] for c in box_all), max(c["box"][3] for c in box_all))
                ex, ey, mx, my = HEADS[sheet_name][row][col]
                frames.append({"part": part, "origin": origin, "big": big,
                               "eye": head_to_src(ex, ey, bx, col, row),
                               "mouth": head_to_src(mx, my, bx, col, row)})
            calm, pull = frames
            # tudo abaixo em pixels do recorte
            for f in frames:
                for key in ("eye", "mouth"):
                    f[key] = (f[key][0] - f["origin"][0], f[key][1] - f["origin"][1])
            length = calm["mouth"][0]
            scale = min(1.0, target / length)
            tail = tail_root(calm["part"], length)
            if fid in TAIL_AT:
                x = round(length * TAIL_AT[fid])
                run = column_run(calm["part"].getchannel("A"), x)
                tail = (x, (run[0] + run[1]) / 2)
            cx = (tail[0] + calm["mouth"][0]) / 2
            run = column_run(calm["part"].getchannel("A"), round(cx), round(tail[1]))
            center = (cx, (run[0] + run[1]) / 2)
            start = (pull["eye"][0] - calm["eye"][0], pull["eye"][1] - calm["eye"][1])
            dx, dy = align(calm["part"], pull["part"], start)
            calm["center"], calm["tail"] = center, tail
            pull["center"] = (center[0] + dx, center[1] + dy)
            pull["tail"] = (tail[0] + dx, tail[1] + dy)
            for f in frames:
                f["small"] = pa.resize(f["part"], scale)
                f["off"] = (round(f["center"][0] * scale), round(f["center"][1] * scale))
            left = max(f["off"][0] for f in frames)
            top = max(f["off"][1] for f in frames)
            right = max(f["small"].width - f["off"][0] for f in frames)
            bottom = max(f["small"].height - f["off"][1] for f in frames)
            size = (left + right + 2 * FISH_M, top + bottom + 2 * FISH_M)
            for f, suffix in ((calm, ""), (pull, "_pull")):
                canvas = Image.new("RGBA", size, (0, 0, 0, 0))
                at = (FISH_M + left - f["off"][0], FISH_M + top - f["off"][1])
                canvas.paste(f["small"], at)
                name = f"fish_{fid}{suffix}"
                write_png(name, canvas)
                record(name, size, {k: (f[k][0] * scale + at[0], f[k][1] * scale + at[1])
                                    for k in ("mouth", "center", "tail", "eye")})
            calm_parts[fid] = calm["part"]
    return calm_parts


# ---------------------------------------------------------------- Tiro

TIRO = ["watch", "wag", "curious", "alert", "pull_0", "pull_1", "pull_2", "pull_3",
        "super", "drag", "reach_0", "reach_1", "joy", "proud", "sad", "wet"]
# boca de cada quadro na folha de cabeças (célula 400x400 a partir de (x1-380, y0-10))
TIRO_MOUTH = [(301, 208), (712, 165), (1106, 143), (1510, 245),
              (304, 557), (683, 558), (1074, 576), (1501, 553),
              (297, 1003), (682, 949), (1063, 961), (1450, 991),
              (249, 1396), (705, 1355), (1103, 1381), (1476, 1398)]
TIRO_SCALE = 250.0 / 375.0        # sentado: ~250 px


def paw_feet(part: Image.Image):
    """Meio das patas encostadas no chão: a faixa de baixo do desenho."""
    a = part.getchannel("A").point(lambda v: 255 if v > 128 else 0)
    bottom = a.getbbox()[3]
    band = a.crop((0, bottom - 26, part.width, bottom)).getbbox()
    return ((band[0] + band[2]) / 2, bottom)


def tiro() -> None:
    img = sheet("tiro.png")
    comps = parts_of(img)
    rows, cols = [0, 540, 1045, 1450, 2048], [0, 540, 1050, 1540, 2048]
    frames = []
    for i, name in enumerate(TIRO):
        r, c = i // 4, i % 4
        own = in_box(comps, (cols[c], rows[r], cols[c + 1], rows[r + 1]))
        main = biggest(own)[0]
        if name != "wet":                      # risquinhos de movimento soltos
            own = [main]
        part, origin = take(img, own)
        mx, my = TIRO_MOUTH[i]
        src = (main["box"][2] - 380 + mx - c * 400, main["box"][1] - 10 + my - r * 400)
        feet_part, feet_origin = take(img, [main])
        feet = paw_feet(feet_part)
        feet = (feet[0] + feet_origin[0] - origin[0], feet[1] + feet_origin[1] - origin[1])
        small = pa.resize(part, TIRO_SCALE)
        anchor = (round(feet[0] * TIRO_SCALE), round(feet[1] * TIRO_SCALE))
        mouth = ((src[0] - origin[0]) * TIRO_SCALE, (src[1] - origin[1]) * TIRO_SCALE)
        frames.append({"name": f"tiro_{name}", "img": small, "anchor": anchor,
                       "points": {"feet": anchor, "mouth": mouth}})
    size, _pivot, canvases = pa.place_all(frames, M)      # uma tela só: patas sempre no mesmo pixel
    for f, (canvas, off) in zip(frames, canvases):
        write_png(f["name"], canvas)
        record(f["name"], size, {k: (v[0] + off[0], v[1] + off[1]) for k, v in f["points"].items()})


# ---------------------------------------------------------------- objetos

def drop_line(part: Image.Image) -> Image.Image:
    """Tira a linha fina e clara que passa pelas argolas (some o que uma abertura 11x11 não segura)."""
    alpha = part.getchannel("A")
    solid = alpha.point(lambda v: 255 if v > 20 else 0)
    opened = solid.filter(ImageFilter.MinFilter(11)).filter(ImageFilter.MaxFilter(13))
    thin = ImageChops.subtract(solid, opened)
    r, g, b = part.convert("RGB").split()
    pale = ImageChops.multiply(r.point(lambda v: 255 if v > 150 else 0), g.point(lambda v: 255 if v > 140 else 0))
    pale = ImageChops.multiply(pale, b.point(lambda v: 255 if v > 105 else 0))
    cut = ImageChops.multiply(thin, pale)
    cut = ImageChops.multiply(cut.filter(ImageFilter.MaxFilter(5)), thin)   # leva junto a franja
    cut = ImageChops.multiply(cut, solid)
    out = part.copy()
    out.putalpha(ImageChops.multiply(alpha, ImageChops.invert(cut)))
    # migalhas que sobraram da linha
    keep = [c for c in parts_of(out, 1) if c["area"] >= 300]
    out.putalpha(ImageChops.multiply(out.getchannel("A"), pa.paint(out.size, keep)))
    return out


def top_of(part: Image.Image, x: int):
    return column_run(part.getchannel("A"), x)


OBJECTS = {  # nome: (caixa na folha, escala)
    "jetty": ((0, 40, 1420, 620), 0.48),
    "rod_holder": ((1450, 180, 1690, 640), 0.48),
    "bucket": ((1695, 290, 2048, 640), 0.48),
    "net": ((0, 1340, 400, 2000), 0.48),
    "net_full": ((400, 1340, 845, 2000), 0.48),
    "chest_open": ((845, 1420, 1205, 1900), 0.48),
    "chest_closed": ((1205, 1540, 1525, 1900), 0.48),
    "turtle": ((1500, 1340, 2048, 1650), 0.48),
    "otter": ((1525, 1655, 2048, 2000), 0.48),
}
OBJECT_POINTS = {
    "jetty": {"deck_y": (700, 168), "end": (1378, 168), "post_top": (1258, 90)},
    "net": {"hoop": (290, 1686)},
    "net_full": {"hoop": (671, 1655)},
}
RODS = {"rod_bamboo_rod": (660, 850), "rod_reel_rod": (855, 1085), "rod_angler_rod": (1095, 1345)}


def objects() -> dict:
    img = sheet("objetos.png")
    comps = parts_of(img)
    for name, (box, scale) in OBJECTS.items():
        part, origin = take(img, in_box(comps, box))
        points = dict(OBJECT_POINTS.get(name, {}))
        out = piece(name, part, origin, scale, **points)
        if name == "jetty":
            meta[name]["deck_y"] = meta[name]["deck_y"][1]
        del out
    rods = {}
    for name, (y0, y1) in RODS.items():
        part, origin = take(img, in_box(comps, (0, y0, 2048, y1)))
        part = drop_line(part)
        box = pa.bbox(part, 24)
        part = part.crop(box)
        origin = (origin[0] + box[0], origin[1] + box[1])
        rods[name] = part
        scale = min(1.0, 1100 / part.width)
        butt = column_run(part.getchannel("A"), 12)
        mid = column_run(part.getchannel("A"), int(part.width * 0.55))
        axis = (mid[0] + mid[1]) / 2
        last = column_run(part.getchannel("A"), part.width - 45)
        tip_y = last[0] + 8
        handle = (origin[0] + 2, origin[1] + (butt[0] + butt[1]) / 2)
        tip = (origin[0] + part.width - 3, origin[1] + tip_y)
        piece(name, part, origin, scale, handle=handle, tip=tip)
        meta[name]["axis_y"] = round(axis * scale + M)
    return rods


# ---------------------------------------------------------------- ícones

ICON_COLS = [0, 372, 700, 1035, 1370, 1712, 2048]
ICON_ROWS = [0, 420, 870, 1247, 1630, 2048]
ICON_NAMES = [
    ["bait_worm", "bait_dough", "bait_lure", "golden_worm", "hook", "bubbles"],
    ["piece_tiny_hook", "piece_float", "piece_sinker", "piece_swivel", "piece_steel_line", "piece_glow"],
    ["float_classic", "float_wave", "float_leaf", "float_stars", "float_paw", "float_strawberry"],
    ["float_duck", "float_gold", "bubble", "mud", "splash", "spark"],
    ["knots", "paw_on", "paw_off", "badge_sun", "badge_moon", "book"],
]
ICON_SIZE = {"bubble": 180, "mud": 240, "splash": 260, "spark": 180, "book": 180}


def ring_point(part: Image.Image):
    """Argola de cima: o meio do topo do desenho (ignora as estrelinhas soltas)."""
    a = part.getchannel("A").point(lambda v: 255 if v > 160 else 0)
    main = max(pa.components(a), key=lambda c: c["area"])
    y0 = main["box"][1]
    xs = [x for y, x0, x1 in main["runs"] if y < y0 + 12 for x in (x0, x1 - 1)]
    return ((min(xs) + max(xs)) / 2, y0 + 14)


def icons_sheet() -> dict:
    img = sheet("icones.png")
    comps = parts_of(img)
    raw = Image.open(SRC / "icones.png").convert("RGBA")
    crops = {}
    for r, names in enumerate(ICON_NAMES):
        for c, name in enumerate(names):
            own = in_box(comps, (ICON_COLS[c], ICON_ROWS[r], ICON_COLS[c + 1], ICON_ROWS[r + 1]))
            part, origin = take(img, own)
            if name == "bubble":
                # o miolo é vidro: fica translúcido (nem buraco, nem chapado)
                w, h = part.size
                inner = Image.new("L", part.size, 0)
                ImageDraw.Draw(inner).ellipse((18, 18, w - 19, h - 19), fill=255)
                glass = raw.crop((origin[0], origin[1], origin[0] + w, origin[1] + h)).getchannel("A")
                glass = glass.point(lambda v: max(46, min(225, round((v - 40) * 255 / 196))))
                soft = inner.filter(ImageFilter.GaussianBlur(2))
                alpha = part.getchannel("A")
                part.putalpha(Image.composite(ImageChops.lighter(glass, alpha), alpha, soft))
            crops[name] = part
            target = ICON_SIZE.get(name, 132)
            scale = target / max(part.size)
            points = {}
            if name.startswith("bait_") or name.startswith("float_") or name == "golden_worm":
                p = ring_point(part)
                points["ring"] = (origin[0] + p[0], origin[1] + p[1])
            piece(name, part, origin, scale, **points)
    return crops


# ---------------------------------------------------------------- aquáticos

AQUATIC = {
    "plant_0": (299, 29, 765, 1053), "plant_1": (885, 31, 1292, 1052), "plant_2": (1422, 392, 1810, 1053),
    "log_big": (102, 968, 1312, 1500), "log_small": (1419, 1213, 2016, 1481),
    "rocks": (30, 1553, 765, 2005), "rock_cave": (801, 1533, 1312, 2010),
    "lily_flower": (1251, 1520, 1665, 2040), "lily": (1668, 1550, 2035, 2042),
}
WATER_Y = {"lily_flower": 1652, "lily": 1640}
AQUATIC_SCALE = 0.45


def aquatics() -> None:
    img = sheet("aquaticos.png")
    comps = parts_of(img)
    for name, box in AQUATIC.items():
        x0, y0, x1, y1 = box
        part, origin = take(img, in_box(comps, (x0 - 4, y0 - 4, x1 + 4, y1 + 4)))
        points = {}
        if name.startswith("plant_"):
            a = part.getchannel("A").point(lambda v: 255 if v > 128 else 0)
            foot = a.crop((0, part.height - 20, part.width, part.height)).getbbox()
            points["base"] = (origin[0] + (foot[0] + foot[2]) / 2, origin[1] + part.height - 3)
        elif name in WATER_Y:
            points["water_y"] = (origin[0] + part.width / 2, WATER_Y[name])
        else:
            points["base"] = (origin[0] + part.width / 2, origin[1] + part.height - 3)
        piece(name, part, origin, AQUATIC_SCALE, **points)
        if "water_y" in meta[name]:
            meta[name]["water_y"] = meta[name]["water_y"][1]


# ---------------------------------------------------------------- almanaque

# nome: (caixa na folha, escala)
BOOK_PIECES = {
    "ruler": ((121, 119, 1927, 301), 0.52), "note": ((73, 361, 1091, 828), 0.55),
    "stamp": ((1150, 450, 1510, 805), 0.55), "marker": ((1560, 570, 1710, 715), 0.55),
    "trophy": ((1765, 555, 1995, 765), 0.6), "card_blue": ((40, 884, 1012, 1159), 0.55),
    "card_orange": ((1036, 884, 2010, 1159), 0.55), "card": ((60, 1214, 506, 1637), 0.55),
    "card_gold": ((548, 1214, 1003, 1638), 0.55), "card_grey": ((1044, 1213, 1503, 1638), 0.55),
    "speech": ((1547, 1268, 1996, 1607), 0.6), "tab_0": ((51, 1744, 267, 1968), 0.6),
    "tab_1": ((303, 1744, 511, 1968), 0.6), "tab_2": ((543, 1744, 760, 1968), 0.6),
    "tab_3": ((798, 1745, 1015, 1969), 0.6), "btn_back": ((1052, 1752, 1264, 1964), 0.62),
    "btn_close": ((1293, 1753, 1504, 1966), 0.62), "hand": ((1545, 1701, 1731, 2010), 0.6),
    "plaque": ((1768, 1719, 1993, 1998), 0.6),
}
NINE = {"card_blue": 70, "card_orange": 70, "card": 75, "card_gold": 92, "card_grey": 75}   # px da fonte


def red_ink(part: Image.Image) -> Image.Image:
    r, g, _b, a = part.split()
    red = ImageChops.subtract(r, g).point(lambda v: max(0, min(255, round((v - 36) * 255 / 70))))
    out = part.copy()
    out.putalpha(ImageChops.multiply(a, red))
    keep = [c for c in parts_of(out, 1) if c["area"] >= 12]
    out.putalpha(ImageChops.multiply(out.getchannel("A"), pa.paint(out.size, keep)))
    return out


def ruler_ticks(part: Image.Image, origin) -> tuple:
    """x (fonte) do primeiro e do último traço: colunas escuras na faixa dos traços."""
    y0, y1 = 140 - origin[1], 158 - origin[1]
    gray = part.convert("L").load()
    xs = [x for x in range(40, part.width - 40) if sum(1 for y in range(y0, y1) if gray[x, y] < 125) >= 12]
    groups = [[xs[0]]]
    for x in xs[1:]:
        if x - groups[-1][-1] <= 1:
            groups[-1].append(x)
        else:
            groups.append([x])
    mids = [(g[0] + g[-1]) / 2 for g in groups]
    return origin[0] + mids[0], origin[0] + mids[-1]


def book() -> None:
    page = Image.open(SRC / "livro.png").convert("RGB")
    page.save(OUT / "page.webp", quality=90, method=4)
    record("page", page.size, {"file": "page.webp", "paper": [62, 86, 948, 2052]})

    img = sheet("vinhetas.png")
    comps = parts_of(img)
    for name, box in (("raso", (0, 0, 1024, 1024)), ("meio", (1024, 0, 2048, 1024)),
                      ("fundo", (0, 1024, 1024, 2048)), ("lendas", (1024, 1024, 2048, 2048))):
        part, _origin = take(img, biggest(in_box(comps, box)))
        out = clean(pad(part, M))
        out.save(OUT / f"vignette_{name}.webp", quality=90, method=4, exact=False)
        record(f"vignette_{name}", out.size, {"file": f"vignette_{name}.webp"})

    img = sheet("almanaque_pecas.png")
    comps = parts_of(img, 12)
    for name, (box, scale) in BOOK_PIECES.items():
        own = in_box(comps, box)
        own = [c for c in own if c["area"] >= 200] or own
        part, origin = take(img, own)
        points = {}
        if name == "stamp":
            part = red_ink(part)
        if name == "ruler":
            first, last = ruler_ticks(part, origin)
            points = {"first_tick": (first, 150), "last_tick": (last, 150)}
        if name == "marker":
            points["tip"] = (origin[0] + part.width / 2, origin[1] + part.height - 3)
        if name == "speech":
            a = part.getchannel("A").point(lambda v: 255 if v > 128 else 0)
            low = a.crop((0, part.height - 6, part.width, part.height)).getbbox()
            points["tail"] = (origin[0] + (low[0] + low[2]) / 2, origin[1] + part.height - 3)
        if name == "hand":
            a = part.getchannel("A").point(lambda v: 255 if v > 128 else 0)
            high = a.crop((0, a.getbbox()[1], part.width, a.getbbox()[1] + 10)).getbbox()
            points["finger"] = (origin[0] + (high[0] + high[2]) / 2, origin[1] + a.getbbox()[1] + 6)
        piece(name, part, origin, scale, **points)
        if name == "ruler":
            for key in ("first_tick", "last_tick"):
                meta[name][key] = meta[name][key][0]
        if name in NINE:
            side = round(NINE[name] * scale) + M
            meta[name]["margins"] = [side, side, side, side]


# ---------------------------------------------------------------- ícones do jogo

PIECES = ["tiny_hook", "float", "sinker", "swivel", "steel_line", "glow"]


def shaft_only(part: Image.Image) -> Image.Image:
    """Tira as argolas penduradas: encurtadas, viravam risquinhos ao lado da haste."""
    alpha = part.getchannel("A")
    runs = [column_run(alpha, x) for x in range(part.width)]
    mids = sorted((r[0] + r[1]) / 2 for r in runs if r and r[1] - r[0] < 60)
    axis = mids[len(mids) // 4]      # as argolas puxam o meio para baixo: fica com o quarto de cima
    mask = Image.new("L", part.size, 0)
    d = ImageDraw.Draw(mask)
    for x, r in enumerate(runs):
        if r:
            half = max(8.0, axis - r[0] + 2)
            d.line([(x, axis - half), (x, axis + half)], fill=255)
    out = part.copy()
    out.putalpha(ImageChops.multiply(alpha, mask))
    return out


def short_rod(part: Image.Image) -> Image.Image:
    """Para o ícone: a haste encurtada (cabo, carretel e ponta inteiros), na diagonal."""
    a, b = 600, part.width - 130
    mid = shaft_only(part.crop((a, 0, b, part.height))).convert("RGBa").resize((int((b - a) * 0.16), part.height), Image.LANCZOS)
    out = Image.new("RGBA", (a + mid.width + part.width - b, part.height), (0, 0, 0, 0))
    out.paste(part.crop((0, 0, a, part.height)), (0, 0))
    out.paste(mid.convert("RGBA"), (a, 0))
    out.paste(part.crop((b, 0, part.width, part.height)), (a + mid.width, 0))
    # engrossa um pouco para ler a 64 px e inclina: cabo embaixo à esquerda, ponta em cima à direita
    out = out.convert("RGBa").resize((out.width, round(out.height * 1.45)), Image.LANCZOS)
    return out.rotate(45, Image.BICUBIC, expand=True).convert("RGBA")


def game_icons(fish_parts: dict, crops: dict, rods: dict) -> None:
    ids = [i for _t, names in FISH_SHEETS.values() for i in names if not i.startswith("legend_")]
    for fid in ids:
        icon(fish_parts[fid], 64, 59).save(ICONS / f"item_fish_{fid}.png", optimize=True)
        old = FISHING / f"fish_{fid}.png"
        if old.exists():
            icon(fish_parts[fid], 96, 88).save(old, optimize=True)
    for name, src in (("item_bait_worm", "bait_worm"), ("item_bait_dough", "bait_dough"),
                      ("item_bait_lure", "bait_lure"), ("item_golden_worm", "golden_worm")):
        icon(crops[src], 64, 58).save(ICONS / f"{name}.png", optimize=True)
    for pid in PIECES:
        icon(crops[f"piece_{pid}"], 64, 58).save(ICONS / f"piece_{pid}.png", optimize=True)
    for name, rod in (("rod_bamboo", "rod_bamboo_rod"), ("rod_reel", "rod_reel_rod"),
                      ("rod_angler", "rod_angler_rod")):
        icon(short_rod(rods[rod]), 64, 60).save(ICONS / f"{name}.png", optimize=True)


# ---------------------------------------------------------------- setas de direção

ARROWS = {"arrow_go": (0, 0, 512, 512), "arrow_ok": (512, 0, 1006, 512), "arrow_fish": (1006, 0, 1536, 512),
          "chevron": (0, 500, 512, 1024), "hold": (512, 500, 1024, 1024), "let_go": (1024, 500, 1536, 1024)}


def arrows() -> None:
    """Todas apontam para a direita (o jogo espelha); a âncora é a ponta."""
    img = sheet("setas.png")
    comps = parts_of(img)
    for name, box in ARROWS.items():
        part, origin = take(img, in_box(comps, box))
        points = {}
        if name not in ("hold", "let_go"):
            points["tip"] = (origin[0] + part.width - 2, origin[1] + part.height / 2)
        piece(name, part, origin, 260 / max(part.size), **points)


# ---------------------------------------------------------------- briga nova (argola na patinha)

DUEL = {"duel_paw_red": ((0, 0, 508, 580), 260), "duel_paw_tired": ((508, 0, 1020, 580), 260),
        "duel_ring": ((1030, 0, 1530, 580), 0), "duel_ring_ok": ((1530, 0, 2048, 580), 0),
        "duel_goal": ((0, 600, 520, 1152), 250), "duel_stump": ((530, 600, 1030, 1152), 250),
        "duel_rail": ((1030, 600, 1740, 1152), 700), "duel_knob": ((1740, 600, 2048, 1152), 150)}


def duel() -> None:
    img = sheet("duelo.png")
    comps = parts_of(img)
    for name, (box, width) in DUEL.items():
        part, origin = take(img, in_box(comps, box))
        if name.startswith("duel_ring"):
            # Centro do buraco (a argola tem um aro pendurado embaixo, onde a cordinha amarra).
            cx, r = origin[0] + part.width / 2, part.width / 2
            piece(name, part, origin, 354 / part.width, center=(cx, origin[1] + r), loop=(cx, origin[1] + part.height - 6))
        else:
            piece(name, part, origin, width / part.width, center=(origin[0] + part.width / 2, origin[1] + part.height / 2))


def only_duel() -> None:
    """Grava só as peças da briga nova, mantendo o resto de lake_art.json."""
    meta.update(json.loads(META.read_text(encoding="utf-8")))
    duel()
    write_meta()


# ---------------------------------------------------------------- pranchas

ANCHOR_COLORS = {"mouth": (255, 0, 0), "center": (0, 200, 0), "tail": (0, 80, 255), "eye": (255, 0, 255),
                 "feet": (0, 80, 255), "ring": (255, 0, 0), "base": (0, 80, 255), "handle": (0, 200, 0),
                 "tip": (255, 0, 0), "hoop": (255, 0, 0), "end": (255, 0, 0), "post_top": (0, 200, 0),
                 "finger": (255, 0, 0)}


def marked(name: str) -> Image.Image:
    entry = meta[name]
    img = Image.open(OUT / entry.get("file", f"{name}.png")).convert("RGBA")
    d = ImageDraw.Draw(img)
    r = max(4, img.width // 90)

    def cross(p, color):
        d.line([(p[0] - r, p[1]), (p[0] + r, p[1])], fill=color, width=3)
        d.line([(p[0], p[1] - r), (p[0], p[1] + r)], fill=color, width=3)

    for key, color in ANCHOR_COLORS.items():
        if isinstance(entry.get(key), list):
            cross(entry[key], color)
    for key in ("water_y", "deck_y", "axis_y"):
        if key in entry:
            d.line([(0, entry[key]), (img.width, entry[key])], fill=(255, 0, 0), width=1)
    for key in ("first_tick", "last_tick"):
        if key in entry:
            d.line([(entry[key], 0), (entry[key], img.height)], fill=(255, 0, 0), width=1)
    if "margins" in entry:
        m = entry["margins"]
        d.rectangle((m[0], m[1], img.width - m[2], img.height - m[3]), outline=(255, 0, 0))
    if "paper" in entry:
        d.rectangle(entry["paper"], outline=(255, 0, 0), width=3)
    return img


def board(file: str, names: list, width: int, scale: float = 1.0) -> None:
    """Cada peça duas vezes: sobre fundo claro e escuro, com âncoras."""
    font = ImageFont.load_default(size=16)
    cells = []
    for name in names:
        img = marked(name)
        if scale != 1.0:
            img = img.resize((max(1, round(img.width * scale)), max(1, round(img.height * scale))), Image.LANCZOS)
        cell = Image.new("RGBA", (img.width * 2 + 8, img.height + 22), (128, 128, 128, 255))
        for i, color in enumerate(((244, 236, 214, 255), (22, 40, 62, 255))):
            bg = Image.new("RGBA", img.size, color)
            bg.alpha_composite(img)
            cell.paste(bg, (i * (img.width + 8), 22))
        ImageDraw.Draw(cell).text((4, 2), name, fill=(0, 0, 0, 255), font=font)
        cells.append(cell)
    x = y = row_h = 0
    places = []
    for cell in cells:
        if x and x + cell.width > width:
            x, y, row_h = 0, y + row_h + 8, 0
        places.append((x, y))
        x += cell.width + 8
        row_h = max(row_h, cell.height)
    out = Image.new("RGBA", (max(width, max(c.width for c in cells)), y + row_h), (110, 110, 110, 255))
    for cell, at in zip(cells, places):
        out.paste(cell, at)
    out.convert("RGB").save(BOARDS / f"prancha_{file}.png")


def icon_board() -> None:
    names = sorted([p for p in ICONS.glob("item_fish_*.png") if p.stem not in ("item_fish_mash", "item_fish_stew")])
    names += [ICONS / f"{n}.png" for n in ("item_bait_worm", "item_bait_dough", "item_bait_lure", "item_golden_worm",
                                           "rod_bamboo", "rod_reel", "rod_angler")]
    names += [ICONS / f"piece_{p}.png" for p in PIECES] + sorted(FISHING.glob("fish_*.png"))
    cols, cell = 8, 200
    rows = (len(names) + cols - 1) // cols
    out = Image.new("RGBA", (cols * cell, rows * 104), (110, 110, 110, 255))
    for i, path in enumerate(names):
        img = Image.open(path).convert("RGBA")
        x, y = (i % cols) * cell, (i // cols) * 104
        for j, color in enumerate(((244, 236, 214, 255), (22, 40, 62, 255))):
            bg = Image.new("RGBA", (98, 98), color)
            bg.alpha_composite(img, ((98 - img.width) // 2, (98 - img.height) // 2))
            out.paste(bg, (x + j * 99, y))
    out.convert("RGB").resize((cols * cell, rows * 104)).save(BOARDS / "prancha_itens.png")


def boards() -> None:
    BOARDS.mkdir(parents=True, exist_ok=True)
    for sheet_name, (_t, ids) in FISH_SHEETS.items():
        names = [f"fish_{i}{s}" for i in ids for s in ("", "_pull")]
        board(f"peixes_{sheet_name}", names, 1600, 0.8 if sheet_name == "lendas" else 1.0)
    board("tiro", [f"tiro_{n}" for n in TIRO], 1800, 0.9)
    board("objetos", list(OBJECTS) + list(RODS), 1700)
    board("icones", [n for row in ICON_NAMES for n in row], 1700)
    board("aquaticos", list(AQUATIC), 1700)
    board("almanaque", list(BOOK_PIECES), 1700)
    board("vinhetas", [f"vignette_{n}" for n in ("raso", "meio", "fundo", "lendas")], 2000, 0.5)
    board("cenario", ["page", "shore"], 2000, 0.4)
    icon_board()


# ---------------------------------------------------------------- dicas do gesto e raridade

GESTURES = ["want_hops", "want_near_top", "want_slow_rise", "want_still_bottom",
            "want_drag_bottom", "want_still_plants", "want_still_rock", "want_still_wood",
            "want_fast_side", "want_flee", "want_still_then_pull", "mark_x"]
RARITY = ["rare_0", "rare_1", "rare_2", "rare_3", "medal_idle", "medal_ok", "medal_bad", "mark_ok"]
WANT_BOX = (204, 138)   # 68 x 46 u dentro do cartãozinho
SIDES = {"mark_x": 66, "mark_ok": 66, "medal_idle": 150, "medal_ok": 150, "medal_bad": 150,
         "rare_0": 132, "rare_1": 132, "rare_2": 132, "rare_3": 132}


def grid(img: Image.Image, names: list, cols: int, rows: int) -> None:
    """Folha em grade: cada desenho fica com os componentes cujo centro cai na célula (a seta pode passar um pouco)."""
    comps = parts_of(img, 60)
    cw, ch = img.width / cols, img.height / rows
    for i, name in enumerate(names):
        c, r = i % cols, i // cols
        part, origin = take(img, in_box(comps, (c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)))
        if name in SIDES:
            scale = SIDES[name] / max(part.size)
        else:
            scale = min(WANT_BOX[0] / part.width, WANT_BOX[1] / part.height)
        piece(name, part, origin, scale)


def hints() -> None:
    grid(sheet("gestos.png"), GESTURES, 4, 3)
    grid(sheet("raridades.png"), RARITY, 4, 2)
    board("dicas", GESTURES + RARITY, 1700)


def only_hints() -> None:
    """Grava só as peças das dicas, mantendo o resto de lake_art.json."""
    meta.update(json.loads(META.read_text(encoding="utf-8")))
    BOARDS.mkdir(parents=True, exist_ok=True)
    hints()
    write_meta()


def write_meta() -> None:
    lines = ",\n".join(f'  "{k}": {json.dumps(v, ensure_ascii=False)}' for k, v in meta.items())
    META.write_text("{\n" + lines + "\n}\n", encoding="utf-8", newline="\n")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    scenery()
    fish_parts = fish()
    tiro()
    rods = objects()
    crops = icons_sheet()
    aquatics()
    book()
    arrows()
    game_icons(fish_parts, crops, rods)
    hints()
    duel()
    write_meta()
    boards()
    print(len(meta), "pecas")


if __name__ == "__main__":
    if "dicas" in sys.argv[1:]:
        only_hints()
    elif "duelo" in sys.argv[1:]:
        only_duel()
    else:
        main()
