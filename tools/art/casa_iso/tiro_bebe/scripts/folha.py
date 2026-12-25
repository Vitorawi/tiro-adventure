"""Folha de contato de quadros: folha.py <pasta> <saida.jpg> [inicio] [passo] [n] [colunas] [caixa x0,y0,x1,y1]"""
import sys, glob
from PIL import Image, ImageDraw
d, out = sys.argv[1:3]
a = int(sys.argv[3]) if len(sys.argv) > 3 else 0
st = int(sys.argv[4]) if len(sys.argv) > 4 else 1
n = int(sys.argv[5]) if len(sys.argv) > 5 else 40
cols = int(sys.argv[6]) if len(sys.argv) > 6 else 8
fs = sorted(glob.glob(d + '/*.png'))
box = tuple(int(v) for v in sys.argv[7].split(',')) if len(sys.argv) > 7 else None
pick = fs[a::st][:n]
im0 = Image.open(pick[0]); 
if box is None: box = (0, 0) + im0.size
w = 200; h = round(w * (box[3] - box[1]) / (box[2] - box[0]))
rows = (len(pick) + cols - 1) // cols
o = Image.new('RGB', (w * cols, h * rows), (40, 40, 40)); g = ImageDraw.Draw(o)
for i, f in enumerate(pick):
    m = Image.open(f).convert('RGB').crop(box).resize((w, h), Image.LANCZOS); x, y = (i % cols) * w, (i // cols) * h
    o.paste(m, (x, y)); g.text((x + 4, y + 2), str(a + i * st), fill=(255, 255, 255))
o.save(out, quality=85); print(out, o.size, len(fs), 'quadros no total')
