#!/usr/bin/env python3
"""Recorta as folhas do cachorro dos joguinhos (estilo "game") no conjunto único que todos os joguinhos usam.
Entrada: tools/art/tiro/jogo/fonte/<folha>.webp + pranchas.json (de qual folha e lugar sai cada pose; escrito uma vez, não muda).
Saída: game/assets/sprites/dogs/tiro/puppy/game/<pose>.png e game/data/dog_tiro_puppy.json (tamanho e pontos de cada pose).
Todas as poses saem no MESMO tamanho de cachorro: `u` diz a escala de cada desenho. O tamanho em cada joguinho mora em data/dog_scenes.json.
Depois: godot --headless --path game --import. Uso: python3 tools/tiro_jogo_art.py [--folha /tmp/conferir]"""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "tools/art/tiro/jogo"
SRC = ART / "fonte"
OUT = ROOT / "game/assets/sprites/dogs/tiro/puppy/game"
DATA = ROOT / "game/data/dog_tiro_puppy.json"
M = 3            # folga em volta do desenho
# Quanto cada folha encolhe para o cachorro ficar do mesmo tamanho em todas.
SCALE = {"run": 0.62, "front": 0.56, "back": 0.62, "yard": 0.62, "leap": 0.62, "stand": 0.66, "sit": 0.8, "paw": 0.8, "roll": 0.8,
         "spin": 0.8, "jump": 0.8, "talk": 0.8, "down": 0.8, "faces": 0.8, "chef_a": 0.7, "chef_b": 0.7, "lake_a": 0.6, "lake_b": 0.62}
POSE_SCALE = {}
# Tamanho do cachorro em cada folha (sentado de frente = 1): `u` de cada pose. Com ele, toda pose sai do mesmo tamanho na tela.
UNIT = {"run": 0.625, "front": 0.685, "back": 0.66, "yard": 0.68, "leap": 0.66, "stand": 0.78, "chef_a": 0.91, "chef_b": 0.93,
        "lake_a": 0.75, "lake_b": 0.72}
POSE_UNIT = {"dizzy": 0.86}
# Pontos acertados à mão, em fração da caixa do desenho (x, y a partir do canto de cima).
FIX = {"stay_toss": {"hat": (0.5, 0.17)}}
ANGLE = {"stay_toss": 0}
# Bandana um pouco mais embaixo (px no desenho) onde ela cobria a boca; todo chapéu assenta SINK px no pelo.
DROP = {"sit_0": 40, "sit_1": 40, "sit_2": 40, "sit_3": 40, "sit_5": 24, "sit_6": 24, "sit_7": 24, "paw_0": 30, "paw_1": 24}
SINK = 20
# Folhas em que o gerador soltou estrelinhas em volta do cachorro: só o corpo vale.
ALONE = {("faces", "clumsy")}


def old_points() -> dict:
    """Pontos do desenho antigo de cada pose (em px dele), para levar ao novo pelo mesmo lugar da caixa."""
    out = {}
    for name, pre in [("yard_ball_art", "yard/ball/"), ("yard_rain_art", "yard/rain/"), ("trick_play_art", "trick/play/")]:
        for key, entry in json.loads((ROOT / f"tools/art/tiro/jogo/pontos_antigos/{name}.json").read_text())["images"].items():
            out[pre + key] = entry
    return out


