"""Quadros de movimento do Tiro bebê (rabo abanando e piscar), desenhados no Scenario.

Regra do Vitor: nada de esticar, entortar ou girar um desenho para fingir movimento. Aqui saem quadros de verdade:
- `lake_tail_0..7`: o rabo de baixo para cima, todos presos pela mesma raiz;
- `<pose>_blink`: o MESMO desenho da pose, só com os olhos trocados pelos da folha `blink` (patas e corpo não mudam um ponto).
Rode depois de `tools/tiro_jogo_art.py` e termine com o `--import`.
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "tools/art/tiro/jogo"
OUT = ROOT / "game/assets/sprites/dogs/tiro/puppy/game"
DATA = ROOT / "game/data/dog_tiro_puppy.json"
CELL = (576, 768)
TAIL_K, TAIL_U, ROOT_IN = 0.34, 0.615, (84, 84)  # raiz = a partir do canto de baixo, à direita, do rabo
# Olhos na folha `blink`, em meia escala: [x, y, raio x, raio y].
EYES = {
    "lake_wag": [(166, 170, 25, 25), (224, 152, 17, 20)], "lake_curious": [(456, 158, 25, 25), (502, 130, 15, 19)],
    "lake_watch": [(738, 216, 26, 23), (791, 222, 18, 20)], "lake_alert": [(1026, 173, 26, 24), (1081, 153, 18, 20)],
    "lake_sad": [(174, 603, 25, 22), (220, 611, 17, 20)], "sit_0": [(397, 492, 25, 24), (467, 491, 25, 24)],
    "idle_0": [(686, 537, 25, 24), (757, 537, 25, 24)], "lake_pull_0": [(1046, 586, 25, 24), (1093, 570, 15, 20)],
}


def main() -> None:
    data = json.loads(DATA.read_text())["images"]
    extra_path = ART / "pontos_extra.json"
    extra = json.loads(extra_path.read_text())
    sheet = Image.open(ART / "fonte/tail.webp").convert("RGBA")
    side = 190
    for i in range(8):
        x, y = i % 4 * CELL[0], i // 4 * CELL[1]
        cell = sheet.crop((x, y, x + CELL[0], y + CELL[1]))
        box = cell.getchannel("A").point(lambda a: 255 if a > 90 else 0).getbbox()
        rx, ry = box[2] - ROOT_IN[0], box[3] - ROOT_IN[1]
        big = Image.new("RGBA", (int(side / TAIL_K), int(side / TAIL_K)))
        ax, ay = int(138 / TAIL_K), int(140 / TAIL_K)
        big.alpha_composite(cell.crop((box[0] - 4, box[1] - 4, box[2] + 4, box[3] + 4)), (ax - rx + box[0] - 4, ay - ry + box[1] - 4))
        big.resize((side, side), Image.LANCZOS).save(OUT / f"lake_tail_{i}.png", optimize=True)
        extra[f"lake_tail_{i}"] = {"size": [side, side], "u": TAIL_U, "foot": [138, 140]}
    sheet = Image.open(ART / "fonte/blink.webp").convert("RGBA")
    for pose, (x, y, w, h) in json.loads((ART / "piscar_pos.json").read_text()).items():
        base = Image.open(OUT / f"{pose}.png").convert("RGBA")
        closed = sheet.crop((x, y, x + w, y + h)).resize(base.size, Image.LANCZOS)
        k = base.width / w
        mask = Image.new("L", base.size)
        for ex, ey, rx, ry in EYES[pose]:
            cx, cy = (ex * 2 - x) * k, (ey * 2 - y) * k
            ImageDraw.Draw(mask).ellipse((cx - rx * 2 * k, cy - ry * 2 * k, cx + rx * 2 * k, cy + ry * 2 * k), fill=255)
        out = Image.composite(closed, base, mask.filter(ImageFilter.GaussianBlur(3)))
        out.putalpha(base.getchannel("A"))
        out.save(OUT / f"{pose}_blink.png", optimize=True)
        extra[f"{pose}_blink"] = dict(data[pose])
    for old in [k for k in extra if k.startswith("lake_") and k.endswith("_tail")]:
        del extra[old]
        (OUT / f"{old}.png").unlink(missing_ok=True)
        (OUT / f"{old}.png.import").unlink(missing_ok=True)
    extra_path.write_text("{\n" + ",\n".join(f"  {json.dumps(k)}: {json.dumps(v)}" for k, v in extra.items()) + "\n}\n")
    text = json.loads(DATA.read_text())
    text["images"] = {k: v for k, v in text["images"].items() if not (k.startswith("lake_") and k.endswith("_tail"))}
    for k, v in extra.items():
        text["images"].setdefault(k, {}).update(v)
    lines = ",\n    ".join(f'"{k}": {json.dumps(v)}' for k, v in text["images"].items())
    DATA.write_text(f'{{\n  "_": {json.dumps(text["_"], ensure_ascii=False)},\n  "dir": {json.dumps(text["dir"])},\n  "images": {{\n    {lines}\n  }}\n}}\n')


if __name__ == "__main__":
    main()
