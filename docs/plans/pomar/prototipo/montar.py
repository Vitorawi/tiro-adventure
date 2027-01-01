#!/usr/bin/env python3
"""Monta o popup do pomar num arquivo só, com a arte do jogo. py montar.py saida.html"""
import base64, io, json, sys
from pathlib import Path
from PIL import Image, ImageFilter, ImageDraw, ImageOps
import numpy as np
ROOT = Path("/home/user/tiro-adventure"); UI = ROOT / "game/assets/sprites/ui"; HERE = Path(__file__).resolve().parent; A = HERE / "arte"; art = {}
def put(n, im, side, q=86):
    im = im.convert("RGBA"); k = min(1, side / max(im.size)); im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    o = io.BytesIO(); im.save(o, "WEBP", quality=q, method=5); art[n] = "data:image/webp;base64," + base64.b64encode(o.getvalue()).decode()
def clean(im):
    a = np.array(im.convert("RGBA")); a[..., 3] = np.where(a[..., 3] < 24, 0, a[..., 3]); return Image.fromarray(a)
def trim(im): return im.crop(im.getbbox())
# topo e abas de verdade: tira o fundo marrom ligado ao meio da tela
hud = np.array(Image.open(A / "hud.png").convert("RGBA")).astype(int); near = np.abs(hud[..., :3] - hud[850, 390, :3]).max(-1) < 3
flat = Image.fromarray((near * 255).astype("uint8")).copy(); ImageDraw.floodfill(flat, (390, 850), 128)
hud[..., 3] = np.where(np.array(flat) == 128, 0, 255)
hud = Image.fromarray(hud.astype("uint8")); put("top", hud.crop((0, 0, 780, 360)), 780, 90); put("tabs", hud.crop((0, 1440, 780, 1688)), 780, 90)
put("world", Image.open(A / "mundo.png"), 1688, 78)
put("bag", Image.open(UI / "home/home_tab_bag.png"), 130)
t = clean(Image.open(A / "arvores.png"))
for i, b in enumerate([(0, 0, 745, 750), (745, 0, 1536, 750), (0, 752, 745, 1536), (760, 752, 1536, 1536)]):
    im = trim(t.crop(b)); put(f"tree{i}", im, 460)
    g = np.array(im).astype(float); l = g[..., :3].mean(-1, keepdims=True); g[..., :3] = (g[..., :3] * .42 + l * .58) * .52 + np.array([238, 234, 196]) * .48; put(f"pale{i}", Image.fromarray(g.astype("uint8")), 460)
f = clean(Image.open(A / "frutas.png")); xs = [0, 383, 785, 1150, 1536]
for r, y in enumerate([(0, 490), (540, 1024)]):
    for c in range(4): put(("ripe" if r == 0 else "green") + str(c), trim(f.crop((xs[c], y[0], xs[c + 1], y[1]))), 190, 90)
bg = Image.open(A / "fundo.png").convert("RGB"); m = Image.new("L", bg.size, 0); ImageDraw.Draw(m).rectangle((560, 520, 1100, 1560), fill=255)
bg = Image.composite(ImageOps.mirror(bg), bg, m.filter(ImageFilter.GaussianBlur(40))); put("lawn", bg.crop((0, 90, 1024, 1500)), 1410, 82)
for n, p in {"box": "horta/box3", "close": "horta/close", "body": "home/lock_body", "bow": "home/lock_bow", "clock": "horta/clock", "leaf": "yard/rain/leaf_0", "leaf1": "yard/rain/leaf_1", "spark": "yard/rain/spark", "hand": "cook_together/hand"}.items(): put(n, Image.open(UI / (p + ".png")), 1056 if n == "box" else 200)
font = base64.b64encode((ROOT / "tools/art/livro_receitas/prototipo/Fredoka.ttf").read_bytes()).decode()
h = (HERE / "tela.html").read_text()
for k, v in {"/*FONTE*/": "@font-face{font-family:Fredoka;src:url(data:font/ttf;base64,%s) format('truetype');font-weight:300 700}" % font, "/*ARTE*/": "const ART=" + json.dumps(art) + ";", "/*TELA*/": (HERE / "tela.js").read_text()}.items(): h = h.replace(k, v)
Path(sys.argv[1]).write_text(h); print(round(len(h) / 1024), "KB")
