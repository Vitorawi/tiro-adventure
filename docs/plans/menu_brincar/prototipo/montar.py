#!/usr/bin/env python3
"""Junta a arte do protótipo: atlas_*.webp (figuras), fundos, mapas de verdade e arte.js (medidas)."""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
UI = ROOT / "game/assets/sprites/ui"
FONTE = ROOT / "tools/art/menu_brincar/fonte"
DATA = json.loads((ROOT / "game/data/trick_play_art.json").read_text())["images"]
NINA = {"nina_0": 163 / 249, "nina_1": 152 / 257, "nina_2": 103 / 237, "nina_3": 117 / 260}
POSE = 0.8  # as poses novas saem da folha nesta escala


def game_items():
    """(nome, arquivo, escala)"""
    for name in ("treat_apple", "treat_bone", "treat_carrot", "treat_cheese", "treat_strawberry"):
        yield name, f"yard/rain/{name}.png", 0.7
    for clip in ("sit", "paw", "down", "roll", "spin", "jump", "talk"):
        for i in range(8):
            if (UI / f"trick/play/{clip}_{i}.png").exists():
                yield f"t_{clip}_{i}", f"trick/play/{clip}_{i}.png", 0.72
    for name in ("spark", "hat_party"):
        yield name, f"trick/play/{name}.png", 0.6
    for i in range(4):
        yield f"nina_{i}", FONTE / f"nina_{i}.png", 0.95
    yield "ball_red", "yard/ball/ball_red.png", 0.8
    yield "star", "horta/star.png", 0.6
    yield "lock_body", "home/lock_body.png", 0.8
    yield "lock_bow", "home/lock_bow.png", 0.8
    yield "hand", "cook_together/hand.png", 0.6
    yield "close", "horta/close.png", 1.0
    yield "yard", "../areas/farm/figma_quintal.png", 1.0
    yield "stage", "../areas/farm/figma_palco.png", 1.0


def poses():
    """As 12 poses novas: b = Bolinha, c = Chuva, r = Corrida, p = Pega no ar."""
    for sheet, rows in (("tiro_bola_chuva", "bc"), ("tiro_corrida_pega", "rp")):
        image = Image.open(FONTE / f"{sheet}.png").convert("RGBA")
        for y, row in enumerate(rows):
            for x in range(3):
                cell = image.crop((x * 512, y * 512, x * 512 + 512, y * 512 + 512))
                solid = cell.getchannel("A").point(lambda a: 255 if a > 24 else 0)
                cell = cell.crop(solid.getbbox())
                yield f"{row}{x}", cell.resize((round(cell.width * POSE), round(cell.height * POSE)), Image.LANCZOS), 0.5, 1.0


def pack(cuts):
    cuts.sort(key=lambda c: -c[1].height)
    table, sheets, side = {}, [], 2048
    x = y = shelf = 0
    sheet = Image.new("RGBA", (side, side))
    for name, image, fx, fy in cuts:
        if x + image.width + 2 > side:
            x, y, shelf = 0, y + shelf + 2, 0
        if y + image.height + 2 > side:
            sheets.append(sheet)
            sheet, x, y, shelf = Image.new("RGBA", (side, side)), 0, 0, 0
        sheet.paste(image, (x, y))
        table[name] = [len(sheets), x, y, image.width, image.height, fx, fy]
        x, shelf = x + image.width + 2, max(shelf, image.height)
    sheets.append(sheet)
    for i, one in enumerate(sheets):
        one.crop((0, 0, side, one.getbbox()[3])).save(HERE / f"atlas_{i}.webp", quality=88, method=4)
    return table, len(sheets)


def hud_pieces():
    """O que está por cima do mapa, separado do mapa: canto, faixa, lados e abas (3 px por ponto)."""
    farm = Image.open(FONTE / "hud_sitio.png").convert("RGBA")
    farm.paste((0, 0, 0, 0), (440, 146, 620, 230))
    full = Image.open(FONTE / "tela_praca.png").convert("RGB")
    bare = np.asarray(Image.open(FONTE / "mapa_praca.png").convert("RGB"), np.int16)
    diff = np.abs(np.asarray(full, np.int16) - bare).max(axis=2) > 5
    mask = np.zeros(diff.shape, bool)
    for x0, y0, x1, y1 in ((0, 225, 1080, 440), (0, 500, 440, 690), (880, 490, 1080, 840), (0, 1980, 1080, 2340)):
        mask[y0:y1, x0:x1] = diff[y0:y1, x0:x1]
    alpha = Image.fromarray((mask * 255).astype("uint8")).filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.MinFilter(11)).filter(ImageFilter.GaussianBlur(1))
    park = full.convert("RGBA")
    park.putalpha(alpha)
    boxes = {"canto": (450, 0, 1080, 236), "faixa": (0, 40, 1080, 480), "lados": (0, 495, 1080, 850), "abas": (0, 1980, 1080, 2340)}
    for name, box in boxes.items():
        cut = farm.crop(box)
        if name == "faixa":
            cut.paste((0, 0, 0, 0), (450, 0, 1080, 196))
        cut.save(HERE / f"hud_{name}.webp", quality=88, method=4)
    park.crop(boxes["lados"]).save(HERE / "hud_lados2.webp", quality=88, method=4)


def main() -> None:
    cuts = list(poses())
    for name, path, scale in game_items():
        image = Image.open(UI / path).convert("RGBA")
        foot = DATA.get(Path(path).stem, {}).get("foot") if name.startswith("t_") else None
        fx, fy = (foot[0] / image.width, foot[1] / image.height) if foot else (NINA.get(name, 0.5), 1.0)
        cuts.append((name, image.resize((max(1, round(image.width * scale)), max(1, round(image.height * scale))), Image.LANCZOS), round(fx, 4), round(fy, 4)))
    table, count = pack(cuts)
    for sheet, names in (("fundos", ("bola", "chuva", "corrida", "pega")), ("fundos_truques", ("verde", "girassol", "lavanda", "palco"))):
        image = Image.open(FONTE / f"{sheet}.png").convert("RGB")
        for i, name in enumerate(names):
            image.crop((i % 2 * 768 + 3, i // 2 * 512 + 3, i % 2 * 768 + 765, i // 2 * 512 + 509)).save(HERE / f"bg_{name}.webp", quality=82, method=5)
    Image.open(FONTE / "mapa_sitio.png").convert("RGB").save(HERE / "mapa_sitio.webp", quality=80, method=5)
    Image.open(FONTE / "mapa_praca.png").convert("RGB").save(HERE / "mapa_praca.webp", quality=80, method=5)
    Image.open(UI / "horta/box2.png").convert("RGBA").save(HERE / "caixa.webp", quality=90, method=5)
    hud_pieces()
    (HERE / "arte.js").write_text(f"const SHEETS={count};\nconst POSE={POSE};\nconst ART=" + json.dumps(table, separators=(",", ":")) + ";\n")
    print(len(table), "figuras,", count, "folhas")


if __name__ == "__main__":
    main()
