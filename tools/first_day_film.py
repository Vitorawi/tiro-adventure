"""Junta os quadros de `tests/first_day_film.gd` numa prancha de um trecho ou num vídeo (GIF/WebP animado) na velocidade real.
  py -X utf8 -I tools/first_day_film.py prancha <pasta> <de> <ate> <saida.png> [--passo=0.5] [--colunas=8]
  py -X utf8 -I tools/first_day_film.py filme <pasta> <de> <ate> <saida.webp> [--largura=300] [--rotulo=Antes]
"""
import csv
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


def frames(folder: Path, start: float, end: float):
    rows = [(int(a), float(b)) for a, b in csv.reader((folder / "quadros.csv").read_text().splitlines(), delimiter=";")]
    return [(folder / f"q{n:05d}.jpg", t) for n, t in rows if start <= t <= end]


def option(name: str, default: str) -> str:
    for arg in sys.argv:
        if arg.startswith(f"--{name}="):
            return arg.split("=", 1)[1]
    return default


def font(px: int):
    try:
        return ImageFont.truetype("arialbd.ttf", px)
    except OSError:
        return ImageFont.load_default()


def main() -> None:
    kind, folder, start, end, out = sys.argv[1], Path(sys.argv[2]), float(sys.argv[3]), float(sys.argv[4]), Path(sys.argv[5])
    found = frames(folder, start, end)
    if kind == "prancha":
        step, columns = float(option("passo", "0.5")), int(option("colunas", "8"))
        picked, due = [], start
        for path, t in found:
            if t >= due:
                picked.append((path, t))
                due = max(due + step, t)
        wide = int(option("largura", "195"))
        images = [(Image.open(p).convert("RGB"), t) for p, t in picked]
        high = round(images[0][0].height * wide / images[0][0].width)
        board = Image.new("RGB", (columns * (wide + 6), -(-len(images) // columns) * (high + 24)), "white")
        pen = ImageDraw.Draw(board)
        for i, (image, t) in enumerate(images):
            x, y = (i % columns) * (wide + 6), (i // columns) * (high + 24)
            pen.text((x + 4, y + 3), f"{t:.2f} s", fill="black", font=font(15))
            board.paste(image.resize((wide, high), Image.LANCZOS), (x, y + 22))
        board.save(out)
        print(out, board.size, len(images))
        return
    wide = int(option("largura", "300"))
    label = option("rotulo", "")
    images, times = [], []
    for path, t in found:
        image = Image.open(path).convert("RGB")
        image = image.resize((wide, round(image.height * wide / image.width)), Image.LANCZOS)
        if label:
            pen = ImageDraw.Draw(image)
            pen.rectangle((0, image.height - 26, wide, image.height), fill=(60, 26, 8))
            pen.text((8, image.height - 23), f"{label}  {t - start:4.1f} s", fill="white", font=font(17))
        images.append(image)
        times.append(t)
    lasts = [max(20, round((b - a) * 1000)) for a, b in zip(times, times[1:])] + [1200]
    images[0].save(out, save_all=True, append_images=images[1:], duration=lasts, loop=0, quality=72, method=3)
    print(out, len(images), f"{out.stat().st_size / 1e6:.1f} MB")


main()
