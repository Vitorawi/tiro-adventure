"""O Tiro do passeio de coleira de uma fase (Dentinhos em diante).

  python3 tools/tiro_passeio_fases.py dentinhos [--folha /tmp/prancha.png]

Entrada (tools/art/tiro/passeio/<fase>/fonte/): corrida.mp4 e andar.mp4 (vídeos do Scenario, ele no lugar, fundo cinza),
acoes.webp (4x4) e paradas.webp (4x2). Ajustes em ajustes.json: trecho do laço, escala e pontos acertados à mão.
Saída: game/assets/sprites/dogs/tiro/<fase>/walk/tiro_*.png e game/data/dog_walk_<fase>.json.
A tela de cada desenho é a mesma do filhote (306x248 no passeio de plataforma, pé em 162,229), por isso cabe nos mesmos lugares.
"""
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parents[1]
RUN_BOX, RUN_FOOT = (306, 248), (162, 229)       # igual a data/leash_course_art.json
OLD_BOX, OLD_FOOT = (304, 255), (152, 249)       # passeios antigos: 1,5x a tela do filhote, patas embaixo
BODY_X = 150                                     # meio do corpo na tela de plataforma
CENTER = (162, 137)                              # meio da bolinha (pulo duplo)
ACTIONS = ["takeoff", "rise", "apex", "fall", "land", "flip_0", "flip_1", "flip_2",
           "crawl_0", "crawl_1", "slide", "hurt", "wet", "fly", "sniff", "dig"]
STILLS = ["greet_0", "greet_1", "proud", "sulk", "scared_0", "pull_0", "sniff_0", "sniff_1"]


def video(path: Path, first: int, count: int, step: int) -> list:
    size = (640, 480)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                         capture_output=True, check=True).stdout
    frames = np.frombuffer(raw, np.uint8).reshape(-1, size[1], size[0], 3)
    return [cut_grey(frames[first + i * step].astype(float)) for i in range(count)]


def cut_grey(a: np.ndarray) -> Image.Image:
    """Tira o fundo cinza, inclusive os vãos entre as pernas; a cor da borda vem de dentro do desenho."""
    ground = np.median(a[:24].reshape(-1, 3), 0)
    near = np.abs(a - ground).max(2)
    lab, n = nd.label(near <= 42)
    border = np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])
    out = np.isin(lab, border[border > 0])
    low = np.nonzero(~out)[0]
    low = low.min() + .76 * np.ptp(low)                       # abaixo daqui só há pernas: qualquer cinza é fundo
    for i in range(1, n + 1):
        if i in border:
            continue
        hole = lab == i
        if hole.sum() >= 10 and nd.center_of_mass(hole)[0] > low:
            out |= nd.binary_dilation(hole, iterations=2) & (near <= 62)
    fg = nd.binary_opening(~out, iterations=1)
    lab, n = nd.label(fg)
    fg = lab == (1 + np.argmax(nd.sum(fg, lab, range(1, n + 1))))
    alpha = np.clip(nd.gaussian_filter(fg.astype(float), .7) * 2 - .9, 0, 1)
    core = nd.distance_transform_edt(fg) > 1.5
    i = nd.distance_transform_edt(~core, return_distances=False, return_indices=True)
    color = np.where(core[..., None], a, a[i[0], i[1]])
    return Image.fromarray(np.dstack([color, alpha * 255]).astype("uint8"), "RGBA")


