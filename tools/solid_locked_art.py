"""Gera cv_button_locked.png opaco em tom areia (mantem contorno marrom e relevo)."""
import colorsys
from PIL import Image
P = "game/assets/sprites/ui/cook_v2/cv_button_locked.png"
im = Image.open(P).convert("RGBA")
px = im.load()
w, h = im.size
sand = (236, 208, 160)
for y in range(h):
    for x in range(w):
        r, g, b, a = px[x, y]
        if a == 0:
            continue
        s = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)[1]
        if s < 0.30:
            l = (0.3 * r + 0.59 * g + 0.11 * b) / 175.0
            k = max(0.75, min(1.12, 1 + (l - 1) * 0.9))
            px[x, y] = (min(255, int(sand[0] * k)), min(255, int(sand[1] * k)), min(255, int(sand[2] * k)), a)
        else:
            px[x, y] = (r, g, b, a)
im.save(P)

# Estreita a imagem (pontas de 110 px + miolo de 80): larga demais, o miolo encolhia muito e o mipmap o deixava borrado/escuro.
im = Image.open(P).convert("RGBA")
w, h = im.size
if w > 300:
    L, M = 110, 80
    out = Image.new("RGBA", (2 * L + M, h))
    out.paste(im.crop((0, 0, L, h)), (0, 0))
    out.paste(im.crop((w // 2 - M // 2, 0, w // 2 + M // 2, h)), (L, 0))
    out.paste(im.crop((w - L, 0, w, h)), (L + M, 0))
    out.save(P)
