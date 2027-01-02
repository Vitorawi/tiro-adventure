#!/usr/bin/env python3
"""Folhas do Tiro da home numa fase, a partir dos vídeos do Scenario (fundo liso, câmera parada, início = fim).

Entrada: tools/art/tiro/home/<fase>/fonte/<clipe>.mp4
Saída:   game/assets/sprites/dogs/tiro/<fase>/home/<clipe>.png e game/data/dog_home_<fase>.json (GERADOS, não editar à mão).
Uso:     python3 tools/tiro_home_art.py [fase] [--only=clipe,clipe]    (padrão: dentinhos; precisa de ffmpeg, numpy, Pillow e scipy); depois `--import` e
         `python3 tools/web_lossy_imports.py`.
Outra fase: os números abaixo são os do Dentinhos; só o que for diferente vai em tools/art/tiro/home/<fase>/ajustes.json
         ({"home": {"TALL": 600, "CLIPS": {...}}, "roupas": {"ITEMS": {...}}}).

Todo vídeo começa no mesmo desenho, então a escala e o chão saem do primeiro quadro da respiração e valem para todos:
as patas ficam no mesmo lugar em todos os clipes. Nenhum quadro é esticado ou torcido.
"""
import json, subprocess, sys, tempfile
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parent.parent
PHASE = next((a for i, a in enumerate(sys.argv) if i and a[:1] != "-" and sys.argv[i - 1] != "--conferir"), "dentinhos")
CANVAS = (1016, 857)        # o mesmo quadro virtual da home do filhote
CENTER_X, FOOT_Y, TALL = 507, 734, 575   # o filhote tem 529 de altura; no Dentinhos ele é um pouco maior
HEAD = 0.56                 # até onde vai a cabeça (parte da altura dele)
STEP = 1 / 12               # o modelo desenha em passos alternados: 1 quadro a cada 2
# clipe: (altura do cachorro na folha em px, último quadro usado; depois dele o vídeo fica parado)
CLIPS = {"idle_breathe": (470, 47), "head_tilt": (400, 41), "close_eyes": (400, 43), "sad": (400, 38), "lick_paw": (400, 40),
         "pet_head": (400, 40)}
SHEET = {"idle_breathe": "breathe"}   # outro nome: o web_lossy_imports guarda `idle_breathe.png` sem perda
# Partes de um vídeo só (barriga para cima): clipe: (vídeo, altura na folha, primeiro e último quadro).
PARTS = {"belly_enter": ("belly", 400, 10, 25), "belly_loop": ("belly", 400, 36, 59), "belly_exit": ("belly", 400, 71, 85)}
# Deitado ele é mais comprido que a tela: encolhe por igual (o desenho inteiro) enquanto rola, e volta ao sentar.
LYING = 0.74
ROLL = (12, 22, 72, 83)     # quadros em que começa e termina de deitar, e de levantar
# Clipes com uma ordem própria de quadros do vídeo: clipe: (vídeo, altura na folha, quadros, segundos por quadro).
# Um quadro (a, b, t) mistura dois desenhos do cachorro parado: é a tigela aparecendo e sumindo, inteira.
ORDERS = {
    "eat_enter": ("eat", 400, [0, 1, (2, 11, .35), (2, 11, .7)] + list(range(11, 26)), STEP),
    "eat_loop": ("eat", 400, list(range(26, 42)), STEP),
    "eat_exit": ("eat", 400, list(range(42, 65)) + [(72, 64, .7), (72, 64, .35), 72, 73], STEP),
    "sleep_enter": ("sleep", 400, list(range(10, 41)), STEP),
    "sleep_loop": ("sleep", 400, list(range(41, 58)), 0.13),
    "sleep_exit": ("sleep", 400, list(range(73, 92)), STEP),
    "bath": ("bath", 400, list(range(0, 21)) + list(range(19, 11, -1)) + list(range(34, 39)) + [7, 5, 4, 3, 2, 1, 0], STEP),
    "play_ball": ("play_ball", 400, list(range(0, 48)), STEP),
}
PROPS = {"bath": "foam", "play_ball": "ball", "eat": "bowl"}     # o que vem junto com ele no vídeo
BUBBLE = (226, 240, 252)     # cor da bolha de sabão: o miolo dela é transparente
# O que ainda não foi desenhado nesta fase -> o clipe que entra no lugar.
ALIASES = {}   # os do filhote (PUPPY_ALIASES) já servem; aqui só o que for diferente
REACTIONS = {}


