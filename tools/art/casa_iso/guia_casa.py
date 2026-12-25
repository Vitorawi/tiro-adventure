# Guia exato da Casa maior: o canto da cozinha de hoje no lugar e o resto em cores chapadas (a pintura final é gerada em cima).
# Unidades da sala medidas a partir do canto do fundo do chão (0, 0). Rodar: py -X utf8 tools/art/casa_iso/guia_casa.py
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
S = 1.6                       # pixels por unidade
X0, Y0, W, H = -515, -575, 1030, 1360
L = 560                       # lado do losango do chão
CX, CY = L * math.cos(math.radians(30)), L * math.sin(math.radians(30))   # 485, 280
K = CY / CX
WALL = 188                    # altura das paredes
TILE = 104                    # altura do azulejo


def p(x, y):
    return ((x - X0) * S, (y - Y0) * S)


def poly(d, pts, fill, outline=None, width=1):
    pts = [p(*q) for q in pts]
    d.polygon(pts, fill=fill)
    if outline:
        d.line(pts + [pts[0]], fill=outline, width=width, joint="curve")


def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(len(a)))


def main():
    im = Image.new("RGB", (round(W * S), round(H * S)), (255, 236, 205))
    d = ImageDraw.Draw(im)
    # Céu e cidade ao longe
    for y in range(im.height):
        t = min(1.0, y / (420 * S))
        d.line([(0, y), (im.width, y)], fill=tuple(int(v) for v in lerp((196, 226, 240), (253, 234, 204), t)))
    old = Image.open(ROOT / "game/assets/sprites/areas/house/apartment/room.webp").convert("RGB")
    f = S / 2.0
    small = old.resize((round(old.width * f), round(old.height * f)), Image.LANCZOS)
    # canto do fundo do chão de hoje: unidade (300, 245) -> pixel ((300+11)*2, (245+325)*2)
    ox, oy = (300 + 11) * 2 * f, (245 + 325) * 2 * f
    at = p(0, 0)
    shift = (round(at[0] - ox), round(at[1] - oy))
    wide = small.resize((im.width, round(small.height * im.width / small.width)), Image.LANCZOS).filter(ImageFilter.GaussianBlur(3))
    im.paste(wide.crop((0, 150, im.width, 150 + round(560 * S))), (0, 0))
    im.paste(small, shift)
    d = ImageDraw.Draw(im)
    # Fachada do andar de baixo (quase toda atrás das abas)
    poly(d, [(-CX, CY), (0, L), (0, L + 330), (-CX, CY + 330)], (240, 176, 122), (90, 50, 30), 3)
    poly(d, [(CX, CY), (0, L), (0, L + 330), (CX, CY + 330)], (246, 188, 134), (90, 50, 30), 3)
    poly(d, [(-CX - 6, CY + 6), (0, L + 9), (0, L + 34), (-CX - 6, CY + 31)], (247, 226, 194), (90, 50, 30), 2)
    poly(d, [(CX + 6, CY + 6), (0, L + 9), (0, L + 34), (CX + 6, CY + 31)], (252, 233, 204), (90, 50, 30), 2)
    # Paredes
    for side in (-1, 1):
        cream = (246, 224, 190) if side < 0 else (250, 230, 198)
        poly(d, [(0, -WALL), (side * CX, CY - WALL), (side * CX, CY), (0, 0)], cream)
        k0, k1 = (0, 268) if side < 0 else (0, 268)
        tile = (214, 98, 66) if side < 0 else (222, 106, 72)
        poly(d, [(side * k0, k0 * K - TILE), (side * k1, k1 * K - TILE), (side * k1, k1 * K), (side * k0, k0 * K)], tile)
        for i in range(1, 7):
            h = TILE * i / 7
            d.line([p(side * k0, k0 * K - h), p(side * k1, k1 * K - h)], fill=(240, 170, 130), width=2)
        for i in range(0, 19):
            x = k1 * i / 18
            d.line([p(side * x, x * K), p(side * x, x * K - TILE)], fill=(240, 170, 130), width=2)
        # lambri de madeira clara depois da cozinha
        wood = (222, 164, 104) if side < 0 else (230, 174, 112)
        poly(d, [(side * k1, k1 * K - 82), (side * CX, CY - 82), (side * CX, CY), (side * k1, k1 * K)], wood, (120, 70, 40), 3)
        for i in range(1, 12):
            x = k1 + (CX - k1) * i / 12
            d.line([p(side * x, x * K), p(side * x, x * K - 80)], fill=(180, 122, 74), width=2)
        d.line([p(side * k1, k1 * K - 88), p(side * CX, CY - 88)], fill=(150, 92, 54), width=9)
        # beiral de telhas
        poly(d, [(0, -WALL - 34), (side * (CX + 16), CY - WALL - 25), (side * (CX + 16), CY - WALL + 6), (0, -WALL)], (214, 112, 62), (110, 56, 34), 3)
        for i in range(0, 34):
            x = (CX + 14) * i / 33
            d.line([p(side * x, x * K - WALL - 33), p(side * x, x * K - WALL - 2)], fill=(170, 80, 46), width=4)
        d.line([p(side * CX, CY - WALL), p(side * CX, CY)], fill=(120, 70, 40), width=10)
    # Chão
    poly(d, [(0, 0), (CX, CY), (0, L), (-CX, CY)], (232, 152, 84), (90, 50, 30), 3)
    for i in range(1, 28):
        t = i / 28
        a, b = (CX * t, CY * t), (-CX + CX * t, CY + CY * t)
        d.line([p(*a), p(*b)], fill=(205, 124, 62), width=2)
    # Rodapé da frente
    poly(d, [(-CX, CY), (0, L), (0, L + 12), (-CX, CY + 12)], (140, 82, 48))
    poly(d, [(CX, CY), (0, L), (0, L + 12), (CX, CY + 12)], (158, 94, 56))
    # Tapete grande no meio da sala
    cx, cy, rx, ry = 0, 372, 152, 88
    for r, c in ((1.0, (246, 226, 184)), (0.86, (206, 66, 46)), (0.74, (246, 226, 184)), (0.35, (236, 210, 160))):
        a, b = p(cx - rx * r, cy - ry * r), p(cx + rx * r, cy + ry * r)
        d.ellipse([a, b], fill=c, outline=(150, 96, 56), width=3)
    # Canto da cozinha de hoje (janela, cortina, bancada, prateleiras, mesa e telhadinho) no lugar exato
    keep = [(-268, -62), (-60, -186), (-64, -222), (0, -252), (64, -222), (60, -186), (268, -62), (268, 150), (196, 150), (62, 84), (0, 62), (-66, 82),
            (-112, 58), (-268, 154)]
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).polygon([p(*q) for q in keep], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(1.5))
    layer = Image.new("RGB", im.size)
    layer.paste(small, shift)
    im.paste(layer, (0, 0), mask)
    d = ImageDraw.Draw(im)
    # Porta na parede da esquerda
    a, b, top = -272, -352, 152
    poly(d, [(a + 9, -a * K - 5 - top - 10), (b - 9, -b * K + 5 - top - 10), (b - 9, -b * K + 5), (a + 9, -a * K - 5)], (126, 74, 42), (70, 38, 22), 3)
    poly(d, [(a, -a * K - top), (b, -b * K - top), (b, -b * K), (a, -a * K)], (190, 116, 62), (70, 38, 22), 3)
    wa, wb = -290, -334
    poly(d, [(wa, -wa * K - 132), (wb, -wb * K - 132), (wb, -wb * K - 84), (wa, -wa * K - 84)], (178, 222, 236), (90, 50, 30), 4)
    d.ellipse([p(-284, 164 - 72), p(-276, 164 - 62)], fill=(240, 196, 84), outline=(90, 50, 30), width=2)
    # Aparador baixo na parede da direita (em cima dele ficam os troféus)
    a, b, dep, hh = 292, 438, (-36, 21), 46
    A, B = (a, a * K), (b, b * K)
    C, D = (b + dep[0], b * K + dep[1]), (a + dep[0], a * K + dep[1])
    poly(d, [(A[0], A[1] - hh), (B[0], B[1] - hh), (C[0], C[1] - hh), (D[0], D[1] - hh)], (236, 180, 112), (90, 50, 30), 3)
    poly(d, [(D[0], D[1] - hh), (C[0], C[1] - hh), C, D], (206, 142, 80), (90, 50, 30), 3)
    poly(d, [(A[0], A[1] - hh), (D[0], D[1] - hh), D, A], (180, 118, 64), (90, 50, 30), 3)
    for i in (1, 2):
        x = D[0] + (C[0] - D[0]) * i / 3
        y = D[1] + (C[1] - D[1]) * i / 3
        d.line([p(x, y - hh), p(x, y)], fill=(90, 50, 30), width=3)
    # Vasos de planta nos cantos
    for x, y in ((-446, 276), (452, 282)):
        d.ellipse([p(x - 24, y - 92), p(x + 24, y - 30)], fill=(108, 156, 66), outline=(60, 90, 40), width=3)
        poly(d, [(x - 14, y - 32), (x + 14, y - 32), (x + 10, y), (x - 10, y)], (204, 104, 60), (90, 50, 30), 3)
    # Ganchos com a coleira e o casaco, ao lado da porta
    d.line([p(-368, 368 * K - 118), p(-428, 428 * K - 118)], fill=(126, 74, 42), width=10)
    out = HERE / "refs" / "guia_casa.png"
    im.save(out)
    print(out, im.size, out.stat().st_size)
    im.resize((im.width // 2, im.height // 2), Image.LANCZOS).save(ROOT / "build" / "guia_casa.png")


main()
