import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image
from lib import arr
V = {'s': ('w_s', 19, 17), 'se': ('w_se', 16, 20), 'e': ('w_e', 28, 19), 'ne': ('w_ne', 31, 15), 'n': ('w_n', 19, 16)}
def info(n, f):
    a = arr(Image.open(f'clipes/k_{n}/{f:03d}.png'))[..., 3]
    m = a > 60; ys, xs = np.where(m)
    w = a / 255.0; tot = w.sum()
    cx = (w.sum(0) * np.arange(a.shape[1])).sum() / tot; cy = (w.sum(1) * np.arange(a.shape[0])).sum() / tot
    # cabeça+tronco: metade de cima
    top = ys.min(); bot = ys.max() + 1
    up = w[:top + (bot - top) * 55 // 100]; ux = (up.sum(0) * np.arange(a.shape[1])).sum() / up.sum()
    return dict(x0=xs.min(), x1=xs.max() + 1, y0=top, y1=bot, cx=cx, cy=cy, ux=ux)
for v, (n, s, P) in V.items():
    st = info(n, 0); en = info(n, 72)
    L = [info(n, f) for f in range(s, s + P + 1)]
    ux = np.array([i['ux'] for i in L]); cy = np.array([i['cy'] for i in L]); y1 = np.array([i['y1'] for i in L]); y0 = np.array([i['y0'] for i in L])
    print(v, 'parado caixa', (st['x0'], st['y0'], st['x1'], st['y1']), 'ux %.1f' % st['ux'], '| fim y1', en['y1'], 'ux %.1f' % en['ux'])
    print('   laço: ux médio %.1f (dif %.1f) min %.1f max %.1f | deriva ux %.1f cy %.1f | base mediana %d min %d max %d | topo mediana %d min %d max %d' % (
        ux[:-1].mean(), ux[:-1].mean() - st['ux'], ux.min(), ux.max(), ux[-1] - ux[0], cy[-1] - cy[0], np.median(y1), y1.min(), y1.max(), np.median(y0), y0.min(), y0.max()))