def adjust(names, part):
    """Troca os números de um script pelos da fase (ajustes.json); chaves com número voltam a ser número."""
    file = ROOT / f"tools/art/tiro/home/{PHASE}/ajustes.json"
    for name, value in (json.loads(file.read_text(encoding="utf-8")).get(part, {}) if file.exists() else {}).items():
        if name not in names:
            sys.exit(f"{file}: {part}.{name} não existe")
        names[name] = {int(k) if k.isdigit() else k: v for k, v in value.items()} if isinstance(value, dict) else value


adjust(globals(), "home")


def ear_tip(a, pad=24):
    """A ponta da orelha encosta na beirada do vídeo: abre espaço dos lados e fecha a ponta, arredondada e com contorno."""
    ground = np.median(a[:a.shape[0] // 20].reshape(-1, 3), 0)
    out = np.tile(ground, (a.shape[0], a.shape[1] + pad * 2, 1))
    out[:, pad:-pad] = a
    rows = np.where(np.abs(a[:, 1] - ground).max(1) > 60)[0]
    if len(rows) < 3:
        return out
    top, end = rows.min(), rows.max()
    middle, half = (top + end) / 2, (end - top) / 2 + .5
    for y in range(top, end + 1):
        reach = min(half * .55, 9) * (1 - ((y - middle) / half) ** 2) ** .5
        for i in range(pad):
            inside = min(1.0, max(0.0, reach - i))
            ink = min(1.0, max(0.0, i - reach + 2.4))      # contorno escuro de 2 px por fora
            color = a[y, 1] * (1 - ink) + np.array([38, 22, 14]) * ink
            out[y, pad - 1 - i] = out[y, pad - 1 - i] * (1 - inside) + color * inside
    return out


def matte(path, wide=False, prop=""):
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), tmp + "/%03d.png"], check=True)
        files = sorted(Path(tmp).glob("*.png"))[1::2]
        out, ground, start = [], None, None
        for file in files:
            a = np.asarray(Image.open(file).convert("RGB")).astype(float)
            h = a.shape[0]
            if wide:
                a = ear_tip(a)
            k = h / 720
            if ground is None:
                ground = np.median(a[:h // 20].reshape(-1, 3), 0)
                start = a
            if prop == "foam":
                move = feet_shift(a, start)
                a = cap_foam(a, ground)
                a = np.roll(a, -move, 0) if move > 0 else a
                a[-max(1, move):] = ground if move > 0 else a[-1:]
            elif prop == "ball":
                a = close_ball(a, ground)
            elif prop == "bowl":
                a = close_bowl(a, ground)
            lab, _ = nd.label(np.abs(a - ground).max(2) <= 60)
            border = np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])
            fg = nd.binary_opening(~np.isin(lab, border[border > 0]), iterations=max(1, int(k)))
            lab, n = nd.label(fg)
            sizes = nd.sum(fg, lab, range(1, n + 1))
            fg = np.isin(lab, 1 + np.where(sizes > 250)[0]) if prop == "ball" else lab == 1 + np.argmax(sizes)
            alpha = np.clip(nd.gaussian_filter(fg.astype(float), .7 * k) * 2 - .9, 0, 1)
            core = nd.distance_transform_edt(fg) > 1.5 * k      # cor da borda vem de dentro, sem o cinza
            i = nd.distance_transform_edt(~core, return_distances=False, return_indices=True)
            color = np.where(core[..., None], a, a[i[0], i[1]])
            full = np.dstack([color, alpha * 255])
            if prop == "foam":
                if not out:
                    dog = full[..., 3] > 128
                full = foam(a, ground, full, 40, dog)
            out.append(Image.fromarray(full.clip(0, 255).astype("uint8"), "RGBA"))
        return out


