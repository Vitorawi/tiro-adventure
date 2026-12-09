import sys
from PIL import Image, ImageDraw
d = sys.argv[1]
names = ["carrossel_1","carrossel_2","sugerido_1","sugerido_2","arco_1","arco_2"]
labels = ["A1 Carrossel","A2 Carrossel","B1 Sugerido + prateleira","B2 Sugerido + prateleira","C1 Arco","C2 Arco"]
W, H = 504, 1088
sheet = Image.new("RGB", (W*6 + 50, H + 60), (245, 235, 215))
dr = ImageDraw.Draw(sheet)
for i, n in enumerate(names):
    im = Image.open(f"{d}/fonte/{n}.png").convert("RGB").resize((W, H), Image.LANCZOS)
    x = 10 + i*(W+8)
    sheet.paste(im, (x, 50))
    dr.text((x+8, 15), labels[i], fill=(80, 50, 20))
sheet.save(f"{d}/prancha_comida.png")
