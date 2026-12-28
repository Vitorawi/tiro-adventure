"""Monta o Sítio do jogo a partir da planta aprovada (tools/art/sitio_opus/planta).

    python3 -I tools/build_farm.py [--debug foto.jpg]

Escreve `game/data/rooms/farm.json` (sala, chão, bloqueios, construções, toques e pontos), `game/data/farm_life.json`
(o que balança, o rio, os bichinhos e a luz) e `game/data/farm_grass.bin` (o capim e as plantas fixas, num pedaço só).
Não edite nenhum dos três à mão: mude aqui e rode de novo. A arte sai de `tools/sitio_art.py`, que roda antes.

Contas: a planta usa o chão x/z em pontos; na tela da prévia U = (x − z)·0,7071 e V = −(x + z)·0,4082 (para cima).
Uma unidade da sala vale dois pontos da prévia, com o canto de cima à esquerda em (−1900, 1750).
"""
import argparse
import json
import math
import struct
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
PLANTA = ROOT / "tools/art/sitio_opus/planta"
GAME = ROOT / "game"
ART = "res://assets/sprites/areas/farm/sitio/"
LEFT, TOP, SCALE = -1900.0, 1750.0, 2.0
SIZE = (1975, 1400)
FIELD = (-170, -90, 2150, 1390)  # até onde vai o chão de verdade, em volta da sala (igual a sitio_art.py)
BLEED = [146, 1950, 155, 560]  # o que a câmera mostra além da sala: esquerda, vale, direita, campo da frente
R2, S = math.sqrt(0.5), 1 / math.sqrt(6)  # 0,7071 e 0,4082
SQUASH = 0.57735  # quanto o chão achata de cima para baixo
PIECE = 1 / 2.8  # as peças têm 2,8 pontos de desenho por unidade da sala

plan = json.loads((PLANTA / "sitio_pecas.json").read_text())
grass = json.loads((PLANTA / "sitio_capim.json").read_text())
BUILDINGS = {o["id"]: o for o in plan["objects"]}


def room(x, z):
    return (((x - z) * R2 - LEFT) / SCALE, (TOP + (x + z) * S) / SCALE)


# Daqui para baixo quem aparece é a pintura do campo da frente: só ficam as árvores que ela repete no mesmo lugar.
CAMPO = 1340
REPETIDAS = [(545, 1360), (708, 1392), (2060, 1395)]


def no_sitio(p):
    x, y = p["at"]
    return y < CAMPO or p["art"].startswith("arv") and any(abs(x - a) < 30 and abs(y - b) < 30 for a, b in REPETIDAS)


for group in ("pieces", "alive"):
    plan[group] = [p for p in plan[group] if p.get("shadow") or no_sitio(p)]
grass["tufts"] = [t for t in grass["tufts"] if t[2] < CAMPO + 90 - (t[1] * 7.3 + t[2] * 3.1) % 130]  # some aos poucos na emenda
plan["river"] = [p for p in plan["river"] if room(p[0], p[1])[1] < CAMPO + 120]


def r1(v):
    return round(v, 1)


def pt(p):
    return [round(p[0]), round(p[1])]


def poly(points):
    return [pt(p) for p in points]


def rect(x0, z0, x1, z1):
    """Retângulo do chão da prévia: vira losango na sala."""
    return [room(x0, z0), room(x1, z0), room(x1, z1), room(x0, z1)]


def diamond(c, a, b=None):
    b = a * SQUASH if b is None else b
    return [(c[0], c[1] - b), (c[0] + a, c[1]), (c[0], c[1] + b), (c[0] - a, c[1])]


def oval(c, a, n=14):
    return [(c[0] + a * math.cos(i * math.tau / n), c[1] + a * SQUASH * math.sin(i * math.tau / n)) for i in range(n)]


# ---------------------------------------------------------------- a base de cada construção
# Pontos lidos no desenho (px do arquivo): canto da frente, da esquerda e da direita. O de trás fecha o losango.
BASES = {
    "market": [(236, 274), (75, 235), (298, 232)],
    "week_training": [(237, 454), (3, 330), (388, 375)],
    "week_yard": [(155, 283), (5, 215), (272, 215)],
    "chicken_coop": [(268, 461), (35, 330), (390, 400)],
    "cow_barn": [(345, 539), (30, 360), (515, 445)],
    "week_cart": [(230, 437), (30, 330), (370, 350)],
    "workbench": [(300, 460), (18, 315), (462, 375)],
    "dairy": [(270, 465), (15, 330), (455, 368)],
    "warehouse": [(265, 421), (15, 290), (455, 335)],
    "greenhouse": [(245, 379), (20, 260), (430, 290)],
}
ROUNDS = {"mill": ((190, 485), 178), "silo": ((125, 312), 112), "orchard": ((118, 246), 34)}


def corner(id_):
    o = BUILDINGS[id_]
    return o["at"][0] + o["box"][0], o["at"][1] + o["box"][1]


def base(id_):
    x, y = corner(id_)
    if id_ == "home":
        a, b, c = BUILDINGS["home"]["foot"]
        return [(a[0], a[1]), (a[0] + c[0] - b[0], a[1] + c[1] - b[1]), (c[0], c[1]), (b[0], b[1] - 3)]
    if id_ in ROUNDS:
        (cx, cy), r = ROUNDS[id_]
        return oval((x + cx * PIECE, y + cy * PIECE), r * PIECE)
    front, left, right = [(x + p[0] * PIECE, y + p[1] * PIECE) for p in BASES[id_]]
    back = (left[0] + right[0] - front[0], left[1] + right[1] - front[1])
    return [left, back, right, front]


