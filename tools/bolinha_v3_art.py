# Arte da Bolinha v3 (docs/plans/bolinha/01_JOGO.md). Só Pillow.
# Fontes: tools/art/bolinha_v3/fonte/  ->  game/assets/sprites/ui/yard/ball/
# e game/data/yard_ball_art.json (tamanhos e âncoras em pixels de cada imagem; 3 px = 1 u, campo: 3,2).
# Rodar: py -X utf8 tools/bolinha_v3_art.py
# Depois: Godot --headless --path game --import, mipmaps/generate=true nos .import novos, --import de novo.
import json
import sys

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

import passeio_art as pa          # só as funções; nada é gravado por importar
from tiro_cena import drop_dog

ROOT = pa.ROOT
SRC = ROOT / "tools" / "art" / "bolinha_v3" / "fonte"
OUT = ROOT / "game" / "assets" / "sprites" / "ui" / "yard" / "ball"
META = ROOT / "game" / "data" / "yard_ball_art.json"
K = 3
M = 2                             # margem transparente
D = 2048 / 1932                   # coordenadas medidas na prévia 1932 -> fonte 2048
meta: dict = {}


# ---------------------------------------------------------------- base

def sheet(name: str) -> Image.Image:
    """As folhas vêm com um brilho quase invisível em volta e o miolo em alfa ~250: limpa e fecha."""
    img = Image.open(SRC / name).convert("RGBA")
    img.putalpha(img.getchannel("A").point(lambda v: max(0, min(255, round((v - 40) * 255 / (236 - 40))))))
    return img


def box(x0, y0, x1, y1):
    return (x0 * D, y0 * D, x1 * D, y1 * D)


def pt(part: dict, x: float, y: float, s: float):
    """Ponto medido na prévia -> pixels da peça já reduzida."""
    return ((x * D - part["origin"][0]) * s, (y * D - part["origin"][1]) * s)


def pad(img: Image.Image, margin: int = M) -> Image.Image:
    out = Image.new("RGBA", (img.width + margin * 2, img.height + margin * 2), (0, 0, 0, 0))
    out.paste(img, (margin, margin))
    return out


def trim(img: Image.Image):
    b = img.getchannel("A").point(lambda v: 255 if v > 6 else 0).getbbox()
    return img.crop(b), (b[0], b[1])


def record(name: str, size, anchors: dict, **extra) -> None:
    entry = {"size": list(size)}
    for key, value in anchors.items():
        entry[key] = [round(v) for v in value] if isinstance(value, (tuple, list)) else round(value)
    entry.update(extra)
    meta[name] = entry


def save(name: str, img: Image.Image, **anchors) -> None:
    """Grava com M px em volta; as âncoras entram em pixels da imagem SEM a margem."""
    OUT.mkdir(parents=True, exist_ok=True)
    img = pad(img).convert("RGBa").convert("RGBA")
    img.save(OUT / f"{name}.png", optimize=True)
    shifted = {k: ((v[0] + M, v[1] + M) if isinstance(v, (tuple, list)) else v) for k, v in anchors.items()}
    record(name, img.size, shifted)


def bottom(img):
    return (img.width / 2, img.height)


def middle(img):
    return (img.width / 2, img.height / 2)


def solid_box(img: Image.Image):
    return pa.bbox(img, 128)


# ---------------------------------------------------------------- fundo

def field() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    img = Image.open(SRC / "fundo3.png").convert("RGB")
    w, h = img.size
    img.save(OUT / "field.webp", quality=90, method=6)
    # continuação para cima (telas mais altas): só a faixa do topo (folhas e nuvens, sem a vila) espelhada,
    # sumindo na cor do céu; o resto é céu liso
    ext_h, band = 640, 250
    sky = img.crop((420, 0, 700, 24)).resize((1, 1), Image.BOX).getpixel((0, 0))
    strip = img.crop((0, 0, w, band)).transpose(Image.FLIP_TOP_BOTTOM)
    ramp = Image.new("L", (1, band))
    ramp.putdata([int(255 * max(0.0, min(1.0, 1.0 - (y - 40) / (band - 40.0)))) for y in range(band)])
    mirror = Image.new("RGB", (w, ext_h), sky)
    mirror.paste(Image.composite(Image.new("RGB", strip.size, sky), strip, ramp.resize(strip.size)), (0, ext_h - band))
    mirror.save(OUT / "field_top.webp", quality=90, method=6)
    hexa = "#%02x%02x%02x" % sky
    record("field", img.size, {"bottom": (w / 2, h)}, file="field.webp", px_per_unit=3.2, top_color=hexa,
           extend="field_top")
    record("field_top", (w, ext_h), {"bottom": (w / 2, ext_h)}, file="field_top.webp", px_per_unit=3.2,
           top_color=hexa)


