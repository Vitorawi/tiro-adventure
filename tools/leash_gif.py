# Junta os quadros de tests/leash_shots.gd -- --gif em um GIF (recorta HUD vazio e a barra de abas).
# Rodar: py -X utf8 -I tools/leash_gif.py build/screenshots/praca_02/gif [saida.gif]
import sys
from pathlib import Path
from PIL import Image

folder = Path(sys.argv[1])
out = Path(sys.argv[2]) if len(sys.argv) > 2 else folder.parent / "passear_junto.gif"
files = sorted(folder.glob("f_*.png"))
if not files:
    raise SystemExit("sem quadros em " + str(folder))
frames = []
for f in files:
    image = Image.open(f).convert("RGB")
    w, h = image.size
    frames.append(image.crop((0, 0, w, int(h * 0.88))).resize((w * 3 // 4, int(h * 0.88) * 3 // 4)))
frames[0].save(out, save_all=True, append_images=frames[1:], duration=50, loop=0)
print(out, len(frames))
