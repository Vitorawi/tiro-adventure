"""Monta a Praça do jogo a partir da planta aprovada (tools/art/praca_opus/planta).

    python3 -I tools/build_park.py [--debug foto.png]

Escreve `game/data/rooms/park.json` (sala, chão, bloqueios, móveis, toques e pontos) e `game/data/park_life.json`
(as peças que balançam, o muro, o mato, o ipê e a paisagem). Não edite os dois à mão: mude aqui e rode de novo.

Contas: a planta usa o chão x/z em pontos; na tela da prévia X = (x − z)·0,7071 e Y = −(x + z)·0,4082 (para cima).
Uma unidade da sala vale dois pontos da prévia, com o canto de cima à esquerda em (−1200, 2950).
"""
import argparse
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PLANTA = ROOT / "tools/art/praca_opus/planta"
ART = "res://assets/sprites/areas/park/praca/"
LEFT, TOP, SCALE = -1200.0, 2950.0, 2.0
SIZE = (1200, 2175)
R2, S = math.sqrt(0.5), 1 / math.sqrt(6)  # 0,7071 e 0,4082
PIECE = 1 / 2.8  # as peças têm 2,8 pontos de desenho por unidade da sala

plan = json.loads((PLANTA / "praca_pecas.json").read_text())
ground = json.loads((PLANTA / "praca_chao.json").read_text())
NOS = ground["NOS"]


def screen(X, Y):
    return ((X - LEFT) / SCALE, (TOP - Y) / SCALE)


def room(x, z, y=0.0):
    return screen((x - z) * R2, -(x + z) * S + y * 2 * S)


def world(rx, ry):
    a, b = (rx * SCALE + LEFT) / R2, -(TOP - ry * SCALE) / S
    return ((a + b) / 2, (b - a) / 2)


def r1(v):
    return round(v, 1)


def pt(p):
    return [round(p[0]), round(p[1])]


def poly(points):
    return [pt(p) for p in points]


def circle(x, z, r, n=12):
    return poly(room(x + r * math.cos(i * math.tau / n), z + r * math.sin(i * math.tau / n)) for i in range(n))


def box(x0, z0, x1, z1):
    return poly([room(x0, z0), room(x1, z0), room(x1, z1), room(x0, z1)])


# ---------------------------------------------------------------- onde dá para andar
def segments(points):
    return list(zip(points, points[1:]))


def distance(lines, x, z):
    best = 1e9
    for a, b in lines:
        dx, dz = b[0] - a[0], b[1] - a[1]
        u = max(0.0, min(1.0, ((x - a[0]) * dx + (z - a[1]) * dz) / (dx * dx + dz * dz)))
        best = min(best, math.hypot(x - a[0] - dx * u, z - a[1] - dz * u))
    return best


PET = (-130, -880)
PICNIC = (-640, -640)
TRAIL = segments([NOS[k] for k in ("a5", "c1", "t1", "t2", "trilha")]) + segments(ground["ESTRADA"][:3]) + \
    segments([NOS["trilha"], [-1010, -330]]) + segments([NOS["trilha"], [-930, -440]])
SIDE = segments([NOS[k] for k in ("c1", "m1", "m2", "m3")]) + segments([NOS["a6"], NOS["p1"], NOS["pet"]]) + segments([NOS["c1"], NOS["piq"]]) + segments([NOS["pet"], [-215, -720]])
DISCS = [(NOS["pet"], 118), (NOS["piq"], 100), (PICNIC, 150), ((-330, -330), 150)]  # o último dá a volta no canteiro do caminho


def outside(x, z):
    """Fora da praça: só o caminho da trilha, do pet shop e do piquenique."""
    if x > 846 or z > 925 or (z > 846 and abs(x - 580) > 78):
        return True
    if x >= -425 and z >= -425 and x + z >= -640:
        return False
    return distance(TRAIL, x, z) > 66 and distance(SIDE, x, z) > 60 and all(math.hypot(x - c[0], z - c[1]) > r for c, r in DISCS)


