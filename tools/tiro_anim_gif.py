# Junta os quadros de tests/tiro_anim_shots.gd em GIFs (um por minigame), recortando a faixa do palco.
# Rodar: py -X utf8 -I tools/tiro_anim_gif.py build/screenshots/tiro_anim
import sys
from pathlib import Path
from PIL import Image

base = Path(sys.argv[1])
for folder in sorted(p for p in base.iterdir() if p.is_dir()):
    files = sorted(folder.glob("f_*.png"))
    if not files:
        continue
    frames = [Image.open(f).convert("RGB") for f in files]
    w, h = frames[0].size
    frames = [f.crop((0, int(h * 0.12), w, int(h * 0.92))).resize((w * 3 // 4, int(h * 0.8) * 3 // 4)) for f in frames]
    out = base / f"{folder.name}.gif"
    frames[0].save(out, save_all=True, append_images=frames[1:], duration=50, loop=0)
    print(out, len(frames))
