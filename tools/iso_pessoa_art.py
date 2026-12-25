"""Gera o atlas e os dados da Laís desenhada quadro a quadro (andar em cinco vistas, giro, parada, piscada e gestos).

Uso: py -X utf8 tools/iso_pessoa_art.py [--debug]
  --debug grava build/iso_pessoa/passos.png (cada vista com a linha do chão e a marca de cada pé).
Entrada: tools/art/casa_iso/lais/quadros.webp + quadros.json (recortes com contorno, origem no chão embaixo do corpo).
Saída:   game/assets/sprites/characters/iso/lais_quadros.png + game/data/iso_person.json (não editar à mão) e
         game/data/iso_person_legs.json (onde uma perna se separa da outra em cada quadro do andar).
Depois: `--import` do Godot. Regras em docs/plans/isometrico/04_LAIS.md. Só PIL e biblioteca padrão.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageMath

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "art" / "casa_iso" / "lais"
OUT_PNG = ROOT / "game" / "assets" / "sprites" / "characters" / "iso" / "lais_quadros.png"
OUT_JSON = ROOT / "game" / "data" / "iso_person.json"
OUT_LEGS = ROOT / "game" / "data" / "iso_person_legs.json"

HEIGHT_PX = 288        # altura em pé no atlas
ATLAS_W = 2048
PAD = 4                # folga entre desenhos (mipmaps)

# Números do andar, em frações da altura em pé. O giro ("yaw") é 0 de frente, 90 de lado e 180 de costas.
GAIT = {
    "height": 122,                 # unidades de sala
    "stance": 0.60,                # parte do ciclo com o pé no chão
    "mid": 0.30,                   # momento do apoio em que o pé está embaixo do corpo
    "stride": [[0, 0.66], [45, 0.80], [90, 0.82], [135, 0.72], [180, 0.62]],
    "bend": [-0.42, -0.075],       # a perna dobra entre a coxa e o tornozelo (y; negativo = acima do chão)
    "grip": [1.0, 0.7],            # quanto o pé segue o chão de verdade (x, y)
    "reach": 0.075,                # maior puxão da perna
}
YAW = {"s": 0, "se": 45, "e": 90, "ne": 135, "n": 180}
POSES = {"acena": "wave", "agacha": "crouch", "senta": "sit"}
# Linhas da malha das pernas (do alto de `bend` à sola), postas em cada quadro onde a divisa entre as pernas faz curva.
# `LEG_STEP`: maior distância entre duas; `JOINED`: até esta parte da perna a calça ainda é uma só.
LEG_ROWS, LEG_STEP, JOINED = 18, 18, 0.5


def _divide(env):
    value = env["float"](env["c"]) * 255.0 / env["max"](env["float"](env["a"]), 1.0)
    return env["convert"](env["min"](value, 255.0), "L")


def shrink(image, factor):
    """Reduz com alfa pré-multiplicado (sem franja no contorno)."""
    r, g, b, a = image.split()
    size = (max(1, round(image.width * factor)), max(1, round(image.height * factor)))
    r, g, b, a = (c.resize(size, Image.LANCZOS) for c in [ImageChops.multiply(c, a) for c in (r, g, b)] + [a])
    return Image.merge("RGBA", [ImageMath.lambda_eval(_divide, c=c, a=a) for c in (r, g, b)] + [a])


def head_of(image, at):
    """Meio e topo da cabeça (px do atlas, a partir dos pés)."""
    alpha = image.getchannel("A").point(lambda v: 255 if v > 128 else 0)
    top = alpha.getbbox()[1]
    band = alpha.crop((0, top, image.width, top + max(2, round(HEIGHT_PX * 0.10)))).resize((image.width, 1), Image.BOX)
    row = [band.getpixel((x, 0)) for x in range(image.width)]
    return [round(at[0] + sum(x * v for x, v in enumerate(row)) / max(1, sum(row)), 1), round(at[1] + top, 1)]


def light(pixel):
    """Claridade de um ponto (0 a 255; transparente = 0). O contorno fica perto de 40 e a calça perto de 100."""
    r, g, b, a = pixel
    return (r * 3 + g * 6 + b) / 10 * a / 255


def leg_rows(seam, free):
    """Escolhe `LEG_ROWS` linhas para a linha quebrada por elas ficar o mais perto possível da divisa `seam` (um x por
    linha do desenho). `free`: quanto vale errar em cada uma (no vão, quase nada)."""
    marks = list(range(0, len(seam) - 1, 2)) + [len(seam) - 1]
    sums = [(0.0,) * 6]
    for k, (x, w) in enumerate(zip(seam, free)):
        sums.append(tuple(a + b for a, b in zip(sums[-1], (w, w * k, w * k * k, w * x, w * x * k, w * x * x))))

    def error(i, j):  # soma dos quadrados até a reta entre as linhas i e j
        n, k1, k2, x1, xk, x2 = (b - a for a, b in zip(sums[i], sums[j + 1]))
        slope = (seam[j] - seam[i]) / (j - i)
        base = seam[i] - slope * i
        return x2 + base * base * n + slope * slope * k2 + 2 * base * slope * k1 - 2 * base * x1 - 2 * slope * xk

    best = {0: (0.0, None)}
    trail = [best]
    for _ in range(LEG_ROWS - 1):
        reached = {}
        for at, (cost, _from) in best.items():
            for j in marks:
                if at < j <= at + LEG_STEP:
                    total = cost + error(at, j)
                    if j not in reached or total < reached[j][0]:
                        reached[j] = (total, at)
        best = reached
        trail.append(best)
    rows, at = [], marks[-1]
    for step in reversed(trail):
        rows.append(at)
        at = step[at][1]
    return rows[::-1]


def leg_sides(px, size, feet):
    """Entre que colunas a divisa pode passar em cada linha: à direita da perna da esquerda e à esquerda da outra. Cada
    perna é seguida do tênis para cima enquanto for um pedaço separado no desenho; onde as duas já se juntaram, o limite
    são as bordas de fora do corpo."""
    w, h = size
    limits = [[-1, w] for _ in range(h)]
    legs = [None, None]
    joined = False
    for y in range(h - 1, -1, -1):
        runs, start = [], None
        for c in range(w + 1):
            if c < w and px[c, y][3] > 24:
                start = c if start is None else start
            elif start is not None:
                runs.append((start, c - 1))
                start = None
        for side, (fx, fy) in enumerate(feet):
            if y > fy - 5 or (joined and side):
                continue
            last = legs[side] or (fx - 6, fx + 6)
            near = [run for run in runs if run[0] <= last[1] and run[1] >= last[0]]
            if joined and near:  # as duas pernas podem voltar a se separar mais acima (joelho levantado)
                legs[side] = (near[0][0], near[-1][1])
            else:
                legs[side] = max(near, key=lambda run: min(run[1], last[1]) - max(run[0], last[0])) if near else last
        if not joined and legs[0] is not None and legs[0] == legs[1]:
            joined = True
        if joined:
            limits[y] = [legs[0][0] + 10, legs[0][1] - 10]
        else:
            if legs[0] is not None and legs[0][1] < feet[1][0]:
                limits[y][0] = legs[0][1]
            if legs[1] is not None and legs[1][0] > feet[0][0]:
                limits[y][1] = legs[1][0]
    return limits


def leg_cuts(image, row):
    """Por onde passa a divisa entre as duas pernas: em cada linha da malha, a altura, a borda direita da perna da
    esquerda e a borda esquerda da perna da direita (px, a partir do corpo). Onde há fundo entre elas, um ponto no vão;
    onde se encostam, o contorno escuro (o caminho mais barato de cima a baixo), que fica inteiro nas duas; na calça
    inteira, ou onde a divisa corta o desenho (barra da calça na frente da outra perna), uma faixa em volta, que estica."""
    if row.get("flip"):
        image = image.transpose(Image.FLIP_LEFT_RIGHT)
    w, h = image.size
    ax, ay = row["at"]
    px = image.load()
    high, low = GAIT["bend"][0] * HEIGHT_PX, GAIT["bend"][1] * HEIGHT_PX
    feet = sorted((row["l"], row["r"]))
    left, right = feet[0][0], feet[1][0]
    middle, apart = (left + right) / 2, right - left
    limits = leg_sides(px, (w, h), [(int(x - ax), int(y - ay)) for x, y in feet])
    shoes = min(row["l"][1], row["r"][1]) - 30
    first, far = int(high - ay), 1e9

    # Costura: programação dinâmica num corredor entre os dois pés; fundo não custa, contorno escuro custa pouco.
    cost = [abs(c + ax) * 2 if abs(c + ax) < 8 else far for c in range(w)]
    back = []
    for y in range(first, h):
        t = min(1.0, max(0.0, (y + ay - high) / (low - high)))
        line, came = [far] * w, list(range(w))
        for c in range(w):
            x = c + ax
            if not limits[y][0] - 2 <= c <= limits[y][1] + 2:
                continue  # do lado de fora de uma das pernas
            if abs(x - middle * t) > 9 + (0.3 + 0.3 * t) * apart * t or (y + ay > shoes and not left - 2 <= x <= right + 2):
                continue
            total, came[c] = min((cost[c + d] + abs(d) * 0.7, c + d) for d in range(-4, 5) if 0 <= c + d < w)
            if total < far:
                line[c] = total + px[c, y][3] / 255 * 25 + light(px[c, y]) + abs(x - middle * t) * 0.15
        if min(line) >= far:  # o corredor pulou: recomeça no meio
            line, came = [cost[c] if cost[c] < far else 5000 + abs(c + ax - middle) for c in range(w)], list(range(w))
        back.append(came)
        cost = line
    c = min(range(w), key=lambda i: cost[i])
    seam = [0] * (h - first)
    for y in range(h - 1, first - 1, -1):
        seam[y - first] = c
        c = back[y - first][c]

    # No vão a divisa foge dos contornos; ali a malha pode passar um pouco ao lado dela.
    free = []
    for i, at in enumerate(seam):
        y = first + i
        a = b = at
        while a > 0 and px[a, y][3] <= 24:
            a -= 1
        while b < w - 1 and px[b, y][3] <= 24:
            b += 1
        if b - a > 3:
            clear = min(7, (b - a) / 2)
            seam[i] = min(max(at, a + clear), b - clear)
        free.append(0.05 if b - a >= 14 else 1.0)

    rows = leg_rows(seam, free)
    cuts = []
    for i, at_row in enumerate(rows):
        y = first + at_row
        at = seam[at_row]
        top = first + rows[max(0, i - 1)]
        end = first + rows[min(len(rows) - 1, i + 1)]
        solid = sorted(min(light(px[c, k]) for c in (max(0, x - 1), x, min(w - 1, x + 1)))
                       for k in range(top, end + 1) for x in [int(seam[k - first])] if px[x, k][3] >= 128)
        if i and len(solid) < 0.2 * (end + 1 - top):
            pair = (at, at)
        elif y + ay < high + (low - high) * JOINED:
            wide = max(0.02 * HEIGHT_PX, min(0.07 * HEIGHT_PX, (apart - 0.09 * HEIGHT_PX) * 0.3))
            pair = (max(0, at - wide), min(w, at + wide))
        elif y + ay > min(low, shoes) or solid[len(solid) // 2] < 72:  # tênis encostado não estica: viraria um borrão
            pair = (at + 1.5, at - 1.5)
        else:
            pair = (at - 3, at + 3)
        cuts += [round(y + ay, 1) if i < len(rows) - 1 else round(h + ay, 1)] + [round(v + ax, 1) for v in pair]
    return cuts


def mid_stance(frames, side, start, mid):
    """Posição do pé no meio do apoio, entre os dois quadros vizinhos."""
    want = (start + mid) % 1.0
    ordered = sorted(((f["phase"] - want + 0.5) % 1.0 - 0.5, f[side]) for f in frames)
    before = [o for o in ordered if o[0] <= 0][-1]
    after = [o for o in ordered if o[0] > 0][0]
    t = -before[0] / (after[0] - before[0])
    return [round(before[1][i] + (after[1][i] - before[1][i]) * t, 2) for i in (0, 1)]


def main():
    source = json.loads((SRC / "quadros.json").read_text(encoding="utf-8"))
    sheet = Image.open(SRC / "quadros.webp").convert("RGBA")
    factor = HEIGHT_PX / source["altura"]
    images = {}
    for name, item in source["frames"].items():
        x, y, w, h = item["rect"]
        images[name] = shrink(sheet.crop((x, y, x + w, y + h)), factor)
    # Prateleiras: as mais altas primeiro.
    places, x, y, shelf = {}, 0, 0, 0
    for name in sorted(images, key=lambda n: (-(images[n].height // 6), n)):
        image = images[name]
        if x + image.width > ATLAS_W:
            x, y, shelf = 0, y + shelf + PAD, 0
        places[name] = (x, y)
        x += image.width + PAD
        shelf = max(shelf, image.height)
    atlas = Image.new("RGBA", (ATLAS_W, (y + shelf + 3) // 4 * 4), (0, 0, 0, 0))
    for name, place in places.items():
        atlas.paste(images[name], place)
    OUT_PNG.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(OUT_PNG)

    def entry(name):
        at = [round(v * factor, 2) for v in source["frames"][name]["at"]]
        return {"rect": [*places[name], images[name].width, images[name].height], "at": at}

    views = {}
    for view, frames in source["views"].items():
        rows = []
        for frame in frames:
            row = entry(frame["f"])
            if frame["flip"]:
                row["at"][0] = round(-row["at"][0] - row["rect"][2], 2)
                row["flip"] = True
            row["phase"] = round(frame["phase"] % 1.0, 4)
            for side in ("l", "r"):
                row[side] = [round(v * factor, 2) for v in frame[side]]
            rows.append(row)
        heads = [head_of(images[f["f"]], entry(f["f"])["at"]) for f in frames]
        sign = [-1 if f["flip"] else 1 for f in frames]
        views[view] = {
            "yaw": YAW[view],
            "head": [round(sum(h[0] * s for h, s in zip(heads, sign)) / len(heads), 1), round(sum(h[1] for h in heads) / len(heads), 1)],
            "l": mid_stance(rows, "l", 0.5, GAIT["mid"]),
            "r": mid_stance(rows, "r", 0.0, GAIT["mid"]),
            "frames": rows,
        }
    turn = [(YAW[n.split("/")[1]], n) for n in source["frames"] if n.startswith("parada/")]
    turn += [(int(n.split("/")[1]), n) for n in source["frames"] if n.startswith("giro/")]
    body = {"atlas": "res://assets/sprites/characters/iso/lais_quadros.png", "height_px": HEIGHT_PX, **GAIT,
            "bob": [round(v, 4) for v in source["balanco"]], "views": views,
            "turn": [{"yaw": yaw, **entry(name), "head": head_of(images[name], entry(name)["at"])} for yaw, name in sorted(turn)],
            "blink": {str(YAW[n.split("/")[1]]): entry(n) for n in source["frames"] if n.startswith("pisca/")},
            "poses": {POSES[n.split("/")[1]]: {**entry(n), "head": head_of(images[n], entry(n)["at"])}
                      for n in source["frames"] if n.startswith("pose/")}}
    OUT_JSON.write_text(render(body), encoding="utf-8", newline="\n")
    legs = {view: [leg_cuts(images[f["f"]], row) for f, row in zip(frames, views[view]["frames"])]
            for view, frames in source["views"].items()}
    write_legs(legs)
    print(f"{OUT_PNG.name}: {atlas.size[0]}x{atlas.size[1]}, {len(images)} desenhos; {OUT_JSON.name} gravado")
    if "--debug" in sys.argv:
        debug(atlas, body, legs)


def render(body):
    """JSON legível: um desenho por linha."""
    dump = lambda value: json.dumps(value, ensure_ascii=False)
    out = ['{', '\t"_leia": "Gerado por tools/iso_pessoa_art.py; não editar à mão. Coordenadas em px do atlas, contadas a partir do chão embaixo do corpo.",',
           '\t"bodies": {', '\t\t"lais": {']
    fields = []
    for key, value in body.items():
        if key == "views":
            views = []
            for name, view in value.items():
                head = ", ".join(f'"{k}": {dump(v)}' for k, v in view.items() if k != "frames")
                rows = ",\n".join("\t\t\t\t\t" + dump(f) for f in view["frames"])
                views.append(f'\t\t\t\t"{name}": {{{head}, "frames": [\n{rows}\n\t\t\t\t]}}')
            fields.append('\t\t\t"views": {\n' + ",\n".join(views) + "\n\t\t\t}")
        elif key == "turn":
            fields.append('\t\t\t"turn": [\n' + ",\n".join("\t\t\t\t" + dump(f) for f in value) + "\n\t\t\t]")
        else:
            fields.append(f'\t\t\t"{key}": {dump(value)}')
    return "\n".join(out) + "\n" + ",\n".join(fields) + "\n\t\t}\n\t}\n}\n"


def write_legs(legs):
    lines = ",\n".join(f'\t\t\t"{view}": [\n' + ",\n".join(f"\t\t\t\t{json.dumps(row)}" for row in rows) + "\n\t\t\t]"
                      for view, rows in legs.items())
    OUT_LEGS.write_text(
        '{\n\t"_leia": "Gerado por tools/iso_pessoa_art.py; não editar à mão. Por quadro do andar: em cada linha da malha '
        'das pernas, a altura, onde acaba a perna da esquerda e onde começa a da direita (px do atlas, a partir do corpo).",\n'
        f'\t"bodies": {{\n\t\t"lais": {{\n{lines}\n\t\t}}\n\t}}\n}}\n', encoding="utf-8", newline="\n")


def debug(atlas, body, legs):
    folder = ROOT / "build" / "iso_pessoa"
    folder.mkdir(parents=True, exist_ok=True)
    cell_w, cell_h = 170, 330
    out = Image.new("RGB", (cell_w * 14, cell_h * 10), (214, 170, 120))
    draw = ImageDraw.Draw(out)
    for r, (name, view) in enumerate(body["views"].items()):
        for k, frame in enumerate(view["frames"]):
            ox, oy = (k % 14) * cell_w + cell_w // 2, (r * 2 + k // 14) * cell_h + cell_h - 28
            draw.line((ox - 80, oy, ox + 80, oy), fill=(150, 105, 65))
            x, y, w, h = frame["rect"]
            piece = atlas.crop((x, y, x + w, y + h))
            if frame.get("flip"):
                piece = piece.transpose(Image.FLIP_LEFT_RIGHT)
            out.paste(piece, (round(ox + frame["at"][0]), round(oy + frame["at"][1])), piece)
            for side, color in (("l", (210, 30, 30)), ("r", (20, 60, 220))):
                fx, fy = ox + frame[side][0], oy + frame[side][1]
                draw.line((fx - 8, fy, fx + 8, fy), fill=color, width=2)
            cuts = legs[name][k]
            for line, a, b in zip(cuts[::3], cuts[1::3], cuts[2::3]):
                draw.line((ox + a - (a == b), oy + line, ox + b + (a == b), oy + line), fill=(0, 160, 0), width=3)
            draw.text((ox - 80, oy - 296), f"{name}{k}", fill=(60, 20, 0))
    out.save(folder / "passos.png")


if __name__ == "__main__":
    main()