def outline(step=2):
    """Contorno do chão: marca os quadradinhos andáveis e segue a borda do maior pedaço."""
    w, h = SIZE[0] // step, SIZE[1] // step
    inside = {(i, j) for i in range(w) for j in range(h) if not outside(*world((i + .5) * step, (j + .5) * step))}
    follow = {}
    for i, j in inside:  # bordas com o chão sempre à direita
        for there, a, b in (((i, j - 1), (i, j), (i + 1, j)), ((i + 1, j), (i + 1, j), (i + 1, j + 1)),
                            ((i, j + 1), (i + 1, j + 1), (i, j + 1)), ((i - 1, j), (i, j + 1), (i, j))):
            if there not in inside:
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
    best = max(loops, key=len)
    half = len(best) // 2
    line = simplify(best[:half + 1], 1.2)[:-1] + simplify(best[half:] + best[:1], 1.2)[:-1]
    return [[p[0] * step, p[1] * step] for p in line]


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


def obstacles():
    out = [("fountain", circle(0, 0, 158, 16)), ("ipe", circle(-392, -86, 46)), ("bowl", circle(ground["TIGELA"]["x"], ground["TIGELA"]["z"], 30, 8))]
    out += [(f"lamp_{i}", circle(*p, 24, 8)) for i, p in enumerate(ground["POSTES"])]
    out += [(f"gate_{i}", circle(x, ground["PORTAO"]["z"], 40, 8)) for i, x in enumerate(ground["PORTAO"]["x"])]
    out += [(f"tree_{i}", circle(a[0], a[1], max(26, a[3] * .13), 8)) for i, a in enumerate(ground["arvores"])]
    out += [(f"bush_{i}", circle(m[0], m[1], m[3] * .36, 8)) for i, m in enumerate(ground["moitas"]) if any(k in m[2] for k in ("moita", "roseira", "buxo"))]
    out += [(f"log_{i}", circle(*t, 34, 8)) for i, t in enumerate(ground["troncos"])]
    out += [("stump", circle(ground["TOCO"]["x"], ground["TOCO"]["z"], 44, 8)), ("sign", circle(-944, -508, 20, 8))]
    out += [("hedge_left", box(-400, 850, 470, 895)), ("hedge_right", box(690, 850, 880, 895))]
    for i, (x, z, way, _name, w) in enumerate(ground["CANTEIROS"]):
        a, b = w * .36 * (1.4 if way == "x" else .75), w * .36 * (.75 if way == "x" else 1.4)
        out.append((f"bed_{i}", box(x - a, z - b, x + a, z + b)))
    b = ground["BANCOS"][1]  # o outro banco é a obra da vila
    out.append(("bench", box(b["x"] - 36, b["z"] - 72, b["x"] + 36, b["z"] + 72)))
    return out


# ---------------------------------------------------------------- móveis que o jogo conhece
def furniture(at, size, base, center=None, corner=None):
    """`size` = tamanho do desenho, `base` = os quatro cantos do pé no desenho. Coloca o centro da base (ou um canto) em `at`.

    A ordem do desenho sai do meio da base: quem passa pela frente cobre, quem passa por trás some."""
    middle = [sum(p[0] for p in base) / 4, sum(p[1] for p in base) / 4]
    hold = corner or middle
    pos = (at[0] + (size[0] / 2 - hold[0]) * PIECE, at[1] + (size[1] - hold[1]) * PIECE)
    foot = [(pos[0] + (x - size[0] / 2) * PIECE, pos[1] + (y - size[1]) * PIECE) for x, y in base]
    return {"scale": round(PIECE, 4), "pos": [r1(pos[0]), r1(pos[1])], "sort_shift": r1((size[1] - middle[1]) * PIECE), "footprint": poly(foot)}


def near(p, dx, dy):
    return [round(p[0] + dx), round(p[1] + dy)]