# ---------------------------------------------------------------- horta
QS = (20, 639)
ORDER = (0, 1, 3, 4, 5, 6, 7, 8, 2)  # plot_0 é o canto de cima; plot_1 à direita, plot_2 à esquerda; o do milho (plot_8) fica encostado neles
BED = 46.0  # meia largura do canteiro na sala


def bed(n):
    i = ORDER[n]
    return room(QS[0] + 247 + (i % 3 - 1) * 165, QS[0] + 247 + (i // 3 - 1) * 165)


# ---------------------------------------------------------------- por onde se anda (em pontos da prévia)
NOS = {
    "porta": (-200, 30), "a": (-60, 20), "a2": (70, -55), "v": (390, -55), "y": (66, -235), "y2": (118, -500), "y3": (120, -655),
    "b": (760, -55), "q": (-760, 40), "t": (-790, -62), "c": (-1180, 40), "d": (-1800, 40), "d2": (-2290, 40), "e": (760, -1300),
    "e2": (905, -1268), "f": (-1180, -1400), "fa": (-1760, -1400), "fb": (-220, -1400), "h2": (-78, 270), "g": (-68, 740),
    "h": (-55, 1100), "i": (-60, 1430), "j": (1160, -55), "k": (1250, -60), "m": (-800, -270), "p1": (-840, -330),
}
TRECHOS = [("d2", "d", "c", "q", "porta", "a", "a2", "v", "b", "j", "k"), ("b", "e", "e2"), ("q", "t"), ("a2", "y", "y2", "y3"), ("c", "f"),
           ("fa", "f", "fb"), ("a", "h2", "g", "h", "i"), ("t", "m", "p1")]
PATH = 78  # meia largura do caminho
NARROW = {("y2", "y3"): 58, ("y", "y2"): 62, ("a2", "y"): 62}
YARDS = [  # clareiras: onde o Tiro passeia fora da estrada
    rect(-560, -60, 60, 150), rect(-1060, -640, -665, -60), rect(300, -130, 1000, 90), rect(-170, 60, -8, 760),
    rect(930, -150, 1440, 20), rect(-300, 1290, 90, 1560), rect(-2380, -120, -1180, 110), rect(-1330, -1470, -1040, -1320),
    rect(700, -1420, 1010, -1180), rect(-1720, -1470, -240, -1330), rect(560, 60, 1180, 420), rect(-420, 150, -130, 620),
]
GARDEN = [((120, -755), 175)]  # o meio do jardim de flores
PIER = rect(1190, -157, 1440, -37)  # o tablado do píer é mais alto que o chão: o meio dele fica em z = −97
BRIDGES = [rect(-1180 - 62, -1330, -1180 + 62, -960), rect(760 - 62, -1300, 760 + 62, -940)]


def river_side(sign, extra):
    return [room(x + dz * w * sign * extra, z - dx * w * sign * extra) for x, z, dx, dz, w in plan["river"]]


def water(extra=1.0):
    return river_side(1, extra) + river_side(-1, extra)[::-1]


SKIP_FLOOR = {"tapete", "violeta", "florzinhas", "margarida", "papoula", "trigo1", "trigo2", "pedra0", "pedra1", "mato_a", "mato_b", "cogumelos", "taboa", "iris",
              "trevo", "ponte", "ponte_frente", "pier", "cata_cabo", "correio_f_sombra", "bandana", "avental", "lencol"}
FENCES = {"cerca", "rustica"}
FEET = {"arv1": .13, "arv2": .11, "arv3": .13, "lampiao": .22, "poste": .3, "girassois": .3, "varal_a": .3, "bananeira": .16, "espantalho": .16, "mourao": .4,
        "cerca_fim": .4, "rustica_fim": .4, "roda": .5, "poco": .42, "porteira": 0, "arco": 0, "casinha_ave": .2, "lanterna": .3, "pl_martelo": .2, "pl_trigo": .2, "pl_queijo": .2,
        "setas": .1, "bebedouro": .3, "lanterna_pedra": .3, "banco": .4, "cata_cabo": .1, "colmeia": .4, "iris": .2}


def foot_of(p):
    """O pedaço de chão que uma peça ocupa, ou nada (miudeza se pisa)."""
    art = p["art"].split("_#")[0]
    key = "arv3" if art.startswith("arv3") else art
    if key in SKIP_FLOOR or key.startswith("r_") or p.get("shadow"):
        return None
    x, y = p["at"]
    left, top, w, h = p["box"]
    if key == "roda":  # canteiro redondo do jardim: o anel inteiro de pedra
        return oval((x + left + w / 2, y + top + h * .5), w * .47)
    if key in FENCES:
        run = w * .5
        lean = SQUASH * (-1 if not p.get("flip") else 1)
        cx = x + left + w / 2
        return [(cx - run, y - run * lean - 3), (cx + run, y + run * lean - 3), (cx + run, y + run * lean + 3), (cx - run, y - run * lean + 3)]
    a = w * FEET.get(key, .36)
    if a <= 0:
        return None
    return oval((x, y - a * .2), a, 10)


# ---------------------------------------------------------------- lotes e cercados
LOTS = {
    "chicken_coop": rect(-240 - 240, -1700 - 200, -240 + 240, -1700 + 190),
    "cow_barn": rect(-980 - 300, -1700 - 200, -980 + 300, -1700 + 190),
}


def lot(id_):
    return LOTS.get(id_) or base(id_)


CLOSED = [rect(20, 640, 640, 1260), rect(640, 20, 1260, 640)]  # terrenos da horta ainda fechados
PATCHES = []  # bloqueios a mais, em pontos da sala


# ---------------------------------------------------------------- o chão andável, pintado e contornado
STEP = 2


def paint(shapes, value, image):
    draw = ImageDraw.Draw(image)
    for shape in shapes:
        draw.polygon([(p[0] / STEP, p[1] / STEP) for p in shape], fill=value)


def allowed():
    """União das estradas e clareiras. Pinta sem o achatado do chão (círculo é círculo) e depois achata."""
    w, h = SIZE[0] // STEP, SIZE[1] // STEP
    tall = round(h / SQUASH)
    flat = Image.new("L", (w, tall), 0)
    draw = ImageDraw.Draw(flat)

    def p(name):
        q = room(*NOS[name])
        return q[0] / STEP, q[1] / STEP / SQUASH

    for line in TRECHOS:
        for a, b in zip(line, line[1:]):
            r = NARROW.get((a, b), PATH) / SCALE / STEP
            (ax, ay), (bx, by) = p(a), p(b)
            draw.line([ax, ay, bx, by], fill=255, width=round(r * 2))
            for x, y in ((ax, ay), (bx, by)):
                draw.ellipse([x - r, y - r, x + r, y + r], fill=255)
    for (x, z), r in GARDEN:
        c = room(x, z)
        r = r / SCALE / STEP
        draw.ellipse([c[0] / STEP - r, c[1] / STEP / SQUASH - r, c[0] / STEP + r, c[1] / STEP / SQUASH + r], fill=255)
    mask = flat.resize((w, h), Image.NEAREST)
    paint(YARDS, 255, mask)
    return mask


def walkable():
    mask = allowed()
    paint([water(1.06)], 0, mask)
    paint(BRIDGES + [PIER], 255, mask)
    walls = [diamond(bed(n), BED + 1) for n in range(9)] + CLOSED + PATCHES
    walls += [base("home"), base("market")] + [lot(id_) for id_ in BUILDINGS if id_ not in ("home", "market")]
    for p in plan["pieces"]:
        shape = foot_of(p)
        if shape and p["of"] not in LOTS:
            walls.append(shape)
    paint(walls, 0, mask)
    return mask


def simplify(points, slack):
    keep, stack = {0, len(points) - 1}, [(0, len(points) - 1)]
    while stack:
        a, b = stack.pop()
        (ax, ay), (bx, by) = points[a], points[b]
        size = math.hypot(bx - ax, by - ay) or 1.0
        far, at = 0.0, 0
        for i in range(a + 1, b):
            d = abs((points[i][0] - ax) * (by - ay) - (points[i][1] - ay) * (bx - ax)) / size
            if d > far:
                far, at = d, i
        if far > slack:
            keep.add(at)
            stack += [(a, at), (at, b)]
    return [points[i] for i in sorted(keep)]


def outlines(mask):
    """Contorno do maior pedaço de chão e, por dentro dele, um bloqueio para cada buraco."""
    w, h = mask.size
    data = mask.load()
    todo = {(i, j) for i in range(w) for j in range(h) if data[i, j] > 127}
    best = set()
    while todo:
        seed = todo.pop()
        part, stack = {seed}, [seed]
        while stack:
            i, j = stack.pop()
            for c in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
                if c in todo:
                    todo.discard(c)
                    part.add(c)
                    stack.append(c)
        if len(part) > len(best):
            best = part
    follow = {}
    for i, j in best:  # bordas com o chão sempre à direita
        for there, a, b in (((i, j - 1), (i, j), (i + 1, j)), ((i + 1, j), (i + 1, j), (i + 1, j + 1)),
                            ((i, j + 1), (i + 1, j + 1), (i, j + 1)), ((i - 1, j), (i, j + 1), (i, j))):
            if there not in best:
                follow.setdefault(a, []).append(b)
    loops = []
    while follow:
        start = next(iter(follow))
        loop, at = [start], start
        while True:
            nexts = follow[at]
            to = nexts.pop()
            if not nexts:
                del follow[at]
            if to == start:
                break
            loop.append(to)
            at = to
        loops.append(loop)
    loops.sort(key=len, reverse=True)

    def clean(loop, slack=1.3):
        half = len(loop) // 2
        line = simplify(loop[:half + 1], slack)[:-1] + simplify(loop[half:] + loop[:1], slack)[:-1]
        return [[p[0] * STEP, p[1] * STEP] for p in line]

    return clean(loops[0]), [clean(l) for l in loops[1:] if len(l) > 9]


# ---------------------------------------------------------------- objetos
SIGNS = {"workbench": "Bancada", "silo": "Silo", "warehouse": "Armazém", "greenhouse": "Estufa", "chicken_coop": "Galinheiro", "cow_barn": "Curral", "mill": "Moinho", "dairy": "Queijaria"}
STATIONS = {"workbench", "chicken_coop", "cow_barn", "mill", "dairy"}


def furniture(id_):
    o = BUILDINGS[id_]
    left, top, w, h = o["box"]
    pos = [r1(o["at"][0] + left + w / 2), r1(o["at"][1] + top + h)]
    foot = base(id_)
    middle = (sum(p[0] for p in foot) / len(foot), sum(p[1] for p in foot) / len(foot))
    return {"sprite": ART + id_ + ".webp", "scale": round(w / o["size"][0], 5), "pos": pos, "sort_shift": r1(pos[1] - o["at"][1]),
            "footprint": poly(foot)}, middle


def objects(near):
    out = []
    for n in range(9):
        c = bed(n)
        foot = diamond(c, BED)
        out.append({"id": f"plot_{n}", "action": "plot", "plot": n, "sprite": "res://assets/sprites/areas/farm/figma_canteiro_vazio.png", "scale": 0.6624,
                    "always_behind": True, "pos": [r1(c[0]), r1(foot[2][1] + 3.3)], "footprint": [[r1(p[0]), r1(p[1])] for p in foot], "approach": near(c)})
    for id_ in ("home", "market"):
        shape, _ = furniture(id_)
        out.append({"id": id_, "pass_tap": True} | shape)
    for id_, name in SIGNS.items():
        shape, middle = furniture(id_)
        o = {"id": id_, "action": "place:" + id_, "upgrade": id_}
        if id_ in STATIONS:
            o["station"] = id_
        if id_ == "greenhouse":
            o["greenhouse_indicator"] = True
        top = BUILDINGS[id_]["at"][1] + BUILDINGS[id_]["box"][1]
        o |= shape | {"buy_at": pt(middle), "approach": near(shape["footprint"][-1] if id_ not in ROUNDS else (middle[0], shape["pos"][1]))}
        o |= {"label": name, "label_pos": [round(shape["pos"][0]), round(top - 12)], "detail_label": True}
        out.append(o)
    shape, middle = furniture("orchard")
    out.append({"id": "orchard", "action": "place:orchard", "upgrade": "orchard"} | shape | {"buy_at": pt(middle), "approach": near((middle[0], shape["pos"][1] + 14))})
    for id_, more in (("week_cart", {"requirements": {"story_day": 3}}), ("week_yard", {"requirements": {"story_day": 10}, "label": "Quintal do Tiro"}),
                      ("week_training", {"requirements": {"quests": ["week_biscuits"]}, "label": "Palco de truques"})):
        shape, middle = furniture(id_)
        o = {"id": id_, "action": "place:" + id_} | more | shape | {"approach": near(shape["footprint"][-1])}
        if "label" in o:
            o["label_pos"] = [round(shape["pos"][0]), round(BUILDINGS[id_]["at"][1] + BUILDINGS[id_]["box"][1] - 12)]
        out.append(o)
    return out


def silhouette(id_, slack=5):
    """Contorno simples do desenho (para o toque), pela imagem reduzida."""
    im = Image.open(GAME / ("assets/sprites/areas/farm/sitio/" + id_ + ".webp")).convert("RGBA").getchannel("A")
    x, y = corner(id_)
    w, h = im.size
    small = im.resize((w // 8, h // 8), Image.BOX)
    left, right = [], []
    for j in range(small.height):
        row = [i for i in range(small.width) if small.getpixel((i, j)) > 60]
        if row:
            left.append((row[0], j))
            right.append((row[-1] + 1, j))
    line = simplify(left, 1.2)[::-1] + simplify(right, 1.2)
    return poly((x + p[0] * 8 * PIECE, y + (p[1] + .5) * 8 * PIECE) for p in line)


def lake():
    """A água da lagoa: o rio daqui para baixo da ponte da frente, já larga."""
    part = [p for p in plan["river"] if p[4] > 105 and p[0] < 1960]
    a = [room(x + dz * w * .97, z - dx * w * .97) for x, z, dx, dz, w in part]
    b = [room(x - dz * w * .97, z + dx * w * .97) for x, z, dx, dz, w in part]
    shore = simplify(b[::-1], 2.5)
    pier = [(1468, 1180), (1486, 1186), (1534, 1157), (1516, 1134)]  # a água contorna a ponta do píer
    shore = [p for p in shore if p[1] > 1186] + pier + [p for p in shore if p[1] < 1134 and p[0] > 1530]
    line = simplify(a, 2.5) + shore
    return poly((min(max(p[0], 4), SIZE[0] - 4), min(p[1], SIZE[1] - 4)) for p in line)


POINTS = {"dog_start": (-150, 40), "npc_bloblo": (-330, 40), "fishing_spot": (1366, -97)}
DIGS = [(-640, 60), (330, 40), (1050, -20), (-1500, 60), (-860, -330), (-60, 1180), (-1180, -700), (830, -700)]
SPOTS = [((-420, 40), "lie", "se"), ((60, -30), "sit", "sw"), ((-760, -300), "sniff", "ne"), ((420, 10), "sit", "ne"), ((1120, -80), "look", "se"), ((-1180, -40), "sniff", "nw"),
         ((-70, 660), "sit", "se"), ((-110, 1380), "sniff", "sw"), ((120, -600), "sniff", "ne"), ((-1500, 60), "lie", "se"), ((820, -1240), "sit", "se")]


def build_room():
    global SEEN
    floor, holes = outlines(walkable())
    data = {
        "background": ART + "chao.webp", "background_size": list(SIZE), "life": "farm_life",
        "backdrop": {"sky": ["#f6d3a0", "#fbe3b4"], "ground": "#8f8a3c", "clouds": False},
        "framing": "content_width", "framing_width": 428, "view_center": [968, 905], "min_zoom": 0.15, "zoom_cover": True, "view_bleed": BLEED,
        "floor": floor, "obstacles": [{"id": "lake", "polygon": lake()}] + [{"id": f"bloqueio_{i}", "polygon": h} for i, h in enumerate(holes)],
        "regions": [], "zones": [], "objects": [], "spots": [], "points": {}, "dig_spots": [],
        "dog_scale": 0.92, "sprite_scale": 0.95, "animal_scale": 0.62, "navigation_margin": 8, "navigation_full_cell": True, "main_floor_only": True,
        "floor_squash": 0.577, "iso_figures": True, "depth_sort": True, "region_shade": False, "region_fence": False, "plot_signs": True, "plot_px": 0.8385,
    }
    start = room(*POINTS["dog_start"])
    SEEN = free_cells(data, start)

    def near(p):
        i, j = min(SEEN, key=lambda c: (c[0] * 8 + 4 - p[0]) ** 2 + ((c[1] * 8 + 4 - p[1]) / SQUASH) ** 2)
        return [i * 8 + 4, j * 8 + 4]

    data["points"] = {k: near(room(*p)) for k, p in POINTS.items()}
    data["dig_spots"] = [near(room(*p)) for p in DIGS]
    data["spots"] = [{"pos": near(room(*p)), "do": do, "face": face} for p, do, face in SPOTS]
    data["objects"] = objects(near)
    data["marks"] = marks(data["points"])
    data["regions"] = regions()
    data["zones"] = [
        {"id": "early_market", "action": "place:early_market", "polygon": silhouette("market"), "label": "Vender Colheita", "label_pos": pt((BUILDINGS["market"]["at"][0] - 8, BUILDINGS["market"]["at"][1] - 34))},
        {"id": "bloblo_house", "action": "npc:bloblo", "polygon": silhouette("home"), "label": "Bloblo", "label_pos": [960, 640]},
        {"id": "lake", "action": "place:fishing", "polygon": lake(), "label": "Lagoa", "label_pos": pt(room(1665, -190))},
    ]
    return data


# Plaquinhas de "aqui dá para tocar" (`PlaceMark`): lugar -> desenho em assets/sprites/ui, nome e tamanho da luz no chão.
MARKS = {
    "home": ("npc:bloblo", "missions/talk_bloblo", "Vovó", 300), "market": ("place:early_market", "missions/coin", "Banca", 210),
    "week_training": ("place:week_training", "missions/star", "Truques", 230), "week_yard": ("place:week_yard", "missions/ball", "Brincar", 200),
    "week_cart": ("place:week_cart", "missions/talk_merchant", "Feirante", 220), "workbench": ("place:workbench", "missions/workbench", "Bancada", 250),
    "silo": ("place:silo", "missions/carrot", "Silo", 190), "warehouse": ("place:warehouse", "missions/wood", "Armazém", 260),
    "chicken_coop": ("place:chicken_coop", "missions/egg", "Galinhas", 250), "cow_barn": ("place:cow_barn", "missions/milk", "Vacas", 300),
    "mill": ("place:mill", "missions/flour", "Moinho", 230), "dairy": ("place:dairy", "icons/item_cheese", "Queijaria", 270),
    "greenhouse": ("place:greenhouse", "missions/strawberry", "Estufa", 260), "orchard": ("place:orchard", "missions/apple", "Pomar", 170),
}


def marks(points):
    out = []
    for id_, (action, art, text, glow) in MARKS.items():
        shape, middle = furniture(id_)
        top = BUILDINGS[id_]["at"][1] + BUILDINGS[id_]["box"][1]
        out.append({"action": action, "art": f"res://assets/sprites/ui/{art}.png", "text": text, "tip": [r1(middle[0]), r1(top + 6)],
                    "light": [r1(middle[0]), r1(middle[1]), glow]})
    x, y = points["fishing_spot"]
    out.append({"action": "place:fishing", "art": "res://assets/sprites/ui/missions/lambari.png", "text": "Pescar", "tip": [x, y - 46], "light": [x, y, 170]})
    return out


def regions():
    out = []
    for id_, need, action, plaque in (("warehouse", {"growth": "teething"}, "week:later", None), ("cow_barn", {"growth": "teething"}, "week:later", None),
                                      ("mill", {"growth": "teething"}, "week:later", None), ("chicken_coop", {"story_day": 4}, "week:coop", 3), ("lake", {"story_day": 6}, "place:fishing", 5)):
        shape = poly(lake() if id_ == "lake" else lot(id_))
        low = sorted(shape, key=lambda p: -p[1])[:2]
        r = {"id": id_, "polygon": shape, "gate": low, "requirements": need, "action": action}
        if plaque:
            c = room(1665, -190) if id_ == "lake" else (sum(p[0] for p in shape) / len(shape), sum(p[1] for p in shape) / len(shape))
            r |= {"plaque": pt(c), "plaque_from": plaque, "text": "Em breve"}
        out.append(r)
    return out


# ---------------------------------------------------------------- mesma regra do jogo para o chão
def inside(p, area):
    hit = False
    for (ax, ay), (bx, by) in zip(area, area[1:] + area[:1]):
        if (ay > p[1]) != (by > p[1]) and p[0] < (bx - ax) * (p[1] - ay) / (by - ay) + ax:
            hit = not hit
    return hit


def free_cells(data, start):
    """Célula de 8, com os oito vizinhos livres, só o pedaço que o Tiro alcança."""
    w, h = SIZE[0] // 8, SIZE[1] // 8
    boxes = [(b, min(p[0] for p in b), max(p[0] for p in b), min(p[1] for p in b), max(p[1] for p in b)) for b in (o["polygon"] for o in data["obstacles"])]
    open_ = set()
    for i in range(w):
        for j in range(h):
            p = (i * 8 + 4, j * 8 + 4)
            if inside(p, data["floor"]) and not any(x0 <= p[0] <= x1 and y0 <= p[1] <= y1 and inside(p, b) for b, x0, x1, y0, y1 in boxes):
                open_.add((i, j))
    free = {(i, j) for i, j in open_ if all((i + a, j + b) in open_ for a in (-1, 0, 1) for b in (-1, 0, 1))}
    parts = []
    todo = set(free)
    while todo:
        seed = todo.pop()
        part, stack = {seed}, [seed]
        while stack:
            i, j = stack.pop()
            for c in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
                if c in todo:
                    todo.discard(c)
                    part.add(c)
                    stack.append(c)
        parts.append(part)
    parts.sort(key=len, reverse=True)
    for part in parts[1:]:
        if len(part) > 25:
            i, j = next(iter(part))
            print("PEDAÇO SOLTO:", len(part), "casas perto de", (i * 8, j * 8))
    print(f"chão: {len(parts[0])} casas de {len(free)}; contorno {len(data['floor'])} pontos, {len(data['obstacles'])} bloqueios")
    return parts[0]


# ---------------------------------------------------------------- o que é fixo, o que é peça solta
BODY = (15, 62)  # meia largura e altura de quem anda
LOW = {"violeta", "florzinhas", "margarida", "papoula", "trigo1", "trigo2", "pedra0", "pedra1", "pedra2", "mato_a", "mato_b"}
MOVES = {"arv1": 1.0, "arv2": 1.0, "arv3": 1.0}


def drawn(p):
    return p["at"][0] + p["box"][0], p["at"][1] + p["box"][1], p["at"][0] + p["box"][0] + p["box"][2], p["at"][1] + p["box"][1] + p["box"][3]


def cross(a, b, slack=0.0):
    return a[0] < b[2] - slack and b[0] < a[2] - slack and a[1] < b[3] - slack and b[1] < a[3] - slack


def sort_pieces():
    """Atrás de todo mundo, na frente de todo mundo ou peça solta (quando alguém passa dos dois lados)."""
    walkers = [(i * 8 + 4, j * 8 + 4) for i, j in SEEN]
    solid = [(drawn(o), o["at"][1]) for o in plan["objects"]]
    loose, back, front = [], [], []
    for p in plan["pieces"]:
        if p.get("shadow"):
            continue
        if p["of"]:
            loose.append(p)
            continue
        if p["art"] in LOW or p["art"] == "pier":
            back.append(p)
            continue
        r, y = drawn(p), p["at"][1]
        behind = before = False
        for wx, wy in walkers:
            if wx + BODY[0] > r[0] and wx - BODY[0] < r[2] and wy > r[1] and wy - BODY[1] < r[3]:
                if wy < y:
                    behind = True
                else:
                    before = True
                if behind and before:
                    break
        for s, sy in solid:
            if cross(r, s, 2):
                if sy < y:
                    behind = True
                else:
                    before = True
        (loose if behind and before else front if behind else back).append(p)
    changed = True
    while changed:  # quem fica preso entre uma peça solta e outra também vira peça solta
        changed = False
        for group, wrong in ((back, lambda y, ny: ny < y), (front, lambda y, ny: ny > y)):
            for p in list(group):
                if p["art"] in LOW or p["art"] == "pier":
                    continue
                r = drawn(p)
                if any(wrong(p["at"][1], n["at"][1]) and cross(r, drawn(n), 3) for n in loose):
                    group.remove(p)
                    loose.append(p)
                    changed = True
    return back, front, loose


BAND = 260
STRIP = 480  # largura dos pedaços de cada faixa: o que está fora da tela não se desenha
FLOATS = 16


CELL = 25  # lado dos quadradinhos do chão, igual ao da FarmLand


def ground_cells():
    """Que chão tem cada quadradinho: "g" = só grama (o efeito leve), "m" = tem terra ou o gramado aparado da horta e
    "." = todo debaixo do rio, que nem se desenha."""
    wide, tall = FIELD[2] - FIELD[0], FIELD[3] - FIELD[1]
    paint = Image.open(GAME / "assets/sprites/areas/farm/sitio/chao.webp").getchannel("A")
    paint = paint.filter(ImageFilter.MaxFilter(13)).resize((wide, tall))  # quanto de terra tem ali: a partir de 121 ela aparece
    water = Image.new("L", (wide, tall))
    shores = [[], []]
    for x, z, along, across, half in plan["river"]:
        for side, sign in enumerate((-1, 1)):
            px, py = room(x + sign * across * half, z - sign * along * half)
            shores[side].append((px - FIELD[0], py - FIELD[1]))
    ImageDraw.Draw(water).polygon([*shores[0], *reversed(shores[1])], fill=255)
    water = water.filter(ImageFilter.MinFilter(7))
    rows = []
    for top in range(0, tall, CELL):
        row = ""
        for left in range(0, wide, CELL):
            box = (left, top, min(left + CELL, wide), min(top + CELL, tall))
            mown = any(abs(x + FIELD[0] - LAWN[0]) / LAWN[2] + abs(y + FIELD[1] - LAWN[1]) / LAWN[3] < 1.1 for x in (box[0], box[2]) for y in (box[1], box[3]))
            if water.crop(box).getextrema()[0] == 255:
                row += "."
            else:
                row += "m" if mown or paint.crop(box).getextrema()[1] > 118 else "g"
        rows.append(row)
    return rows


def pack_vertices(items):
    """Uma peça = 16 números: a transformação (8), a cor (4: luz, fase, balanço, tipo) e o lugar no desenho (4)."""
    aw, ah = plan["atlas_size"]
    raw = bytearray()
    for it in items:
        x, y, w, h = it["rect"]
        c, s = math.cos(it.get("turn", 0)), math.sin(it.get("turn", 0))
        # gira em volta do pé da peça
        px, py = it["foot"]
        ox, oy = px + (x - px) * c - (y - py) * s, py + (x - px) * s + (y - py) * c
        u, v, uw, vh = it["art"]
        # meio ponto para dentro: o vizinho do atlas não vaza
        u, v, uw, vh = u + .5, v + .5, uw - 1, vh - 1
        if it["flip"]:
            u, uw = u + uw, -uw
        raw += struct.pack("<16f", w * c, -h * s, 0, ox, w * s, h * c, 0, oy, it["light"], it["phase"], it["sway"], it["kind"], u / aw, v / ah, uw / aw, vh / ah)
    return raw


def fixed(back, front):
    """O capim e as plantas fixas numa fila só, por ordem de quem está na frente, em faixas."""
    tufts = []
    for n, x, y, w, h, flip, phase, sway, light, wild in grass["tufts"]:
        if wild:  # o mato dos terrenos fechados fica baixo e ralo: a cerca e as moitas de flor aparecem
            if phase > .2:
                continue
            w, h, light = w * WILD, h * WILD, light * .9
        # o pé do tufo fica um pouco acima da base do desenho
        tufts.append({"y": y, "rect": (x - w / 2, y - h * .87, w, h), "foot": (x, y), "art": plan["atlas"][grass["names"][n]], "flip": flip, "phase": phase, "sway": sway,
                      "light": light / 1.5, "kind": .2 if not wild else .5})

    def piece(p):
        x0, y0, x1, y1 = drawn(p)
        i = math.sin(p["at"][0] * 12.9898 + p["at"][1] * 78.233) * 43758.5453
        return {"y": p["at"][1], "rect": (x0, y0, x1 - x0, y1 - y0), "foot": tuple(p["at"]), "art": plan["atlas"][p["art"]], "flip": p.get("flip"), "phase": i - math.floor(i),
                "sway": p.get("wind") or 0, "light": 1 / 1.5, "kind": .8, "turn": p.get("turn") or 0, "tall": y1 - y0}

    behind, before = [piece(p) for p in back], [piece(p) for p in front]
    over = []
    for t in list(tufts):  # o capim que cobre o pé de uma árvore da frente vai junto com ela
        r = (t["rect"][0], t["rect"][1], t["rect"][0] + t["rect"][2], t["rect"][1] + t["rect"][3])
        if any(t["y"] > p["y"] and cross(r, (p["rect"][0], p["rect"][1], p["rect"][0] + p["rect"][2], p["rect"][1] + p["rect"][3])) for p in before):
            over.append(t)
    gone = {id(t) for t in over}
    behind += [t for t in tufts if id(t) not in gone]
    before += over
    raw, bands = bytearray(), []
    for name, group in (("back", behind), ("front", before)):
        group.sort(key=lambda t: t["y"])
        at = 0
        while at < len(group):
            end = at
            limit = group[at]["y"] + BAND
            while end < len(group) and group[end]["y"] < limit:
                end += 1
            for part in strips(group[at:end]):
                bands.append([name, len(raw) // 4 // FLOATS, len(part)])
                raw += pack_vertices(part)
            at = end
    return raw, bands


def strips(band):
    """Uma faixa cortada em pedaços lado a lado, da esquerda para a direita. Quem fica na frente de uma peça do pedaço
    seguinte passa para ele, senão seria desenhado antes dela."""
    where = [int(t["foot"][0] // STRIP) for t in band]
    tall = [i for i, t in enumerate(band) if t["rect"][3] > 26]
    for i, t in enumerate(band):
        x, y, w, h = t["rect"]
        for j in tall:
            if j < i and where[j] > where[i]:
                bx, by, bw, bh = band[j]["rect"]
                if x < bx + bw and bx < x + w and y < by + bh and by < y + h:
                    where[i] = where[j]
    parts = {}
    for i, t in enumerate(band):
        parts.setdefault(where[i], []).append(t)
    return [parts[k] for k in sorted(parts)]


WILD = .6
LAWN = [950, 996, 262, 152]  # o gramado aparado da horta na sala: centro e meia medida do losango


# O que fica na frente de tudo: [desenho, meio, topo, largura, espelhado, quanto corre com a câmera].
FRONT = [["galho", 90, -1954, 640, 0, .6]]


def turn_of(piece):
    """A planta conta o giro com o Y para cima; a sala, com o Y para baixo."""
    return round(-(piece.get("turn") or 0), 3) + 0.0


def build_life():
    back, front, loose = sort_pieces()
    raw, bands = fixed(back, front)
    pieces = []
    for p in sorted(loose, key=lambda p: p["at"][1]):
        left, top, w, h = p["box"]
        pieces.append([p["art"], r1(p["at"][0]), r1(p["at"][1]), r1(left), r1(top), r1(w), r1(h), int(bool(p.get("flip"))), round(p.get("wind") or 0, 2), turn_of(p), p["of"]])
    shades = [[p["of"], p["art"]] + [r1(v) for v in p["box"]] for p in plan["pieces"] if p.get("shadow")]
    alive = []
    for p in plan["alive"]:
        left, top, w, h = p["box"]
        alive.append([p["art"], r1(p["at"][0]), r1(p["at"][1]), r1(left), r1(top), r1(w), r1(h), int(bool(p.get("flip"))), round(p.get("wind") or 0, 2), turn_of(p), p["of"]])
    used = {*plan["poses"], *(p[0] for p in pieces)} | {p[0] for p in alive} | {s[1] for s in shades}
    river = [[r1(v) if i in (0, 1, 4) else round(v, 3) for i, v in enumerate(p)] for p in plan["river"]]
    print(f"fixas: {len(back)} atrás, {len(front)} na frente; soltas: {len(loose)} ({sum(1 for p in loose if not p['of'])} sem dono); {len(raw) // 64} tufos e plantas em {len(bands)} faixas")
    valley = json.loads((ROOT / "tools/art/sitio_opus/planta/sitio_vale.json").read_text()) | {"front": FRONT}
    return {"size": list(SIZE), "field": list(FIELD), "valley": valley, "poses": plan["poses"], "tails": plan["tails"], "lawn": LAWN, "ground": ground_cells(), "atlas": ART + "vivo.webp", "atlas_size": plan["atlas_size"], "parts": {k: v for k, v in plan["atlas"].items() if k in used}, "bands": bands, "pieces": pieces, "shades": shades,
            "alive": alive, "windows": plan["windows"], "chimney": plan["chimney"], "river": river, "stones": stones()}, raw


def stones():
    """Pedras que ficam dentro da água: em volta delas a água faz ondinhas."""
    out = []
    for p in plan["pieces"]:
        if p["art"] in ("pedra0", "pedra1", "pedra2"):
            px, py = p["at"]
            if any(math.hypot(px - room(x, z)[0], (py - 8 - room(x, z)[1]) / SQUASH) < half * .5 for x, z, _a, _b, half in plan["river"]):
                out.append([r1(px), r1(py), r1(p["box"][2])])
    return out


def lines(data, wide=("floor", "bands", "windows")):
    """JSON legível: um item por linha nas listas grandes."""
    out = []
    for key, value in data.items():
        text = json.dumps(value, ensure_ascii=False, separators=(", ", ": "))
        if isinstance(value, list) and value and isinstance(value[0], (list, dict)) and len(text) > 160 and key not in wide:
            text = "[\n" + ",\n".join("    " + json.dumps(v, ensure_ascii=False) for v in value) + "\n  ]"
        elif isinstance(value, dict) and len(text) > 400:
            text = "{\n" + ",\n".join("    %s: %s" % (json.dumps(k), json.dumps(v, ensure_ascii=False)) for k, v in value.items()) + "\n  }"
        out.append("  %s: %s" % (json.dumps(key), text))
    return "{\n" + ",\n".join(out) + "\n}\n"


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--debug")
    args.add_argument("--fundo", help="foto da sala inteira para desenhar por cima (com --debug)")
    args = args.parse_args()
    data = build_room()
    life, raw = build_life()
    (GAME / "data/rooms/farm.json").write_text(lines(data))
    (GAME / "data/farm_life.json").write_text(lines(life))
    (GAME / "data/farm_grass.bin").write_bytes(raw)
    if args.debug:
        debug(args.debug, args.fundo, data)


def debug(path, photo, data):
    ground = Image.open(photo or GAME / "assets/sprites/areas/farm/sitio/chao.webp").convert("RGB").resize(SIZE)
    d = ImageDraw.Draw(ground, "RGBA")
    for i, j in SEEN:
        d.rectangle([i * 8 + 2, j * 8 + 2, i * 8 + 5, j * 8 + 5], fill=(40, 255, 255, 170))
    for o in data["obstacles"]:
        d.polygon([tuple(p) for p in o["polygon"]], outline=(255, 40, 40, 255))
    d.polygon([tuple(p) for p in data["floor"]], outline=(255, 40, 40, 255))
    for o in data["objects"]:
        d.polygon([tuple(p) for p in o["footprint"]], outline=(255, 170, 40, 255))
        a = o.get("approach")
        if a:
            d.ellipse([a[0] - 3, a[1] - 3, a[0] + 3, a[1] + 3], fill=(255, 120, 0, 255))
    for z in data["zones"] + data["regions"]:
        d.polygon([tuple(p) for p in z["polygon"]], outline=(60, 110, 255, 255))
    for name, p in data["points"].items():
        d.ellipse([p[0] - 5, p[1] - 5, p[0] + 5, p[1] + 5], fill=(255, 0, 255, 255))
        d.text((p[0] + 7, p[1] - 6), name, fill=(255, 255, 255, 255))
    for p in data["dig_spots"]:
        d.ellipse([p[0] - 4, p[1] - 4, p[0] + 4, p[1] + 4], fill=(255, 230, 0, 255))
    ground.save(path, quality=85)


if __name__ == "__main__":
    main()