INK = np.array([38.0, 26, 22])


def feet_shift(a, first):
    """A câmera escorrega no fim do banho: quanto o desenho inteiro desceu (linha das patas)."""
    def line(f):
        return np.where((f[:, 200:440, 0] - f[:, 200:440, 2] > 70).sum(1) > 20)[0].max()
    return int(line(a) - line(first))


def close_ball(a, ground):
    """A bola passa uns pixels abaixo do vídeo: fecha o arco de baixo com a cor de dentro e o contorno."""
    h, w = a.shape[:2]
    m = (a.max(2) - a.min(2) > 110) & (np.abs(a - ground).max(2) > 60)
    m &= ~((a[..., 0] > a[..., 1] + 25) & (a[..., 1] > a[..., 2] + 25) & (a[..., 0] - a[..., 1] < 150) & (a[..., 1] < 190))   # pelo
    lab, n = nd.label(nd.binary_closing(nd.binary_opening(m[h - 160:], iterations=2), iterations=3))
    out = np.concatenate([a, np.tile(ground, (14, w, 1))])
    if not n:
        return out
    sizes = nd.sum(lab > 0, lab, range(1, n + 1))
    if sizes.max() < 150:
        return out
    ys, xs = np.where(lab == 1 + np.argmax(sizes))
    ys = ys + h - 160
    # círculo pelas bordas da esquerda e da direita de cada linha
    pts = []
    for y in range(ys.min() + 4, h - 3):
        row = xs[ys == y]
        if len(row) > 3:
            pts += [(x, y) for x in (row.min(), row.max()) if 3 < x < w - 4]
    if len(pts) < 20:
        return out
    pts = np.array(pts, float)
    for _ in range(4):
        sol = np.linalg.lstsq(np.c_[pts * 2, np.ones(len(pts))], (pts ** 2).sum(1), rcond=None)[0]
        r = (sol[2] + sol[0] ** 2 + sol[1] ** 2) ** .5
        off = np.abs(np.hypot(pts[:, 0] - sol[0], pts[:, 1] - sol[1]) - r)
        if (off < 3).sum() < 12:
            break
        pts = pts[off < max(3, np.median(off) * 2)]
    cx, cy, r = sol[0], sol[1], r + 2.5
    if not 62 < r < 88:
        return out
    yy, xx = np.mgrid[h - 3:h + 14, 0:w]
    d = np.hypot(xx - cx, yy - cy)
    src = np.clip((cx + (xx - cx) * .96), 0, w - 1).astype(int)
    color = a[h - 5][src]
    ink = np.clip(d - r + 4, 0, 1)[..., None]
    color = color * (1 - ink) + INK * ink
    cover = np.clip(r - d + .5, 0, 1)[..., None] * ((yy >= h - 3) & (d > 0))[..., None]
    out[h - 3:] = out[h - 3:] * (1 - cover) + color * cover
    return out


def close_bowl(a, ground):
    """A tigela encosta na beirada de baixo do vídeo: fecha com a base arredondada e o contorno."""
    h, w = a.shape[:2]
    out = np.concatenate([a, np.tile(ground, (8, w, 1))])
    row = a[h - 3]
    green = np.where((row[:, 1] > row[:, 0] + 15) & (row[:, 1] > 90))[0]
    if len(green) < 60:
        return out
    x0, x1 = green.min() - 3, green.max() + 3
    for i in range(7):
        inset = round((i / 6) ** 2 * 9)
        line = a[h - 3, x0:x1 + 1] * (.9 - .03 * i)
        ink = min(1, max(0, (i - 2) / 2))
        line = line * (1 - ink) + INK * ink
        line[:inset + 3], line[len(line) - inset - 3:] = INK, INK
        out[h - 1 + i, x0 + inset:x1 + 1 - inset] = line[inset:len(line) - inset]
    return out