def objects():
    pet = furniture(room(PET[0], PET[1] - 10), (420, 423), [(18, 342), (240, 425), (402, 382), (180, 300)])
    sew = furniture(room(-262, -770), (165, 156), [(8, 128), (100, 154), (156, 112), (62, 88)])
    bench = furniture(screen(266.9, 59.0), (283, 209), [(5, 120), (150, 200), (203, 168), (58, 88)], corner=(150, 200))
    cloth = furniture(room(*PICNIC), (266, 155), [(2, 74), (133, 154), (264, 76), (134, 2)])
    return [
        {"id": "petshop", "sprite": ART + "petshop.png", **pet, "upgrade": "petshop", "action": "place:petshop", "label": "Pet shop",
         "label_pos": near(pet["pos"], 0, -166), "approach": pt(room(-50, -752))},
        {"id": "sewing_table", "sprite": ART + "costura.png", **sew, "upgrade": "sewing_table", "station": "sewing", "action": "place:sewing",
         "label": "Costura", "label_pos": near(sew["pos"], 0, -66), "approach": pt(room(-165, -712)), "touch_minimum": 44},
        {"id": "community_bench", "sprite": ART + "banco_base.png", **bench, "project": "park_bench",
         "project_sprites": {"ghost": ART + "banco_base.png", "base": ART + "banco_base.png", "comfort": ART + "banco_almofada.png", "welcome": ART + "banco_florido.png"},
         "action": "place:bench", "label": "Banco", "label_pos": near(bench["pos"], -14, 10), "requirements": {"quests": ["atelier_open"]},
         "approach": pt(room(40, -205))},
        {"id": "community_picnic", "sprite": ART + "piquenique_pano.png", **cloth, "project": "park_picnic",
         "project_sprites": {"ghost": ART + "piquenique_pano.png", "corner": ART + "piquenique_pano.png", "basket": ART + "piquenique_cesta.png", "meeting": ART + "piquenique_festa.png"},
         "action": "place:picnic", "label": "Piquenique", "label_pos": near(cloth["pos"], 0, 12), "requirements": {"projects": ["park_bench"]},
         "approach": pt(room(-560, -545))},
    ]


def zones():
    quad = lambda *p: poly(screen(*q) for q in p)
    return [
        {"id": "walk_gate", "action": "place:walk", "label": "Passeio", "label_pos": pt(screen(-206, -352)),
         "polygon": quad((-310, -372), (-104, -462), (-104, -676), (-310, -590))},
        {"id": "park_trail", "action": "place:trail", "label": "Trilha", "label_pos": pt(screen(-478, 930)),
         "polygon": quad((-640, 900), (-320, 900), (-290, 560), (-640, 590))},
        {"id": "friends", "action": "place:friends", "label": "Amigos", "label_pos": pt(room(610, 300)), "requirements": {"quests": ["nina_pipoca"]},
         "polygon": circle(610, 300, 76, 10)},
        {"id": "training", "action": "place:training", "label": "Treino", "label_pos": pt(room(470, 330)), "requirements": {"quests": ["nina_pipoca"]},
         "polygon": circle(445, 350, 58, 10)},
    ]


POINTS = {"dog_start": (330, 560), "npc_nina": (590, 110), "npc_guide": (-880, -400), "npc_dog_pipoca": (660, 200), "friend_1": (600, 340)}
DIGS = [(-90, 560), (90, 640), (640, 60), (700, 180), (-310, 470), (250, 560), (520, -40), (690, 620)]
SPOTS = [((170, 330), "lie", "se"), ((-60, 330), "sit", "ne"), ((330, 180), "look", "nw"), ((-150, 640), "sniff", "sw"),
         ((-190, 200), "lie", "se"), ((420, 560), "sit", "se"), ((-560, -545), "look", "se"), ((-100, -700), "sit", "se")]


