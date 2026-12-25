"""Acha o ciclo do andar num clipe recortado: ciclo.py <clipes/k_nome> [ini] [fim]"""
import sys, glob
import numpy as np
from PIL import Image
d = sys.argv[1]; fs = sorted(glob.glob(d + '/*.png'))
ini = int(sys.argv[2]) if len(sys.argv) > 2 else 8
fim = int(sys.argv[3]) if len(sys.argv) > 3 else len(fs) - 6
def prep(f):
    im = Image.open(f).convert('RGBA').resize((240, 240), Image.BOX)
    a = np.asarray(im).astype(np.float32); al = a[..., 3:4] / 255.0
    return a[..., :3] * al + 128.0 * (1 - al)
fr = [prep(f) for f in fs]; n = len(fr)
def dif(a, b): return float(np.abs(fr[a] - fr[b]).mean())
mov = [dif(i, i + 1) for i in range(n - 1)]
print('movimento por quadro:', ' '.join(f'{i}:{m:.1f}' for i, m in enumerate(mov)))
res = []
for P in range(8, 40):
    for s in range(ini, fim - P):
        e = dif(s, s + P); e2 = dif(s + 1, s + P + 1) if s + P + 1 < n else e
        res.append(((e + e2) / 2, P, s))
res.sort()
print('melhores (erro, período, início):', [(round(a, 2), p, s) for a, p, s in res[:12]])
best = {}
for a, p, s in res: best.setdefault(p, (round(a, 2), s))
print('por período:', {p: best[p] for p in sorted(best)})
# erro de referência: quadros vizinhos (movimento típico)
print('movimento médio no trecho:', round(sum(mov[ini:fim]) / (fim - ini), 2))
