#!/usr/bin/env python3
"""Junta a arte do jogo em folhas pequenas para o protótipo (atlas_*.webp, bg_*.webp, arte.js)."""
import json
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
UI = HERE.parents[3] / "game/assets/sprites/ui"
DATA = json.loads((HERE.parents[3] / "game/data/trick_play_art.json").read_text())["images"]
NINA = {"nina_0": 163 / 249, "nina_1": 152 / 257, "nina_2": 103 / 237, "nina_3": 117 / 260}


def items():
    """(nome, arquivo, escala)"""
    for clip in ("run", "carry", "catch", "jump", "back"):
        for i in range(6):
            yield f"{clip}_{i}", f"yard/anim/{clip}_{i}.png", 0.9
    for name in ("tiro_ball", "tiro_leap", "tiro_ready", "tiro_dizzy", "bush", "grandma_arm", "frisbee", "mud", "letter_t", "letter_i", "letter_r", "letter_o"):
        yield name, f"yard/{name}.png", 0.8 if name != "bush" else 1.0
    for i in range(8):
        yield f"rain_run_{i}", f"yard/rain/tiro_run_{i}.png", 0.9
        yield f"sq_{i}", f"yard/rain/squirrel_run_{i}.png", 0.75
    for name in ("tiro_joy", "tiro_idle_0", "squirrel_drop", "branch", "treat_apple", "treat_bone", "treat_carrot", "treat_cheese", "treat_strawberry", "basket_straw", "basket_straw_front", "jar", "jar_front"):
        yield f"r_{name}", f"yard/rain/{name}.png", 0.8
    for clip in ("sit", "paw", "down", "roll", "spin", "jump", "talk", "stay"):
        for i in range(8):
            yield f"t_{clip}_{i}", f"trick/play/{clip}_{i}.png", 0.75
    yield "t_puzzled", "trick/play/puzzled.png", 0.75
    for who in ("lais", "bloblo"):
        for i in range(4):
            yield f"{who}_{i}", f"trick/play/{who}_{i}.png", 0.55
    for name in ("disc", "spark", "hat_party", "hat_tophat"):
        yield name, f"trick/play/{name}.png", 0.6
    for i in range(4):
        yield f"nina_{i}", f"play/nina_{i}.png", 0.95
    yield "crate_back", "play/crate_back.png", 0.9
    yield "crate_front", "play/crate_front.png", 0.9
    yield "ball_red", "yard/ball/ball_red.png", 1.0
    yield "sign_back", "pen/sign_back.png", 0.9
    yield "star", "horta/star.png", 0.6
    yield "halo", "horta/tool_halo.png", 0.8
    yield "lock_body", "home/lock_body.png", 0.7
    yield "lock_bow", "home/lock_bow.png", 0.7
    yield "hand", "cook_together/hand.png", 0.6
    for name in ("trophy", "coin", "biscuit"):
        yield name, f"missions/{name}.png", 0.7
    for name in ("bag", "map", "pet", "tasks"):
        yield f"tab_{name}", f"home/home_tab_{name}.png", 0.8
    yield "tabbar", "home/home_tabbar.png", 0.8


def main() -> None:
    cuts = []
    for name, path, scale in items():
        file = UI / path
        if not file.exists():
            print("falta", path)
            continue
        image = Image.open(file).convert("RGBA")
        foot = DATA.get(path.rsplit("/", 1)[-1][:-4], {}).get("foot") if name.startswith(("t_", "lais", "bloblo")) else None
        fx, fy = (foot[0] / image.width, foot[1] / image.height) if foot else (NINA.get(name, 0.5), 1.0)
        image = image.resize((max(1, round(image.width * scale)), max(1, round(image.height * scale))), Image.LANCZOS)
        cuts.append((name, image, round(fx, 4), round(fy, 4)))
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
        one.crop((0, 0, side, one.getbbox()[3])).save(HERE / f"atlas_{i}.webp", quality=84, method=4)
    for name, path in (("yard", "yard/ball/field.webp"), ("aula", "trick/play/field_aula.webp"), ("show", "trick/play/field_show.webp"), ("praca", "play/praca.webp")):
        image = Image.open(UI / path).convert("RGB")
        image.resize((800, round(image.height * 800 / image.width)), Image.LANCZOS).save(HERE / f"bg_{name}.webp", quality=76, method=5)
    (HERE / "arte.js").write_text(f"const SHEETS={len(sheets)};\nconst ART=" + json.dumps(table, separators=(",", ":")) + ";\n")
    print(len(table), "figuras,", len(sheets), "folhas")


if __name__ == "__main__":
    main()