def foam(a, ground, rgba, pad, dog):
    """Espuma e bolhas soltas: o que é claro e azulado fora do cachorro entra com a transparência da própria bolha."""
    light = np.clip(((a - ground) / (np.array(BUBBLE) - ground)).min(2) * 1.25 - .05, 0, 1)
    dark = np.clip((ground - a).max(2) / 90 - .12, 0, 1)
    solid = rgba[..., 3] / 255
    white = nd.binary_opening((a[..., 2] > a[..., 0] + 4) & (a.mean(2) > 165), iterations=2)
    lab, n = nd.label(white)
    if n:
        white = lab == 1 + np.argmax(nd.sum(white, lab, range(1, n + 1)))
    lump = nd.binary_closing(white, iterations=2)
    # a espuma fina na frente da cabeça tem quase a cor do fundo: ali o desenho é inteiro
    dog = dog & (np.arange(len(dog))[:, None] < 200)
    veil = dog & (a.mean(2) > ground.mean() + 5) & (a[..., 2] > a[..., 0] - 4)
    veil = nd.binary_opening(veil)
    gap = nd.binary_closing(veil | (solid > .9), iterations=5) & nd.binary_dilation(veil, iterations=9)
    middle = np.zeros(dog.shape, bool)
    middle[:, 250:392] = True              # no alto da cabeça o vão entre a espuma e o pelo é maior
    gap |= nd.binary_closing(veil | (solid > .9), iterations=13) & nd.binary_dilation(veil, iterations=24) & middle
    veil = (veil | gap) & dog & (solid < .95)
    lab, n = nd.label(veil)
    for k, spot in enumerate(nd.find_objects(lab), 1):
        if (lab[spot] == k).sum() < 120:
            veil[spot][lab[spot] == k] = False
    solid = np.maximum(solid, nd.gaussian_filter(veil.astype(float), .6) * nd.binary_dilation(veil))
    near = nd.binary_dilation(lump, iterations=34)
    grey = np.abs(a - ground).max(2) < 46
    # só é bolha se for cinza-azulado como o fundo; o pelo é laranja ou preto
    cold = (a[..., 0] - a[..., 2] < 22) & (a.mean(2) > 110)
    top = np.where(a.shape[0] * .36 > np.arange(a.shape[0]), 1, 0)[:, None].astype(bool)
    film = cold & ~nd.binary_erosion(lump, iterations=2) & (near & top | (solid < .05)) & ~dog      # por cima dele a espuma é inteira
    bubble = np.maximum(light, .16 * (solid > .5))
    alpha = np.where(film, np.where(solid > .05, np.minimum(solid, np.maximum(bubble, dark * .5)), light), solid)
    # fora do cachorro só bolhas de verdade, com um anel claro
    free = nd.binary_closing(nd.binary_dilation((light > .22) & (solid < .05)), iterations=3)
    lab, n = nd.label(free)
    keep = np.zeros(n + 1, bool)
    for k, spot in enumerate(nd.find_objects(lab), 1):
        part = lab[spot] == k
        touches = spot[0].start <= pad + 1
        keep[k] = part.sum() > 60 and light[spot][part].max() > .45 and not touches
    alpha = np.where((solid < .05) & ~nd.binary_fill_holes(keep[lab]), 0, alpha)
    inner = nd.binary_fill_holes(keep[lab]) & (solid < .05)
    alpha = np.where(inner, np.maximum(alpha, .14), alpha)
    t = np.maximum(alpha, .05)[..., None]
    clear = np.clip((a - ground * (1 - t)) / t, 0, 255)          # a cor sem o cinza do fundo
    clear = np.where(film[..., None] | inner[..., None], clear * .5 + np.array(BUBBLE) * .5, rgba[..., :3])
    clear = np.where(veil[..., None], a, clear)
    return np.dstack([clear, alpha * 255])


