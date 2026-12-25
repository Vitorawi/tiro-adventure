"""Deriva as 13 caras de frente que faltam (game/assets/sprites/ui/lake/face_<id>.png) das 9 desenhadas à mão:
recolore corpo e nadadeiras com as cores tiradas do próprio desenho de lado (fish_<id>.png), preservando luz e escamas,
e acrescenta os detalhes de cada espécie. Pode rodar de novo: só lê as 9 originais e os desenhos de lado.
Rodar: py -X utf8 tools/pesca_frentes.py   (depois `godot --headless --path game --import`)"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pesca_v3_art as art  # noqa: E402

DEST = art.DEST
SS = 4  # sobreamostragem dos detalhes
INK = (52, 29, 18)
HEIGHT = {"barrigudinho": 270, "cara": 340, "piau": 300, "mandi": 320, "golden": 340, "curimbata": 340, "matrinxa": 330,
          "tucunare": 350, "aruana": 320, "pirarara": 360, "legend_barriguda": 420, "legend_relampago": 390, "legend_vovo": 400}

# Medidas das originais (px da própria imagem): contorno da cabeça, olhos (x, y, raio) e boca.
BASES = {
    "lambari": {"head": [(134, 73), (160, 78), (182, 96), (200, 126), (214, 160), (218, 196), (210, 224), (188, 248), (160, 259), (134, 261),
                         (108, 259), (80, 248), (58, 224), (50, 196), (54, 160), (68, 126), (86, 96), (108, 78)],
                "eyes": [(86, 176, 25), (186, 176, 25)], "mouth": (135, 198)},
    "tilapia": {"head": [(193, 71), (232, 80), (262, 105), (286, 142), (303, 185), (309, 232), (300, 270), (270, 298), (235, 314), (193, 320),
                         (150, 314), (115, 298), (86, 270), (78, 232), (84, 185), (101, 142), (125, 105), (155, 80)],
                "eyes": [(128, 208, 27), (260, 208, 27)], "mouth": (193, 250)},
    "pacu": {"head": [(184, 63), (225, 71), (256, 95), (284, 133), (305, 180), (312, 233), (298, 274), (265, 307), (225, 325), (180, 332),
                      (132, 325), (91, 307), (57, 274), (43, 233), (50, 180), (72, 133), (101, 95), (135, 71)],
             "eyes": [(108, 209, 30), (250, 209, 30)], "mouth": (180, 241)},
    "pintado": {"head": [(232, 85), (275, 92), (312, 115), (342, 150), (360, 195), (356, 232), (330, 258), (290, 275), (232, 283),
                         (175, 275), (134, 258), (108, 232), (104, 195), (122, 150), (152, 115), (190, 92)],
                "eyes": [(154, 192, 24), (309, 192, 24)], "mouth": (232, 236)},
    "tambaqui": {"head": [(230, 65), (278, 75), (320, 105), (355, 150), (382, 205), (390, 255), (375, 295), (340, 327), (290, 350),
                          (230, 358), (170, 350), (120, 327), (85, 295), (70, 255), (78, 205), (105, 150), (140, 105), (182, 75)],
                 "eyes": [(144, 224, 30), (316, 224, 30)], "mouth": (230, 268)},
}


# ---------------------------------------------------------------- cor

def rgb2lab(rgb):
    c = rgb / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    m = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
    xyz = c @ m.T / np.array([0.9505, 1.0, 1.089])
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def lab2rgb(lab):
    fy = (lab[..., 0] + 16) / 116
    f = np.stack([fy + lab[..., 1] / 500, fy, fy - lab[..., 2] / 200], -1)
    xyz = np.where(f ** 3 > 0.008856, f ** 3, (f - 16 / 116) / 7.787) * np.array([0.9505, 1.0, 1.089])
    m = np.array([[3.2406, -1.5372, -0.4986], [-0.9689, 1.8758, 0.0415], [0.0557, -0.2040, 1.0570]])
    c = np.clip(xyz @ m.T, 0, 1)
    c = np.where(c > 0.0031308, 1.055 * c ** (1 / 2.4) - 0.055, 12.92 * c)
    return np.clip(c, 0, 1) * 255


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Side:
    """Desenho de lado, fonte das cores."""

    def __init__(self, name):
        self.img = Image.open(DEST / f"fish_{name}.png").convert("RGBA")
        self.a = np.asarray(self.img).astype(float)

    def pal(self, *boxes):
        """Amostra (em frações da imagem) sem o contorno escuro; devolve pixels LAB."""
        h, w = self.a.shape[:2]
        out = []
        for x0, y0, x1, y1 in boxes:
            p = self.a[int(y0 * h):int(y1 * h), int(x0 * w):int(x1 * w)].reshape(-1, 4)
            p = p[p[:, 3] > 250][:, :3]
            lab = rgb2lab(p)
            out.append(lab[lab[:, 0] > 24])
        return np.concatenate(out)


def flat(*colors):
    """Paleta sintética (escuro → claro) a partir de cores RGB."""
    c = np.array(colors, float)
    t = np.linspace(0, 1, 400)
    s = np.linspace(0, 1, len(c))
    return rgb2lab(np.stack([np.interp(t, s, c[:, i]) for i in range(3)], -1))


def ramp(lab, pal, weight, keep=0.5, contrast=1.0):
    """Leva os pixels (peso > 0) para a paleta: casa o histograma de luz e tira a/b da paleta naquela luz."""
    sel = weight > 0.3
    if not sel.any():
        return lab
    src = np.sort(lab[..., 0][sel])
    pal = pal[np.argsort(pal[:, 0])]
    q = np.interp(lab[..., 0], src, np.linspace(0, 1, len(src)))
    matched = np.interp(q, np.linspace(0, 1, len(pal)), pal[:, 0])
    shifted = (lab[..., 0] - np.median(src)) * contrast + np.median(pal[:, 0])
    L = np.clip(matched * (1 - keep) + shifted * keep, 0, 100)
    n = 24
    idx = np.array_split(np.arange(len(pal)), n)
    xs = [pal[i, 0].mean() for i in idx]
    out = np.empty_like(lab)
    out[..., 0] = L
    for ch in (1, 2):
        ys = np.array([pal[i, ch].mean() for i in idx])
        out[..., ch] = np.interp(L, xs, ys)
    return out


def mix(lab, new, w):
    return lab + (new - lab) * w[..., None]


# ---------------------------------------------------------------- tela de trabalho

class Face:
    def __init__(self, base, name, pad=70):
        src = Image.open(DEST / f"face_{base}.png").convert("RGBA")
        self.k = HEIGHT[name] / src.height
        g = BASES[base]
        k = self.k
        big = src.convert("RGBa").resize((round(src.width * k), round(src.height * k)), Image.LANCZOS).convert("RGBA")
        p = round(pad * k)
        self.pad = p
        self.img = Image.new("RGBA", (big.width + 2 * p, big.height + 2 * p))
        self.img.paste(big, (p, p))
        self.W, self.H = self.img.size
        self.eyes = [(self.x(a), self.y(b), r * k) for a, b, r in g["eyes"]]
        self.mouth = self.pt(g["mouth"])
        self.head_pts = [self.pt(q) for q in g["head"]]
        a = np.asarray(self.img).astype(float)
        self.lab = rgb2lab(a[..., :3])
        self.orig = self.lab.copy()
        self.alpha = a[..., 3] / 255
        yy, xx = np.mgrid[0:self.H, 0:self.W].astype(float)
        self.xx, self.yy = xx, yy
        hm = Image.new("L", (self.W * 2, self.H * 2))
        ImageDraw.Draw(hm).polygon([(x * 2, y * 2) for x, y in self.head_pts], fill=255)
        hm = hm.resize((self.W, self.H), Image.LANCZOS)
        self.head = np.asarray(hm.filter(ImageFilter.GaussianBlur(1.2))).astype(float) / 255
        self.fin = (1 - self.head) * (self.alpha > 0.02)
        ys = [q[1] for q in self.head_pts]
        xs = [q[0] for q in self.head_pts]
        self.top, self.bot = min(ys), max(ys)
        self.left, self.right = min(xs), max(xs)
        self.cx = (self.left + self.right) / 2
        self.eye = np.zeros((self.H, self.W))
        for ex, ey, r in self.eyes:
            self.eye = np.maximum(self.eye, 1 - smooth(r * 1.0, r * 1.14, np.hypot(xx - ex, yy - ey)))
        solid = Image.fromarray((self.alpha > 0.6).astype(np.uint8) * 255)
        inner = solid.filter(ImageFilter.MinFilter(int(5 * self.k) * 2 + 1)).filter(ImageFilter.GaussianBlur(1))
        band = 1 - np.asarray(inner).astype(float) / 255
        L0 = self.orig[..., 0]
        self.ink = np.maximum(1 - smooth(14, 30, L0), band * (1 - smooth(30, 46, L0)))

    def x(self, v):
        return v * self.k + self.pad

    def y(self, v):
        return v * self.k + self.pad

    def pt(self, q):
        return (self.x(q[0]), self.y(q[1]))

    def v(self):
        """0 no topo da cabeça, 1 no queixo."""
        return (self.yy - self.top) / (self.bot - self.top)

    def u(self):
        return (self.xx - self.cx) / ((self.right - self.left) / 2)

    def free(self):
        """Onde a tinta nova pode entrar: fora dos olhos e do contorno."""
        return (1 - self.eye) * (1 - self.ink) * (self.alpha > 0.02)

    def paint(self, pal, mask, **kw):
        w = mask * self.free()
        self.lab = mix(self.lab, ramp(self.lab, pal, w, **kw), w)

    def tone(self, mask, dL=0.0, color=None, amount=1.0):
        """Escurece/clareia (dL) ou puxa para uma cor (mantendo a luz relativa)."""
        w = np.clip(mask * amount, 0, 1) * self.free()
        new = self.lab.copy()
        if color is not None:
            c = rgb2lab(np.array(color, float))
            new[..., 1], new[..., 2] = c[1], c[2]
            new[..., 0] = c[0] + (self.lab[..., 0] - np.median(self.lab[..., 0][w > 0.3] if (w > 0.3).any() else self.lab[..., 0])) * 0.8
        new[..., 0] = np.clip(new[..., 0] + dL, 0, 100)
        self.lab = mix(self.lab, new, w)

    def rim(self, width):
        """Faixa externa das nadadeiras (junto do contorno)."""
        a = Image.fromarray((self.alpha > 0.5).astype(np.uint8) * 255)
        er = a.filter(ImageFilter.MinFilter(int(width * self.k) * 2 + 1)).filter(ImageFilter.GaussianBlur(3 * self.k))
        return self.fin * (1 - np.asarray(er).astype(float) / 255)

    def interior(self, mask, px):
        a = Image.fromarray((np.clip(mask, 0, 1) * (self.alpha > 0.9) * 255).astype(np.uint8))
        a = a.filter(ImageFilter.MinFilter(int(px * self.k) * 2 + 1)).filter(ImageFilter.GaussianBlur(1))
        return np.asarray(a).astype(float) / 255

    def flush(self):
        rgb = lab2rgb(self.lab)
        a = np.dstack([rgb, self.alpha * 255])
        self.img = Image.fromarray(np.round(a).astype(np.uint8), "RGBA")

    def reload(self):
        a = np.asarray(self.img).astype(float)
        self.lab = rgb2lab(a[..., :3])
        self.alpha = a[..., 3] / 255

    # ------------------------------------------------------------ detalhes (coordenadas da tela, sobreamostrados)

    def layer(self):
        return Image.new("RGBA", (self.W * SS, self.H * SS))

    def put(self, layer, clip=None, behind=False):
        small = layer.convert("RGBa").resize((self.W, self.H), Image.LANCZOS).convert("RGBA")
        if clip is not None:
            a = np.asarray(small).astype(float)
            a[..., 3] *= np.clip(clip, 0, 1)
            small = Image.fromarray(a.astype(np.uint8), "RGBA")
        if behind:
            small.alpha_composite(self.img)
            self.img = small
        else:
            self.img.alpha_composite(small)
        self.reload()
        self.flush()


def bez(p, n=40):
    """Bézier de qualquer grau."""
    out = []
    for i in range(n + 1):
        t = i / n
        q = [np.array(v, float) for v in p]
        while len(q) > 1:
            q = [a + (b - a) * t for a, b in zip(q, q[1:])]
        out.append(q[0])
    return out


def stroke(d, pts, w0, w1, fill):
    """Traço que afina de w0 a w1 (coordenadas 1x; desenha em SS)."""
    dense = [np.asarray(pts[0], float)]
    for a, b in zip(pts, pts[1:]):
        m = max(1, int(math.dist(a, b) * SS / 2))
        dense += [a + (b - a) * (j / m) for j in range(1, m + 1)]
    n = max(1, len(dense) - 1)
    for i, p in enumerate(dense):
        r = (w0 + (w1 - w0) * i / n) * SS / 2
        x, y = p[0] * SS, p[1] * SS
        d.ellipse([x - r, y - r, x + r, y + r], fill=fill)


def whisker(d, pts, w0, w1, color, light, ink=INK, edge=2.6):
    stroke(d, pts, w0 + edge * 2, w1 + edge * 1.4, ink + (255,))
    stroke(d, pts, w0, w1, color + (255,))
    stroke(d, [p + np.array((-w0 * 0.12, -w0 * 0.18)) for p in pts], w0 * 0.34, w1 * 0.2, light + (255,))


def S(pts):
    return [(x * SS, y * SS) for x, y in pts]


def soft_dot(d, x, y, rx, ry, fill, ang=0.0):
    pts = []
    for i in range(24):
        t = i / 24 * math.tau
        a, b = math.cos(t) * rx, math.sin(t) * ry
        pts.append((x + a * math.cos(ang) - b * math.sin(ang), y + a * math.sin(ang) + b * math.cos(ang)))
    d.polygon(S(pts), fill=fill)


# ---------------------------------------------------------------- peixes

def barrigudinho():
    f = Face("lambari", "barrigudinho")
    s = Side("barrigudinho")
    v = f.v()
    f.paint(s.pal((0.50, 0.33, 0.68, 0.45)), f.head * (1 - smooth(0.40, 0.66, v)), keep=0.55)
    f.paint(s.pal((0.60, 0.62, 0.74, 0.74)), f.head * smooth(0.40, 0.66, v), keep=0.6)
    f.paint(s.pal((0.10, 0.28, 0.27, 0.72)), f.fin, keep=0.45)
    f.flush()
    # pintinhas escuras nas nadadeiras
    lay = f.layer()
    d = ImageDraw.Draw(lay)
    for x, y, r in [(52, 120, 7), (66, 146, 6), (46, 150, 4.5), (62, 180, 5), (24, 214, 6.5), (46, 228, 5), (28, 232, 3.5),
                    (242, 214, 6.5), (222, 230, 5), (240, 233, 3.5), (133, 30, 5.5), (139, 52, 5), (125, 56, 3.5),
                    (96, 268, 3.5), (174, 268, 3.5)]:
        k = f.k
        soft_dot(d, *f.pt((x, y)), r * k * 1.25, r * k * 1.25, (70, 220, 215, 110))
        soft_dot(d, *f.pt((x, y)), r * k * 0.82, r * k * 0.9, (38, 30, 34, 245))
    f.put(lay, clip=f.interior(f.fin, 3))
    return f


def cara():
    f = Face("tilapia", "cara")
    s = Side("cara")
    v = f.v()
    f.paint(s.pal((0.28, 0.30, 0.55, 0.55)), f.head, keep=0.45, contrast=0.8)
    f.tone(f.head, dL=11)
    f.tone(f.head * smooth(0.72, 1.0, v), dL=7)
    f.paint(s.pal((0.04, 0.36, 0.17, 0.64), (0.33, 0.14, 0.52, 0.22)), f.fin, keep=0.45)
    f.tone(f.fin, dL=4)
    f.flush()
    lay = f.layer()
    d = ImageDraw.Draw(lay)
    k = f.k
    rnd = random.Random(3)
    mx, my = f.mouth
    row = 0
    y = f.top + 14 * k
    while y < f.bot - 12 * k:
        x = f.left + 10 * k + (row % 2) * 11 * k
        while x < f.right - 8 * k:
            px, py = x + rnd.uniform(-2, 2) * k, y + rnd.uniform(-2, 2) * k
            in_mouth = ((px - mx) / (66 * k)) ** 2 + ((py - my - 14 * k) / (44 * k)) ** 2 < 1
            near_eye = any(math.hypot(px - ex, py - ey) < r * 1.55 for ex, ey, r in f.eyes)
            if not in_mouth and not near_eye:
                r = rnd.uniform(3.6, 4.8) * k
                soft_dot(d, px, py, r * 0.8, r * 1.15, (24, 120, 170, 170))
                soft_dot(d, px, py - 0.6 * k, r * 0.6, r * 0.85, (130, 232, 250, 245))
            x += 22 * k
        y += 17 * k
        row += 1
    # pintas azuis em fileiras nas nadadeiras
    for a, b in [((193, 66), (193, 18)), ((165, 68), (150, 34)), ((221, 68), (236, 34)), ((82, 180), (54, 134)), ((82, 214), (50, 176)),
                 ((304, 180), (332, 134)), ((304, 214), (336, 176)), ((74, 270), (24, 248)), ((78, 288), (34, 286)),
                 ((312, 270), (362, 248)), ((308, 288), (352, 286))]:
        for i, p in enumerate(bez([f.pt(a), f.pt(b)], 3)):
            r = (4.6 - i * 0.8) * k
            ang = math.atan2(b[1] - a[1], b[0] - a[0])
            soft_dot(d, p[0], p[1], r * 1.3, r * 0.75, (120, 228, 250, 235), ang)
    f.put(lay, clip=f.interior(f.alpha, 5) * (1 - f.eye))
    return f


def piau():
    f = Face("lambari", "piau")
    s = Side("piau")
    v = f.v()
    f.paint(s.pal((0.36, 0.40, 0.44, 0.52), (0.55, 0.38, 0.64, 0.50)), f.head * (1 - smooth(0.55, 0.8, v)), keep=0.5)
    f.tone(f.head * (1 - smooth(0.55, 0.8, v)), dL=6, color=(226, 190, 108), amount=0.45)
    f.paint(s.pal((0.45, 0.60, 0.70, 0.68)), f.head * smooth(0.55, 0.8, v), keep=0.6)
    f.paint(s.pal((0.03, 0.30, 0.13, 0.70)), f.fin, keep=0.45)
    f.flush()
    k = f.k
    # as manchas pretas do flanco aparecem nas bochechas e na testa
    lay = f.layer()
    d = ImageDraw.Draw(lay)
    for x, y, rx, ry, ang in [(59, 214, 10, 13, 0.2), (209, 214, 10, 13, -0.2), (88, 122, 13, 13, 0), (180, 122, 13, 13, 0)]:
        soft_dot(d, *f.pt((x, y)), rx * k, ry * k, (255, 255, 255, 255), ang)
    spots = np.asarray(lay.getchannel("A").resize((f.W, f.H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.1 * k))).astype(float) / 255
    f.tone(spots * f.head, dL=-27, color=(96, 70, 42), amount=0.92)
    f.flush()
    # dois dentinhos de coelho
    lay = f.layer()
    d = ImageDraw.Draw(lay)
    for x0, x1 in [(121.5, 135), (135, 148.5)]:
        box = [f.x(x0) * SS, f.y(194) * SS, f.x(x1) * SS, f.y(217) * SS]
        d.rounded_rectangle(box, radius=4.5 * k * SS, fill=(255, 250, 232, 255), outline=INK + (255,), width=round(2.6 * k * SS))
        d.line(S([f.pt((x0 + 4, 200)), f.pt((x0 + 4, 209))]), fill=(255, 255, 255, 255), width=round(2.4 * k * SS))
        d.line(S([f.pt((x1 - 3.5, 199)), f.pt((x1 - 3.5, 211))]), fill=(222, 196, 150, 255), width=round(2.4 * k * SS))
    f.put(lay)
    lay = f.layer()
    d = ImageDraw.Draw(lay)
    lip = bez([f.pt((113, 204)), f.pt((124, 190)), f.pt((135, 193)), f.pt((146, 190)), f.pt((157, 204))])
    stroke(d, lip, 8.5 * k, 8.5 * k, INK + (255,))
    stroke(d, lip, 5.2 * k, 5.2 * k, (236, 180, 118, 255))
    stroke(d, [p + (0, -1.2 * k) for p in lip], 1.8 * k, 1.8 * k, (255, 226, 178, 255))
    f.put(lay)
    return f


def mandi():
    f = Face("pintado", "mandi")
    s = Side("mandi")
    v = f.v()
    body = f.head + (1 - f.head) * 0  # barbilhões são pintados depois
    fins = f.fin * ((f.yy < f.y(246)) | ((f.xx > f.x(135)) & (f.xx < f.x(330)) & (f.yy > f.y(270))))
    whisk = f.fin * (1 - fins)
    f.paint(s.pal((0.30, 0.36, 0.52, 0.46), (0.50, 0.40, 0.66, 0.52)), body * (1 - smooth(0.50, 0.82, v)), keep=0.6, contrast=0.8)
    f.paint(s.pal((0.40, 0.60, 0.62, 0.68)), body * smooth(0.50, 0.82, v), keep=0.65)
    f.paint(s.pal((0.06, 0.42, 0.18, 0.68), (0.43, 0.20, 0.52, 0.30)), fins, keep=0.55)
    f.paint(flat((96, 62, 24), (182, 132, 56), (240, 204, 120)), whisk, keep=0.35)
    # íris verde-azulada escura, como no desenho de lado
    for ex, ey, r in f.eyes:
        d = np.hypot(f.xx - ex, f.yy - ey)
        lum = f.orig[..., 0]
        iris = (d < r * 0.86) * smooth(14, 26, lum) * smooth(1.5, 9, np.hypot(f.orig[..., 1], f.orig[..., 2]) - 16) * (1 - smooth(82, 92, lum))
        new = f.lab.copy()
        new[..., 0] = f.lab[..., 0] * 0.52
        new[..., 1], new[..., 2] = -20, -8
        f.lab = mix(f.lab, new, iris)
    f.flush()
    k = f.k
    # pálpebras caídas para fora e sobrancelhas tristes
    lid_pal = lab2rgb(np.median(f.lab[(f.head > 0.9) & (f.yy > f.y(130)) & (f.yy < f.y(165))], axis=0))
    lid = tuple(int(c) for c in lid_pal)
    for i, (ex, ey, r) in enumerate(f.eyes):
        side = -1 if i == 0 else 1  # para fora
        inner = (ex - side * r * 1.08, ey - r * 0.78)
        outer = (ex + side * r * 1.08, ey - r * 0.12)
        edge = bez([inner, (ex, ey - r * 0.72), outer])
        lay = f.layer()
        d = ImageDraw.Draw(lay)
        d.polygon(S([tuple(p) for p in edge] + [(ex + side * r * 1.2, ey - r * 1.5), (ex - side * r * 1.2, ey - r * 1.5)]), fill=lid + (255,))
        eye_clip = 1 - smooth(r * 0.98, r * 1.08, np.hypot(f.xx - ex, f.yy - ey))
        f.put(lay, clip=eye_clip)
        lay = f.layer()
        d = ImageDraw.Draw(lay)
        stroke(d, edge, 4.6 * k, 4.6 * k, INK + (255,))
        brow = bez([(ex - side * r * 1.0, ey - r * 1.58), (ex, ey - r * 1.38), (ex + side * r * 1.15, ey - r * 0.82)])
        stroke(d, brow, 7.5 * k, 3.5 * k, (74, 46, 24, 235))
        f.put(lay)
    # lágrima brilhando
    ex, ey, r = f.eyes[1]
    tx, ty = ex + r * 0.62, ey + r * 1.02
    lay = f.layer()
    d = ImageDraw.Draw(lay)
    drop = [(tx, ty - 15 * k)] + [(tx + math.cos(t) * 8 * k, ty + math.sin(t) * 8 * k) for t in np.linspace(-0.45, math.pi + 0.45, 24)]
    d.polygon(S(drop), fill=(150, 222, 250, 245))
    d.line(S(drop + [drop[0]]), fill=(36, 92, 130, 255), width=round(2.2 * k * SS), joint="curve")
    soft_dot(d, tx - 2.6 * k, ty - 1 * k, 2.6 * k, 3.6 * k, (255, 255, 255, 255))
    f.put(lay)
    return f


def golden():
    f = Face("lambari", "golden")
    s = Side("golden")
    v = f.v()
    f.paint(s.pal((0.42, 0.42, 0.66, 0.60)), f.head * (1 - smooth(0.6, 0.9, v)), keep=0.55)
    f.paint(flat((196, 116, 8), (250, 184, 22), (255, 220, 92), (255, 246, 190)), f.head * smooth(0.6, 0.9, v), keep=0.6)
    f.paint(s.pal((0.10, 0.34, 0.30, 0.62)), f.fin, keep=0.45)
    # só as pontas das nadadeiras puxam para o creme, raio a raio, como no desenho de lado
    far = smooth(88, 132, np.hypot(f.xx - f.x(135), (f.yy - f.y(180)) * 0.9) / f.k)
    w = np.clip(f.rim(9) * 0.6 + f.fin * far, 0, 1) * f.free()
    light = f.lab.copy()
    light[..., 0] = f.lab[..., 0] + (94 - f.lab[..., 0]) * 0.55
    light[..., 1] *= 0.35
    light[..., 2] *= 0.55
    f.lab = mix(f.lab, light, w)
    f.lab[..., 0] = np.clip(f.lab[..., 0] + 5 * f.free() * smooth(55, 85, f.lab[..., 0]), 0, 100)
    f.flush()
    k = f.k
    lay = f.layer()
    d = ImageDraw.Draw(lay)

    def star(x, y, r):
        for scale, color in [(1.55, (255, 214, 80, 120)), (1.0, (255, 255, 236, 255))]:
            R = r * scale
            pts = []
            for i in range(8):
                a = i * math.pi / 4 - math.pi / 2
                rr = R if i % 2 == 0 else R * 0.2
                pts.append((x + math.cos(a) * rr, y + math.sin(a) * rr))
            d.polygon(S(pts), fill=color)

    for x, y, r in [(108, 108, 13), (196, 232, 9), (58, 122, 10), (232, 208, 8), (146, 34, 7)]:
        star(*f.pt((x, y)), r * k)
    f.put(lay)
    return f


def lips(f, base_color, light, y_off=0.0, wide=1.0, thick=1.0, shade=(150, 108, 82)):
    """Boca carnuda por cima da original (cobre os dentes)."""
    k = f.k
    mx, my = f.mouth
    my += y_off * k

    def P(dx, dy):
        return (mx + dx * k * wide, my + dy * k)

    lay = f.layer()
    d = ImageDraw.Draw(lay)
    low = bez([P(-30, 6), P(-16, 21), P(0, 22), P(16, 21), P(30, 6)])
    up = bez([P(-40, 9), P(-24, -14), P(0, -9), P(24, -14), P(40, 9)])
    for pts, w in [(low, 11 * thick), (up, 15 * thick)]:
        stroke(d, pts, (w + 6) * k, (w + 6) * k, INK + (255,))
        stroke(d, pts, w * k, w * k, shade + (255,))
        stroke(d, [p + (0, -1.4 * k) for p in pts], w * k * 0.76, w * k * 0.76, base_color + (255,))
        stroke(d, [p + (0, -w * 0.2 * k) for p in pts[6:-6]], w * k * 0.24, w * k * 0.24, light + (255,))
    stroke(d, bez([P(-33, 10), P(-16, 4), P(0, 5), P(16, 4), P(33, 10)]), 4.5 * k, 4.5 * k, (70, 36, 26, 255))
    f.put(lay)


def curimbata():
    f = Face("pacu", "curimbata")
    s = Side("curimbata")
    v = f.v()
    f.paint(s.pal((0.30, 0.34, 0.60, 0.50)), f.head * (1 - smooth(0.52, 0.76, v)), keep=0.6)
    f.paint(s.pal((0.36, 0.60, 0.62, 0.70)), f.head * smooth(0.52, 0.76, v), keep=0.5, contrast=0.85)
    f.paint(s.pal((0.02, 0.28, 0.14, 0.72), (0.40, 0.14, 0.52, 0.24)), f.fin, keep=0.55)
    f.flush()
    lips(f, (222, 182, 160), (246, 220, 200), y_off=6, wide=1.04, thick=1.3, shade=(158, 116, 100))
    return f


def matrinxa():
    f = Face("pacu", "matrinxa")
    s = Side("matrinxa")
    v = f.v()
    f.paint(s.pal((0.32, 0.36, 0.60, 0.50)), f.head * (1 - smooth(0.52, 0.76, v)), keep=0.6)
    f.tone(f.head * (1 - smooth(0.2, 0.6, v)), dL=4)
    f.paint(s.pal((0.40, 0.62, 0.66, 0.72)), f.head * smooth(0.52, 0.76, v), keep=0.55, contrast=0.85)
    f.paint(s.pal((0.03, 0.26, 0.10, 0.74), (0.43, 0.13, 0.52, 0.22)), f.fin, keep=0.45)
    f.flush()
    k = f.k
    lips(f, (240, 190, 150), (255, 228, 196), y_off=3, wide=0.8, thick=0.82, shade=(182, 120, 90))
    lay = f.layer()
    d = ImageDraw.Draw(lay)
    for i, (ex, ey, r) in enumerate(f.eyes):
        side = -1 if i == 0 else 1

        def on(a, m):
            return (ex + side * math.cos(a) * r * m, ey - math.sin(a) * r * m)

        lid = bez([on(2.35, 1.04), on(1.55, 1.32), on(0.75, 1.2), on(0.25, 1.08)])
        stroke(d, lid, 4 * k, 6 * k, INK + (255,))
        for a, ln in [(1.18, 1.52), (0.82, 1.68), (0.45, 1.72)]:
            stroke(d, bez([on(a, 1.14), on(a - 0.06, 1.38), on(a - 0.24, ln)]), 6 * k, 1.2 * k, INK + (255,))
    f.put(lay)
    return f


def tucunare():
    f = Face("tilapia", "tucunare")
    s = Side("tucunare")
    v = f.v()
    f.paint(s.pal((0.30, 0.30, 0.34, 0.40), (0.42, 0.30, 0.45, 0.40), (0.54, 0.30, 0.57, 0.40), (0.62, 0.36, 0.70, 0.46)),
            f.head * (1 - smooth(0.42, 0.72, v)), keep=0.5)
    f.tone(f.head, dL=9)
    f.paint(s.pal((0.30, 0.62, 0.58, 0.70)), f.head * smooth(0.42, 0.72, v), keep=0.55)
    f.paint(s.pal((0.03, 0.36, 0.13, 0.66), (0.36, 0.16, 0.50, 0.24)), f.fin, keep=0.45)
    f.flush()
    k = f.k
    lay = f.layer()
    d = ImageDraw.Draw(lay)

    def bar(pts, w):
        stroke(d, bez([f.pt(p) for p in pts]), w * k, w * 0.2 * k, (30, 36, 20, 232))

    bar([(193, 72), (192, 110), (193, 165)], 26)
    for m in (1, -1):
        X = lambda x: 193 + (x - 193) * m
        bar([(X(140), 84), (X(137), 120), (X(154), 164)], 25)
        bar([(X(92), 140), (X(110), 156), (X(124), 164)], 23)
        bar([(X(80), 236), (X(104), 252), (X(124), 270)], 22)
    lay = lay.filter(ImageFilter.GaussianBlur(1.6 * SS * k))
    f.put(lay, clip=f.head * (1 - f.eye) * smooth(8, 45, f.orig[..., 0]) * 0.95)
    return f


def aruana():
    f = Face("lambari", "aruana")
    s = Side("aruana")
    f.paint(s.pal((0.25, 0.34, 0.60, 0.62)), f.head, keep=0.6)
    f.paint(s.pal((0.16, 0.23, 0.55, 0.32), (0.02, 0.45, 0.10, 0.62)), f.fin, keep=0.55)
    f.tone(f.head, dL=-3, color=(182, 176, 168), amount=0.35)
    f.flush()
    k = f.k
    # escamas grandes, marca do aruanã
    lay = f.layer()
    d = ImageDraw.Draw(lay)
    row = 0
    y = 82
    while y < 252:
        x = 50 + (row % 2) * 14
        while x < 222:
            px, py = f.pt((x, y))
            r = 14.5 * k
            box = [(px - r) * SS, (py - r) * SS, (px + r) * SS, (py + r) * SS]
            d.arc(box, 25, 155, fill=(128, 100, 78, 185), width=round(2.4 * k * SS))
            d.arc([box[0], box[1] - 2.6 * k * SS, box[2], box[3] - 2.6 * k * SS], 40, 140, fill=(255, 250, 238, 190), width=round(2 * k * SS))
            x += 28
        y += 17
        row += 1
    mx, my = f.mouth
    mouth_free = 1 - (1 - smooth(0.85, 1.15, np.hypot((f.xx - mx) / (50 * k), (f.yy - my - 4 * k) / (28 * k))))
    eyes_free = np.ones_like(f.eye)
    for ex, ey, r in f.eyes:
        eyes_free *= smooth(r * 1.4, r * 1.65, np.hypot(f.xx - ex, f.yy - ey))
    f.put(lay, clip=f.interior(f.head, 6) * mouth_free * eyes_free)
    # dois barbilhões finos no queixo
    lay = f.layer()
    d = ImageDraw.Draw(lay)
    for m in (1, -1):
        X = lambda x: 135 + (x - 135) * m
        pts = bez([f.pt((X(124), 224)), f.pt((X(108), 238)), f.pt((X(98), 262)), f.pt((X(104), 292)), f.pt((X(94), 306))])
        whisker(d, pts, 6.5 * k, 2 * k, (238, 208, 160), (255, 244, 220), edge=2.3 * k)
        soft_dot(d, *f.pt((X(124), 224)), 5.5 * k, 4.5 * k, (230, 202, 164, 255))
    f.put(lay)
    return f


def pirarara():
    f = Face("pintado", "pirarara")
    s = Side("pirarara")
    k = f.k
    u = f.u()
    fins = f.fin * ((f.yy < f.y(246)) | ((f.xx > f.x(135)) & (f.xx < f.x(330)) & (f.yy > f.y(270))))
    whisk = f.fin * (1 - fins)
    # divisa escuro / claro: desce pelos lados, passando por baixo dos olhos
    edge = f.y(212) + 16 * k * u * u + 3 * k * np.sin(u * 11) * np.abs(u)
    low = smooth(-3 * k, 3 * k, f.yy - edge)
    f.paint(s.pal((0.42, 0.34, 0.56, 0.42), (0.66, 0.40, 0.72, 0.46)), f.head * (1 - low), keep=0.45, contrast=0.6)
    f.paint(flat((168, 136, 112), (222, 200, 172), (246, 232, 208), (255, 248, 232)), f.head * low, keep=0.45, contrast=0.8)
    f.paint(s.pal((0.02, 0.38, 0.10, 0.58)), fins, keep=0.5, contrast=0.9)
    base = np.zeros_like(fins)
    for x, y, rx, ry in [(232, 88, 88, 56), (105, 205, 40, 40), (359, 205, 40, 40), (180, 275, 30, 16), (285, 275, 30, 16)]:
        base = np.maximum(base, 1 - smooth(0.7, 1.15, np.hypot((f.xx - f.x(x)) / (rx * k), (f.yy - f.y(y)) / (ry * k))))
    f.paint(s.pal((0.30, 0.34, 0.44, 0.40)), fins * base, keep=0.55)
    f.paint(flat((178, 148, 120), (236, 218, 190), (255, 246, 226)), whisk, keep=0.35)
    f.flush()
    # pintas miúdas na parte de cima
    lay = f.layer()
    d = ImageDraw.Draw(lay)
    rnd = random.Random(11)
    for _ in range(150):
        x, y = rnd.uniform(f.left, f.right), rnd.uniform(f.top, f.y(200))
        r = rnd.uniform(1.1, 2.6) * k
        soft_dot(d, x, y, r, r * 0.85, (24, 18, 18, rnd.randint(140, 220)))
    eyes_free = np.ones_like(f.eye)
    for ex, ey, r in f.eyes:
        eyes_free *= smooth(r * 1.25, r * 1.5, np.hypot(f.xx - ex, f.yy - ey))
    f.put(lay, clip=f.interior(f.head, 5) * eyes_free * (1 - low))
    return f


def specks_out(mask, smallest):
    """Tira os pontinhos soltos (ilhas menores que `smallest` px) do recorte."""
    out = mask.copy()
    seen = np.zeros_like(mask)
    h, w = mask.shape
    for y, x in zip(*np.nonzero(mask)):
        if seen[y, x]:
            continue
        seen[y, x] = True
        island = [(y, x)]
        for cy, cx in island:
            for ny in range(max(0, cy - 1), min(h, cy + 2)):
                for nx in range(max(0, cx - 1), min(w, cx + 2)):
                    if mask[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        island.append((ny, nx))
        if len(island) < smallest:
            for q in island:
                out[q] = False
    return out


def moss(f, pieces):
    """Musgo recortado do próprio desenho de lado da Barriguda (mesma mão): cada peça é (tufo, x, y, largura, giro, espelho)."""
    s = Side("legend_barriguda")
    lab = rgb2lab(s.a[..., :3])
    green = (lab[..., 1] < -5) & (lab[..., 2] > 20) & (s.a[..., 3] > 200)
    cut = s.a.copy()
    cut[..., 3] = np.where(specks_out(green, 12), 255, 0)
    src = Image.fromarray(cut.astype(np.uint8), "RGBA")
    boxes = {"a": (405, 55, 592, 150), "b": (208, 86, 376, 240)}
    k = f.k
    lay = Image.new("RGBA", (f.W, f.H))
    for which, x, y, width, angle, mirror in pieces:
        c = src.crop(boxes[which])
        if mirror:
            c = c.transpose(Image.FLIP_LEFT_RIGHT)
        w = round(width * k)
        c = c.convert("RGBa").resize((w, round(c.height * w / c.width)), Image.LANCZOS)
        c = c.rotate(angle, Image.BICUBIC, expand=True).convert("RGBA")
        px, py = f.pt((x, y))
        c.putalpha(c.getchannel("A").point(lambda v: 0 if v < 48 else v))
        c = Image.merge("RGBA", [ch.point(lambda v: min(255, int(v * 1.12))) for ch in c.split()[:3]] + [c.getchannel("A")])
        al = c.getchannel("A").filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.6))
        under = Image.new("RGBA", c.size, (44, 42, 8, 0))
        under.putalpha(al)
        under.alpha_composite(c)
        lay.alpha_composite(under, (round(px - c.width / 2), round(py - c.height / 2)))
    f.img.alpha_composite(lay)
    f.reload()
    f.flush()


def legend_barriguda():
    f = Face("tambaqui", "legend_barriguda")
    s = Side("legend_barriguda")
    v = f.v()
    f.paint(s.pal((0.42, 0.46, 0.60, 0.58)), f.head * (1 - smooth(0.45, 0.72, v)), keep=0.55)
    f.paint(s.pal((0.50, 0.68, 0.66, 0.78), (0.78, 0.46, 0.86, 0.64)), f.head * smooth(0.45, 0.72, v), keep=0.55)
    f.paint(s.pal((0.03, 0.34, 0.14, 0.68)), f.fin, keep=0.6)
    f.flush()
    moss(f, [("a", 196, 92, 150, 12, False), ("a", 278, 96, 140, -16, True), ("b", 144, 122, 90, -8, False),
             ("b", 318, 120, 82, 8, True), ("a", 236, 80, 150, -3, False)])
    k = f.k
    # sobrancelhas pesadas de peixe velho
    lay = f.layer()
    d = ImageDraw.Draw(lay)
    for m in (1, -1):
        X = lambda x: 230 + (x - 230) * m
        brow = bez([f.pt((X(98), 190)), f.pt((X(138), 172)), f.pt((X(188), 208))])
        stroke(d, brow, 13 * k, 13 * k, INK + (255,))
        stroke(d, brow, 8 * k, 8 * k, (112, 98, 34, 255))
        stroke(d, [p + (0, -2 * k) for p in brow[4:-6]], 3 * k, 2 * k, (202, 178, 82, 255))
    f.put(lay)
    return f


def bolt(f, pts):
    k = f.k
    lay = f.layer()
    d = ImageDraw.Draw(lay)
    poly = [f.pt(p) for p in pts]
    glow = f.layer()
    g = ImageDraw.Draw(glow)
    g.polygon(S(poly), fill=(255, 230, 60, 255))
    g.line(S(poly + poly[:2]), fill=(255, 230, 60, 255), width=round(15 * k * SS), joint="curve")
    glow = glow.filter(ImageFilter.GaussianBlur(5 * k * SS))
    glow.putalpha(glow.getchannel("A").point(lambda a: int(a * 0.55)))
    f.put(glow, clip=(f.alpha > 0.5).astype(float))
    d.line(S(poly + poly[:2]), fill=INK + (255,), width=round(7 * k * SS), joint="curve")
    d.polygon(S(poly), fill=(255, 208, 20, 255))
    cx = sum(p[0] for p in poly) / len(poly)
    cy = sum(p[1] for p in poly) / len(poly)
    inner = [(cx + (x - cx) * 0.62 - 1.5 * k, cy + (y - cy) * 0.78 - 2 * k) for x, y in poly]
    d.polygon(S(inner), fill=(255, 244, 120, 255))
    f.put(lay)


def legend_relampago():
    f = Face("tilapia", "legend_relampago")
    s = Side("legend_relampago")
    v = f.v()
    blue = flat((10, 24, 70), (22, 58, 136), (34, 96, 186), (92, 164, 226), (196, 230, 250))
    silver = s.pal((0.64, 0.56, 0.76, 0.66), (0.40, 0.62, 0.56, 0.66))
    f.paint(silver, f.head, keep=0.55)
    f.paint(flat((40, 66, 110), (100, 138, 180), (184, 204, 218), (244, 248, 248)), f.head * (1 - smooth(0.3, 0.7, v)), keep=0.55)
    f.paint(blue, f.fin, keep=0.45)
    f.paint(flat((150, 92, 0), (232, 166, 8), (255, 210, 40), (255, 240, 150)), f.rim(20) * smooth(0.02, 0.2, f.fin), keep=0.45)
    f.flush()
    k = f.k
    lay = f.layer()
    d = ImageDraw.Draw(lay)

    def bar(pts, w):
        stroke(d, bez([f.pt(p) for p in pts]), w * k, w * 0.3 * k, (20, 52, 138, 240))

    for m in (1, -1):
        X = lambda x: 193 + (x - 193) * m
        bar([(X(150), 70), (X(132), 118), (X(140), 168)], 30)
        bar([(X(90), 130), (X(108), 150), (X(118), 166)], 27)
        bar([(X(78), 240), (X(100), 252), (X(122), 274)], 27)
    bar([(193, 68), (193, 110), (193, 186)], 30)
    lay = lay.filter(ImageFilter.GaussianBlur(1.4 * SS * k))
    tex = smooth(6, 42, f.orig[..., 0])
    f.put(lay, clip=f.head * (1 - f.eye) * tex * 0.92)
    bolt(f, [(201, 92), (173, 133), (190, 133), (178, 170), (217, 122), (198, 122), (215, 92)])
    return f


def tuft(d, pts, color, light, k, edge=3.0):
    d.line(S(pts + pts[:2]), fill=(40, 34, 40, 255), width=round(edge * 2 * k * SS), joint="curve")
    d.polygon(S(pts), fill=color + (255,))


def legend_vovo():
    f = Face("pintado", "legend_vovo")
    s = Side("legend_vovo")
    k = f.k
    v = f.v()
    fins = f.fin * ((f.yy < f.y(246)) | ((f.xx > f.x(135)) & (f.xx < f.x(330)) & (f.yy > f.y(270))))
    whisk = f.fin * (1 - fins)
    # pintas do pintado (manchas escuras) viram pintinhas claras
    L = Image.fromarray(np.clip(f.orig[..., 0] * 2.55, 0, 255).astype(np.uint8))
    around = np.asarray(L.filter(ImageFilter.GaussianBlur(9 * k))).astype(float) / 2.55
    local = np.asarray(L.filter(ImageFilter.GaussianBlur(1.6 * k))).astype(float) / 2.55
    spots = smooth(5, 14, around - local) * (f.yy < f.y(232))
    for ex, ey, r in f.eyes:
        spots = spots * smooth(r * 1.35, r * 1.6, np.hypot(f.xx - ex, f.yy - ey))
    navy = s.pal((0.32, 0.36, 0.60, 0.52))
    f.lab[..., 0] = np.where(spots > 0, f.lab[..., 0] + (around - f.lab[..., 0]) * spots, f.lab[..., 0])
    f.paint(navy, f.head * (1 - smooth(0.62, 0.9, v)), keep=0.55, contrast=0.85)
    f.paint(s.pal((0.50, 0.58, 0.66, 0.64), (0.76, 0.52, 0.82, 0.60)), f.head * smooth(0.62, 0.9, v), keep=0.6)
    f.paint(s.pal((0.02, 0.40, 0.12, 0.62), (0.34, 0.66, 0.42, 0.72)), fins, keep=0.55)
    f.paint(flat((160, 140, 122), (226, 214, 196), (255, 250, 236)), whisk, keep=0.3)
    f.flush()
    mask = f.interior(spots * f.interior(f.head + fins, 4), 0)
    f.tone(mask, dL=4, color=(216, 204, 180), amount=0.92)
    f.lab[..., 0] += mask * f.free() * np.clip(58 - f.lab[..., 0], 0, 40)
    f.flush()
    moss(f, [("a", 190, 100, 80, 14, False), ("a", 280, 102, 72, -18, True)])
    white, light, shade = (222, 218, 208), (250, 248, 240), (164, 160, 166)
    for m in (1, -1):
        X = lambda x: 232 + (x - 232) * m
        P = lambda x, y: f.pt((X(x), y))
        brow = []
        brow += bez([P(204, 183), P(186, 150), P(152, 146)], 14)      # borda de cima
        brow += bez([P(152, 146), P(132, 134), P(100, 134)], 10)      # tufo alto
        brow += bez([P(100, 134), P(120, 148), P(122, 156)], 8)
        brow += bez([P(122, 156), P(104, 158), P(88, 174)], 10)       # tufo do meio
        brow += bez([P(88, 174), P(114, 168), P(126, 172)], 8)
        brow += bez([P(126, 172), P(116, 182), P(112, 198)], 8)       # ponta caída
        brow += bez([P(112, 198), P(134, 172), P(160, 168)], 10)
        brow += bez([P(160, 168), P(184, 170), P(204, 183)], 10)
        brow = [tuple(p) for p in brow]
        lay = f.layer()
        tuft(ImageDraw.Draw(lay), brow, white, light, k)
        f.put(lay)
        # sombra e fios ficam dentro do tufo
        inside = Image.new("L", (f.W * SS, f.H * SS))
        ImageDraw.Draw(inside).polygon(S(brow), fill=255)
        inside = np.asarray(inside.resize((f.W, f.H), Image.LANCZOS)).astype(float) / 255
        lay = f.layer()
        stroke(ImageDraw.Draw(lay), bez([P(202, 184), P(160, 170), P(118, 188)]), 14 * k, 6 * k, shade + (215,))
        f.put(lay.filter(ImageFilter.GaussianBlur(3.5 * SS * k)), clip=inside)
        lay = f.layer()
        d = ImageDraw.Draw(lay)
        for pts, col, w in [([(196, 176), (162, 156), (112, 140)], light, 4.5), ([(178, 168), (140, 158), (98, 170)], shade, 3.2),
                            ([(164, 167), (132, 166), (115, 190)], shade, 3.2), ([(188, 166), (160, 152), (134, 152)], light, 3.5)]:
            stroke(d, bez([P(*p) for p in pts]), w * k, 0.8 * k, col + (255,))
        rnd = random.Random(5)
        for j in range(20):
            x, y = rnd.uniform(130, 190), rnd.uniform(150, 168)
            y += (x - 160) * 0.3
            stroke(d, bez([P(x + 8, y + 3), P(x - 4, y - 3), P(x - 17, y + rnd.uniform(-1, 4))], 12), 2.4 * k, 0.5 * k,
                   rnd.choice([shade, light, (206, 204, 208)]) + (255,))
        f.put(lay, clip=inside)
    lay = f.layer()
    d = ImageDraw.Draw(lay)
    # bigodão branco, com as pontas enroladas
    mx, my = f.mouth
    for m in (1, -1):
        X = lambda x: 232 + (x - 232) * m
        P = lambda x, y: f.pt((X(x), y))
        first = bez([P(204, 226), P(160, 214), P(130, 262), P(112, 318)], 50)
        curl = bez([P(112, 318), P(102, 352), P(66, 350), P(68, 326), P(72, 310), P(92, 314), P(90, 326)], 40)
        whisker(d, first + curl[1:], 10 * k, 2.8 * k, white, light, ink=(52, 36, 32), edge=2.4 * k)
    f.put(lay)
    return f


def finish(name, f):
    img = f.img
    a = np.asarray(img).copy()
    a[a[..., 3] < 6] = 0
    img = Image.fromarray(a, "RGBA")
    img = img.crop(img.getbbox())
    h = HEIGHT[name]
    w = round(img.width * h / img.height)
    img = img.convert("RGBa").resize((w, h), Image.LANCZOS).convert("RGBA")
    file = DEST / f"face_{name}.png"
    if not file.exists() or Image.open(file).convert("RGBA").tobytes() != img.tobytes():
        img.save(file, optimize=True)
    art.done[f"face_{name}"] = {"size": [w, h], "center": [w / 2, h / 2]}


def main() -> None:
    for name in HEIGHT:
        finish(name, globals()[name]())
    art.write_meta()
    print(f"{len(HEIGHT)} caras de frente")


if __name__ == "__main__":
    main()
