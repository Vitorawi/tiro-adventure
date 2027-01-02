#!/usr/bin/env python3
"""Monta as pranchas de pose do Tiro dos joguinhos (estilo "game"): 8 quadros por folha, 4x2, no mesmo lugar e tamanho.
A prancha vai para o gerador junto com o desenho do personagem; a folha que volta é recortada por tools/tiro_jogo_art.py.
Uso: python3 tools/tiro_jogo_pranchas.py SAIDA   (grava <folha>.png e pranchas.json com a caixa de cada quadro)"""
import json, sys
from pathlib import Path
from PIL import Image

UI = Path(__file__).resolve().parent.parent / "game/assets/sprites/ui"
W, H = 2304, 1536
CW, CH = W // 4, H // 2
T, B, R, L = "trick/play/", "yard/ball/tiro_", "yard/rain/tiro_", "lake/pup_"
CHEF = "cook_together/v3/chef_"
# folha: (escala, [(pose nova, desenho de hoje)])
SHEETS = {
    "run": (1.9, [(f"run_{i}", B + f"side_{i}") for i in range(8)]),
    "front": (1.9, [(f"front_{i}", B + f"front_{i}") for i in range(8)]),
    "back": (1.9, [(f"back_{i}", B + f"back_{i}") for i in range(8)]),
    "sit": (1.15, [(f"sit_{i}", T + f"sit_{i}") for i in range(8)]),
    "paw": (1.15, [(f"paw_{i}", T + f"paw_{i}") for i in range(6)] + [("paw_7", T + "paw_7"), ("look_up", T + "look_up")]),
    "roll": (1.12, [(f"roll_{i}", T + f"roll_{i}") for i in range(8)]),
    "spin": (1.15, [(f"spin_{i}", T + f"spin_{i}") for i in range(8)]),
    "jump": (1.15, [(f"jump_{i}", T + f"jump_{i}") for i in range(8)]),
    "talk": (1.15, [(f"talk_{i}", T + f"talk_{i}") for i in range(8)]),
    "down": (1.15, [(f"down_{i}", T + f"down_{i}") for i in range(8)]),
    "faces": (1.12, [(p, T + p) for p in ["stay_0", "stay_1", "stay_toss", "puzzled", "chew", "bow", "clumsy"]] + [("dizzy", R + "dizzy")]),
    "stand": (1.35, [(p, R + p) for p in ["idle_0", "idle_1", "open", "ouch", "joy", "pour", "turn"]] + [("run_slow", R + "run_0")]),
    "yard": (1.9, [(p, B + p) for p in ["watch_0", "watch_1", "watch_2", "watch_3", "scratch_0", "scratch_1", "flop", "ready_0"]]),
    "leap": (1.9, [(f"leap_{i}", B + f"jump_{i}") for i in range(4)] + [("cross", B + "butterfly")]),
    "chef_a": (1.2, [("chef_" + p, CHEF + p) for p in ["idle", "blink_1", "blink_2", "tilt", "happy", "laugh", "party_1", "party_2"]]),
    "chef_b": (1.2, [("chef_" + p, CHEF + p) for p in ["sniff_1", "sniff_2", "lick_1", "lick_2", "oops", "shy", "point", "wave"]]),
    "lake_a": (1.9, [("lake_" + p, L + p) for p in ["wag", "curious", "watch", "alert", "joy", "proud", "sad"]]),
    "lake_b": (1.75, [("lake_" + p, L + p) for p in ["pull_0", "pull_1", "pull_2", "pull_3", "super", "drag"]]),
}


def main(out: Path) -> None:
    out.mkdir(parents=True, exist_ok=True)
    data = {}
    for name, (k, cells) in SHEETS.items():
        sheet = Image.new("RGBA", (W, H), (255, 255, 255, 255))
        for i, (pose, src) in enumerate(cells):
            im = Image.open(UI / (src + ".png")).convert("RGBA")
            x0, y0, x1, y1 = im.getbbox()
            kk = min(k, (CW - 24) / (x1 - x0), (CH - 30) / (y1 - y0))
            part = im.crop((x0, y0, x1, y1))
            part = part.resize((round(part.width * kk), round(part.height * kk)), Image.LANCZOS)
            cx, cy = i % 4 * CW, i // 4 * CH
            px, py = cx + (CW - part.width) // 2, cy + CH - 20 - part.height
            sheet.alpha_composite(part, (px, py))
            data[pose] = {"sheet": name, "cell": i, "k": kk, "src": src, "bbox": [x0, y0, x1, y1], "at": [px, py, px + part.width, py + part.height]}
        sheet.convert("RGB").resize((1536, 1024), Image.LANCZOS).save(out / f"{name}.png")
    (out / "pranchas.json").write_text(json.dumps(data))


if __name__ == "__main__":
    main(Path(sys.argv[1]))
