"""Junta os quadros de `tests/first_day_film.gd` numa prancha de um trecho ou num vídeo (GIF/WebP animado) na velocidade real.
  py -X utf8 -I tools/first_day_film.py prancha <pasta> <de> <ate> <saida.png> [--passo=0.5] [--colunas=8]
  py -X utf8 -I tools/first_day_film.py filme <pasta> <de> <ate> <saida.webp> [--largura=300] [--rotulo=Antes]
  py -X utf8 -I tools/first_day_film.py lado <antes> <de> <ate> <saida.webp ou .gif> --agora=<pasta> --de=<s> --ate=<s> [--largura=300]
Para mandar ao Vitor use a saída .gif (em 25/12/2026 o .webp animado não tocou no celular dele).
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


def side_by_side(before: list, before_start: float, now: list, now_start: float, out: Path, gap: float = 0.08) -> None:
    """Os dois partem juntos; quem acaba primeiro fica parado no último quadro, com o tempo que levou."""
    wide = int(option("largura", "300"))
    sides = [("Antes", before, before_start), ("Agora", now, now_start)]
    total = max(rows[-1][1] - begin for _, rows, begin in sides)
    images, clock = [], 0.0
    while clock <= total:
        shots = []
        for label, rows, begin in sides:
            path, t = max((row for row in rows if row[1] - begin <= clock + 0.001), key=lambda row: row[1], default=rows[0])
            image = Image.open(path).convert("RGB")
            image = image.resize((wide, round(image.height * wide / image.width)), Image.LANCZOS)
            shots.append((label, image, min(clock, rows[-1][1] - begin), clock > rows[-1][1] - begin))
        high = shots[0][1].height
        board = Image.new("RGB", (wide * 2 + 8, high + 34), (60, 26, 8))
        pen = ImageDraw.Draw(board)
        for i, (label, image, t, over) in enumerate(shots):
            x = i * (wide + 8)
            if over:
                image = Image.blend(image, Image.new("RGB", image.size, (60, 26, 8)), 0.45)
            board.paste(image, (x, 34))
            pen.text((x + 10, 7), f"{label}   {t:.0f} s" + ("  (acabou)" if over else ""), fill="white", font=font(18))
        images.append(board)
        clock += gap
    if out.suffix == ".gif":  # metade dos quadros e uma paleta só, senão pesa demais
        images = [image.resize((460, round(image.height * 460 / image.width)), Image.LANCZOS) for image in images[::2]]
        sample = Image.new("RGB", (460 * 4, images[0].height))
        for i in range(4):
            sample.paste(images[(len(images) - 1) * i // 3], (460 * i, 0))
        palette = sample.quantize(128)
        images = [image.quantize(palette=palette, dither=Image.Dither.NONE) for image in images]
        gap *= 2
    images[0].save(out, save_all=True, append_images=images[1:], duration=[round(gap * 1000)] * (len(images) - 1) + [2500], loop=0, quality=70, method=3)
    print(out, len(images), images[0].size, f"{out.stat().st_size / 1e6:.1f} MB")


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
    if kind == "lado":
        side_by_side(found, start, frames(Path(option("agora", "")), float(option("de", "0")), float(option("ate", "0"))), float(option("de", "0")), out)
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
