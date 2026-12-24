"""Peças dos cuidados, do balão do Tiro e da noite da home nova (protótipo de 24/12).

Saída: game/assets/sprites/ui/home/home_nova_<nome>.png, em 3x do tamanho final.
Fontes: tools/art/home/roleta-v1_*.png (cartões da roleta) e peças que o jogo já tem.
Rodar: py -X utf8 -I tools/home_cuidados_art.py ; depois py -X utf8 -I tools/web_lossy_imports.py e --import.
"""
import colorsys
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools", "art", "home")
UI = os.path.join(ROOT, "game", "assets", "sprites", "ui")
OUT = os.path.join(UI, "home")
S = 3
KEY = (255, 0, 255)


def save(im, name):
    path = os.path.join(OUT, "home_nova_%s.png" % name)
    im.save(path)
    print(name, im.size)


def resize(im, size):
    return im.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


def shadowed(im, pad, dy, blur, color, alpha):
    """Peça com a sombra do CSS (drop-shadow 0 dy blur cor), numa tela com `pad` de folga."""
    w, h = im.size[0] + 2 * pad, im.size[1] + 2 * pad
    mask = Image.new("L", (w, h), 0)
    mask.paste(im.getchannel("A"), (pad, pad + dy))
    mask = mask.filter(ImageFilter.GaussianBlur(blur)).point(lambda v: int(v * alpha))
    out = Image.new("RGBA", (w, h), color + (0,))
    out.putalpha(mask)
    out.alpha_composite(im, (pad, pad))
    return out


# ---------- ícones dos cuidados (sem o fundo colorido do cartão) ----------