# ---------------------------------------------------------------- brinquedos

def hole_mask(img: Image.Image, seed) -> Image.Image:
    """Miolo do trampolim (lona, patinha, molas): tudo o que não é a borda colorida, a partir do centro."""
    hsv = img.convert("RGB").convert("HSV")
    sat = hsv.getchannel("S").point(lambda v: 255 if v > 80 else 0)
    val = hsv.getchannel("V").point(lambda v: 255 if v > 120 else 0)
    ring = ImageChops.multiply(ImageChops.multiply(sat, val), img.getchannel("A").point(lambda v: 255 if v > 128 else 0))
    free = ImageChops.invert(ring).filter(ImageFilter.MinFilter(3))
    ImageDraw.floodfill(free, seed, 128)
    hole = free.point(lambda v: 255 if v == 128 else 0).filter(ImageFilter.MaxFilter(7))
    big = Image.new("L", (hole.width + 2, hole.height + 2), 0)
    big.paste(hole, (1, 1))
    ImageDraw.floodfill(big, (0, 0), 128)
    return big.point(lambda v: 0 if v == 128 else 255).crop((1, 1, hole.width + 1, hole.height + 1))


def trampolines(parts: dict) -> None:
    base = parts["tramp"]
    full = base["img"]
    seeds = {"tramp": (340, 265), "tramp_down": (967, 300), "tramp_up": (1613, 260)}
    holes = {}
    for name, seed in seeds.items():
        p = parts[name]
        local = (round(seed[0] * D - p["origin"][0]), round(seed[1] * D - p["origin"][1]))
        m = hole_mask(p["img"], local)
        holes[name] = (m, m.getbbox())
    bm, bb = holes["tramp"]
    scale = 110 * K / full.width
    squash = 0.86                      # um pouco mais baixo (~51 u)
    images = {}
    for name in seeds:
        out = full.copy()
        if name != "tramp":
            m, b = holes[name]
            size = (bb[2] - bb[0], bb[3] - bb[1])
            patch = parts[name]["img"].crop(b).convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")
            own = m.crop(b).resize(size, Image.LANCZOS)
            clip = ImageChops.multiply(own, bm.crop(bb)).filter(ImageFilter.GaussianBlur(0.8))
            under = out.crop(bb)
            under.paste(patch, (0, 0), ImageChops.multiply(clip, patch.getchannel("A")))
            out.paste(under, bb[:2])
        images[name] = out
    for name, img in images.items():
        small = pa.resize(img, scale)
        sy = round(small.height * squash)
        small = small.convert("RGBa").resize((small.width, sy), Image.LANCZOS).convert("RGBA")
        fy = sy / img.height
        mat = ((bb[0] + bb[2]) / 2 * scale, (bb[1] + bb[3]) / 2 * fy)
        mat_w = (bb[2] - bb[0]) * scale
        save(name, small, foot=(small.width / 2, small.height), mat=mat, mat_rx=mat_w / 2,
             mat_ry=(bb[3] - bb[1]) * fy / 2)