def cap_foam(a, ground, pad=40):
    """A espuma passa do alto do vídeo: uma bolha inteira, copiada do próprio vídeo, fecha o corte."""
    out = np.concatenate([np.tile(ground, (pad, a.shape[1], 1)), a])
    cut = np.where(np.abs(a[1] - ground).max(1) > 40)[0]
    cut = cut[(cut > 250) & (cut < 400)]
    if len(cut) < 8:
        return out
    cx, r = (cut.min() + cut.max()) / 2, max(13, len(cut) / 2 + 2)
    yy, xx = np.mgrid[0:pad + 14, 0:a.shape[1]]
    d = np.hypot(xx - cx, yy - (pad + 2)) / r
    body = ground * .9 + np.array(BUBBLE) * .1
    shade = np.clip(.5 + (yy - pad - 2) / r * .3 + (xx - cx) / r * .12, 0, 1)[..., None]
    color = body * (1 - shade * .25) + np.array(BUBBLE) * shade * .25
    rim = np.clip(1 - np.abs(d - .9) / .1, 0, 1)[..., None]
    color = color * (1 - rim * .75) + np.array([236, 245, 252.]) * rim * .75
    shine = np.clip(1.4 - np.hypot(xx - cx + r * .38, yy - pad - 2 + r * .4) / (r * .18), 0, 1)[..., None]
    color = color * (1 - shine) + 252 * shine
    cover = (np.clip((1 - d) * r + .5, 0, 1) * np.clip((pad + 8 - yy) / 8, 0, 1))[..., None]
    out[:pad + 14] = out[:pad + 14] * (1 - cover) + color * cover
    return out


def lying(i):
    down, flat, rise, up = ROLL
    t = min(1, max(0, (i - down) / (flat - down))) - min(1, max(0, (i - rise) / (up - rise)))
    return 1 - (1 - LYING) * t * t * (3 - 2 * t)


def shrink(f, factor, c, dx, dy, size):
    """Reduz com filtro bom (Lanczos), mantendo a fração de pixel da posição."""
    back = 1 / factor
    area = (c[0] - dx * back, c[1] - dy * back, c[0] + (size[0] - dx) * back, c[1] + (size[1] - dy) * back)
    pad = 8
    canvas = Image.new("RGBA", (f.width + pad * 2, f.height + pad * 2))
    canvas.paste(f, (pad, pad))
    return canvas.resize(size, Image.LANCZOS, box=tuple(v + pad for v in area))


def mix(a, b, t):
    """Mistura dois quadros dele parado (só o que aparece entre um e outro muda)."""
    a, b = (np.asarray(f).astype(float) for f in (a, b))
    alpha = a[..., 3:] * (1 - t) + b[..., 3:] * t
    color = (a[..., :3] * a[..., 3:] * (1 - t) + b[..., :3] * b[..., 3:] * t) / np.maximum(alpha, 1)
    return Image.fromarray(np.dstack([color, alpha]).clip(0, 255).astype("uint8"), "RGBA")


def box(im):
    return im.getchannel("A").point(lambda v: 255 * (v > 8)).getbbox()