def grab(sheet: str, cells: list, alone: list = []) -> dict:
    """Separa os cachorros da folha. Vale a ORDEM na fileira, não a grade: quem passa um pouco da linha continua inteiro."""
    rgba = np.array(Image.open(SRC / f"{sheet}.webp").convert("RGBA"))
    solid = rgba[..., 3] > 40
    lab, n = nd.label(solid)
    h, w = solid.shape
    idx = range(1, n + 1)
    area, mid = nd.sum(solid, lab, idx), nd.center_of_mass(solid, lab, idx)
    dogs = [i for i in range(n) if area[i] > 0.25 * max(area)]
    owner = {}
    for row in (0, 1):
        line = sorted((i for i in dogs if int(mid[i][0] // (h / 2)) == row), key=lambda i: mid[i][1])
        want = sorted(c for c in cells if c // 4 == row)
        if len(line) != len(want):
            raise SystemExit(f"{sheet}: fileira {row + 1} tem {len(line)} cachorros separados e devia ter {len(want)}")
        owner.update(zip(line, want))
    parts = {c: [] for c in cells}
    for i in range(n):
        if area[i] >= 300:   # pedaço solto (biscoito, borboleta) fica com o cachorro mais perto
            near = i if i in owner else min(owner, key=lambda d: np.hypot(mid[d][0] - mid[i][0], mid[d][1] - mid[i][1]))
            if near == i or owner[near] not in alone:
                parts[owner[near]].append(i + 1)
    out = {}
    for cell, labels in parts.items():
        mask = nd.binary_dilation(np.isin(lab, labels), iterations=3)
        part = rgba.copy()
        part[..., 3] = np.where(mask & (part[..., 3] > 16), part[..., 3], 0)
        out[cell] = Image.fromarray(part)
    return out


def hole(im: Image.Image) -> tuple:
    """De frente com a bolinha, a boca vem pintada de verde: vira um furo."""
    a = np.array(im).astype(int)
    green = (a[..., 3] > 100) & (a[..., 1] > a[..., 0] + 35) & (a[..., 1] > a[..., 2] + 35)
    lab, n = nd.label(green)
    if n == 0:
        return im, None, 0
    big = lab == 1 + int(np.argmax(nd.sum(green, lab, range(1, n + 1))))
    ys, xs = np.nonzero(big)
    at, d = (xs.mean(), ys.mean()), 2 * (big.sum() / np.pi) ** 0.5
    big = nd.binary_dilation(big, iterations=3)
    soft = nd.gaussian_filter(big.astype(float), 1.0)
    a[..., 3] = (a[..., 3] * (1 - np.clip(soft * 1.4, 0, 1))).astype(int)
    return Image.fromarray(a.astype("uint8")), at, d + 4


CLIP_K, CLIP_X, CLIP_FLOOR = 1 / 1.1633, 489.0, 825.0   # clipe (960 px) -> jogo; o meio das patas e o chao no clipe


def clips(images: dict) -> None:
    """Movimentos do Tiro filmados no Scenario (fonte/clipes): cada quadro e um desenho inteiro dele, vira `<clipe>_<n>`.
    O clipe todo usa a mesma caixa e o mesmo `foot`: as patas caem sempre no mesmo lugar, sem acerto nenhum em codigo."""
    folder = ART / "fonte" / "clipes"
    points = json.loads((folder / "pontos.json").read_text())   # chapeu, bandana e boca (tiro_clipe_pontos.py)
    for clip, info in json.loads((folder / "clipes.json").read_text()).items():
        sheet = Image.open(folder / f"{clip}.webp").convert("RGBA")
        x0, y0, x1, y1 = info["caixa"]
        w, h = x1 - x0, y1 - y0
        # clipe filmado noutro tamanho diz o seu (tiro_clipe_verde.py)
        k, mid, floor = info.get("k", CLIP_K), info.get("x", CLIP_X), info.get("chao", CLIP_FLOOR)
        size = (round(w * k), round(h * k))
        for i in range(len(info["quadros"])):
            part = sheet.crop((i % 5 * w, i // 5 * h, i % 5 * w + w, i // 5 * h + h))
            canvas = Image.new("RGBA", (size[0] + 2 * M, size[1] + 2 * M))
            canvas.paste(part.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA"), (M, M))
            canvas.save(OUT / f"{info['name']}_{i}.png", optimize=True)
            at = lambda p: [round(M + (p[0] - x0) * k), round(M + (p[1] - y0) * k)]
            entry = images[f"{info['name']}_{i}"] = {"size": list(canvas.size), "u": info.get("u", 1.0), "foot": at((mid, floor))}
            if clip in points:   # corrida de costas nao leva chapeu nem bandana
                row = points[clip][i]
                hat, neck = dict(zip("xy", at(row["hat"]))), dict(zip("xy", at(row["neck"])))
                hat.update(angle=row["hat"][2], scale=row["hat"][3], hide=False)
                neck.update(angle=row["neck"][2], squash=row["neck"][3:5], **({"back": True} if row.get("back") else {}))
                entry.update(mouth=at(row["mouth"]), hat=hat, neck=neck)
            if info.get("assenta"):   # deitado de lado o video deixa um vao: o desenho inteiro desce ate encostar
                solid = [y for y, n in enumerate((np.array(canvas)[..., 3] > 128).sum(axis=1)) if n > 6][-1]
                entry["foot"][1] = min(entry["foot"][1], solid + 2)


# Corrida de costas (folha run_back2): poses que o desenho antigo nunca teve. `foot` = chão embaixo do meio do corpo.
RUN2 = ["run2_stand", "run2_up", "run2_air", "run2_fall", "run2_duck_0", "run2_duck_1", "run2_turn", "run2_trip"]
RUN2_K = 0.62


def run_back(images: dict) -> None:
    for i, part in grab("run_back2", list(range(8))).items():
        part = part.crop(part.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox())
        size = (round(part.width * RUN2_K), round(part.height * RUN2_K))
        canvas = Image.new("RGBA", (size[0] + 2 * M, size[1] + 2 * M))
        canvas.paste(part.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA"), (M, M))
        canvas.save(OUT / f"{RUN2[i]}.png", optimize=True)
        images[RUN2[i]] = {"size": list(canvas.size), "u": 0.66, "foot": [canvas.width // 2, M + size[1]]}


def main() -> None:
    plan = json.loads((ART / "pranchas.json").read_text())   # de qual folha e lugar sai cada pose
    OUT.mkdir(parents=True, exist_ok=True)
    old = old_points()
    by_hand = json.loads((ART / "pontos_pose.json").read_text())
    sheets = {}
    for pose, cell in plan.items():
        sheets.setdefault(cell["sheet"], {})[pose] = cell
    images = {}
    for sheet, poses in sheets.items():
        found = grab(sheet, [c["cell"] for c in poses.values()], [c["cell"] for p, c in poses.items() if (sheet, p) in ALONE])
        boxes = {pose: found[c["cell"]].getbbox() for pose, c in poses.items()}
        for pose, c in poses.items():
            im, at, d = hole(found[c["cell"]]) if sheet == "front" else (found[c["cell"]], None, 0)
            x0, y0, x1, y1 = boxes[pose]
            k = SCALE[sheet] * POSE_SCALE.get(pose, 1.0)
            part = im.crop((x0, y0, x1, y1))
            size = (round(part.width * k), round(part.height * k))
            small = part.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")
            canvas = Image.new("RGBA", (size[0] + 2 * M, size[1] + 2 * M))
            canvas.paste(small, (M, M))
            canvas.save(OUT / f"{pose}.png", optimize=True)
            bx0, by0, bx1, by1 = c["bbox"]
            # Onde o desenho antigo tinha o ponto, em fração da caixa -> mesma fração na caixa nova.
            def carry(p):
                return [round(M + (p[0] - bx0) / (bx1 - bx0) * size[0]), round(M + (p[1] - by0) / (by1 - by0) * size[1])]
            ref = old.get(c["src"], {})
            entry = {"size": list(canvas.size), "u": POSE_UNIT.get(pose, UNIT.get(sheet, 1.0))}
            foot = ref.get("foot", [(bx0 + bx1) / 2, by1])
            entry["foot"] = [carry(foot)[0], M + size[1] + round((foot[1] - by1) * c["k"] * k)]
            for key in ("mouth", "head", "body"):
                if key in ref:
                    entry[key] = carry(ref[key])
            if "hat" in ref:
                hat = dict(ref["hat"])
                hat["x"], hat["y"] = carry((hat["x"], hat["y"]))
                entry["hat"] = hat
            if "neck" in ref:
                neck = dict(ref["neck"])
                neck["x"], neck["y"] = carry((neck["x"], neck["y"]))
                entry["neck"] = neck
            # Na folha "stand" o pé antigo ficava embaixo da cabeça; aqui `foot` é sempre o meio do corpo e `head` diz onde ela está.
            if "body" in entry:
                entry["foot"][0] = entry.pop("body")[0]
            if sheet == "run":
                hx = round(canvas.width * 0.70)
                col = np.array(canvas)[:, hx - 4:hx + 5, 3].max(axis=1)
                entry["head"] = [hx, int(np.argmax(col > 120)) + 9]
            if at:
                entry["mouth"] = [round(M + (at[0] - x0) * k), round(M + (at[1] - y0) * k)]
                entry["hole_d"] = round(d * k)
            for key, (fx, fy) in FIX.get(pose, {}).items():
                spot = [round(M + fx * size[0]), round(M + fy * size[1])]
                if key in ("hat", "neck"):
                    entry[key]["x"], entry[key]["y"] = spot
                else:
                    entry[key] = spot
            # Medidos à mão no desenho novo: [x, y] ou, no chapéu e na bandana, [x, y, ângulo].
            for key, spot in by_hand.get(pose, {}).items():
                if key in ("hat", "neck"):
                    entry[key].update(zip(("x", "y", "angle"), spot))
                else:
                    entry[key] = spot
            if "hat" in entry:
                turn = np.radians(ANGLE.get(pose, entry["hat"]["angle"]))
                entry["hat"]["angle"] = ANGLE.get(pose, entry["hat"]["angle"])
                entry["hat"]["x"] = round(entry["hat"]["x"] - SINK * float(np.sin(turn)))
                entry["hat"]["y"] = round(entry["hat"]["y"] + SINK * float(np.cos(turn)))
            if "neck" in entry:
                entry["neck"]["y"] += DROP.get(pose, 0)
            images[pose] = entry
    # Pontos da bancada e da lagoa, e os rabos (arte propria): acertados sobre os desenhos antigos.
    for pose, extra in json.loads((ART / "pontos_extra.json").read_text()).items():
        images.setdefault(pose, {}).update(extra)
    clips(images)
    run_back(images)
    lines = ",\n    ".join(f'"{k}": {json.dumps(v)}' for k, v in images.items())
    DATA.write_text('{\n  "_": "Gerado por tools/tiro_jogo_art.py. Pontos em px de cada pose: foot = chao entre as patas (chef: linha da bancada), tail = raiz do rabo, lip = borda de cima dos dentes.",\n'
                    f'  "dir": "res://assets/sprites/dogs/tiro/puppy/game/",\n  "images": {{\n    {lines}\n  }}\n}}\n')
    if "--folha" in sys.argv:
        check(images, Path(sys.argv[sys.argv.index("--folha") + 1]), sheets)


def check(images: dict, out: Path, sheets: dict) -> None:
    """Folha de conferência: todas as poses na mesma escala, com os pontos marcados (chão azul, boca vermelha, chapéu roxo)."""
    out.mkdir(parents=True, exist_ok=True)
    names = [(s, list(p)) for s, p in sheets.items()]
    for page in range(0, len(names), 6):
        sheet = Image.new("RGBA", (8 * 230, 6 * 235), (200, 225, 190, 255))
        for row, (_, poses) in enumerate(names[page:page + 6]):
            for col, pose in enumerate(poses):
                im, e = Image.open(OUT / f"{pose}.png"), images[pose]
                f = 0.5 / e["u"]
                im = im.resize((round(im.width * f), round(im.height * f)), Image.LANCZOS)
                ox, oy = col * 230 + 115 - round(e["foot"][0] * f), row * 235 + 228 - round(e["foot"][1] * f)
                sheet.alpha_composite(im, (max(ox, 0), max(oy, 0)))
                d = ImageDraw.Draw(sheet)
                for key, color in [("foot", "blue"), ("mouth", "red"), ("head", "purple"), ("hat", "purple")]:
                    if key in e:
                        p = (e[key]["x"], e[key]["y"]) if key == "hat" else e[key]
                        x, y = ox + p[0] * f, oy + p[1] * f
                        d.ellipse((x - 4, y - 4, x + 4, y + 4), fill=color, outline="white")
        sheet.convert("RGB").save(out / f"conferir_{page // 6}.png")


if __name__ == "__main__":
    main()
