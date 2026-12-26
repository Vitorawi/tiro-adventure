"""Deixa as texturas do chao repetiveis (sem emenda) e grava em WebP.
Uso: python3 -I texturas.py <pasta fonte> <pasta saida>"""
import sys
import numpy as np
from PIL import Image, ImageFilter

def ruido(n, celulas, rng):
    """Ruido suave e repetivel (n x n), entre 0 e 1."""
    g = rng.random((celulas, celulas)).astype(np.float32)
    im = Image.fromarray((g * 255).astype(np.uint8))
    # amplia com volta: cola 3x3 antes de ampliar para as bordas baterem
    t = Image.new('L', (celulas * 3, celulas * 3))
    for i in range(3):
        for j in range(3):
            t.paste(im, (i * celulas, j * celulas))
    t = t.resize((n * 3, n * 3), Image.BICUBIC).crop((n, n, 2 * n, 2 * n))
    return np.asarray(t, dtype=np.float32) / 255.0

def emenda(a, faixa, rng):
    """Cruza as bordas: a saida tem (N - faixa) de lado e repete sem emenda. A troca segue um ruido, nao uma linha."""
    n = a.shape[0]
    m = n - faixa
    out = a[:m, :m].astype(np.float32).copy()
    r = ruido(m, 9, rng)
    # borda esquerda: mistura com o que vem depois do fim
    rampa = (np.arange(faixa, dtype=np.float32) + 0.5) / faixa
    w = np.clip((rampa[None, :] - 0.5) * 3.0 + 0.5 + (r[:, :faixa] - 0.5) * 1.6, 0, 1)[:, :, None]
    out[:, :faixa] = a[:m, :faixa] * w + a[:m, m:m + faixa] * (1 - w)
    # borda de cima, ja com a coluna corrigida: precisa da faixa de baixo com a mesma correcao
    baixo = a[m:m + faixa, :m].astype(np.float32).copy()
    w2 = np.clip((rampa[None, :] - 0.5) * 3.0 + 0.5 + (r[:faixa, :faixa].T - 0.5) * 1.6, 0, 1)[:, :, None]
    baixo[:, :faixa] = a[m:m + faixa, :faixa] * w2 + a[m:m + faixa, m:m + faixa] * (1 - w2)
    wv = np.clip((rampa[:, None] - 0.5) * 3.0 + 0.5 + (r[:faixa, :] - 0.5) * 1.6, 0, 1)[:, :, None]
    out[:faixa, :] = out[:faixa, :] * wv + baixo * (1 - wv)
    return np.clip(out, 0, 255).astype(np.uint8)

def periodo(sinal, lo, hi):
    """Deslocamento (entre lo e hi) em que o sinal 2D mais se parece com ele mesmo, no eixo 0."""
    s = sinal - sinal.mean()
    melhor, valor = lo, -1e9
    for d in range(lo, hi):
        v = float((s[d:] * s[:-d]).mean())
        if v > valor:
            melhor, valor = d, v
    return melhor

def main(fonte, saida):
    rng = np.random.default_rng(7)
    # grama: um pouco menos amarela e mais calma, para as pecas saltarem
    g = np.asarray(Image.open(f'{fonte}/t_grama.png').convert('RGB')).astype(np.float32)
    g[:, :, 0] *= 0.86; g[:, :, 1] *= 0.93; g[:, :, 2] *= 0.98
    media = g.mean(axis=(0, 1), keepdims=True)
    g = media + (g - media) * 0.88
    Image.fromarray(emenda(np.clip(g, 0, 255), 160, rng)).save(f'{saida}/grama.webp', quality=88, method=6)
    a = np.asarray(Image.open(f'{fonte}/t_areia.png').convert('RGB')).astype(np.float32)
    media = a.mean(axis=(0, 1), keepdims=True)
    a = media + (a - media) * 0.9
    a[:, :, 1] *= 0.985; a[:, :, 2] *= 1.06
    Image.fromarray(emenda(np.clip(a, 0, 255), 160, rng)).save(f'{saida}/areia.webp', quality=88, method=6)
    # calcada: acha o periodo das ondas e corta em periodos inteiros antes de cruzar as bordas
    im = Image.open(f'{fonte}/t_calcada.png').convert('RGB')
    cinza = np.asarray(im.convert('L').filter(ImageFilter.GaussianBlur(10)), dtype=np.float32)
    py = periodo(cinza, 200, 420)
    px = periodo(cinza.T, 380, 640)
    print('periodo das ondas: y', py, 'x', px)
    c = np.asarray(im)
    ny, nx = (c.shape[0] - 40) // py, (c.shape[1] - 40) // px
    hy, hx = ny * py, nx * px
    fy, fx = c.shape[0] - hy, c.shape[1] - hx
    print('repete em', hx, 'x', hy, 'faixas', fx, fy)
    out = c[:hy, :hx].astype(np.float32).copy()
    rx = (np.arange(fx, dtype=np.float32) + 0.5) / fx
    wx = np.clip((rx - 0.5) * 2.2 + 0.5, 0, 1)[None, :, None]
    out[:, :fx] = c[:hy, :fx] * wx + c[:hy, hx:hx + fx] * (1 - wx)
    baixo = c[hy:hy + fy, :hx].astype(np.float32).copy()
    baixo[:, :fx] = c[hy:hy + fy, :fx] * wx + c[hy:hy + fy, hx:hx + fx] * (1 - wx)
    ry = (np.arange(fy, dtype=np.float32) + 0.5) / fy
    wy = np.clip((ry - 0.5) * 2.2 + 0.5, 0, 1)[:, None, None]
    out[:fy, :] = out[:fy, :] * wy + baixo * (1 - wy)
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(f'{saida}/calcada.webp', quality=90, method=6)
    for n in ('grama', 'areia', 'calcada'):
        t = Image.open(f'{saida}/{n}.webp')
        print(n, t.size)
        m = Image.new('RGB', (t.width * 2, t.height * 2))
        for i in range(2):
            for j in range(2):
                m.paste(t, (i * t.width, j * t.height))
        m.resize((m.width // 2, m.height // 2), Image.LANCZOS).save(f'/tmp/praca/ver/rep_{n}.jpg', quality=88)

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
