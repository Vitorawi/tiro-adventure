"""Escolhe os quadros dos clipes recortados, acerta a origem (chão embaixo do corpo), põe o contorno e grava
quadros.webp + quadros.json (entrada de tools/iso_pet_art.py).  uso: monta.py <pasta de saída> [--debug]"""
import sys, os, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi
from concurrent.futures import ProcessPoolExecutor
from lib import arr, img

D = os.path.dirname(os.path.abspath(__file__))
H_REF = 600.0      # altura do Tiro parado nos clipes (px)
INTER = 240        # altura do Tiro parado no arquivo de quadros
F = INTER / H_REF
COR = (62, 34, 20)

# vista: clipe, início do laço, período (quadros a 24 qps), quadro em que a pata dianteira direita pousa, k da origem
VIEWS = {
    's': dict(clip='w_s', start=19, P=17, zero=35.5, k=0.06, yaw=0),
    'se': dict(clip='w_se', start=16, P=20, zero=35.5, k=0.08, yaw=45),
    'e': dict(clip='w_e', start=28, P=19, zero=31.0, k=0.04, yaw=90),
    'ne': dict(clip='w_ne', start=31, P=15, zero=45.0, k=0.08, yaw=135),
    'n': dict(clip='w_n', start=19, P=16, zero=30.5, k=0.06, yaw=180),
}
TURN = {15: 21, 30: 23, 60: 28, 75: 31, 105: 42, 120: 44, 150: 49, 165: 52}   # giro: ângulo -> quadro
# gestos (vista se): nome -> (clipe, quadros, cabeça manual ou None)
HEAD = {'lie': (560, 360), 'sleep': (620, 430), 'sniff': (620, 420), 'dig': (560, 372)}
CLIPS = {
    'wag': ('p_idle', list(range(6, 20, 2)), None),
    'blink': ('p_idle', [30, 32, 34, 36], None),
    'bark': ('p_idle', list(range(37, 62, 2)), None),
    'sit_in': ('p_sit', list(range(12, 27, 2)), None),
    'sit': ('p_sit', list(range(28, 43, 2)), None),
    'lie_in': ('p_sleep', list(range(6, 34, 3)), ('stand', 'lie')),
    'lie': ('p_sleep', [33], 'lie'),
    'sleep_in': ('p_sleep', [36, 39, 42, 45, 48], ('lie', 'sleep')),
    'sleep': ('p_sleep', [66], 'sleep'),
    'sniff_in': ('p_sniff', [12, 14, 16, 18, 20, 22], ('stand', 'sniff')),
    'sniff': ('p_sniff', list(range(24, 47, 2)), 'sniff'),
    'dig_in': ('p_dig', [9, 12, 15, 18, 21], ('stand', 'dig')),
    'dig': ('p_dig', list(range(23, 35)), 'dig'),
}


def path(clip, f):
    return f'{D}/clipes/k_{clip}/{f:03d}.png'


def load(clip, f):
    return arr(Image.open(path(clip, f)))