def main():
    source = ROOT / f"tools/art/tiro/home/{PHASE}/fonte"
    target = ROOT / f"game/assets/sprites/dogs/tiro/{PHASE}/home"
    target.mkdir(parents=True, exist_ok=True)
    clips = {}
    jobs = [(name, name, tall, range(last + 1), STEP) for name, (tall, last) in CLIPS.items()]
    jobs += [(name, video, tall, range(first, last + 1), STEP) for name, (video, tall, first, last) in PARTS.items()]
    jobs += [(name, *part) for name, part in ORDERS.items()]
    only = next((a[7:].split(",") for a in sys.argv if a.startswith("--only=")), None)
    data_file = ROOT / f"game/data/dog_home_{PHASE}.json"
    if only:        # só estes clipes: o resto fica como está no JSON
        clips = json.loads(data_file.read_text(encoding="utf-8"))["clips"]
        jobs = [job for job in jobs if job[0] in only]
    videos = {}
    for name, video, tall, order, seconds in jobs:
        wide = video == "belly"
        if video not in videos:
            videos = {video: matte(source / f"{video}.mp4", wide, PROPS.get(video, ""))}
        b, h = box(videos[video][0]), videos[video][0].height     # sentado, no começo do vídeo: escala, chão e meio
        rest = (b[3] - b[1], b[3], (b[0] + b[2]) / 2)
        scale = tall / TALL     # px da folha por px do quadro virtual
        frames, spots = [], []
        unique = list(dict.fromkeys(order))
        for i in unique:
            f = videos[video][i] if isinstance(i, int) else mix(videos[video][i[0]], videos[video][i[1]], i[2])
            factor = tall / rest[0] * (lying(i) if wide else 1.0)
            c = box(f)
            c = (max(0, c[0] - 3), max(0, c[1] - 3), min(f.width, c[2] + 3), min(f.height, c[3] + 3))
            x, y = CENTER_X * scale + (c[0] - rest[2]) * factor, FOOT_Y * scale + (c[1] - rest[1]) * factor
            # posição inteira na folha: o resto da conta vai no recorte, para as patas não tremerem
            left, top = int(x // 1), int(y // 1)
            w, tall_px = int((c[2] - c[0]) * factor + 2), int((c[3] - c[1]) * factor + 2)
            frames.append(shrink(f, factor, c, x - left, y - top, (w, tall_px)))
            spots.append((left, top))
        x0, y0 = min(p[0] for p in spots), min(p[1] for p in spots)
        size = (max(p[0] + f.width for p, f in zip(spots, frames)) - x0, max(p[1] + f.height for p, f in zip(spots, frames)) - y0)
        columns = max(1, min(4000 // size[0], round((len(frames) * size[1] / size[0]) ** .5)))
        sheet = Image.new("RGBA", (columns * size[0], -(-len(frames) // columns) * size[1]))
        for i, (f, p) in enumerate(zip(frames, spots)):
            sheet.paste(f, (i % columns * size[0] + p[0] - x0, i // columns * size[1] + p[1] - y0))
        sheet.save(target / f"{SHEET.get(name, name)}.png")
        if name == "idle_breathe":      # o rostinho do alto da tela: a cabeça do primeiro quadro
            frames[0].crop((0, 0, frames[0].width, round(HEAD * tall))).save(target / "head.png")
        clips[name] = {"sheet": SHEET.get(name, name), "cell": list(size), "columns": columns, "at": [x0, y0],
                       "canvas": [round(CANVAS[0] * scale, 2), round(CANVAS[1] * scale, 2)],
                       "order": [unique.index(i) for i in order], "seconds": round(seconds, 4)}
        print(name, len(frames), sheet.size, "%.0f MB" % (sheet.width * sheet.height * 4 / 1e6))
    data = {"_leia": "GERADO por tools/tiro_home_art.py.", "dir": f"res://assets/sprites/dogs/tiro/{PHASE}/home/",
            "portrait": f"res://assets/sprites/dogs/tiro/{PHASE}/home/head.png", "clips": clips, "aliases": ALIASES, "reactions": REACTIONS}
    text = json.dumps(data, ensure_ascii=False, indent=2)
    import re
    text = re.sub(r"\[\s+([^\[\]]*?)\s+\]", lambda m: "[" + re.sub(r"\s+", " ", m.group(1)) + "]", text)
    data_file.write_text(text + "\n", encoding="utf-8")


if __name__ == "__main__":
    sys.exit(main())
