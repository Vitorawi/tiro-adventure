"""Caixinha da chegada em camadas (E1b da home): caixa aberta, tampa com laço, Tiro que sobe por dentro (recortado na
borda), Tiro com as patas na borda, o pulo e os raios de luz. Porte de docs/plans/home/prototipo/box.py.

Uso:  py -X utf8 -I tools/home_caixa_art.py [--saida pasta]     (depois: tools/web_lossy_imports.py e Godot --import)

Todas as peças da caixa têm a mesma tela (600x610; no jogo 323x328, base da caixa 10 px acima das patas do Tiro).
O pulo é só o recorte dele (434x489; no jogo 233x263)."""
import argparse
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/art/entrada/fonte/caixa.png"
RAYS = ROOT / "tools/art/home/fonte/raios.webp"
BOX = [(72, 499), (58, 491), (61, 488), (51, 477), (41, 464)]  # caixa em cada quadro da fonte
KEEP = [(30, 30), (12, 12), (12, 44), (16, 30), (60, 110)]  # folga além da caixa: corta riscos do quadro vizinho
W, H, BASE, SRC_BASE, TOP = 600, 1010, 990, 916, 400
LID, RIM, CUT = 784, 738, 668


def frame(src, i):
    cell = src.width // 6
    left, right = BOX[i]
    k = 427 / (right - left)
    before, after = KEEP[i]
    piece = src.crop((i * cell, 0, (i + 1) * cell, src.height))
    mask = Image.new("L", piece.size, 0)
    mask.paste(255, (max(3, left - before), 0, min(cell - 3, right + after), src.height))
    piece.putalpha(ImageChops.multiply(piece.getchannel("A"), mask))
    piece = piece.convert("RGBa").resize((round(cell * k), round(src.height * k)), Image.LANCZOS).convert("RGBA")
    result = Image.new("RGBA", (W, H))
    result.alpha_composite(piece, (max(0, round(W / 2 - (left + right) / 2 * k)), round(BASE - SRC_BASE * k)))
    return result


def cut(image, box):
    result = Image.new("RGBA", image.size)
    result.paste(image.crop(box), box[:2])
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--saida", default=str(ROOT / "game/assets/sprites/ui/intro"))
    out = Path(parser.parse_args().saida)
    out.mkdir(parents=True, exist_ok=True)
    src = Image.open(SRC).convert("RGBA")
    closed, peek, jump = frame(src, 0), frame(src, 3), frame(src, 4)
    pup = cut(peek, (0, 0, W, RIM))
    mask = Image.new("L", (W, H), 0)
    draw = ImageDraw.Draw(mask)
    draw.rectangle((0, 0, W, 676), fill=255)
    draw.rectangle((176, 660, 440, RIM), fill=255)
    pup.putalpha(ImageChops.multiply(pup.getchannel("A"), mask.filter(ImageFilter.GaussianBlur(3))))
    pieces = {"open": cut(jump, (0, CUT, W, H)), "lid": cut(closed, (0, 0, W, LID)), "pup": cut(pup, (0, 0, W, RIM)), "peek": peek}
    for name, image in pieces.items():
        image.crop((0, TOP, W, H)).save(out / f"arrival_{name}.png", optimize=True)
    air = cut(jump, (0, 0, W, CUT - 1))
    air = air.crop(air.getchannel("A").point(lambda v: 255 if v > 30 else 0).getbbox())
    air.save(out / "arrival_jump.png", optimize=True)
    Image.open(RAYS).convert("RGBA").save(out / "arrival_rays.png", optimize=True)
    for path in sorted(out.glob("arrival_*.png")):
        print(path.name, Image.open(path).size, path.stat().st_size)


if __name__ == "__main__":
    main()
