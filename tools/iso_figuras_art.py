"""Gera os bonecos ilustrados das salas (atlas + JSON) a partir das folhas em tools/art/casa_iso/fonte/.

Uso: py -X utf8 tools/iso_figuras_art.py [--debug]
  --debug grava em build/iso_figuras/ a sobreposição colorida das máscaras e o boneco parado x desenho.
Só PIL e biblioteca padrão. Recortes em tools/art/casa_iso/figuras.json (ver docs/plans/isometrico/02_BONECOS.md).

Regra: o desenho inteiro é a verdade. Cada parte pega os pixels originais dentro do seu polígono; o que estiver
escondido atrás de outra parte é preenchido (peça da folha, cópia da perna perto ou extensão do pelo vizinho) e o
corpo perde a parte só por dentro da cobertura dela. Parado, a soma das partes é o desenho original.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "tools" / "art" / "casa_iso"
OUT_PNG = ROOT / "game" / "assets" / "sprites" / "characters" / "iso"
OUT_JSON = ROOT / "game" / "data" / "iso_figures.json"
DEBUG_DIR = ROOT / "build" / "iso_figuras"
DEBUG = "--debug" in sys.argv

DOG_HEIGHT_PX = 240          # altura do cachorro parado no atlas
LAIS_HEIGHT_PX = 300
ATLAS_W = 1024
PAD = 5

# altura (unidades de sala), passada, subida do pé e sobe-e-desce do corpo (tabela do doc).
GAIT = {
    "puppy": {"height": 64, "stride": 30, "lift": 4.5, "bob": 1.5},
    "young": {"height": 75, "stride": 36, "lift": 5.0, "bob": 1.5},
    "mocinho": {"height": 80, "stride": 42, "lift": 5.5, "bob": 1.4},
    "adult": {"height": 84, "stride": 42, "lift": 5.5, "bob": 1.4},
    "lais": {"height": 122, "stride": 56, "lift": 6.0, "bob": 1.6},
}
SQUASH = 0.58
STANCE = 0.58

FIG = json.loads((ART / "figuras.json").read_text(encoding="utf-8"))
_sheets = {}


def sheet(name):
    if name not in _sheets:
        _sheets[name] = Image.open(ART / "fonte" / name).convert("RGBA")
    return _sheets[name]


def clear_hidden(img):
    """Zera a cor sob transparência (a folha guarda halo claro sob alfa 0)."""
    alpha = img.getchannel("A")
    black = Image.new("RGBA", img.size, (0, 0, 0, 0))
    return Image.composite(img, black, alpha.point(lambda v: 255 if v > 0 else 0))


def crop_view(sheet_name, info, margin=0):
    x, y = info["origin"]
    cx, cy = info.get("crop_from", (0, 0))
    w, h = info["size"]
    return clear_hidden(sheet(sheet_name).crop((x + cx, y + cy, x + cx + w, y + cy + h)))


# --- máscaras ----------------------------------------------------------------

def poly_mask(size, poly):
    big = Image.new("L", (size[0] * 4, size[1] * 4), 0)
    ImageDraw.Draw(big).polygon([(p[0] * 4, p[1] * 4) for p in poly], fill=255)
    return big.resize(size, Image.LANCZOS).point(lambda v: 255 if v >= 128 else 0)


def dilate(mask, r):
    return mask.filter(ImageFilter.MaxFilter(r * 2 + 1)) if r > 0 else mask


def erode(mask, r):
    return mask.filter(ImageFilter.MinFilter(r * 2 + 1)) if r > 0 else mask


def mul(a, b):
    return ImageChops.multiply(a, b)


def union(a, b):
    return ImageChops.lighter(a, b)


def minus(a, b):
    return mul(a, ImageChops.invert(b))


def soft_out(mask, radius=1.2):
    """Cobertura de uma parte: sólida dentro, esfumada para fora (onde a parte se mexe não há degrau)."""
    return union(mask, mask.filter(ImageFilter.GaussianBlur(radius)))


def soft_in(mask, radius=1.5):
    """Remoção do corpo: esfumada só para dentro (nunca tira nada fora da cobertura da parte)."""
    return mask.filter(ImageFilter.GaussianBlur(radius)).point(lambda v: max(0, min(255, v * 2 - 255)))


def opaque(img, threshold=200):
    return img.getchannel("A").point(lambda v: 255 if v >= threshold else 0)


def extend_fill(img, source_mask, region_mask, reach):
    """Cor do pelo/tecido vizinho estendida até `reach` px para dentro da região (binária)."""
    seed = img.copy()
    seed.putalpha(source_mask)
    cur = seed
    for _ in range(reach):
        grown = cur
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            grown = Image.alpha_composite(ImageChops.offset(cur, dx, dy), grown)
        cur = grown
    alpha = mul(cur.getchannel("A"), region_mask)
    cur.putalpha(alpha)
    return cur


def with_alpha(img, alpha_mask):
    out = img.copy()
    out.putalpha(mul(img.getchannel("A"), alpha_mask))
    return out


def shade(img, k):
    r, g, b, a = img.split()
    lut = lambda v: int(v * k)
    return Image.merge("RGBA", (r.point(lut), g.point(lut), b.point(lut), a))


def fade_top(img, height):
    """Some suavemente o topo (a cópia escondida não deixa uma borda reta debaixo da barriga)."""
    box = img.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    if box is None:
        return img
    ramp = Image.new("L", img.size, 255)
    draw = ImageDraw.Draw(ramp)
    for i in range(height):
        draw.line([(0, box[1] + i), (img.width, box[1] + i)], fill=int(255 * i / height))
    out = img.copy()
    out.putalpha(mul(img.getchannel("A"), ramp))
    return out


def shifted(img, dx, dy):
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste(img, (dx, dy))
    return out


def piece_on_canvas(piece_name, size, mapping):
    """Peça da folha da Laís registrada no desenho inteiro (escala + um ponto)."""
    x, y, w, h = FIG["lais"]["pieces"][piece_name]
    piece = clear_hidden(sheet(FIG["lais"]["sheet"]).crop((x, y, x + w, y + h)))
    fx, fy = mapping["from"]
    tx, ty = mapping["to"]
    sx, sy = mapping["sx"], mapping["sy"]
    # AFFINE do PIL: destino -> origem.
    return piece.convert("RGBa").transform(
        size, Image.AFFINE, (1 / sx, 0, fx - tx / sx, 0, 1 / sy, fy - ty / sy), Image.BICUBIC).convert("RGBA")


# --- montagem de uma vista ----------------------------------------------------

class Part:
    def __init__(self, name, img, kind="rigid", **extra):
        self.name = name
        self.img = img            # camada no tamanho do desenho
        self.kind = kind
        self.extra = extra


def below_line(size, line):
    """Máscara do que está abaixo da linha do corte (dois pontos, esquerda e direita)."""
    a, b = sorted(line)
    slope = (b[1] - a[1]) / max(1, b[0] - a[0])
    left = [0, a[1] - slope * a[0]]
    right = [size[0], a[1] + slope * (size[0] - a[0])]
    return poly_mask(size, [left, right, [size[0], size[1]], [0, size[1]]])


def grow(cores, allowed, blocked, steps):
    """Crescimento competitivo: cada parte ganha os pixels vizinhos (o contorno que o polígono deixou de fora),
    só dentro do que é permitido a ela e sem invadir as outras."""
    for _ in range(steps):
        for name in allowed:
            others = blocked
            for other, mask in cores.items():
                if other != name:
                    others = union(others, mask)
            add = minus(mul(dilate(cores[name], 1), allowed[name]), others)
            cores[name] = union(cores[name], add)
    return cores


def connected(mask, solid_mask, seed):
    """Só o pedaço ligado à pata (sem lascas soltas de outras partes)."""
    work = solid_mask.point(lambda v: 255 if v > 128 else 0)
    x, y = seed
    if not (0 <= x < work.width and 0 <= y < work.height):
        return mask
    for dx, dy in ((0, 0), (0, -20), (0, -40), (0, -10), (10, -20), (-10, -20)):
        if 0 <= x + dx < work.width and 0 <= y + dy < work.height and work.getpixel((x + dx, y + dy)) == 255:
            ImageDraw.floodfill(work, (x + dx, y + dy), 128)
            break
    else:
        return mask
    return mul(mask, dilate(work.point(lambda v: 255 if v == 128 else 0), 2))


def build_view(draw, spec, order, *, body_name="body", piece_fill=None):
    """Recorta `draw` nas partes descritas em `spec` (nome -> {poly, body_cut, ...}); `order` de trás p/ frente.

    Devolve dict nome -> Part, com o corpo (`body_name`), as partes e, nas pernas longe, a camada escondida
    (`<perna>_under`, a cópia da perna perto, que só aparece andando). Pálpebras ficam fora daqui.
    """
    size = draw.size
    empty = Image.new("L", size, 0)
    solid = opaque(draw, 8)
    cores = {}
    for name in order:
        if name == body_name or name not in spec or "poly" not in spec[name]:
            continue
        cores[name] = poly_mask(size, spec[name]["poly"])
    raise_cut = 16 if piece_fill is None else 0
    cuts = {n: below_line(size, [[x, y - raise_cut] for x, y in spec[n]["body_cut"]]) for n in cores
            if "body_cut" in spec[n]}

    # o contorno que o polígono deixou de fora vai para a parte: pernas abaixo da barriga; orelhas, rabo e cabeça
    # nas regiões onde não há corpo (acima da base; do lado do focinho).
    def box_mask(x0, y0, x1, y1):
        return poly_mask(size, [[x0, y0], [x1, y0], [x1, y1], [x0, y1]])

    limbs, tips = {}, {}
    for name in cores:
        if name.startswith("leg") and name in cuts:
            box = cores[name].getbbox()
            line_y = min(spec[name]["body_cut"][0][1], spec[name]["body_cut"][1][1]) - raise_cut
            limbs[name] = mul(mul(solid, cuts[name]), box_mask(box[0] - 14, max(box[1], line_y - 6), box[2] + 14, size[1]))
        elif name.startswith("ear"):
            tips[name] = mul(solid, box_mask(0, 0, size[0], spec[name]["pivot"][1] + 6))
        elif name == "tail":
            tips[name] = mul(solid, box_mask(0, 0, size[0], spec[name]["pivot"][1] + 8))
        elif name == "head" and "pivot" in spec[name]:
            px, py = spec[name]["pivot"]
            tips[name] = mul(solid, union(box_mask(px + 40, 0, size[0], py + 40), box_mask(0, 0, size[0], py - 90)))
        elif name.startswith("arm") and piece_fill is not None:
            py = spec[name]["pivot"][1]
            outside_torso = piece_fill.getchannel("A").point(lambda v: 255 if v < 60 else 0)
            tips[name] = mul(mul(solid, outside_torso), box_mask(0, py + 20, size[0], size[1]))
    head_core = cores.get("head", empty)
    grow(cores, tips, empty, 16)
    grow(cores, limbs, empty, 90 if piece_fill is None else 7)
    head_core = cores.get("head", empty)
    cloth = {}
    if piece_fill is not None:
        # Laís: a perna só leva calça e tênis; o braço nunca leva calça (nada de fio de cabelo ou retalho solto).
        r, g, b = draw.convert("RGB").split()
        blue = ImageChops.subtract(b, r).point(lambda v: 255 if v > 18 else 0)
        light = mul(mul(r.point(lambda v: 255 if v > 150 else 0), g.point(lambda v: 255 if v > 135 else 0)),
                    b.point(lambda v: 255 if v > 118 else 0))
        jeans = erode(dilate(union(blue, light), 1), 1)
        for name in cores:
            if name.startswith("leg"):
                ankle = poly_mask(size, [[0, spec[name]["paw"] - 24], [size[0], spec[name]["paw"] - 24],
                                         [size[0], size[1]], [0, size[1]]])
                hair = ImageChops.subtract(r, b).point(lambda v: 255 if v > 45 else 0)
                cloth[name] = union(minus(dilate(jeans, 4), hair), ankle)
            elif name.startswith("arm"):
                cloth[name] = minus(solid, dilate(ImageChops.subtract(b, r).point(lambda v: 255 if v > 6 else 0), 1))
            if name in cloth:
                cores[name] = mul(cores[name], cloth[name])
            if name.startswith("arm"):  # só pele e o contorno dela: cabelo não vai com o braço
                skin = mul(r.point(lambda v: 255 if v > 168 else 0), b.point(lambda v: 255 if v > 50 else 0))
                skin = dilate(erode(dilate(erode(skin, 1), 1), 0), 1)
                skin = erode(dilate(skin, 5), 5)
                cloth[name] = mul(cloth[name], dilate(skin, round(size[1] / 170)))
                cores[name] = mul(cores[name], cloth[name])
            if name.startswith("arm"):  # abertura: tufos de cabelo e linguetas finas ficam com o tronco
                slim = round(size[1] / 130)
                opened = dilate(erode(cores[name], slim), slim + 1)
                cores[name] = mul(cores[name], opened)
                cloth[name] = mul(cloth[name], dilate(opened, 3))
    cover = {n: mul(dilate(c, 3), cloth[n]) if n in cloth else dilate(c, 3) for n, c in cores.items()}
    remove_core = {n: dilate(c, 1) for n, c in cores.items()}
    for n in cores:
        if n.startswith("arm"):  # o contorno escuro do braço não fica para trás no tronco
            cover[n] = dilate(cover[n], 2)
            remove_core[n] = dilate(remove_core[n], 2)
            if n in cloth:
                cover[n] = mul(cover[n], cloth[n])
                remove_core[n] = mul(remove_core[n], cloth[n])

    any_cover = empty
    for n in cores:
        any_cover = union(any_cover, dilate(cores[n], 3))
    body_only = minus(opaque(draw), any_cover)

    def front_of(name):
        """Partes (menos o corpo) desenhadas na frente de `name`."""
        mask = empty
        for other in order[order.index(name) + 1:]:
            if other not in cores or (name.startswith("ear") and other == "head"):
                continue  # orelha em pé fica atrás da cabeça, mas a cabeça é que perde a orelha
            if other.startswith("ear") and name != "head":
                continue
            mask = union(mask, cores[other])
        return mask

    parts = {}
    removal = empty
    for name, core in cores.items():
        info = spec[name]
        kind = "leg" if name.startswith("leg") else ("arm" if name.startswith("arm") else "rigid")
        rm = remove_core[name]
        if name in cuts:
            rm = mul(rm, cuts[name])
        if kind == "rigid" and not name.startswith("ear"):
            rm = minus(rm, dilate(body_only, 4 if name == "tail" else 2))
        elif kind == "arm":
            rm = minus(dilate(remove_core[name], 1), dilate(body_only, 1))
        removal = union(removal, rm)

        hidden_by = front_of(name)
        area = cover[name]
        if kind == "leg" and name in cuts and info.get("cut_part"):
            area = mul(area, cuts[name])
        visible = minus(area, hidden_by)
        if kind == "leg" and "paw_seed" in info:
            visible = connected(visible, mul(solid, visible), info["paw_seed"])
        if kind == "leg" and name in cuts:
            # sobe a perna 26 px para dentro do pelo do corpo (mesmos pixels, idêntico parado) e esfuma o topo:
            # assim não há borda reta quando ela anda.
            up = empty
            for step in range(2, 28, 2):
                up = union(up, ImageChops.offset(visible, 0, -step))
            up = mul(minus(minus(mul(up, solid), cuts[name]), hidden_by), cloth.get(name, solid))
            visible = union(visible, up)
        layer = with_alpha(draw, soft_out(visible))
        if kind == "leg" and name in cuts:
            layer = fade_top(layer, 26)
        hidden = mul(dilate(core, 2), hidden_by)
        source = mul(opaque(draw), minus(cover[name], dilate(hidden_by, 1)))
        if hidden.getbbox() and kind == "leg" and "copy" not in info:
            fill = extend_fill(draw, source, mul(hidden, solid), 40)
            layer = Image.alpha_composite(fill, layer)
        elif hidden.getbbox() and name in ("head", "tail"):
            fill = extend_fill(draw, source, mul(hidden, solid), 14)
            layer = Image.alpha_composite(fill, layer)
        if kind in ("arm", "leg") and piece_fill is not None:
            slim = round(size[1] / 150)
            alpha = layer.getchannel("A")
            opened = dilate(erode(alpha, slim), slim + 1)
            layer.putalpha(ImageChops.darker(alpha, opened))
        parts[name] = Part(name, layer, kind)
        src_name = info.get("copy") or info.get("under_copy")
        if src_name:
            src_mask = minus(dilate(cores[src_name], 3), front_of(src_name))
            if "paw_seed" in spec[src_name]:
                src_mask = connected(src_mask, mul(solid, src_mask), spec[src_name]["paw_seed"])
            src = shade(with_alpha(draw, soft_out(src_mask)), info.get("shade", 0.8))
            src = fade_top(src, 34)
            dx, dy = info.get("shift") or info["under_shift"]
            parts[name + "_under"] = Part(name + "_under", shifted(src, int(dx), int(dy)), "leg")

    # corpo: desenho sem as partes, preenchido por baixo delas
    body_removal = soft_in(removal)
    body = with_alpha(draw, ImageChops.invert(body_removal))
    under_parts = empty
    for name in cores:
        if not name.startswith("leg"):
            under_parts = union(under_parts, remove_core[name])
        elif piece_fill is None and name in cuts and order.index(name) > order.index(body_name):
            # barriga: a faixa logo abaixo do corte da perna da frente continua com pelo (sem degrau quando ela sai)
            lower = below_line(size, [[x, y - raise_cut + 26] for x, y in spec[name]["body_cut"]])
            under_parts = union(under_parts, minus(mul(remove_core[name], cuts[name]), lower))
    fill_region = mul(mul(removal, solid), under_parts)
    if fill_region.getbbox():
        under = extend_fill(draw, mul(body_only, solid), fill_region, 14 if piece_fill is None else 4)
        if piece_fill is not None:
            under = Image.alpha_composite(under, with_alpha(piece_fill, fill_region))
        body = Image.alpha_composite(under, body)

    if piece_fill is not None:
        # Laís: fios soltos e contornos finos que sobram em volta das mãos e da cintura (sem o braço viram riscos).
        near = empty
        for name in cores:
            if name.startswith("arm"):
                near = union(near, dilate(cores[name], round(size[1] / 40)))
        hips = min(spec[n]["pivot"][1] for n in cores if n.startswith("arm")) + 20
        near = union(near, box_mask(0, hips, size[0], size[1]))
        slim = round(size[1] / 150)
        alpha = body.getchannel("A")
        opened = dilate(erode(alpha.point(lambda v: 255 if v > 90 else 0), slim), slim + 1)
        body.putalpha(ImageChops.darker(alpha, union(opened, ImageChops.invert(near))))

    # a cabeça perde as orelhas
    ear_names = [n for n in cores if n.startswith("ear")]
    if "head" in parts and ear_names:
        head_only = mul(head_core, solid)
        for n in ear_names:
            head_only = minus(head_only, remove_core[n])
        ear_rm = empty
        for n in ear_names:
            ear_rm = union(ear_rm, minus(remove_core[n], dilate(head_only, 3)))
        head_cut = with_alpha(parts["head"].img, ImageChops.invert(soft_in(ear_rm)))
        fill = extend_fill(draw, mul(head_only, opaque(draw)), mul(mul(ear_rm, solid), dilate(head_core, 3)), 14)
        parts["head"].img = Image.alpha_composite(fill, head_cut)

    parts[body_name] = Part(body_name, body)
    return parts


def eye_patch(draw, closed, eyes):
    """Camada só com os olhos fechados (elipses esfumadas)."""
    mask = Image.new("L", (draw.width * 4, draw.height * 4), 0)
    d = ImageDraw.Draw(mask)
    for cx, cy, w, h in eyes:
        d.ellipse([(cx - w / 2 - 2) * 4, (cy - h / 2 - 2) * 4, (cx + w / 2 + 2) * 4, (cy + h / 2 + 2) * 4], fill=255)
    mask = mask.resize(draw.size, Image.LANCZOS).filter(ImageFilter.GaussianBlur(2.0))
    out = closed.copy()
    out.putalpha(mul(mul(closed.getchannel("A"), mask), opaque(draw)))
    return out


def affine_from_points(dst, src):
    """Coeficientes do AFFINE do PIL (destino -> origem) a partir de três pares de pontos."""
    def solve(m, v):
        n = len(v)
        a = [row[:] + [v[i]] for i, row in enumerate(m)]
        for c in range(n):
            p = max(range(c, n), key=lambda r: abs(a[r][c]))
            a[c], a[p] = a[p], a[c]
            for r in range(n):
                if r != c:
                    f = a[r][c] / a[c][c]
                    a[r] = [x - f * y for x, y in zip(a[r], a[c])]
        return [a[i][n] / a[i][i] for i in range(n)]
    m = [[x, y, 1] for x, y in dst]
    return tuple(solve(m, [s[0] for s in src]) + solve(m, [s[1] for s in src]))


# --- saída ---------------------------------------------------------------------

def resize_layer(img, scale):
    size = (max(1, round(img.width * scale)), max(1, round(img.height * scale)))
    return img.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


class Atlas:
    """Empacota os recortes (prateleiras) e guarda onde ficou cada um."""

    def __init__(self):
        self.items = []

    def add(self, key, crop):
        self.items.append((key, crop))

    def pack(self):
        self.pos = {}
        x = y = shelf = 0
        for key, img in sorted(self.items, key=lambda it: -it[1].height):
            if x + img.width + PAD > ATLAS_W:
                x, y, shelf = 0, y + shelf + PAD, 0
            self.pos[key] = (x, y)
            x += img.width + PAD
            shelf = max(shelf, img.height)
        self.height = y + shelf + PAD
        return self.height


def part_entry(crop_box, foot, rect_pos, scale, extra):
    x0, y0, x1, y1 = crop_box
    entry = {"rect": [rect_pos[0], rect_pos[1], x1 - x0, y1 - y0],
             "at": [round(x0 - foot[0] * scale, 2), round(y0 - foot[1] * scale, 2)]}
    entry.update(extra)
    return entry


def scaled_point(p, foot, scale):
    return [round((p[0] - foot[0]) * scale, 2), round((p[1] - foot[1]) * scale, 2)]


def gait_need(body, draw_height):
    """Espaço mínimo (px do desenho) entre o topo parado e o pé, para a tira não virar do avesso."""
    g = GAIT[body]
    reach = g["stride"] * STANCE / 2 * SQUASH + g["lift"]
    return reach * draw_height / g["height"] * 1.6


class BodyBuild:
    def __init__(self, name, height_px):
        self.name = name
        self.height_px = height_px
        self.atlas = Atlas()
        self.views = {}           # nome -> {"parts": [...]}
        self.pending = []         # (entrada, chave)
        self.layers = {}          # chave -> (camada redimensionada, bbox)

    def add_layer(self, key, img, scale):
        small = resize_layer(img, scale)
        small = small.point([0] * 768 + [0 if v < 3 else v for v in range(256)]) if False else small
        box = small.getchannel("A").point(lambda v: 255 if v > 2 else 0).getbbox()
        if box is None:
            box = (0, 0, 1, 1)
        self.atlas.add(key, small.crop(box))
        self.layers[key] = (small, box)
        return box


def shoulder_or_pivot(info):
    return info.get("pivot")


def dog_view_parts(who, view_name, build_body, draw, view, closed_draw, closed_head, scale):
    """Monta as partes de uma vista em pé de um cachorro (filhote ou jovem/adulto)."""
    spec = {k: dict(v) for k, v in view.items() if isinstance(v, dict) and k not in ("paws", "blink")}
    paws = view["paws"]
    for name, info in spec.items():
        src = info.get("copy") or info.get("under_copy")
        if src and "shift" not in info:
            info["under_shift"] = [paws[name[4:]][0] - paws[src[4:]][0], paws[name[4:]][1] - paws[src[4:]][1]]
    order = view["order"]
    for name, info in spec.items():
        if name.startswith("leg"):
            info["paw_seed"] = tuple(paws[name[4:]])
    parts = build_view(draw, spec, order)
    if "blink" in order:
        if who == "filhote":
            blink_info = view["blink"]
            coeffs = affine_from_points(blink_info["points_to"], blink_info["points_from"])
            warped = closed_head.convert("RGBa").transform(draw.size, Image.AFFINE, coeffs, Image.BICUBIC).convert("RGBA")
            parts["blink"] = Part("blink", eye_patch(draw, warped, blink_info["eyes"]), "blink")
        else:
            parts["blink"] = Part("blink", eye_patch(draw, closed_draw, view["eyes"]), "blink")
    return parts, spec


def leg_data(name, spec, paws, foot, scale, need):
    info = spec[name]
    src = spec[info["copy"]] if "copy" in info else info
    dy = info["shift"][1] if "copy" in info else 0
    paw = info.get("paw") or src["paw"] + dy
    top = info.get("top") or src["top"] + dy
    top = min(top, paw - need)
    return {
        "top": round((top - foot[1]) * scale, 2),
        "paw": round((paw - foot[1]) * scale, 2),
        "paw_point": scaled_point(paws[name[4:]], foot, scale),
    }


DOG_PHASE = {"leg_nf": 0.0, "leg_fh": 0.02, "leg_ff": 0.5, "leg_nh": 0.52}
LAIS_PHASE = {"leg_near": 0.0, "leg_far": 0.5, "leg_r": 0.0, "leg_l": 0.5}


def finish(body_build, views_meta, poses_meta, height_units):
    """Empacota o atlas e completa o JSON de um corpo."""
    height = body_build.atlas.pack()
    atlas = Image.new("RGBA", (ATLAS_W, height), (0, 0, 0, 0))
    for key, img in body_build.atlas.items:
        atlas.paste(img, body_build.atlas.pos[key])
    return atlas, height


def build_dog(name, who, sheet_name, atlases_extra=None):
    """Devolve (layers, meta) de um cachorro. layers: chave -> imagem cheia; meta: estrutura sem retângulos."""
    fig = FIG[who]
    views = fig["views"]
    layers = {}
    meta = {"views": {}, "poses": {}, "compose": {}}
    se_draw = crop_view(sheet_name, views["se"])
    box = se_draw.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    draw_h = box[3] - box[1]
    scale = DOG_HEIGHT_PX / draw_h
    need = gait_need(name, draw_h)
    for view_name in ("se", "ne"):
        view = views[view_name]
        draw = crop_view(sheet_name, view)
        closed_draw = closed_head = None
        if view_name == "se":
            if who == "filhote":
                closed_head = crop_view(sheet_name, fig["head_closed"])
            else:
                closed_draw = crop_view(sheet_name, fig["closed_full"])
        if view.get("clean"):
            for c in view["clean"]:
                px, py, pw, ph = c["patch"]
                ox, oy, ow, oh = c["over"]
                patch = draw.crop((px, py, pw, ph)).resize((ow - ox, oh - oy), Image.LANCZOS)
                m = Image.new("L", patch.size, 0)
                ImageDraw.Draw(m).ellipse([0, 0, patch.width - 1, patch.height - 1], fill=255)
                m = m.filter(ImageFilter.GaussianBlur(4))
                base = draw.crop((ox, oy, ow, oh))
                merged = Image.composite(patch, base, m)
                merged.putalpha(base.getchannel("A"))
                draw.paste(merged, (ox, oy))
        for poly in view.get("soften", []):
            # apaga um traço escuro que fica sobrando quando a pata sai da frente (fechamento morfológico)
            closed = draw.convert("RGB").filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.MinFilter(9))
            closed.putalpha(draw.getchannel("A"))
            draw = Image.composite(closed, draw, poly_mask(draw.size, poly).filter(ImageFilter.GaussianBlur(2)))
        parts, spec = dog_view_parts(who, view_name, name, draw, view, closed_draw, closed_head, scale)
        foot = view["foot"]
        entries = []
        view_order = []
        for part_name in view["order"]:
            if part_name + "_under" in parts:
                view_order.insert(0, part_name + "_under")
            view_order.append(part_name)
        for under_name in view_order:
            part_name = under_name.replace("_under", "")
            part = parts[under_name]
            key = f"{view_name}/{under_name}"
            layers[key] = part.img
            entry = {"name": under_name, "key": key, "kind": part.kind}
            info = spec.get(part_name, {})
            if under_name != part_name:
                entry["under"] = True
            if "pivot" in info:
                entry["pivot"] = scaled_point(info["pivot"], foot, scale)
            if info.get("floppy"):
                entry["floppy"] = True
            if part_name.startswith("leg"):
                entry.update(leg_data(part_name, spec, view["paws"], foot, scale, need))
                entry["phase"] = DOG_PHASE[part_name]
                if "copy" in info:
                    entry["far"] = True
            if part_name in ("blink", "ear_l", "ear_r"):
                entry["parent"] = "head"
            entries.append(entry)
        meta["views"][view_name] = {"parts": entries, "foot": foot}
        meta["compose"][view_name] = (draw, foot)

    for pose_name, pose in fig["poses"].items():
        draw = crop_view(sheet_name, pose)
        foot = pose["foot"]
        spec = {}
        order = ["body"]
        if "tail" in pose:
            spec["tail"] = pose["tail"]
            order = ["tail", "body"] if pose["tail"].get("behind") else ["body", "tail"]
        if "head" in pose:
            spec["head"] = pose["head"]
            order = order + ["head"]
        parts = build_view(draw, spec, order)
        entries = []
        for part_name in order:
            key = f"{pose_name}/{part_name}"
            layers[key] = parts[part_name].img
            entry = {"name": part_name, "key": key, "kind": "rigid"}
            if part_name in spec and "pivot" in spec[part_name]:
                entry["pivot"] = scaled_point(spec[part_name]["pivot"], foot, scale)
            entries.append(entry)
        meta["poses"][pose_name] = {"parts": entries, "foot": foot, "mirror": bool(pose.get("mirror")),
                                    "view": pose.get("view", "se")}
        meta["compose"][pose_name] = (draw, foot)
    meta["scale"] = scale
    return layers, meta


def build_lais():
    fig = FIG["lais"]
    layers = {}
    meta = {"views": {}, "poses": {}, "compose": {}}

    def piece(name):
        x, y, w, h = fig["pieces"][name]
        return clear_hidden(sheet(fig["sheet"]).crop((x, y, x + w, y + h)))

    full = piece("full_se")
    box = full.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    draw_h = box[3] - box[1]
    scale = LAIS_HEIGHT_PX / draw_h
    need = gait_need("lais", draw_h)
    for view_name, view in fig["views"].items():
        draw = piece(view["full"])
        torso = piece_on_canvas(view["torso"], draw.size, view["torso_map"])
        spec = {k: v for k, v in view.items() if isinstance(v, dict) and k != "torso_map"}
        order = view["order"]
        for name, info in spec.items():
            if name.startswith("leg"):
                info["paw_seed"] = tuple(info["paw_point"])
        parts = build_view(draw, spec, order, piece_fill=torso)
        if "blink" in order:
            closed = piece(view["closed"])
            closed_canvas = Image.new("RGBA", draw.size, (0, 0, 0, 0))
            closed_canvas.paste(closed, (0, 0))
            parts["blink"] = Part("blink", eye_patch(draw, closed_canvas, view["eyes"]), "blink")
        foot = view["foot"]
        entries = []
        for part_name in order:
            part = parts[part_name]
            key = f"{view_name}/{part_name}"
            layers[key] = part.img
            entry = {"name": part_name, "key": key, "kind": part.kind}
            info = spec.get(part_name, {})
            if "pivot" in info:
                entry["pivot"] = scaled_point(info["pivot"], foot, scale)
            if part_name.startswith("leg"):
                top = min(info["top"], info["paw"] - need)
                entry["top"] = round((top - foot[1]) * scale, 2)
                entry["paw"] = round((info["paw"] - foot[1]) * scale, 2)
                entry["paw_point"] = scaled_point(info["paw_point"], foot, scale)
                entry["phase"] = LAIS_PHASE[part_name]
            if part_name.startswith("arm"):
                # braço ao contrário da perna do mesmo lado
                side = part_name[4:]
                entry["phase"] = LAIS_PHASE.get("leg_" + side, 0.0) + 0.5
            entries.append(entry)
        meta["views"][view_name] = {"parts": entries, "foot": foot}
        meta["compose"][view_name] = (draw, foot)

    for pose_name, pose in fig["poses"].items():
        draw = piece(pose["piece"])
        b = draw.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
        foot = pose.get("foot", [(b[0] + b[2]) // 2, b[3] - 12])
        key = f"{pose_name}/body"
        layers[key] = draw
        meta["poses"][pose_name] = {"parts": [{"name": "body", "key": key, "kind": "rigid"}], "foot": foot,
                                    "mirror": False, "view": "se"}
        meta["compose"][pose_name] = (draw, foot)
    meta["scale"] = scale
    return layers, meta


def pack_bodies(built):
    """`built` = {corpo: (layers, meta)}; corpos de `built` que dividem retângulos são empacotados juntos."""
    atlases = {}
    result = {}
    groups = [["puppy"], ["young", "adult"], ["lais"]]
    for group in groups:
        metas = [built[g][1] for g in group]
        scale = metas[0]["scale"]
        keys = list(built[group[0]][0].keys())
        small = {g: {k: resize_layer(built[g][0][k], scale) for k in keys} for g in group}
        boxes = {}
        atlas = Atlas()
        for k in keys:
            box = None
            for g in group:
                b = small[g][k].getchannel("A").point(lambda v: 255 if v > 2 else 0).getbbox()
                if b is None:
                    continue
                box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
            boxes[k] = box or (0, 0, 1, 1)
            atlas.add(k, small[group[0]][k].crop(boxes[k]))
        height = atlas.pack()
        for g in group:
            img = Image.new("RGBA", (ATLAS_W, height), (0, 0, 0, 0))
            for k in keys:
                img.paste(small[g][k].crop(boxes[k]), atlas.pos[k])
            atlases[g] = img
            result[g] = (atlas.pos, boxes, scale)
    return atlases, result


def entry_with_rect(entry, pos, box, foot, scale):
    out = {k: v for k, v in entry.items() if k != "key"}
    key = entry["key"]
    x0, y0, x1, y1 = box[key]
    out["rect"] = [pos[key][0], pos[key][1], x1 - x0, y1 - y0]
    out["at"] = [round(x0 - foot[0] * scale, 2), round(y0 - foot[1] * scale, 2)]
    return out


def compose(atlas, parts, size, origin):
    """Boneco parado montado com o atlas (como o jogo desenha: cada parte no seu lugar, em ordem)."""
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    for part in parts:
        if part["name"] == "blink" or part.get("under"):
            continue
        x, y, w, h = part["rect"]
        crop = atlas.crop((x, y, x + w, y + h))
        layer = Image.new("RGBA", size, (0, 0, 0, 0))
        layer.paste(crop, (round(part["at"][0] + origin[0]), round(part["at"][1] + origin[1])))
        canvas = Image.alpha_composite(canvas, layer)
    return canvas


def identity(atlas, parts, draw, foot, scale, seams):
    """Diferença média por canal entre o boneco parado e o desenho (pixels opacos; fora de 4 px das emendas)."""
    ref = resize_layer(draw, scale)
    origin = (foot[0] * scale, foot[1] * scale)
    made = compose(atlas, parts, ref.size, origin)
    ref_bg = Image.new("RGBA", ref.size, (236, 226, 206, 255))
    ref_bg.alpha_composite(ref)
    made_bg = Image.new("RGBA", ref.size, (236, 226, 206, 255))
    made_bg.alpha_composite(made)
    mask = opaque(ref, 250)
    far = minus(mask, seams) if seams is not None else mask
    diff = ImageChops.difference(made_bg.convert("RGB"), ref_bg.convert("RGB"))

    def mean(m):
        count = m.histogram()[255] + sum(m.histogram()[1:255])
        if count == 0:
            return 0.0
        total = 0
        for band in diff.split():
            total += sum(i * n for i, n in enumerate(mul(band, m).histogram()))
        return total / (3.0 * count)

    return mean(mask), mean(far), made_bg, ref_bg


def seam_mask(atlas, parts, size, origin):
    """4 px em volta das bordas das partes (emendas)."""
    total = Image.new("L", size, 0)
    for part in parts[:]:
        if part["name"] == "blink" or part.get("under"):
            continue
        x, y, w, h = part["rect"]
        layer = Image.new("L", size, 0)
        layer.paste(atlas.crop((x, y, x + w, y + h)).getchannel("A").point(lambda v: 255 if v > 20 else 0),
                    (round(part["at"][0] + origin[0]), round(part["at"][1] + origin[1])))
        total = union(total, minus(dilate(layer, 4), erode(layer, 4)))
    return total


def main():
    OUT_PNG.mkdir(parents=True, exist_ok=True)
    DEBUG_DIR.mkdir(parents=True, exist_ok=True)
    built = {
        "puppy": build_dog("puppy", "filhote", FIG["filhote"]["sheet"]),
        "young": build_dog("young", "jovem", FIG["jovem"]["sheet"]),
    }
    # adulto: mesma folha com outra pelagem, mesmos recortes
    built["adult"] = build_dog("adult", "jovem", FIG["adulto"]["sheet"])
    built["adult"][1]["scale"] = built["young"][1]["scale"]
    built["lais"] = build_lais()
    atlases, packed = pack_bodies(built)
    atlases["mocinho"] = Image.blend(atlases["young"], atlases["adult"], FIG["mocinho"]["amount"])
    packed["mocinho"] = packed["young"]
    built["mocinho"] = built["young"]

    data = {"_leia": "Gerado por tools/iso_figuras_art.py; não editar à mão. Coordenadas em px do atlas, contadas "
                     "a partir dos pés.", "stance": STANCE, "bodies": {}}
    for body in ("puppy", "young", "mocinho", "adult", "lais"):
        _layers, meta = built[body]
        pos, boxes, scale = packed[body]
        entry = {"atlas": f"res://assets/sprites/characters/iso/{body}.png",
                 "height_px": DOG_HEIGHT_PX if body != "lais" else LAIS_HEIGHT_PX}
        entry.update(GAIT[body])
        entry["views"] = {}
        entry["poses"] = {}
        entry["identity"] = {}
        for group, target in (("views", entry["views"]), ("poses", entry["poses"])):
            for name, info in meta[group].items():
                parts = [entry_with_rect(e, pos, boxes, info["foot"], scale) for e in info["parts"]]
                item = {"parts": parts}
                if group == "poses":
                    item["mirror"] = info["mirror"]
                    item["view"] = info["view"]
                target[name] = item
                draw, foot = meta["compose"][name]
                if body == "mocinho":
                    other = built["adult"][1]["compose"][name][0]
                    draw = Image.blend(draw, other, FIG["mocinho"]["amount"])
                ref_size = resize_layer(draw, scale).size
                seams = seam_mask(atlases[body], parts, ref_size, (foot[0] * scale, foot[1] * scale))
                all_d, far_d, made, ref = identity(atlases[body], parts, draw, foot, scale, seams)
                entry["identity"][name] = {"all": round(all_d, 3), "off_seams": round(far_d, 3)}
                if DEBUG:
                    diff = ImageChops.difference(made.convert("RGB"), ref.convert("RGB")).point(lambda v: min(255, v * 6))
                    sheet_img = Image.new("RGB", (ref.width * 3, ref.height), "white")
                    for i, img in enumerate((made, ref, diff)):
                        sheet_img.paste(img.convert("RGB"), (ref.width * i, 0))
                    sheet_img.save(DEBUG_DIR / f"identidade_{body}_{name}.png")
                    overlay(atlases[body], parts, ref, (foot[0] * scale, foot[1] * scale),
                            DEBUG_DIR / f"mascaras_{body}_{name}.png")
        data["bodies"][body] = entry
        atlases[body].save(OUT_PNG / f"{body}.png", optimize=True)
        worst = max(v["off_seams"] for v in entry["identity"].values())
        print(f"{body}: atlas {atlases[body].width}x{atlases[body].height}, "
              f"identidade (fora das emendas, pior) {worst:.3f}; "
              + ", ".join(f"{k} {v['all']:.2f}/{v['off_seams']:.2f}" for k, v in entry["identity"].items()))
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    OUT_JSON.write_text(text + "\n", encoding="utf-8", newline="\n")


def overlay(atlas, parts, ref, origin, path):
    """Cada parte tingida de uma cor sobre o desenho, e, ao lado, as partes separadas."""
    colors = [(255, 0, 0), (0, 160, 0), (0, 0, 255), (255, 160, 0), (200, 0, 200), (0, 190, 190),
              (120, 80, 0), (255, 90, 150), (90, 90, 255), (150, 200, 0), (0, 0, 0)]
    out = ref.copy()
    cell = ref.size
    board = Image.new("RGBA", (cell[0] * (1 + len(parts)), cell[1]), (236, 226, 206, 255))
    for i, part in enumerate(parts):
        x, y, w, h = part["rect"]
        crop = atlas.crop((x, y, x + w, y + h))
        at = (round(part["at"][0] + origin[0]), round(part["at"][1] + origin[1]))
        layer = Image.new("RGBA", cell, (0, 0, 0, 0))
        layer.paste(crop, at)
        tint = Image.new("RGBA", cell, colors[i % len(colors)] + (0,))
        tint.putalpha(layer.getchannel("A").point(lambda v: int(v * 0.4)))
        out = Image.alpha_composite(out, tint)
        board.alpha_composite(layer, (cell[0] * (i + 1), 0))
        ImageDraw.Draw(board).text((cell[0] * (i + 1) + 4, 4), part["name"], fill=(0, 0, 0))
    board.paste(out, (0, 0))
    board.convert("RGB").save(path)


if __name__ == "__main__":
    main()
