import sys; sys.path.insert(0, sys.argv[1])
import numpy as np
from PIL import Image
from lib import *
D = sys.argv[1]; src = sys.argv[2]
im = Image.open(D + '/guia/' + src)
a = np.asarray(im.convert('RGB')).astype(np.float32); K = fundo(a); print('fundo', K)
rgba = recorta(im, k=K)
cols = (rgba[..., 3] > 60).sum(0) > 0
runs = []; s = None
for i, v in enumerate(list(cols) + [False]):
    if v and s is None: s = i
    if not v and s is not None:
        if i - s > 40: runs.append((s, i))
        s = None
print('figuras', runs)
names = ['s', 'se', 'e', 'ne', 'n']
info = {}
for n, (x0, x1) in zip(names, runs):
    part = maior(rgba[:, max(0, x0 - 6):x1 + 6])
    bx = caixa(part); p = img(part).crop(bx); p.save(f'{D}/guia/{n}.png'); info[n] = p.size
    print(n, p.size, 'base y', bx[3])
# prancha para conferir (fundo creme) + quadros iniciais 960x960 no verde
G = tuple(int(round(v)) for v in K)
alt = max(v[1] for v in info.values()); print('altura máxima', alt, 'verde', G)
o = Image.new('RGB', (5 * 420 + 60, 560), (250, 240, 220))
for i, n in enumerate(names):
    p = Image.open(f'{D}/guia/{n}.png'); k = 420 / alt * 0.92
    q = reduz(p, (round(p.width * k), round(p.height * k)))
    o.paste(q, (30 + i * 420 + 210 - q.width // 2, 520 - q.height), q)
o.save(D + '/guia/guia_tiro.png')
for n in names:
    p = Image.open(f'{D}/guia/{n}.png')
    # corpo com ~46% da altura do quadro; patas na linha y=640 (folga para pulinho, rabo e orelhas)
    k = 440 / alt
    q = reduz(p, (round(p.width * k), round(p.height * k)))
    c = Image.new('RGBA', (960, 960), G + (255,)); c.alpha_composite(q, (480 - q.width // 2, 660 - q.height))
    c.convert('RGB').save(f'{D}/guia/inicio_{n}.png')
print('ok')
