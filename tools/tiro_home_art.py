#!/usr/bin/env python3
"""Folhas do Tiro da home numa fase, a partir dos vídeos do Scenario (fundo liso, câmera parada, início = fim).

Entrada: tools/art/tiro/home/<fase>/fonte/<clipe>.mp4
Saída:   game/assets/sprites/dogs/tiro/<fase>/home/<clipe>.png e game/data/dog_home_<fase>.json (GERADOS, não editar à mão).
Uso:     python3 tools/tiro_home_art.py [fase]    (padrão: dentinhos; precisa de ffmpeg, numpy, Pillow e scipy); depois `--import` e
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
# Dormindo enquanto não há o desenho dele deitado: os olhinhos fechados, respirando.
EXTRA = {
    "sleep_enter": ("close_eyes", list(range(0, 13)), STEP),
    "sleep_loop": ("close_eyes", list(range(13, 35)) + list(range(33, 13, -1)), 0.13),
    "sleep_exit": ("close_eyes", list(range(13, 1, -1)), STEP),
}
# O que ainda não foi desenhado nesta fase -> o clipe que entra no lugar.
ALIASES = {}   # os do filhote (PUPPY_ALIASES) já servem; aqui só o que for diferente
REACTIONS = {"feed": "close_eyes", "bathe": "head_tilt", "play": "head_tilt"}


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


def matte(path, wide=False):
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), tmp + "/%03d.png"], check=True)
        files = sorted(Path(tmp).glob("*.png"))[1::2]
        out, ground = [], None
        for file in files:
            a = np.asarray(Image.open(file).convert("RGB")).astype(float)
            h = a.shape[0]
            if wide:
                a = ear_tip(a)
            k = h / 720
            if ground is None:
                ground = np.median(a[:h // 20].reshape(-1, 3), 0)
            lab, _ = nd.label(np.abs(a - ground).max(2) <= 60)
            border = np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])
            fg = nd.binary_opening(~np.isin(lab, border[border > 0]), iterations=max(1, int(k)))
            lab, n = nd.label(fg)
            fg = lab == (1 + np.argmax(nd.sum(fg, lab, range(1, n + 1))))
            alpha = np.clip(nd.gaussian_filter(fg.astype(float), .7 * k) * 2 - .9, 0, 1)
            core = nd.distance_transform_edt(fg) > 1.5 * k      # cor da borda vem de dentro, sem o cinza
            i = nd.distance_transform_edt(~core, return_distances=False, return_indices=True)
            color = np.where(core[..., None], a, a[i[0], i[1]])
            out.append(Image.fromarray(np.dstack([color, alpha * 255]).astype("uint8"), "RGBA"))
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


def box(im):
    return im.getchannel("A").point(lambda v: 255 * (v > 8)).getbbox()


def main():
    source = ROOT / f"tools/art/tiro/home/{PHASE}/fonte"
    target = ROOT / f"game/assets/sprites/dogs/tiro/{PHASE}/home"
    target.mkdir(parents=True, exist_ok=True)
    clips = {}
    jobs = [(name, name, tall, 0, last) for name, (tall, last) in CLIPS.items()] + [(name, *part) for name, part in PARTS.items()]
    videos = {}
    for name, video, tall, first, last in jobs:
        wide = video == "belly"
        if video not in videos:
            videos = {video: matte(source / f"{video}.mp4", wide)}
        b, h = box(videos[video][0]), videos[video][0].height     # sentado, no começo do vídeo: escala, chão e meio
        rest = (b[3] - b[1], b[3], (b[0] + b[2]) / 2)
        scale = tall / TALL     # px da folha por px do quadro virtual
        frames, spots = [], []
        for i in range(first, last + 1):
            f = videos[video][i]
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
                       "order": list(range(len(frames))), "seconds": round(STEP, 4)}
        print(name, len(frames), sheet.size, "%.0f MB" % (sheet.width * sheet.height * 4 / 1e6))
    for name, (base, order, seconds) in EXTRA.items():
        clips[name] = dict(clips[base], order=order, seconds=round(seconds, 4))
    data = {"_leia": "GERADO por tools/tiro_home_art.py.", "dir": f"res://assets/sprites/dogs/tiro/{PHASE}/home/",
            "portrait": f"res://assets/sprites/dogs/tiro/{PHASE}/home/head.png", "clips": clips, "aliases": ALIASES, "reactions": REACTIONS}
    text = json.dumps(data, ensure_ascii=False, indent=2)
    import re
    text = re.sub(r"\[\s+([^\[\]]*?)\s+\]", lambda m: "[" + re.sub(r"\s+", " ", m.group(1)) + "]", text)
    (ROOT / f"game/data/dog_home_{PHASE}.json").write_text(text + "\n", encoding="utf-8")


if __name__ == "__main__":
    sys.exit(main())