def build_room():
    gate = room(580, 872, 176)
    # Tamanho de quem anda, medido pelo poste (102 de altura): pessoa 3/4 dele, o Tiro perto da metade.
    return {
        "background": ART + "grama.png", "background_size": list(SIZE), "life": "park_life",
        "backdrop": {"sky": ["#f7c98a", "#fbe3b4"], "ground": "#8f9a4c", "clouds": False},
        "framing": "content_width", "framing_width": 425, "view_center": [607, 1520], "min_zoom": 0.62, "zoom_cover": True,
        "floor": outline(), "obstacles": [{"id": k, "polygon": p} for k, p in obstacles()],
        "zones": zones(), "objects": objects(),
        "spots": [{"pos": pt(room(*p)), "do": do, "face": face} for p, do, face in SPOTS],
        "points": {**{k: pt(room(*p)) for k, p in POINTS.items()}, "walk_marker": near(gate, 0, -6)},
        "dig_spots": [pt(room(*p)) for p in DIGS],
        "dog_scale": 0.92, "sprite_scale": 0.95, "navigation_margin": 8, "navigation_full_cell": True, "main_floor_only": True, "floor_squash": 0.577, "iso_figures": True,
    }


# ---------------------------------------------------------------- o que tem vida
HALF = {"banco": 21.9}  # meia altura da base de quem está de quina: a ordem vale pelo meio do pé


def build_life():
    depth = math.sqrt(3) * S / SCALE  # profundidade da prévia → altura na sala
    pieces = []
    for p in plan["pieces"]:
        if p["nome"] == "banco" and p["x"] > 0:
            continue  # aqui entra o banco da vila (obra comunitária)
        half = 0.0
        if p["nome"] == "banco":
            half = HALF["banco"]
        elif p["nome"].startswith("canteiro"):
            half = p["w"] * .36 * 2.15 * S / SCALE
        w, h = p["w"] / SCALE, p["h"] / SCALE
        foot = screen(p["tx"], p["ty"])
        us = p.get("us", [0, 1])
        left = foot[0] - p.get("quina", .5) * w
        a, b = us[0], us[-1]  # o portal da trilha vem em duas metades, para o Tiro passar no meio
        at = [foot[0], 1475 + p["fundo"] * depth - half]
        pieces.append([p["nome"], r1(at[0]), r1(at[1]), r1(left + a * w - at[0]), r1(foot[1] - at[1]), r1((b - a) * w), r1(h),
                       round(a, 3), round(b, 3), int(p["vira"]), round(p["luz"], 2), p["j"][0], p["j"][1], int(p["t"] == "cai")])
    walls = []
    for s in plan["walls"] + [plan["arch"]]:
        x0, y0 = screen(s["left"], s["top"])
        x1, y1 = screen(s["right"], s["bottom"])
        walls.append([s["name"], r1(x0), r1(y0), r1(x1 - x0), r1(y1 - y0), r1(y1 - (12 if s["name"] != "arco_portao" else -46))])
    tufts = []
    for t in plan["tufts"]:
        x, y = room(t["x"], t["z"])
        tufts.append([t["n"], r1(x), r1(y), r1(t["w"] / SCALE), int(bool(t["vira"])), round(t["luz"], 2)])
    backs = []
    for b in plan["backs"]:
        x0, y0 = screen(b["left"] , b["top"])
        x1, y1 = screen(b["right"], b["bottom"])
        y0 = 0.0 if y0 <= 3 else y0
        # A arte para a 2 unidades da beirada: o pedaço de fora estica até a borda da sala, senão sobra um fio na tela.
        x0, x1 = (0.0 if x0 <= 3 else x0), (float(SIZE[0]) if x1 >= SIZE[0] - 3 else x1)
        backs.append([b["name"], r1(x0), r1(y0), r1(x1 - x0), r1(y1 - y0)])
    return {"atlas": plan["atlas"], "atlas_size": plan["atlas_size"], "backs": backs, "pieces": pieces, "walls": walls, "tufts": tufts}


def lines(data, wide=("floor",)):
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


def inside(p, area):
    hit = False
    for (ax, ay), (bx, by) in zip(area, area[1:] + area[:1]):
        if (ay > p[1]) != (by > p[1]) and p[0] < (bx - ax) * (p[1] - ay) / (by - ay) + ax:
            hit = not hit
    return hit


