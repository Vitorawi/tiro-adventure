#!/usr/bin/env python3
"""Peças do mapa das estrelas da pesca, feitas com a arte que o jogo já tem: os peixes raros (cor girada), as estrelas e o
ícone da régua. Grava em ui/lake (pacote da lagoa) e as medidas em lake_art.json. Depois: godot --headless --path game --import"""
import json
from pathlib import Path
from PIL import Image
ROOT = Path(__file__).resolve().parents[1]; UI = ROOT / "game/assets/sprites/ui"; LAKE = UI / "lake"; META = ROOT / "game/data/lake_art.json"
TURN = {"lambari": 95, "tilapia": 150, "barrigudinho": 120, "cara": 135, "mandi": 150, "piau": 70, "curimbata": 0, "matrinxa": 110, "tucunare": 130, "aruana": 140,
        "pirarara": 165, "carp": 170, "pacu": 125, "tambaqui": 140, "cascudo": 130, "traira": 95, "pintado": 190, "poraque": 110}  # giro da cor (0 a 255)
raw = META.read_text(); meta = json.loads(raw); new = {}

def hue(img, turn):
    if turn == 0:  # o curimbatá é cinza: girar a cor não aparece, então ele fica rosa
        out = Image.merge("RGB", [c.point(lambda v, m=m: min(255, round(v * m))) for c, m in zip(img.convert("RGB").split(), (1.22, 0.74, 1.12))]); out.putalpha(img.getchannel("A")); return out
    a = img.getchannel("A"); h, s, v = img.convert("RGB").convert("HSV").split()
    h = h.point(lambda q: (q + turn) % 256); s = s.point(lambda q: min(255, int(q * 1.25 + 26))); v = v.point(lambda q: min(255, int(q * 1.06)))
    out = Image.merge("HSV", (h, s, v)).convert("RGB").convert("RGBA"); out.putalpha(a); return out

def put(name, img, points=None):
    img.save(LAKE / f"{name}.png", optimize=True); new[name] = {**(points or {}), "size": list(img.size)}

for fish, turn in TURN.items():
    for tail in ("", "_pull"):
        put(f"shiny_{fish}{tail}", hue(Image.open(LAKE / f"fish_{fish}{tail}.png").convert("RGBA"), turn), meta[f"fish_{fish}{tail}"])
    put(f"shiny_face_{fish}", hue(Image.open(LAKE / f"face_{fish}.png").convert("RGBA"), turn), meta[f"face_{fish}"])
for n in ("star_on", "star_off"):
    img = Image.open(UI / f"cook_together/v3/{n}.png").convert("RGBA"); img.thumbnail((150, 150), Image.LANCZOS); put(n, img)
ruler = Image.open(LAKE / "ruler.png").convert("RGBA").crop((0, 0, 210, 100)).rotate(28, expand=True, resample=Image.BICUBIC); put("goal_cm", ruler.crop(ruler.getbbox()))
rays = Image.open(UI / "missions/rays.png").convert("RGBA"); print("raios", rays.size)
meta.update(new)
META.write_text("{\n" + ",\n".join(f"  {json.dumps(k)}: {json.dumps(v, ensure_ascii=False)}" for k, v in meta.items()) + "\n}\n")
print(len(new), "peças")
