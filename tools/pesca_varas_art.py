"""Cabos das três varas, inclinados: é o que se reconhece pequeno, na caixa de escolher a vara do mapa da lagoa.
Grava ui/lake/rod_head_<vara>.png e as medidas em game/data/lake_art.json. 3 px = 1 u.
Rodar: python3 tools/pesca_varas_art.py   (depois `godot --headless --path game --import`)"""
import json
import re
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "game/assets/sprites/ui/lake"
META = ROOT / "game/data/lake_art.json"
text = re.sub(r'  "rod_head_[^\n]*\n', "", META.read_text())
rows = ""
for rod in ("bamboo_rod", "reel_rod", "angler_rod"):
    img = Image.open(DEST / f"rod_{rod}.png").convert("RGBA").crop((0, 0, 480, 200)).rotate(48, expand=True, resample=Image.BICUBIC)
    img = img.crop(img.getbbox())
    img.thumbnail((300, 300), Image.LANCZOS)
    img.save(DEST / f"rod_head_{rod}.png")
    rows += f'  "rod_head_{rod}": {{"size": [{img.width}, {img.height}]}},\n'
META.write_text(text.replace("{\n", "{\n" + rows, 1))
json.loads(META.read_text())