def card_icon(name, index):
    im = Image.open(os.path.join(SRC, "roleta-v1_%d.png" % index)).convert("RGB")
    W, H = im.size
    big = im.resize((W * 2, H * 2), Image.LANCZOS)
    w, h = big.size
    px = big.load()
    lo, hi, top, bot = int(w * .18), int(w * .82), int(h * .18), int(h * .82)
    ref = [px[x, y] for x, y in ((lo + 20, top + 20), (hi - 20, top + 20), (lo + 20, bot - 20), (hi - 20, bot - 20), (w // 2, top + 4), (w // 2, bot - 6))]
    med = tuple(sorted(c[i] for c in ref)[3] for i in range(3))
    mh, ms, mv = colorsys.rgb_to_hsv(*(v / 255 for v in med))

    def bg(c):
        hh, s, v = colorsys.rgb_to_hsv(c[0] / 255, c[1] / 255, c[2] / 255)
        d = abs(hh - mh)
        d = min(d, 1 - d)
        return (d < (.085 if name == "bath" else .05 if name != "food" else .035) and v > mv - .17 and s < ms + .17
                and s > ms - (.34 if name == "sleep" else .30) and s > (.02 if name == "bath" else .07))

    seen = bytearray(w * h)

    def flood(stack, test):
        while stack:
            x, y = stack.pop()
            for a, b in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= a < w and 0 <= b < h and not seen[b * w + a] and test(a, b):
                    seen[b * w + a] = 1
                    stack.append((a, b))

    start = []
    for x in range(lo, hi, 3):
        for y in (top, top + 6, bot - 6, bot):
            start.append((x, y))
    for y in range(top, bot, 3):
        for x in (lo, lo + 6, hi - 6, hi):
            start.append((x, y))
    start = [p for p in start if bg(px[p])]
    for x, y in start:
        seen[y * w + x] = 1
    flood(start, lambda a, b: bg(px[a, b]))
    # apaga também o que está ligado à borda da imagem (moldura)
    start = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1), (w // 2, 0), (0, h // 2), (w - 1, h // 2), (w // 2, h - 1)]
    for x, y in start:
        seen[y * w + x] = 1
    flood(start, lambda a, b: True)
    alpha = bytearray(0 if s else 255 for s in seen)
    visited = bytearray(w * h)
    for i in range(w * h):
        if alpha[i] and not visited[i]:
            comp = [i]
            visited[i] = 1
            queue = [i]
            while queue:
                j = queue.pop()
                x, y = j % w, j // w
                for a, b in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= a < w and 0 <= b < h:
                        n = b * w + a
                        if alpha[n] and not visited[n]:
                            visited[n] = 1
                            queue.append(n)
                            comp.append(n)
            if len(comp) < 420:
                for j in comp:
                    alpha[j] = 0
    mask = Image.frombytes("L", (w, h), bytes(alpha)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(1.1))
    result = big.convert("RGBA")
    result.putalpha(mask)
    result = result.crop(mask.point(lambda v: 255 if v > 60 else 0).getbbox())
    scale = 160 / max(result.size)
    save(resize(result, (round(result.width * scale), round(result.height * scale))), "ic_" + name)


# ---------- moldura vazia (o miolo fica transparente para a "água" aparecer) ----------

def card_frame():
    im = Image.open(os.path.join(SRC, "roleta-v1_4.png")).convert("RGBA")
    big = im.resize((im.width * 2, im.height * 2), Image.LANCZOS)
    rgb = big.convert("RGB").filter(ImageFilter.GaussianBlur(1.2))
    w, h = rgb.size
    work = rgb.copy()
    lo, hi, top, bot = int(w * .185), int(w * .815), int(h * .185), int(h * .815)
    for t in range(0, 101, 4):
        x = lo + (hi - lo) * t // 100
        y = top + (bot - top) * t // 100
        for p in ((x, top), (x, bot), (lo, y), (hi, y)):
            if work.getpixel(p) != KEY:
                ImageDraw.floodfill(work, p, KEY, thresh=34)
    hole = Image.new("L", (w, h), 0)
    a, b = work.load(), hole.load()
    for y in range(h):
        for x in range(w):
            if a[x, y] == KEY:
                b[x, y] = 255
    fill = hole.copy()
    ImageDraw.floodfill(fill, (0, 0), 128)
    inside = fill.point(lambda v: 0 if v == 128 else 255).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(1.0))
    frame = big.copy()
    frame.putalpha(ImageChops.subtract(big.getchannel("A"), inside))
    frame = resize(frame, (64 * S, 65 * S))
    # drop-shadow(0 3px 2px rgba(70,28,4,.35))
    save(shadowed(frame, 10 * S, 3 * S, 2 * S, (70, 28, 4), .35), "care_frame")


# ---------- peças que no protótipo são CSS ----------

def rounded_mask(size, radius):
    mask = Image.new("L", (size[0] * 4, size[1] * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0] * 4 - 1, size[1] * 4 - 1), radius * 4, fill=255)
    return mask.resize(size, Image.LANCZOS)


def ellipse_gradient(width, height, color, alpha, stop=0.0, pad=0):
    """radial-gradient(closest-side, cor `stop`%, transparente)."""
    w, h = width * S, height * S
    out = Image.new("RGBA", (w, h), color + (0,))
    mask = Image.new("L", (w, h), 0)
    px = mask.load()
    for y in range(h):
        for x in range(w):
            d = (((x + .5) / w * 2 - 1) ** 2 + ((y + .5) / h * 2 - 1) ** 2) ** .5
            t = 0.0 if d <= stop else min(1.0, (d - stop) / max(1e-6, 1 - stop))
            px[x, y] = int(255 * alpha * (1 - t)) if d < 1 else 0
    out.putalpha(mask)
    return out


def halo():
    """.halo: inset -9 px, canto 26, degradê radial do amarelo (55%) ao transparente."""
    im = ellipse_gradient(82, 83, (255, 220, 90), .95, .55)
    fade = im.getchannel("A")
    # o degradê vai até o lado mais próximo; fora dele o CSS já é transparente
    im.putalpha(ImageChops.multiply(fade, rounded_mask(im.size, 26 * S)))
    save(im, "care_halo")


def tank():
    size = (50 * S, 51 * S)
    base = Image.new("RGBA", size, (243, 230, 207, 255))
    # box-shadow: inset 0 3px 6px rgba(90,40,10,.45)
    inner = Image.new("L", (size[0] + 80, size[1] + 80), 255)
    ImageDraw.Draw(inner).rounded_rectangle((40, 40 + 3 * S, 40 + size[0] - 1, 40 + 3 * S + size[1] - 1), 13 * S, fill=0)
    inner = inner.filter(ImageFilter.GaussianBlur(3 * S)).crop((40, 40, 40 + size[0], 40 + size[1]))
    shade = Image.new("RGBA", size, (90, 40, 10, 0))
    shade.putalpha(inner.point(lambda v: int(v * .45)))
    base.alpha_composite(shade)
    base.putalpha(rounded_mask(size, 13 * S))
    save(base, "care_tank")


def sheen():
    """linear-gradient(100deg, rgba(255,255,255,.35), transparente 45%)."""
    import math
    w, h = 50 * S, 51 * S
    out = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    mask = Image.new("L", (w, h), 0)
    px = mask.load()
    sx, sy = math.sin(math.radians(100)), -math.cos(math.radians(100))
    length = abs(w * sx) + abs(h * sy)
    for y in range(h):
        for x in range(w):
            t = ((x - w / 2) * sx + (y - h / 2) * sy) / length + .5
            px[x, y] = int(255 * .35 * max(0.0, 1 - t / .45))
    out.putalpha(mask)
    save(out, "care_sheen")


def wave():
    """M0 6 Q15-2 30 6 T60 6 T90 6 T120 6 V13 H0 Z num viewBox 120x12, em 100x6 (metade da onda que corre), branca."""
    k = 4 * S
    w, h = 100 * k, 7 * k
    points = []
    for i in range(0, 401):
        x = i / 400 * 120
        seg = min(3, int(x // 30))
        t = (x - seg * 30) / 30
        control = -2 if seg % 2 == 0 else 14
        y = (1 - t) ** 2 * 6 + 2 * (1 - t) * t * control + t * t * 6
        points.append((x / 120 * w, y / 12 * 6 * k))
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).polygon(points + [(w, h), (0, h)], fill=255)
    out = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    out.putalpha(mask)
    save(out.resize((100 * S, 7 * S), Image.LANCZOS), "care_wave")


def cloud():
    """Nuvem do pedido: a do balão antigo espelhada, 104x93, com drop-shadow(0 4px 4px rgba(70,28,4,.25))."""
    im = Image.open(os.path.join(OUT, "home_wish_bubble.png")).convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT)
    im = resize(im, (104 * S, 93 * S))
    save(shadowed(im, 12 * S, 4 * S, 4 * S, (70, 28, 4), .25), "cloud")


def sun_moon():
    k = 8
    size = 24 * S * k
    u = size / 24
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(out)
    color = (243, 165, 31, 255)

    def line(a, b):
        d.line((a[0] * u, a[1] * u, b[0] * u, b[1] * u), fill=color, width=int(2.4 * u))
        for p in (a, b):
            d.ellipse(((p[0] - 1.2) * u, (p[1] - 1.2) * u, (p[0] + 1.2) * u, (p[1] + 1.2) * u), fill=color)

    d.ellipse(((12 - 5.8) * u, (12 - 5.8) * u, (12 + 5.8) * u, (12 + 5.8) * u), fill=color)
    for a, b in (((12, 2), (12, 4)), ((12, 20), (12, 22)), ((2, 12), (4, 12)), ((20, 12), (22, 12)), ((5, 5), (6.4, 6.4)),
                 ((17.6, 17.6), (19, 19)), ((5, 19), (6.4, 17.6)), ((17.6, 6.4), (19, 5))):
        line(a, b)
    save(resize(out, (24 * S, 24 * S)), "sun")
    # lua: disco de raio 8.6 menos o mesmo disco deslocado (o caminho "M20 14.6A8.6 8.6 0 0 1 9.4 4a8.6 8.6 0 1 0 10.6 10.6z")
    full = Image.new("L", (size, size), 0)
    ImageDraw.Draw(full).ellipse(((12 - 8.6) * u, (12 - 8.6) * u, (12 + 8.6) * u, (12 + 8.6) * u), fill=255)
    cut = Image.new("L", (size, size), 0)
    ImageDraw.Draw(cut).ellipse(((18.4 - 8.6) * u, (5.6 - 8.6) * u, (18.4 + 8.6) * u, (5.6 + 8.6) * u), fill=255)
    moon = Image.new("RGBA", (size, size), (111, 134, 201, 255))
    moon.putalpha(ImageChops.subtract(full, cut))
    save(resize(moon, (24 * S, 24 * S)), "moon")


def photo_frame():
    """.photo: cartão creme 74x84, borda 3 #7a4524, canto 7, sombra 0 5 8 e o alfinete em cima."""
    k = 4
    w, h = 74 * S * k, 84 * S * k
    card = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(card)
    d.rounded_rectangle((0, 0, w - 1, h - 1), 7 * S * k, fill=(122, 69, 36, 255))
    b = 3 * S * k
    d.rounded_rectangle((b, b, w - 1 - b, h - 1 - b), 4 * S * k, fill=(255, 250, 240, 255))
    out = shadowed(resize(card, (74 * S, 84 * S)), 14 * S, 5 * S, 4 * S, (80, 35, 8), .35)
    pin = Image.new("RGBA", (8 * S * k, 8 * S * k), (0, 0, 0, 0))
    ImageDraw.Draw(pin).ellipse((0, 0, 8 * S * k - 1, 8 * S * k - 1), fill=(122, 69, 36, 255))
    out.alpha_composite(resize(pin, (8 * S, 8 * S)), ((14 + 33) * S, (14 - 7) * S))
    save(out, "photo_frame")


def main():
    for name, index in (("food", 2), ("bath", 3), ("play", 4), ("sleep", 6)):
        card_icon(name, index)
    card_frame()
    halo()
    tank()
    sheen()
    wave()
    cloud()
    sun_moon()
    photo_frame()
    save(ellipse_gradient(196, 30, (86, 36, 8), .42), "sh_dog")


if __name__ == "__main__":
    main()