def measure(a):
    """Caixa, base, meio das patas e meio do corpo (metade de cima) de um quadro RGBA float."""
    al = a[..., 3]; m = al > 60
    ys, xs = np.where(m); y0, y1 = int(ys.min()), int(ys.max()) + 1
    band = m[max(0, y1 - int(0.10 * H_REF)):y1]
    cols = np.where(band.any(0))[0]; paws = (cols.min() + cols.max() + 1) / 2.0
    w = al / 255.0; up = w[:y0 + (y1 - y0) * 55 // 100]
    ux = float((up.sum(0) * np.arange(al.shape[1])).sum() / up.sum())
    cy = float((w.sum(1) * np.arange(al.shape[0])).sum() / w.sum())
    top = m[y0:y0 + int(0.10 * H_REF)]; tc = top.sum(0).astype(np.float64)
    hx = float((tc * np.arange(al.shape[1])).sum() / tc.sum())
    return dict(x0=int(xs.min()), x1=int(xs.max()) + 1, y0=y0, y1=y1, paws=float(paws), ux=ux, cy=cy, hx=hx)


def outline(a, r=2.6):
    """Tira 1 px da borda (franja do verde) e põe um traço marrom-escuro redondo por baixo."""
    al = a[..., 3]
    er = ndi.gaussian_filter(ndi.minimum_filter(al, size=3), 0.7)
    a2 = np.minimum(al, er) / 255.0
    oa = np.clip((ndi.gaussian_filter(al, r) - 12.0) * 7.0, 0, 255) / 255.0
    out = a2 + oa * (1 - a2)
    rgb = (a[..., :3] * a2[..., None] + np.array(COR, dtype=np.float32) * (oa * (1 - a2))[..., None]) / np.maximum(out, 1e-6)[..., None]
    return np.dstack([rgb, out * 255.0])


def shrink(a, box, factor):
    """Recorta `box` (px do clipe) e reduz com alfa pré-multiplicado."""
    x0, y0, x1, y1 = box
    c = a[y0:y1, x0:x1]
    al = c[..., 3:4] / 255.0
    pre = np.dstack([c[..., :3] * al, c[..., 3]])
    size = (max(1, round((x1 - x0) * factor)), max(1, round((y1 - y0) * factor)))
    ch = [np.asarray(Image.fromarray(pre[..., i].astype(np.float32)).resize(size, Image.LANCZOS)) for i in range(4)]
    p = np.dstack(ch); a2 = np.clip(p[..., 3:4], 0, 255)
    rgb = np.where(a2 > 0.5, p[..., :3] * 255.0 / np.maximum(a2, 0.5), 0)
    return Image.fromarray(np.clip(np.dstack([rgb, a2]), 0, 255).astype(np.uint8), 'RGBA')


def render(job):
    """Um quadro: (nome, clipe, quadro, origem x, origem y, cabeça x ou None, cabeça y ou None)."""
    name, clip, f, ox, oy, hx, hy = job
    a = outline(load(clip, f))
    m = a[..., 3] > 8
    ys, xs = np.where(m)
    box = (max(0, int(xs.min()) - 3), max(0, int(ys.min()) - 3), min(a.shape[1], int(xs.max()) + 4), min(a.shape[0], int(ys.max()) + 4))
    im = shrink(a, box, F)
    if hx is None:
        info = measure(a); hx, hy = info['hx'], info['y0']
    k = im.width / (box[2] - box[0]); ky = im.height / (box[3] - box[1])
    return name, im, [round((box[0] - ox) * k, 2), round((box[1] - oy) * ky, 2)], [round((hx - ox) * F, 2), round((hy - oy) * F, 2)]


def main():
    out = sys.argv[1]; debug = '--debug' in sys.argv
    os.makedirs(out, exist_ok=True)
    jobs = []; meta = {'height_px': INTER, 'views': {}, 'turn': [], 'clips': {}}
    stand = {}
    for v, s in VIEWS.items():
        st = measure(load(s['clip'], 0)); stand[v] = st
        ox, oy = st['paws'], st['y1'] - s['k'] * H_REF
        s['origin'] = (ox, oy)
        jobs.append((f'stand_{v}', s['clip'], 0, ox, oy, None, None))
        # laço do andar: tira a deriva e o deslocamento médio das patas em relação ao parado
        P, start = s['P'], s['start']
        L = [measure(load(s['clip'], f)) for f in range(start, start + P + 1)]
        drift = (L[P]['ux'] - L[0]['ux'], L[P]['cy'] - L[0]['cy'])
        paws = np.mean([L[i]['paws'] - drift[0] * i / P for i in range(P)]) - st['paws']
        body = np.mean([L[i]['ux'] - drift[0] * i / P for i in range(P)]) - st['ux']
        shift = (paws + body) / 2.0
        f0 = math.ceil(s['zero'] - 1e-9); offset = (f0 - s['zero']) / P
        while f0 >= start + P: f0 -= P
        while f0 < start: f0 += P
        names = []
        for i in range(P):
            f = start + ((f0 - start + i) % P); t = (f - start) / P
            jobs.append((f'walk_{v}_{i:02d}', s['clip'], f, ox + shift + drift[0] * t, oy + drift[1] * t, None, None))
            names.append(f'walk_{v}_{i:02d}')
        meta['views'][v] = dict(yaw=s['yaw'], stand=f'stand_{v}', walk=names, offset=round(offset, 4))
        print(f"{v}: laço {start}+{P}, deriva ({drift[0]:.1f}, {drift[1]:.1f}), patas {paws:+.1f} corpo {body:+.1f} -> desloca {shift:+.1f}; origem ({ox:.1f}, {oy:.1f})")
    # giro: origem pelas patas do próprio quadro, k interpolado pelo ângulo
    ks = [(s['yaw'], s['k']) for s in VIEWS.values()]
    for yaw, f in sorted(TURN.items()):
        k = float(np.interp(yaw, [a for a, _ in ks], [b for _, b in ks]))
        g = measure(load('giro', f))
        jobs.append((f'turn_{yaw:03d}', 'giro', f, g['paws'], g['y1'] - k * H_REF, None, None))
        meta['turn'].append(dict(yaw=yaw, frame=f'turn_{yaw:03d}'))
    # gestos: mesma câmera do parado de frente-lado
    ox, oy = VIEWS['se']['origin']
    sh = (stand['se']['hx'], stand['se']['y0'])
    pts = dict(HEAD, stand=sh)
    for name, (clip, frames, head) in CLIPS.items():
        names = []
        for i, f in enumerate(frames):
            if head is None:
                hx = hy = None
            elif isinstance(head, tuple):
                a, b = pts[head[0]], pts[head[1]]; t = (i + 1) / (len(frames) + 1)
                hx, hy = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            else:
                hx, hy = pts[head]
            jobs.append((f'{name}_{i:02d}', clip, f, ox, oy, hx, hy)); names.append(f'{name}_{i:02d}')
        meta['clips'][name] = names
    with ProcessPoolExecutor(6) as ex:
        done = list(ex.map(render, jobs, chunksize=4))
    # prateleiras
    W = 4096; pad = 3; x = y = row = 0; place = {}
    for name, im, at, head in done:
        if x + im.width + pad > W: x = 0; y += row + pad; row = 0
        place[name] = (x, y); x += im.width + pad; row = max(row, im.height)
    sheet = Image.new('RGBA', (W, y + row), (0, 0, 0, 0)); frames = {}
    for name, im, at, head in done:
        px, py = place[name]; sheet.paste(im, (px, py))
        frames[name] = dict(rect=[px, py, im.width, im.height], at=at, head=head)
    meta['frames'] = frames
    # fase do andar mais parecida com o parado (onde ele sai andando e onde chega)
    by = {name: (im, at) for name, im, at, head in done}
    def canvas(name):
        im, at = by[name]; c = Image.new('RGBA', (360, 330), (128, 128, 128, 255))
        c.alpha_composite(im, (round(180 + at[0]), round(300 + at[1]))); return np.asarray(c.convert('L')).astype(np.float32)
    cost = np.zeros(40)
    for v, s in VIEWS.items():
        st = canvas(f'stand_{v}'); P = s['P']; off = meta['views'][v]['offset']
        d = np.array([np.abs(canvas(f'walk_{v}_{i:02d}') - st).mean() for i in range(P)]); d /= d.mean()
        for j in range(40):
            for ph in (j / 40.0, j / 40.0 + 0.5):
                cost[j] += d[int(math.floor(((ph - off) % 1.0) * P + 0.5)) % P]
    meta['rest'] = round(float(np.argmin(cost)) / 40.0, 3); meta['stride'] = 0.5
    print('fase de descanso', meta['rest'], 'custos', np.round(cost, 1).tolist())
    sheet.save(os.path.join(out, 'quadros.webp'), quality=94, alpha_quality=100, method=6)
    with open(os.path.join(out, 'quadros.json'), 'w', encoding='utf-8') as h:
        json.dump(meta, h, ensure_ascii=False, separators=(',', ':'))
    print(len(done), 'quadros', sheet.size, os.path.getsize(os.path.join(out, 'quadros.webp')) // 1024, 'KiB')
    if debug:
        cell = 300; cols = 12; rows = (len(done) + cols - 1) // cols
        o = Image.new('RGB', (cols * cell, rows * cell), (236, 228, 210)); g = ImageDraw.Draw(o)
        for i, (name, im, at, head) in enumerate(done):
            cx, cy = (i % cols) * cell + cell // 2, (i // cols) * cell + cell - 28
            o.paste(im, (round(cx + at[0]), round(cy + at[1])), im)
            g.line([(cx - 40, cy), (cx + 40, cy)], fill=(200, 60, 60)); g.line([(cx, cy - 6), (cx, cy + 6)], fill=(200, 60, 60))
            g.ellipse([cx + head[0] - 3, cy + head[1] - 3, cx + head[0] + 3, cy + head[1] + 3], fill=(40, 120, 255))
            g.text(((i % cols) * cell + 4, (i // cols) * cell + 2), name, fill=(0, 0, 0))
        o.save(os.path.join(D, 'debug_quadros.jpg'), quality=85); print('debug', o.size)


if __name__ == '__main__':
    main()