def toys() -> None:
    src = sheet("brinquedos.png")
    cells = {
        "tramp": box(20, 120, 660, 520), "tramp_down": box(660, 120, 1280, 520), "tramp_up": box(1280, 120, 1910, 520),
        "block_heart": box(30, 620, 320, 900), "block_star": box(320, 620, 620, 900),
        "block_moon": box(620, 620, 915, 900), "block_arch": box(915, 620, 1240, 900),
        "block_roof": box(1240, 620, 1560, 900), "cushion": box(1560, 620, 1932, 900),
        "duck": box(20, 960, 400, 1420), "bear": box(400, 960, 780, 1420), "gift": box(780, 960, 1150, 1420),
        "star": box(1150, 960, 1520, 1420), "basket": box(1520, 960, 1932, 1420),
        "train_engine": box(20, 1450, 525, 1880), "wagon_blocks": box(525, 1450, 905, 1880),
        "wagon_bear": box(905, 1450, 1250, 1880), "balloon_pink": box(1250, 1450, 1475, 1880),
        "balloon_blue": box(1475, 1450, 1700, 1880), "balloon_yellow": box(1700, 1450, 1932, 1880),
    }
    parts = dict(zip(cells, pa.cut_parts(src, list(cells.values()), 60)))
    trampolines(parts)

    def w_of(n):
        return parts[n]["img"].width

    def h_of(n):
        return parts[n]["img"].height

    block = 38 * K / w_of("block_heart")
    faces = {"block_heart": 187, "block_star": 186, "block_moon": 180, "block_arch": 164}
    for n in ("block_heart", "block_star", "block_moon", "block_arch", "block_roof"):
        img = pop(pa.resize(parts[n]["img"], block))
        extra = {"stack": faces[n] * block} if n in faces else {}
        save(n, img, foot=(img.width / 2, img.height - 2), **extra)

    scales = {"gift": 62 * K / h_of("gift"), "star": 66 * K / w_of("star"), "cushion": 76 * K / w_of("cushion")}
    for n, sc in scales.items():
        img = pop(pa.resize(parts[n]["img"], sc))
        anchors = {"foot": (img.width / 2, img.height - 2)}
        if n == "star":
            anchors["center"] = middle(img)
        if n == "cushion":
            anchors["seat"] = (img.width / 2, img.height * 0.34)
        save(n, img, **anchors)