def check(data):
    """Mesma regra do jogo: célula de 8, com os oito vizinhos livres e só o pedaço maior."""
    blocked = [o["polygon"] for o in data["obstacles"]] + [o["footprint"] for o in data["objects"]]
    w, h = SIZE[0] // 8, SIZE[1] // 8
    open_ = {(i, j) for i in range(w) for j in range(h) if inside((i * 8 + 4, j * 8 + 4), data["floor"]) and not any(inside((i * 8 + 4, j * 8 + 4), b) for b in blocked)}
    free = {(i, j) for i, j in open_ if all((i + a, j + b) in open_ for a in (-1, 0, 1) for b in (-1, 0, 1))}
    start = data["points"]["dog_start"]
    seen, todo = set(), [(start[0] // 8, start[1] // 8)]
    while todo:
        c = todo.pop()
        if c in seen or c not in free:
            continue
        seen.add(c)
        todo += [(c[0] + 1, c[1]), (c[0] - 1, c[1]), (c[0], c[1] + 1), (c[0], c[1] - 1)]
    named = [(k, v) for k, v in data["points"].items() if k != "walk_marker"] + [("montinho", p) for p in data["dig_spots"]] + \
        [("descanso", s["pos"]) for s in data["spots"]] + [("chega_" + o["id"], o["approach"]) for o in data["objects"]]
    for name, p in named:
        if (p[0] // 8, p[1] // 8) not in seen:
            print("FORA DO CHÃO:", name, p)
    print(f"chão: {len(seen)} casas livres de {len(free)}; contorno com {len(data['floor'])} pontos")
    return seen


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--debug")
    args = args.parse_args()
    data, life = build_room(), build_life()
    (ROOT / "game/data/rooms/park.json").write_text(lines(data))
    (ROOT / "game/data/park_life.json").write_text(lines(life))
    seen = check(data)
    if args.debug:
        debug(args.debug, data, life, seen)


def debug(path, data, life, seen):
    from PIL import Image, ImageDraw
    base = Image.new("RGB", SIZE, (90, 120, 60))
    folder = ROOT / "game/assets/sprites/areas/park/praca"
    for name, x, y, w, h in life["backs"]:
        base.paste(Image.open(folder / f"fundo_{name}.webp").convert("RGB").resize((round(w) + 1, round(h) + 1)), (round(x), round(y)))
    d = ImageDraw.Draw(base, "RGBA")
    for i, j in seen:
        d.rectangle([i * 8 + 2, j * 8 + 2, i * 8 + 5, j * 8 + 5], fill=(60, 255, 120, 150))
    for o in data["obstacles"]:
        d.polygon([tuple(p) for p in o["polygon"]], outline=(255, 60, 40, 255))
    for o in data["objects"]:
        im = Image.open(ROOT / "game" / o["sprite"][6:]).convert("RGBA")
        size = (round(im.width * o["scale"]), round(im.height * o["scale"]))
        base.paste(im.resize(size), (round(o["pos"][0] - size[0] / 2), round(o["pos"][1] - size[1])), im.resize(size))
        d.polygon([tuple(p) for p in o["footprint"]], outline=(255, 160, 40, 255))
    for z in data["zones"]:
        d.polygon([tuple(p) for p in z["polygon"]], outline=(80, 160, 255, 255))
    for name, p in data["points"].items():
        d.ellipse([p[0] - 5, p[1] - 5, p[0] + 5, p[1] + 5], fill=(255, 0, 255, 255))
        d.text((p[0] + 7, p[1] - 6), name, fill=(255, 255, 255, 255))
    for p in data["dig_spots"]:
        d.ellipse([p[0] - 4, p[1] - 4, p[0] + 4, p[1] + 4], fill=(255, 230, 0, 255))
    for name, x, y, *_ in life["pieces"]:
        d.line([x - 3, y, x + 3, y], fill=(255, 255, 255, 220))
    base.crop((120, 930, 1200, 2060)).save(path)


if __name__ == "__main__":
    main()
