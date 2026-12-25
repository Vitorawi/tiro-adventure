"""Recorta a arte da cozinha nova (docs/plans/cozinha/COZINHA_NOVA.md) para game/assets/sprites/ui/kitchen/ (requer Pillow).

Fonte: tools/art/cozinha_nova/fonte/pecas.png (gerada no Figma em 25/12/2026) e a panela do Cozinhar junto
(cook_together/v3/pot.png), de onde sai o caldo em tons de cinza: a cor entra por multiplicação.
Uso: py -X utf8 -I tools/cozinha_nova_art.py ; depois tools/web_lossy_imports.py e godot --headless --path game --import
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "game/assets/sprites/ui/kitchen"
OUT.mkdir(parents=True, exist_ok=True)


def grava(im, nome, lado=None):
    im = im.convert("RGBA")
    if lado:
        k = min(1, lado / max(im.size))
        if k < 1:
            im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    im.save(OUT / (nome + ".png"), optimize=True)
    print(nome, im.size)


def corta(im):
    a = im.getchannel("A").point(lambda v: 255 if v > 26 else 0)
    return im.crop(a.getbbox())

def limpa(im):
    im = im.convert("RGBA")
    im.putalpha(im.getchannel("A").point([0 if v < 24 else min(255, int((v - 24) * 255 / 222)) for v in range(256)]))
    return im

def matiz(im, graus, sat=1.0, val=1.0):
    """Gira só o vermelho do esmalte; o dourado do puxador e o creme ficam."""
    h, s, v = im.convert("RGB").convert("HSV").split()
    H, S, V = list(h.getdata()), list(s.getdata()), list(v.getdata())
    d = round(graus * 255 / 360)
    for i in range(len(H)):
        if (H[i] < 14 or H[i] > 240) and S[i] > 70:
            H[i] = (H[i] + d) % 256; S[i] = min(255, round(S[i] * sat)); V[i] = min(255, round(V[i] * val))
    h.putdata(H); s.putdata(S); v.putdata(V)
    r = Image.merge("HSV", (h, s, v)).convert("RGBA"); r.putalpha(im.getchannel("A")); return r


folha = limpa(Image.open(ROOT / "tools/art/cozinha_nova/fonte/pecas.png"))
CELULAS = {"pan": (20, 30, 360, 300), "pan_open": (400, 40, 745, 300), "lid": (820, 80, 1100, 280), "burner": (1190, 70, 1500, 290),
           "note": (70, 330, 300, 640), "note_gold": (455, 330, 690, 640), "flame": (840, 380, 1080, 630),
           "tab_cook": (30, 700, 380, 960), "tab_invent": (430, 670, 710, 980), "tab_out": (790, 720, 1100, 950), "basket": (1180, 670, 1500, 990)}
CORES = {"r": (0, 1, 1), "b": (196, .78, .92), "g": (112, .72, .86), "y": (34, 1, 1.06)}
for nome, caixa in CELULAS.items():
    im = corta(folha.crop(caixa))
    if nome in ("pan", "pan_open", "lid"):
        im = im.resize((round(im.width * .8), round(im.height * .8)), Image.LANCZOS)
        for cor, (graus, sat, val) in CORES.items():
            grava(matiz(im, graus, sat, val), f"{nome}_{cor}")
    else:
        grava(im, nome, 260 if nome.startswith("note") else 180)

pot = Image.open(ROOT / "game/assets/sprites/ui/cook_together/v3/pot.png").convert("RGBA")
w, h = pot.size
e = w / 570
m = Image.new("L", (w * 2, h * 2), 0)
ImageDraw.Draw(m).ellipse([v * e * 2 for v in (79, 53, 496, 357)], fill=255)
m = m.resize((w, h), Image.LANCZOS)
lum = pot.convert("L")
vals = sorted(v for v, q in zip(lum.getdata(), m.getdata()) if q)
base = vals[len(vals) // 2]
# mais claro e com menos contraste que o original: a cor do caldo fica viva em cima da mesa laranja
luz = lum.point([min(255, round(128 + (v * 226 / base * 1.12 - 128) * .8)) for v in range(256)])
grava(Image.merge("RGBA", (luz, luz, luz, m.filter(ImageFilter.GaussianBlur(1.2)))), "soup", 570)
print("panela", pot.size)
