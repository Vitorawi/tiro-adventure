"""Recorta as carinhas do paladar (Scenario) em PNGs 192 px para ui/home/taste_*.png.
Uso: py -X utf8 -I tools/paladar_art.py tools/art/paladar/fonte/carinhas_tiro.png game/assets/sprites/ui/home"""
import sys
from PIL import Image
src = Image.open(sys.argv[1]).convert("RGBA")
out = sys.argv[2]
w, h = src.size
alpha = src.getchannel("A").load()
cols = [sum(alpha[x, y] for y in range(0, h, 2)) for x in range(w)]
cuts = []
for k in (1, 2, 3):
    c = int(w * k / 4)
    lo, hi = c - w // 10, c + w // 10
    cuts.append(min(range(lo, hi), key=lambda x: cols[x]))
edges = [0] + cuts + [w]
for i, n in enumerate(["liked", "odd", "grimace", "favorite"]):
    piece = src.crop((edges[i], 0, edges[i + 1], h))
    # descarta o que é quase transparente para o recorte ficar justo
    bb = piece.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
    piece = piece.crop(bb)
    s = max(piece.size)
    sq = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    sq.paste(piece, ((s - piece.width) // 2, (s - piece.height) // 2))
    sq.resize((192, 192), Image.LANCZOS).save(f"{out}/taste_{n}.png")
    print(n, edges[i], edges[i + 1], piece.size)
