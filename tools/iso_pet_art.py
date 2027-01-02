"""Gera o atlas e os dados do Tiro bebê desenhado quadro a quadro (andar em cinco vistas, giro, parado e gestos).

Uso: py -X utf8 tools/iso_pet_art.py [--debug]
  --debug grava build/iso_pet/quadros.png (cada desenho com o chão e o ponto da cabeça).
Entrada: tools/art/casa_iso/tiro_bebe/quadros.webp + quadros.json (recortes com contorno, origem no chão embaixo
         do corpo; montados pelos scripts de tools/art/casa_iso/tiro_bebe/scripts).
Saída:   game/assets/sprites/dogs/tiro/puppy/map/tiro_bebe_quadros.png + game/data/iso_pet.json (não editar à mão).
Depois: `--import` do Godot. Regras em docs/plans/isometrico/05_TIRO_BEBE.md. Só PIL e biblioteca padrão.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageMath

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "art" / "casa_iso" / "tiro_bebe"
OUT_PNG = ROOT / "game" / "assets" / "sprites" / "dogs" / "tiro" / "puppy" / "map" / "tiro_bebe_quadros.png"
OUT_JSON = ROOT / "game" / "data" / "iso_pet.json"

BODY = "puppy"
HEIGHT = 64            # altura em pé, unidades de sala (a fase muda este número em DogLook)
HEIGHT_PX = 168        # altura em pé no atlas
ATLAS_W = 2048
PAD = 4                # folga entre desenhos (mipmaps)

# Gestos: quadros por segundo, como repete e de que gesto continua. "enter" = quadros da entrada (nome no arquivo).
#   loop: "loop" repete, "pingpong" vai e volta, "hold" para no último, "once" toca e volta ao parado.
CLIPS = {
    "wag": {"fps": 12, "loop": "loop"},
    "blink": {"fps": 12, "loop": "once"},
    "bark": {"fps": 12, "loop": "once"},
    "sit": {"fps": 12, "loop": "loop", "enter": "sit_in", "enter_fps": 14},
    "lie": {"fps": 8, "loop": "hold", "enter": "lie_in", "enter_fps": 12},
    "sleep": {"fps": 8, "loop": "hold", "enter": "sleep_in", "enter_fps": 9, "after": "lie"},
    "sniff": {"fps": 12, "loop": "pingpong", "enter": "sniff_in", "enter_fps": 14},
    "dig": {"fps": 24, "loop": "loop", "enter": "dig_in", "enter_fps": 14},
}


def _divide(env):
    value = env["float"](env["c"]) * 255.0 / env["max"](env["float"](env["a"]), 1.0)
    return env["convert"](env["min"](value, 255.0), "L")


def shrink(image, factor):
    """Reduz com alfa pré-multiplicado (sem franja no contorno)."""
    r, g, b, a = image.split()
    size = (max(1, round(image.width * factor)), max(1, round(image.height * factor)))
    r, g, b, a = (c.resize(size, Image.LANCZOS) for c in [ImageChops.multiply(c, a) for c in (r, g, b)] + [a])
    return Image.merge("RGBA", [ImageMath.lambda_eval(_divide, c=c, a=a) for c in (r, g, b)] + [a])


def main():
    debug = "--debug" in sys.argv
    meta = json.loads((SRC / "quadros.json").read_text(encoding="utf-8"))
    sheet = Image.open(SRC / "quadros.webp").convert("RGBA")
    factor = HEIGHT_PX / float(meta["height_px"])

    drawings = {}
    for name, item in meta["frames"].items():
        x, y, w, h = item["rect"]
        image = shrink(sheet.crop((x, y, x + w, y + h)), factor)
        kx, ky = image.width / w, image.height / h
        drawings[name] = {
            "image": image,
            "at": [round(item["at"][0] * kx, 2), round(item["at"][1] * ky, 2)],
            "head": [round(item["head"][0] * factor, 2), round(item["head"][1] * factor, 2)],
        }

    # Prateleiras, do mais alto para o mais baixo.
    x = y = row = 0
    for name in sorted(drawings, key=lambda key: (-drawings[key]["image"].height, key)):
        image = drawings[name]["image"]
        if x + image.width + PAD > ATLAS_W:
            x, y, row = 0, y + row + PAD, 0
        drawings[name]["rect"] = [x, y, image.width, image.height]
        x += image.width + PAD
        row = max(row, image.height)
    atlas = Image.new("RGBA", (ATLAS_W, y + row), (0, 0, 0, 0))
    for item in drawings.values():
        atlas.paste(item["image"], tuple(item["rect"][:2]))
    OUT_PNG.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(OUT_PNG, optimize=True)

    def frame(name):
        item = drawings[name]
        return {"rect": item["rect"], "at": item["at"], "head": item["head"]}

    views = {}
    for view, item in meta["views"].items():
        views[view] = {"yaw": item["yaw"], "offset": item["offset"], "stand": frame(item["stand"]),
                       "walk": [frame(name) for name in item["walk"]]}
    turn = [dict(frame(item["frame"]), yaw=item["yaw"]) for item in meta["turn"]]
    clips = {}
    for name, rule in CLIPS.items():
        clip = {"fps": rule["fps"], "loop": rule["loop"], "frames": [frame(key) for key in meta["clips"][name]]}
        if "enter" in rule:
            clip["enter"] = [frame(key) for key in meta["clips"][rule["enter"]]]
            clip["enter_fps"] = rule["enter_fps"]
        if "after" in rule:
            clip["after"] = rule["after"]
        clips[name] = clip
    body = {"atlas": "res://assets/sprites/dogs/tiro/puppy/map/" + OUT_PNG.name, "height_px": HEIGHT_PX, "height": HEIGHT,
            "stride": meta["stride"], "rest": meta["rest"], "views": views, "turn": turn, "clips": clips}
    data = {"_leia": "Gerado por tools/iso_pet_art.py; não editar à mão. Coordenadas em px do atlas, contadas a partir "
                     "do chão embaixo do corpo.", "bodies": {BODY: body}}
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    OUT_JSON.write_text(text.replace('{"rect"', '\n{"rect"') + "\n", encoding="utf-8")
    print(f"{len(drawings)} desenhos, atlas {atlas.size[0]}x{atlas.size[1]}, {OUT_PNG.stat().st_size // 1024} KiB")

    if debug:
        cell, cols = 220, 12
        names = list(meta["frames"])
        board = Image.new("RGB", (cols * cell, ((len(names) + cols - 1) // cols) * cell), (236, 228, 210))
        pen = ImageDraw.Draw(board)
        for index, name in enumerate(names):
            item = drawings[name]
            cx, cy = (index % cols) * cell + cell // 2, (index // cols) * cell + cell - 24
            board.paste(item["image"], (round(cx + item["at"][0]), round(cy + item["at"][1])), item["image"])
            pen.line([(cx - 30, cy), (cx + 30, cy)], fill=(200, 60, 60))
            pen.ellipse([cx + item["head"][0] - 2, cy + item["head"][1] - 2, cx + item["head"][0] + 2, cy + item["head"][1] + 2],
                        fill=(40, 120, 255))
            pen.text(((index % cols) * cell + 4, (index // cols) * cell + 2), name, fill=(0, 0, 0))
        out = ROOT / "build" / "iso_pet"
        out.mkdir(parents=True, exist_ok=True)
        board.save(out / "quadros.png")
        print("debug:", out / "quadros.png")


if __name__ == "__main__":
    main()