def pop(img: Image.Image) -> Image.Image:
    """Peças antigas no mesmo traço das novas: um pouco mais de cor e um contorno escuro fino."""
    alpha = img.getchannel("A")
    rgb = ImageEnhance.Color(img.convert("RGB")).enhance(1.14)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.04)
    body = rgb.convert("RGBA")
    body.putalpha(alpha)
    body = pad(body, 2)
    a = body.getchannel("A")
    grown = a.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(0.6))
    under = Image.new("RGBA", body.size, (92, 52, 24, 0))
    under.putalpha(grown.point(lambda v: v * 150 // 255))
    under.alpha_composite(body)
    return under


def hue(img: Image.Image, shift: int) -> Image.Image:
    h, s, v = img.convert("RGB").convert("HSV").split()
    out = Image.merge("HSV", (h.point(lambda x: (x + shift) % 256), s, v)).convert("RGBA")
    out.putalpha(img.getchannel("A"))
    return out


def toys2() -> None:
    src = sheet("brinquedos2.png")
    comps = [c for c in pa.components(src.getchannel("A").point(lambda v: 255 if v > 0 else 0)) if c["area"] >= 40]
    rows = [["duck", "duck_quack", "duck_squash", "wheel"], ["loco", "wagon_pink", "wagon_blue", "rider_up", "rider_down"],
            ["bear", "bear_squash", "bear_tall", "balloon", "balloon_squash", "balloon_burst"]]
    # o pedaço maior marca cada desenho; os pequenos (fio, cacos) vão para o vizinho mais próximo
    parts = {}
    for r, names in enumerate(rows):
        mine = sorted([c for c in comps if r * src.height / 3 <= c["cy"] < (r + 1) * src.height / 3], key=lambda c: -c["area"])
        burst = names[-1] == "balloon_burst"
        big = sorted(mine[:len(names) - (1 if burst else 0)], key=lambda c: c["cx"])
        edge = big[-1]["box"][2] + 8 if burst else src.width * 2
        owned = [[] for _ in names]
        for c in mine:
            if c["box"][0] >= edge:
                owned[-1].append(c)
                continue
            gaps = [max(0, b["box"][0] - c["box"][2], c["box"][0] - b["box"][2]) + abs(c["cx"] - b["cx"]) * 0.01 for b in big]
            owned[gaps.index(min(gaps))].append(c)
        for n, cs in zip(names, owned):
            part = src.copy()
            part.putalpha(ImageChops.multiply(src.getchannel("A"), pa.paint(src.size, cs)))
            parts[n] = part.crop(part.getchannel("A").getbbox())

    for n in ("duck", "duck_quack", "duck_squash"):
        img = pa.resize(parts[n], 60 * K / parts["duck"].height)
        save(n, img, foot=(img.width / 2, img.height - 2))
    img = pa.resize(parts["wheel"], 22 * K / parts["wheel"].width)
    save("wheel", img, center=middle(img))
    train = 64 * K / parts["loco"].height
    for n in ("loco", "wagon_pink", "wagon_blue", "rider_up", "rider_down"):
        img = pa.resize(parts[n], train)
        save(n, img, foot=(img.width / 2, img.height - 2))
    for n in ("bear", "bear_squash", "bear_tall"):
        img = pa.resize(parts[n], 74 * K / parts["bear"].height)
        save(n, img, foot=(img.width / 2, img.height - 2))
    s = 40 * K / parts["balloon"].width
    for color, shift in (("pink", 0), ("blue", -80), ("yellow", 55)):
        for n, suffix in (("balloon", ""), ("balloon_squash", "_squash"), ("balloon_burst", "_burst")):
            img = pa.resize(hue(parts[n], shift) if shift else parts[n], s)
            if color == "yellow":      # o amarelo tirado do rosa sai lavado
                alpha = img.getchannel("A")
                img = ImageEnhance.Color(img.convert("RGB")).enhance(1.5)
                img = ImageEnhance.Brightness(img).enhance(0.97).convert("RGBA")
                img.putalpha(alpha)
            key = f"balloon_{color}{suffix}"
            if suffix == "_burst":
                save(key, img, center=middle(img))
                continue
            a = img.getchannel("A")
            wide = [y for y in range(img.height) if sum(a.crop((0, y, img.width, y + 1)).histogram()[128:]) > img.width * 0.3]
            save(key, img, center=(img.width / 2, (wide[0] + wide[-1]) / 2), tie=(img.width / 2, wide[-1] + 4))


# ---------------------------------------------------------------- bichos e efeitos

def critters() -> None:
    src = sheet("bichos.png")
    cells = {}
    cells.update({
        "pinwheel": box(20, 1120, 480, 1570), "stick": box(520, 1120, 640, 1570), "post": box(700, 1090, 920, 1570),
        "cloth_blue": box(940, 1180, 1230, 1520), "cloth_pink": box(1240, 1180, 1560, 1520),
        "cloth_yellow": box(1560, 1180, 1900, 1520),
        "butterfly_0": box(30, 1610, 320, 1850), "butterfly_1": box(330, 1610, 520, 1850),
        "puff": box(970, 1640, 1180, 1850), "balloon_pop": box(1190, 1610, 1440, 1860),
        "feathers": box(1450, 1600, 1670, 1850), "hit": box(1670, 1600, 1932, 1860),
    })
    parts = dict(zip(cells, pa.cut_parts(src, list(cells.values()), 30)))

    s = 78 * K / max(parts["pinwheel"]["img"].size)
    img = pa.resize(parts["pinwheel"]["img"], s)
    hub = pt(parts["pinwheel"], 238, 1343, s)
    half_w, half_h = round(max(hub[0], img.width - hub[0])), round(max(hub[1], img.height - hub[1]))
    canvas = Image.new("RGBA", (half_w * 2, half_h * 2), (0, 0, 0, 0))
    canvas.alpha_composite(img, (round(half_w - hub[0]), round(half_h - hub[1])))
    save("pinwheel", canvas, center=(half_w, half_h))

    img = pa.resize(parts["stick"]["img"], 70 * K / parts["stick"]["img"].height)
    save("stick", img, foot=(img.width / 2, img.height - 1), top=(img.width / 2, 2))
    s = 120 * K / parts["post"]["img"].height
    img = pa.resize(parts["post"]["img"], s)
    pole = pt(parts["post"], 792, 1540, s)[0]
    save("post", img, foot=(pole, img.height - 1), rope=pt(parts["post"], 792, 1178, s))

    s = 54 * K / parts["cloth_blue"]["img"].height
    for n in ("cloth_blue", "cloth_pink", "cloth_yellow"):
        img = pop(pa.resize(parts[n]["img"], s))
        save(n, img, top=(img.width / 2, img.height * 0.09))

    # borboleta: os dois quadros na mesma tela, centrados no corpo
    s = 34 * K / parts["butterfly_0"]["img"].width
    bodies = {"butterfly_0": (177, 1735), "butterfly_1": (437, 1755)}
    frames = []
    for n, c in bodies.items():
        img = pa.resize(parts[n]["img"], s)
        frames.append({"name": n, "img": img, "anchor": pt(parts[n], c[0], c[1], s)})
    size, pivot, canvases = pa.place_all(frames, 0)
    for f, (canvas, _o) in zip(frames, canvases):
        save(f["name"], canvas, center=pivot)

    for n, units in (("puff", 36), ("balloon_pop", 48), ("feathers", 46), ("hit", 52)):
        img = pa.resize(parts[n]["img"], units * K / max(parts[n]["img"].size))
        save(n, img, center=middle(img))


# ---------------------------------------------------------------- bolinhas (coleção)

SKINS = ["red", "tennis", "watermelon", "rainbow", "star", "ladybug", "gold", "galaxy"]
BALL_PX = 156                     # o dobro dos 26 u: nítida na boca, na coleção e na bolona


def balls() -> None:
    src = sheet("bolinhas.png")
    parts = pa.cut_parts(src, pa.grid(*src.size, 4, 2), 200)
    for name, part in zip(SKINS, parts):
        img = part["img"]
        img = img.crop(img.getchannel("A").point(lambda v: 255 if v > 100 else 0).getbbox())
        img = img.convert("RGBa").resize((BALL_PX, BALL_PX), Image.LANCZOS).convert("RGBA")
        save(f"ball_{name}", img, center=(BALL_PX / 2, BALL_PX / 2), radius=BALL_PX / 2)


def punch_ball(img: Image.Image):
    """Tira a bolinha vermelha pintada na boca: devolve o quadro com o furo, o centro e o diâmetro dele."""
    w, h = img.size
    px = img.load()
    red = Image.new("L", img.size, 0)
    rp = red.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 100 and r > 60 and g < r * 0.4 and b < r * 0.52:
                rp[x, y] = 255
    comps = pa.components(red)
    main = max(comps, key=lambda c: c["area"])
    # as costuras partem a bolinha em pedaços: junta os vermelhos vizinhos do maior
    reach = max(main["box"][2] - main["box"][0], main["box"][3] - main["box"][1]) * 0.85
    near = [c for c in comps if c["area"] >= 12 and abs(c["cx"] - main["cx"]) < reach and abs(c["cy"] - main["cy"]) < reach]
    mask = pa.paint(img.size, near)
    # as costuras brancas na borda: fecha os vãos e enche os buracos de dentro
    mask = mask.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(7))
    big = Image.new("L", (w + 2, h + 2), 0)
    big.paste(mask, (1, 1))
    ImageDraw.floodfill(big, (0, 0), 128)
    mask = big.point(lambda v: 0 if v == 128 else 255).crop((1, 1, w + 1, h + 1))
    # a beirada avermelhada em volta (sem comer o pelo laranja)
    grown = mask.filter(ImageFilter.MaxFilter(5))
    gp, mp = grown.load(), mask.load()
    for y in range(h):
        for x in range(w):
            if gp[x, y] and not mp[x, y]:
                r, g, b, _a = px[x, y]
                if g < r * 0.55:
                    mp[x, y] = 255
    out = img.copy()
    out.putalpha(ImageChops.subtract(img.getchannel("A"), mask.filter(ImageFilter.GaussianBlur(0.5))))
    bx = mask.getbbox()
    size = max(bx[2] - bx[0], bx[3] - bx[1])
    return out, ((bx[0] + bx[2]) / 2, (bx[1] + bx[3]) / 2), size


# ---------------------------------------------------------------- Tiro, galinha e gatinho (folhas em grade)

SIT_UNITS = 78


def centroid_x(img: Image.Image) -> float:
    """Centro do corpo pela massa do desenho: a cabeça não pula de lado entre os quadros."""
    row = img.getchannel("A").resize((img.width, 1), Image.BOX).tobytes()
    return sum(i * v for i, v in enumerate(row)) / sum(row) + 0.5


def grid_frames(name: str, cols: int, rows: int, names: list, scale: float) -> list:
    src = sheet(name)
    parts = pa.cut_parts(src, pa.grid(*src.size, cols, rows), 60)
    out = []
    for n, p in zip(names, parts):
        img = pa.resize(p["img"], scale)
        out.append({"name": n, "img": img, "anchor": (centroid_x(img), img.height), "extra": {}})
    return out


def pack(frames: list) -> None:
    """Uma tela só por conjunto (os pés caem sempre no mesmo ponto) e uma paleta só."""
    size, pivot, canvases = pa.place_all(frames, M)
    pa.OUT = OUT
    pals = pa.shared_palette([c for c, _ in canvases])
    for f, (_c, off), pal in zip(frames, canvases, pals):
        pa.save(f["name"], pal)
        pa.meta.pop(f["name"])
        anchors = {"foot": pivot}
        for k, v in f["extra"].items():
            anchors[k] = (v[0] + off[0], v[1] + off[1])
        record(f["name"], size, anchors, **f.get("plain", {}))


def tiro() -> None:
    front = grid_frames("tiro2_frente.png", 4, 2, [f"tiro_front_{i}" for i in range(8)], 0.50)
    for f in front:
        f["img"], hole, size = punch_ball(f["img"])
        f["extra"]["mouth"] = hole
        f["plain"] = {"hole_d": size}
    back = grid_frames("tiro2_costas.png", 4, 2, [f"tiro_back_{i}" for i in range(8)], 0.55)
    side = grid_frames("tiro2_lado.png", 4, 2, [f"tiro_side_{i}" for i in range(8)], 0.53)
    for f in side:
        img = f["img"]
        head = img.crop((0, 0, img.width, round(img.height * 0.6))).getchannel("A").point(lambda v: 255 if v > 128 else 0)
        right = head.getbbox()[2]
        column = head.crop((right - 3, 0, right, head.height)).getbbox()
        f["extra"]["mouth"] = (right - 14, (column[1] + column[3]) / 2 + 14)
    names = [f"tiro_watch_{i}" for i in range(4)] + [f"tiro_jump_{i}" for i in range(4)] + \
        ["tiro_ready_0", "tiro_ready_1", "tiro_happy", "tiro_dizzy", "tiro_butterfly", "tiro_scratch_0", "tiro_scratch_1", "tiro_flop"]
    poses = grid_frames("tiro2_poses.png", 4, 4, names, SIT_UNITS * K / 427.0)
    pack(front + back + side + poses)


def animals() -> None:
    names = [f"hen_walk_{i}" for i in range(6)] + [f"cat_run_{i}" for i in range(6)] + \
        ["hen_sit_0", "hen_sit_1", "hen_scare_0", "hen_scare_1", "hen_flee_0", "hen_flee_1"]
    frames = grid_frames("bichos2.png", 6, 3, names, 68 * K / 307.0)
    # O gatinho espiando é a cabeça do mesmo gatinho que corre, cortada reto na linha da cerca.
    run = next(f["img"] for f in frames if f["name"] == "cat_run_1")
    head = run.crop((round(run.width * 0.5), 0, run.width, run.height))
    top = head.getchannel("A").point(lambda v: 255 if v > 6 else 0).getbbox()[1]
    head = head.crop((0, top, head.width, top + round((run.height - top) * 0.6)))
    save("cat_peek", head, foot=(head.width / 2, head.height))
    pack(frames)


def write_meta() -> None:
    drop_dog("ball", meta, OUT)   # as poses dele são do conjunto único
    head = ('{\n  "_": "Gerado por tools/bolinha_v3_art.py. Pixels de cada imagem; px_per_unit 3 (field: 3.2). '
            'Peças e Tiro olham para a direita.",\n  "px_per_unit": 3,\n'
            '  "dir": "res://assets/sprites/ui/yard/ball/",\n  "images": {\n')
    body = ",\n".join(f"    {json.dumps(k)}: {json.dumps(meta[k], ensure_ascii=False)}" for k in sorted(meta))
    META.write_text(head + body + "\n  }\n}\n", encoding="utf-8", newline="\n")


def main() -> None:
    for step in (field, toys, toys2, critters, balls, animals, tiro):
        step()
        print(step.__name__, "ok", flush=True)
    write_meta()
    keep = {f"{n}.png" for n in meta} | {meta[n]["file"] for n in meta if "file" in meta[n]}
    for p in OUT.iterdir():
        if p.name.removesuffix(".import") not in keep:
            p.unlink()
    total = sum(p.stat().st_size for p in OUT.iterdir() if p.suffix in (".png", ".webp"))
    print(f"{len(meta)} imagens, {total / 1024 / 1024:.2f} MB")


if __name__ == "__main__":
    main()
