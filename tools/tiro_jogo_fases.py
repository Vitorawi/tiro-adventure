#!/usr/bin/env python3
"""Conjunto de joguinhos das outras fases do Tiro (Dentinhos em diante), com os MESMOS nomes de pose do bebê.
Entrada: tools/art/tiro/jogo/<corpo>/fonte/<folha>.webp (mesmas folhas e mesma ordem do bebê) e <corpo>/ajustes.json.
Saída: game/assets/sprites/dogs/tiro/<corpo>/game/<pose>.png e game/data/dog_tiro_<corpo>.json.
Os pontos (boca, chapéu, bandana, rabo...) vêm do bebê, pelo mesmo lugar da caixa do desenho, e os que caem errado são
acertados em `ajustes.json -> pontos`. Depois: godot --headless --path game --import.
Uso: python3 tools/tiro_jogo_fases.py dentinhos [--folha /tmp/conferir]"""
import json, sys
from multiprocessing import Pool
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import tiro_jogo_art as base

ROOT, ART, M = base.ROOT, base.ART, base.M
CELL = (576, 768)


def shrink(part: Image.Image, k: float) -> Image.Image:
    size = (round(part.width * k), round(part.height * k))
    canvas = Image.new("RGBA", (size[0] + 2 * M, size[1] + 2 * M))
    canvas.paste(part.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA"), (M, M))
    return canvas


def carry(ref: dict, size: tuple) -> dict:
    """Leva os pontos do desenho do bebê para o novo, na mesma fração da caixa."""
    kx, ky = (size[0] - 2 * M) / (ref["size"][0] - 2 * M), (size[1] - 2 * M) / (ref["size"][1] - 2 * M)
    spot = lambda p: [round(M + (p[0] - M) * kx, 1), round(M + (p[1] - M) * ky, 1)]
    out = {}
    for key in ("foot", "mouth", "head", "tail"):
        if key in ref:
            out[key] = [round(v) for v in spot(ref[key])]
    for key in ("hat", "neck"):
        if key in ref:
            out[key] = dict(ref[key])
            out[key]["x"], out[key]["y"] = [round(v) for v in spot((ref[key]["x"], ref[key]["y"]))]
    if "lip" in ref:
        out["lip"] = [spot(p) for p in ref["lip"]]
    return out


def one_sheet(job: tuple) -> dict:
    sheet, poses, tune, pup, out, source = job
    base.SRC = source
    images = {}
    found = base.grab(sheet, [c["cell"] for c in poses.values()], [c["cell"] for p, c in poses.items() if p in tune["sozinho"]])
    for pose, c in poses.items():
        im = found[c["cell"]]
        box = im.getbbox()
        at, d = None, 0
        if sheet == "front":
            im, at, d = base.hole(im)
        part = im.crop(box)
        if pose in tune["espelhar"]:
            part = part.transpose(Image.FLIP_LEFT_RIGHT)
        k = tune["escala"][sheet]
        small = shrink(part, k)
        entry = {"size": list(small.size), "u": tune["poses"].get(pose, tune["tamanho"][sheet])}
        entry.update(carry(pup[pose], small.size))
        if at:
            entry["mouth"] = [round(M + (at[0] - box[0]) * k), round(M + (at[1] - box[1]) * k)]
            entry["hole_d"] = round(d * k)
        if "lip" in entry:
            entry["lip"] = teeth(small, entry["u"])
            entry["mouth"] = entry["lip"][3]
        for key, spot in tune["pontos"].get(pose, {}).items():
            if key in ("hat", "neck"):
                entry.setdefault(key, dict(pup[pose].get(key, {}))).update(zip(("x", "y", "angle"), spot))
            else:
                entry[key] = spot
        small.save(out / f"{pose}.png", optimize=True)
        images[pose] = entry
    return images


def main() -> None:
    body = sys.argv[1]
    home = ART / body
    base.SRC = home / "fonte"
    out = ROOT / f"game/assets/sprites/dogs/tiro/{body}/game"
    data = ROOT / f"game/data/dog_tiro_{body}.json"
    out.mkdir(parents=True, exist_ok=True)
    tune = json.loads((home / "ajustes.json").read_text())
    pup = json.loads((ROOT / "game/data/dog_tiro_puppy.json").read_text())["images"]
    plan = json.loads((ART / "pranchas.json").read_text())
    sheets, images = {}, {}
    for pose, cell in plan.items():
        sheets.setdefault(cell["sheet"], {})[pose] = cell
    with Pool() as pool:
        for part in pool.map(one_sheet, [(s, p, tune, pup, out, base.SRC) for s, p in sheets.items()]):
            images.update(part)
    if (base.SRC / "run_back2.webp").exists():
        base.OUT, keep = out, base.OUT
        base.run_back(images)
        base.OUT = keep
    if (base.SRC / "tail.webp").exists():
        tails(images, out, tune)
    if (base.SRC / "blink.webp").exists():
        blinks(images, out, home)
    if (base.SRC / "clipes/clipes.json").exists():
        clips(images, out)
    lines = ",\n    ".join(f'"{k}": {json.dumps(v)}' for k, v in images.items())
    data.write_text('{\n  "_": "Gerado por tools/tiro_jogo_fases.py. Mesmos nomes e pontos do conjunto do bebe (dog_tiro_puppy.json).",\n'
                    f'  "dir": "res://assets/sprites/dogs/tiro/{body}/game/",\n  "images": {{\n    {lines}\n  }}\n}}\n')
    missing = [p for p in pup if p not in images]
    print(len(images), "poses;", "faltam:", missing if missing else "nenhuma")
    if "--folha" in sys.argv:
        check(images, pup, sheets, out, Path(sys.argv[sys.argv.index("--folha") + 1]))


def teeth(im: Image.Image, u: float) -> list:
    """Borda de cima dos dentes cerrados (7 pontos da esquerda para a direita): é onde a corda entra."""
    a = np.array(im).astype(int)
    white = (a[..., 3] > 200) & (a[..., :3].min(axis=2) > 175) & (a[..., 0] - a[..., 2] < 45)
    white[:, :im.width // 2] = False
    lab, n = base.nd.label(base.nd.binary_closing(white, iterations=3))
    wide = [np.ptp(np.nonzero(lab == i + 1)[1]) for i in range(n)]
    big = 1 + int(np.argmax(wide))
    ys, xs = np.nonzero(lab == big)
    top, left, right = ys.mean(), xs.min() - 50, xs.max() + 50
    near = [i for i, m in zip(range(1, n + 1), base.nd.center_of_mass(lab > 0, lab, range(1, n + 1))) if abs(m[0] - top) < 16 and left < m[1] < right]
    ys, xs = np.nonzero(np.isin(lab, near))
    out = []
    for x in np.linspace(xs.min() + 2, xs.max() - 2, 7):
        near = np.abs(xs - x) <= 2
        out.append([round(float(x), 1), round(float(ys[near].min()), 1)])
    return out


def tails(images: dict, out: Path, tune: dict) -> None:
    sheet = Image.open(base.SRC / "tail.webp").convert("RGBA")
    t, side = tune["rabo"], 190
    for i in range(8):
        x, y = i % 4 * CELL[0], i // 4 * CELL[1]
        cell = sheet.crop((x, y, x + CELL[0], y + CELL[1]))
        # O gerador solta um halo em volta do rabo: vale só o desenho.
        rgba = np.array(cell)
        body = base.nd.binary_dilation(rgba[..., 3] > 200, iterations=2)
        rgba[..., 3] = np.where(body, rgba[..., 3], 0)
        cell = Image.fromarray(rgba)
        box = cell.getchannel("A").point(lambda a: 255 if a > 90 else 0).getbbox()
        rx, ry = box[2] - t["raiz"][0], box[3] - t["raiz"][1]
        big = Image.new("RGBA", (int(side / t["escala"]), int(side / t["escala"])))
        ax, ay = int(138 / t["escala"]), int(140 / t["escala"])
        big.alpha_composite(cell.crop((box[0] - 4, box[1] - 4, box[2] + 4, box[3] + 4)), (ax - rx + box[0] - 4, ay - ry + box[1] - 4))
        big.resize((side, side), Image.LANCZOS).save(out / f"lake_tail_{i}.png", optimize=True)
        images[f"lake_tail_{i}"] = {"size": [side, side], "u": t["tamanho"], "foot": [138, 140]}


def blinks(images: dict, out: Path, home: Path) -> None:
    """Piscada: o MESMO desenho, só com os olhos da folha `blink`. `piscar.json`: {pose: {"caixa": [x, y, w, h], "olhos": [[x, y, rx, ry]]}} (olhos em px da pose)."""
    sheet = Image.open(base.SRC / "blink.webp").convert("RGBA")
    for pose, info in json.loads((home / "piscar.json").read_text()).items():
        drawn = Image.open(out / f"{pose}.png").convert("RGBA")
        x, y, w, h = info["caixa"]
        closed = sheet.crop((x, y, x + w, y + h)).resize(drawn.size, Image.LANCZOS)
        mask = Image.new("L", drawn.size)
        for ex, ey, rx, ry in info["olhos"]:
            ImageDraw.Draw(mask).ellipse((ex - rx, ey - ry, ex + rx, ey + ry), fill=255)
        mixed = Image.composite(closed, drawn, mask.filter(ImageFilter.GaussianBlur(3)))
        mixed.putalpha(drawn.getchannel("A"))
        mixed.save(out / f"{pose}_blink.png", optimize=True)
        images[f"{pose}_blink"] = dict(images[pose])


def clips(images: dict, out: Path) -> None:
    """Clipes: dos vídeos (todo vídeo começa no mesmo desenho: escala, chão e meio saem dele, uma caixa só por clipe, patas sempre
    no mesmo lugar) e `copias`, feitos com as poses das folhas enquanto não há vídeo (só apontam para o desenho, sem repetir o arquivo)."""
    import tiro_home_art as home
    plan = json.loads((base.SRC / "clipes/clipes.json").read_text())
    for clip, info in plan["videos"].items():
        frames = [alone(f) for f in home.matte(ROOT / info["video"], True)]
        rest = home.box(frames[info.get("regua", 0)])   # nos 4:3 o desenho so acerta a altura no fim: `regua` -1
        k, floor, middle = base_height(images) / (rest[3] - rest[1]), rest[3], (rest[0] + rest[2]) / 2
        boxes = [home.box(frames[i]) for i in info["quadros"]]
        x0, y0, x1, y1 = [f(b[i] for b in boxes) for i, f in enumerate((min, min, max, max))]
        for i, n in enumerate(info["quadros"]):
            drawn = frames[n].crop((x0, y0, x1, y1))
            drop = 0
            if info.get("assenta"):   # deitado de lado o video deixa um vao: o desenho inteiro desce ate encostar
                drop = max(0, floor - boxes[i][3])
                moved = Image.new("RGBA", drawn.size)
                moved.paste(drawn, (0, round(drop)))
                drawn = moved
            small = shrink(closed(drawn, boxes[i][3] >= frames[n].height - 1), k)
            small.save(out / f"{clip}_{i}.png", optimize=True)
            at = lambda p: [round(M + (p[0] - x0) * k), round(M + (p[1] + drop - y0) * k)]
            row = info["pontos"][i]
            hat, neck = dict(zip("xy", at(row["hat"]))), dict(zip("xy", at(row["neck"])))
            hat.update(angle=row["hat"][2], scale=1.0, hide=False)
            neck.update(angle=row["neck"][2], squash=row["neck"][3:5] or [1, 1], **({"back": True} if row.get("back") else {}))
            images[f"{clip}_{i}"] = {"size": list(small.size), "u": 1.0, "foot": [round(M + (middle - x0) * k), round(M + (floor - y0) * k)], "mouth": at(row["mouth"]),
                                     "hat": hat, "neck": neck}
    for clip, poses in plan["copias"].items():
        for i, pose in enumerate(poses):
            images[f"{clip}_{i}"] = {"file": pose, **images[pose]}


def alone(im: Image.Image) -> Image.Image:
    """Só o cachorro: tira riscos soltos que o recorte deixou em volta."""
    a = np.array(im)
    lab, n = base.nd.label(a[..., 3] > 30)
    if n > 1:
        area = base.nd.sum(lab > 0, lab, range(1, n + 1))
        a[..., 3] = np.where(np.isin(lab, [i + 1 for i in range(n) if area[i] > .01 * area.max()]), a[..., 3], 0)
    return Image.fromarray(a)


def closed(im: Image.Image, cut: bool) -> Image.Image:
    """A pata que passou da borda de baixo do video ganha o contorno escuro de volta."""
    if not cut:
        return im
    a = np.array(im)
    line = a[-4:, :, 3] > 120
    a[-4:, :, :3][line] = (34, 24, 20)
    solid = base.nd.binary_erosion(a[-1, :, 3] > 120, iterations=5)
    a[-3:, ~solid, 3] = 0
    return Image.fromarray(a)


def base_height(images: dict) -> float:
    """Altura dele sentado nas folhas: os clipes saem do mesmo tamanho."""
    return images["sit_7"]["foot"][1] - M


def check(images: dict, pup: dict, sheets: dict, out: Path, to: Path) -> None:
    """Conferência: bebê em cima e a fase nova embaixo, na mesma escala do jogo, com os pontos marcados."""
    to.mkdir(parents=True, exist_ok=True)
    for page, group in enumerate([list(sheets.items())[i:i + 3] for i in range(0, len(sheets), 3)]):
        sheet = Image.new("RGBA", (8 * 250, 6 * 265), (200, 225, 190, 255))
        for row, (_, poses) in enumerate(group):
            for col, pose in enumerate(poses):
                for line, (folder, table) in enumerate([(base.OUT, pup), (out, images)]):
                    im, e = Image.open(folder / f"{pose}.png").convert("RGBA"), table[pose]
                    f = 0.52 / e["u"]
                    im = im.resize((round(im.width * f), round(im.height * f)), Image.LANCZOS)
                    ox, oy = col * 250 + 125 - round(e["foot"][0] * f), (row * 2 + line) * 265 + 258 - round(e["foot"][1] * f)
                    layer = Image.new("RGBA", sheet.size)
                    layer.paste(im, (ox, oy))
                    sheet.alpha_composite(layer)
                    d = ImageDraw.Draw(sheet)
                    for key, color in [("foot", "blue"), ("mouth", "red"), ("head", "purple"), ("hat", "magenta"), ("neck", "green"), ("tail", "white")]:
                        if key in e:
                            p = (e[key]["x"], e[key]["y"]) if key in ("hat", "neck") else e[key]
                            x, y = ox + p[0] * f, oy + p[1] * f
                            d.ellipse((x - 4, y - 4, x + 4, y + 4), fill=color, outline="white")
                    for p in e.get("lip", []):
                        d.ellipse((ox + p[0] * f - 1, oy + p[1] * f - 1, ox + p[0] * f + 1, oy + p[1] * f + 1), fill="red")
        sheet.convert("RGB").save(to / f"conferir_{page}.png")


if __name__ == "__main__":
    main()