def sheet(path: Path, cols: int, rows: int) -> list:
    """Um recorte por célula: cada mancha vai para a célula onde cai o seu meio (gotas e terra vão junto)."""
    im = Image.open(path).convert("RGBA")
    a = np.array(im)
    lab, n = nd.label(nd.binary_dilation(a[..., 3] > 40, iterations=2))
    sizes = nd.sum(a[..., 3] > 40, lab, range(1, n + 1))
    mids = nd.center_of_mass(a[..., 3] > 40, lab, range(1, n + 1))
    w, h = im.width / cols, im.height / rows
    out = []
    for c in range(cols * rows):
        ids = [i + 1 for i in range(n) if sizes[i] >= 60 and int(mids[i][1] // w) + int(mids[i][0] // h) * cols == c]
        big = max(ids, key=lambda i: sizes[i - 1])
        one = a.copy()
        one[~np.isin(lab, ids), 3] = 0
        one[one[..., 3] < 12] = 0
        ys, xs = np.nonzero((lab == big) & (a[..., 3] > 40))
        out.append((Image.fromarray(one), (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)))
    return out


def shrink(im: Image.Image, k: float) -> Image.Image:
    return im.convert("RGBa").resize((round(im.width * k), round(im.height * k)), Image.LANCZOS).convert("RGBA")


def put(im: Image.Image, k: float, at: tuple, to: tuple, box: tuple, name: str) -> Image.Image:
    """Diminui e põe o ponto `at` do desenho em cima do ponto `to` da tela."""
    small = shrink(im, k)
    page = Image.new("RGBA", box)
    off = (round(to[0] - at[0] * k), round(to[1] - at[1] * k))
    inside = small.getchannel("A").point(lambda v: 255 if v > 30 else 0).getbbox()
    if inside[0] + off[0] < 0 or inside[1] + off[1] < 0 or inside[2] + off[0] > box[0] or inside[3] + off[1] > box[1]:
        print("AVISO: não coube", name, [inside[0] + off[0], inside[1] + off[1], inside[2] + off[0], inside[3] + off[1]], box)
    page.paste(small, off)
    return page


def warm(ims: list) -> np.ndarray:
    """Cor média do pelo dourado."""
    px = np.concatenate([np.array(im).reshape(-1, 4) for im in ims]).astype(float)
    gold = (px[:, 3] > 250) & (px[:, 0] > 170) & (px[:, 1] > 90) & (px[:, 1] < px[:, 0] * .8) & (px[:, 2] < px[:, 1] * .75)
    return px[gold, :3].mean(0)


def same_gold(pages: dict, like: list, names: list) -> None:
    """As folhas saem um pouco mais pálidas que os vídeos: só o dourado muda, o resto do desenho fica igual."""
    shift = warm(like) - warm([pages[n] for n in names])
    for n in names:
        a = np.array(pages[n]).astype(float)
        gold = np.clip((a[..., 0] - a[..., 2] - 30) / 90, 0, 1) * np.clip((a[..., 1] - a[..., 2]) / 25, 0, 1)
        a[..., :3] = np.clip(a[..., :3] + gold[..., None] * shift, 0, 255)
        pages[n] = Image.fromarray(a.astype("uint8"), "RGBA")


def collar(im: Image.Image, near: list = None) -> list:
    """A argola: a ponta de baixo, na frente, da faixa vermelha. `near` = procurar só em volta deste ponto."""
    a = np.array(im).astype(int)
    if near:
        ys, xs = np.ogrid[:a.shape[0], :a.shape[1]]
        a[(xs - near[0]) ** 2 + (ys - near[1]) ** 2 > 28 ** 2] = 0
    red = (a[..., 3] > 200) & (a[..., 0] > 105) & (a[..., 1] < a[..., 0] * .36) & (a[..., 2] < a[..., 0] * .40)
    lab, n = nd.label(nd.binary_dilation(red, iterations=3))
    if n == 0:
        return [im.width // 2, im.height // 2]
    big = 1 + int(np.argmax(nd.sum(red, lab, range(1, n + 1))))
    ys, xs = np.nonzero(red & (lab == big))
    tip = np.argsort(xs + ys)[int(len(xs) * .85):]
    return [int(round(xs[tip].mean())), int(round(ys[tip].mean() + 3))]


def main() -> None:
    phase = sys.argv[1]
    src = ROOT / "tools/art/tiro/passeio" / phase
    tune = json.loads((src / "ajustes.json").read_text())
    out = ROOT / "game/assets/sprites/dogs/tiro" / phase / "walk"
    out.mkdir(parents=True, exist_ok=True)
    pages, images = {}, {}

    for name, key, box, foot, mid in (("run", "corrida", RUN_BOX, RUN_FOOT, BODY_X), ("walk", "andar", OLD_BOX, OLD_FOOT, OLD_FOOT[0])):
        t = tune[key]
        frames = video(src / "fonte" / (key + ".mp4"), t["inicio"], t["quadros"], t.get("passo", 1))
        boxes = [f.getbbox() for f in frames]
        floor = max(b[3] for b in boxes)                                       # o chão é um só: ele sobe e desce como no vídeo
        middle = np.mean([(b[0] + b[2]) / 2 for b in boxes])
        for i, f in enumerate(frames):
            pages[f"tiro_{name}_{i}"] = put(f, t["escala"], (middle, floor), (mid, foot[1]), box, f"{name}_{i}")
    for (im, b), name in zip(sheet(src / "fonte/acoes.webp", 4, 4), ACTIONS):
        k = tune["acoes"]["escala"] * tune["acoes"].get(name, 1.0)
        mid = (b[0] + b[2]) / 2
        if name.startswith("flip"):
            pages["tiro_" + name] = put(im, k, (mid, (b[1] + b[3]) / 2), CENTER, RUN_BOX, name)
        else:
            pages["tiro_" + name] = put(im, k, (mid, b[3]), (BODY_X, RUN_FOOT[1]), RUN_BOX, name)
    for (im, b), name in zip(sheet(src / "fonte/paradas.webp", 4, 2), STILLS):
        pages["tiro_" + name] = put(im, tune["paradas"]["escala"], ((b[0] + b[2]) / 2, b[3]), OLD_FOOT, OLD_BOX, name)

    moving = [n for n in pages if n[5:8] in ("run", "wal")]
    same_gold(pages, [pages[n] for n in moving], [n for n in pages if n not in moving])
    for name, page in pages.items():
        page.save(out / (name + ".png"))
        run = page.size == RUN_BOX
        images[name] = {"size": list(page.size), "foot": list(RUN_FOOT if run else OLD_FOOT),
                        "collar": tune.get("coleira", {}).get(name) or collar(page, tune[{"run": "corrida", "wal": "andar"}[name[5:8]]]["argola"] if name in moving else None)}
        if run:
            images[name]["k"] = round(tune["andar"]["escala"] / tune["corrida"]["escala"] * RUN_BOX[1] / OLD_BOX[1], 3)   # altura da tela nos passeios antigos
        if "flip" in name:
            images[name]["center"] = list(CENTER)
    data = {"_": "Gerado por tools/tiro_passeio_fases.py. 3 px = 1 unidade; mesmas telas do filhote.",
            "head": tune["cabeca"], "run_frames": tune["corrida"]["quadros"], "walk_frames": tune["andar"]["quadros"], "images": images}
    (ROOT / f"game/data/dog_walk_{phase}.json").write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n")
    print(len(pages), "desenhos")
    if "--folha" in sys.argv:
        check(pages, images, tune["cabeca"], Path(sys.argv[sys.argv.index("--folha") + 1]))


def check(pages: dict, images: dict, head: list, to: Path) -> None:
    cols, cw, ch = 8, 312, 270
    page = Image.new("RGBA", (cols * cw, -(-len(pages) // cols) * ch), (150, 190, 150, 255))
    pen = ImageDraw.Draw(page)
    for i, (name, im) in enumerate(pages.items()):
        x, y = i % cols * cw, i // cols * ch + 12
        page.alpha_composite(im, (x, y))
        pen.text((x + 4, y - 10), name, fill="black")
        cx, cy = images[name]["collar"]
        pen.ellipse((x + cx - 4, y + cy - 4, x + cx + 4, y + cy + 4), fill=(0, 200, 255, 255))
        pen.line((x, y + images[name]["foot"][1], x + 300, y + images[name]["foot"][1]), fill=(255, 255, 255, 120))
        if name == "tiro_run_0":
            pen.rectangle((x + head[0], y + head[1], x + head[0] + head[2], y + head[1] + head[3]), outline="blue")
    page.convert("RGB").save(to)


if __name__ == "__main__":
    main()
