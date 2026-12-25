"""Tira de um trecho de quadros recortados sobre fundo claro: tira.py <k_dir> <ini> <n> <saida> [cols] [cell]"""
import sys, glob
import numpy as np
from PIL import Image, ImageDraw
d, a, n, out = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
cols = int(sys.argv[5]) if len(sys.argv) > 5 else 10
cell = int(sys.argv[6]) if len(sys.argv) > 6 else 190
fs = sorted(glob.glob(d + '/*.png'))[a:a + n]
ims = [Image.open(f).convert('RGBA') for f in fs]
# caixa comum
x0 = y0 = 10**9; x1 = y1 = 0
for m in ims:
    b = m.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox()
    x0 = min(x0, b[0]); y0 = min(y0, b[1]); x1 = max(x1, b[2]); y1 = max(y1, b[3])
w, h = x1 - x0, y1 - y0; k = cell / w; ch = round(h * k)
rows = (len(ims) + cols - 1) // cols
o = Image.new('RGB', (cols * cell, rows * (ch + 4)), (236, 228, 210)); g = ImageDraw.Draw(o)
for i, m in enumerate(ims):
    c = m.crop((x0, y0, x1, y1)).resize((cell, ch), Image.LANCZOS)
    x, y = (i % cols) * cell, (i // cols) * (ch + 4)
    o.paste(c, (x, y), c); g.text((x + 4, y + 2), str(a + i), fill=(0, 0, 0))
    g.line([(x, y + ch - 1), (x + cell, y + ch - 1)], fill=(180, 160, 140))
o.save(out, quality=88); print(out, o.size, 'caixa', (x0, y0, x1, y1))
