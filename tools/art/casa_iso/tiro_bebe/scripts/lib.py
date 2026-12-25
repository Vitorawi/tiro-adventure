"""Ferramentas do recorte do Tiro bebê (numpy + PIL + scipy). Chave de cor no verde, mancha principal, redução limpa."""
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

def fundo(a):
    """Cor média do fundo (cantos)."""
    h, w = a.shape[:2]; k = max(8, min(h, w) // 12)
    c = np.concatenate([a[:k, :k].reshape(-1, 3), a[:k, -k:].reshape(-1, 3), a[-k:, :k].reshape(-1, 3), a[-k:, -k:].reshape(-1, 3)])
    return np.median(c, axis=0)

def recorta(im, lo=0.16, hi=0.46, k=None):
    """Tira o verde e a sombra verde-escura pelo tom (não pelo brilho). Devolve RGBA float (0..255)."""
    a = np.asarray(im.convert('RGB')).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = np.maximum(r, b)
    t = (g - m) / np.maximum(g, 24.0)
    al = np.clip(1.0 - (t - lo) / (hi - lo), 0.0, 1.0)
    if k is None: k = fundo(a)
    aa = np.maximum(al, 0.12)[..., None]
    c = np.clip((a - (1.0 - al[..., None]) * k) / aa, 0, 255)
    c[..., 1] = np.minimum(c[..., 1], np.maximum(c[..., 0], c[..., 2]))  # sem verde vivo na borda
    c[al <= 0] = 0
    return np.dstack([c, al * 255.0])

def maior(rgba, thr=40, keep=1, grow=3):
    """Fica só com as `keep` maiores manchas (tira grãos soltos)."""
    al = rgba[..., 3]
    lab, n = ndi.label(al > thr)
    if n <= keep: return rgba
    sizes = ndi.sum(np.ones_like(lab), lab, index=np.arange(1, n + 1))
    order = np.argsort(sizes)[::-1][:keep] + 1
    mask = np.isin(lab, order)
    mask = ndi.binary_dilation(mask, iterations=grow)
    out = rgba.copy(); out[..., 3] = np.where(mask, al, 0); out[~mask, :3] = 0
    return out

def img(rgba):
    return Image.fromarray(np.clip(rgba, 0, 255).astype(np.uint8), 'RGBA')

def arr(im):
    return np.asarray(im.convert('RGBA')).astype(np.float32)

def caixa(rgba, thr=40):
    ys, xs = np.where(rgba[..., 3] > thr)
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1

def reduz(im, size, box=None):
    """Redimensiona com alfa pré-multiplicado (sem franja)."""
    a = np.asarray(im.convert('RGBA')).astype(np.float32)
    al = a[..., 3:4] / 255.0
    pre = np.dstack([a[..., :3] * al, a[..., 3]])
    chans = [Image.fromarray(pre[..., i]).resize(size, Image.LANCZOS, box=box) for i in range(4)]
    p = np.dstack([np.asarray(c) for c in chans])
    al2 = np.clip(p[..., 3:4], 0, 255)
    rgb = np.where(al2 > 0.5, p[..., :3] * 255.0 / np.maximum(al2, 0.5), 0)
    return Image.fromarray(np.clip(np.dstack([rgb, al2]), 0, 255).astype(np.uint8), 'RGBA')

def sobre(im, cor, size=None, pos=(0, 0)):
    o = Image.new('RGBA', size or im.size, tuple(cor) + (255,)); o.alpha_composite(im, pos); return o.convert('RGB')
