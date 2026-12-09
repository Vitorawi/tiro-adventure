"""Ícone provisório do item first_leash: a coleira azul da Coleção recolorida para vermelho
(o desenho do plano pede coleira vermelha). Só gira o matiz; não deforma nada."""
import colorsys
from PIL import Image
src = "game/assets/sprites/ui/icons/outfit_blue_collar.png"
dst = "game/assets/sprites/ui/icons/item_first_leash.png"
im = Image.open(src).convert("RGBA")
px = im.load()
for y in range(im.height):
    for x in range(im.width):
        r, g, b, a = px[x, y]
        if a == 0:
            continue
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        if s > 0.25 and 0.5 < h < 0.75:  # azul -> vermelho
            h = 0.0 + (h - 0.6) * 0.1
            s = min(1.0, s * 1.1)
            nr, ng, nb = colorsys.hsv_to_rgb(h % 1.0, s, v)
            px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
im.save(dst)
# prancha: ícone novo ao lado dos vizinhos (ampliados 6x)
names = ["item_first_leash", "outfit_blue_collar", "item_lantern", "item_crate", "item_stool",
         "item_birdhouse", "item_garden_fence", "item_fishing_line"]
sheet = Image.new("RGBA", (len(names) * 200, 200), (240, 228, 200, 255))
for i, n in enumerate(names):
    ic = Image.open(f"game/assets/sprites/ui/icons/{n}.png").convert("RGBA").resize((192, 192), Image.NEAREST)
    sheet.alpha_composite(ic, (i * 200 + 4, 4))
import os
os.makedirs("build/screenshots/prancha", exist_ok=True)
sheet.save("build/screenshots/prancha/praca_icones_sem_arte.png")
