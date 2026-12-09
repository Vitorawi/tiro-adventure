"""Monta prancha e GIF da cerimônia a partir dos quadros de tests/ceremony_door_shots.gd.
Uso: py -X utf8 -I tools/ceremony_sheet.py build/screenshots/ceremony_door/360x780"""
import glob, os, sys
from PIL import Image
pasta = sys.argv[1]
quadros = sorted(glob.glob(os.path.join(pasta, "f_*.png")))
ims = [Image.open(q).convert("RGB") for q in quadros]
w, h = ims[0].size
# Prancha: até 12 quadros por linha de cenas (um a cada 3).
escolha = ims[::3] + [Image.open(os.path.join(pasta, "card.png")).convert("RGB")]
colunas = 8
linhas = (len(escolha) + colunas - 1) // colunas
esc = 0.34
tw, th = int(w * esc), int(h * esc)
prancha = Image.new("RGB", (colunas * tw, linhas * th), (30, 20, 10))
for i, im in enumerate(escolha):
    prancha.paste(im.resize((tw, th), Image.LANCZOS), ((i % colunas) * tw, (i // colunas) * th))
prancha.save(os.path.join(pasta, "prancha.png"))
# GIF: um quadro a cada 100 ms, reduzido.
gw = 240
gif = [im.resize((gw, int(h * gw / w)), Image.LANCZOS).convert("P", palette=Image.ADAPTIVE) for im in ims]
gif += [Image.open(os.path.join(pasta, "card.png")).convert("RGB").resize((gw, int(h * gw / w)), Image.LANCZOS).convert("P", palette=Image.ADAPTIVE)] * 12
gif[0].save(os.path.join(pasta, "cerimonia.gif"), save_all=True, append_images=gif[1:], duration=100, loop=0, optimize=True)
print(len(ims), "quadros;", prancha.size)
