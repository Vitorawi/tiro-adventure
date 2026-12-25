"""Monta os GIFs (30 qps) das capturas de game/tests/iso_figure_shots.gd em build/screenshots/iso_figure/.
Uso: py -X utf8 tools/iso_figure_gif.py [pasta]"""
import sys
from pathlib import Path
from PIL import Image

root = Path(sys.argv[1] if len(sys.argv) > 1 else "build/screenshots/iso_figure")
for body in sorted(p for p in root.iterdir() if p.is_dir()):
    for kind in ("walk", "close", "idle"):
        files = sorted((body / kind).glob("*.png"))
        if not files:
            continue
        frames = [Image.open(f).convert("RGB").quantize(colors=255, method=Image.MEDIANCUT) for f in files]
        out = root / f"{body.name}_{kind}.gif"
        frames[0].save(out, save_all=True, append_images=frames[1:], duration=33, loop=0, optimize=False)
        print(out, len(frames), frames[0].size)
