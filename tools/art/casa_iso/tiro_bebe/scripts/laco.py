"""Melhores laços num trecho: laco.py <k_dir> <ini> <fim> [min_periodo] -> pares (a,b) com quadro a ~ quadro b."""
import sys, glob
import numpy as np
from PIL import Image
d, ini, fim = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]); mp = int(sys.argv[4]) if len(sys.argv) > 4 else 8
fs = sorted(glob.glob(d + '/*.png'))
def prep(f):
    im = Image.open(f).convert('RGBA').resize((240, 240), Image.BOX)
    a = np.asarray(im).astype(np.float32); al = a[..., 3:4] / 255.0
    return a[..., :3] * al + 128.0 * (1 - al)
fr = {i: prep(fs[i]) for i in range(max(0, ini - 1), min(len(fs), fim + 2))}
def dif(a, b): return float(np.abs(fr[a] - fr[b]).mean())
mov = [dif(i, i + 1) for i in range(ini, fim)]
print('movimento:', ' '.join(f'{ini + i}:{m:.1f}' for i, m in enumerate(mov)), '| médio', round(sum(mov) / len(mov), 2))
res = []
for a in range(ini, fim):
    for b in range(a + mp, fim + 1):
        e = (dif(a, b) + dif(a + 1, b + 1)) / 2 if b + 1 in fr else dif(a, b)
        res.append((round(e, 2), a, b, b - a))
res.sort(); print('laços (erro, a, b, período):', res[:14])
print('parado vs quadro 0:', ' '.join(f'{i}:{dif(i, max(0, ini - 1)):.1f}' for i in range(ini, fim + 1)) if ini <= 1 else '')
