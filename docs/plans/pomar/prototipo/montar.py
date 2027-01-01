#!/usr/bin/env python3
"""Monta o protótipo do pomar num arquivo só, com a arte real do jogo. py montar.py saida.html"""
import base64, io, json, sys
from pathlib import Path
from PIL import Image
import numpy as np
ROOT = Path("/home/user/tiro-adventure"); UI = ROOT / "game/assets/sprites/ui"; HERE = Path(__file__).resolve().parent; art = {}
def put(n, im, side, q=86):
    im = im.convert("RGBA"); k = min(1, side / max(im.size)); im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    o = io.BytesIO(); im.save(o, "WEBP", quality=q, method=5); art[n] = "data:image/webp;base64," + base64.b64encode(o.getvalue()).decode()
def ui(n, p, side): put(n, Image.open(UI / p), side)
def clean(im):
    a = np.array(im.convert("RGBA")); a[..., 3] = np.where(a[..., 3] < 24, 0, a[..., 3]); return Image.fromarray(a)
sheet = clean(Image.open(HERE / "arte/frutas.png")); geo = []
cols = ((0, 530), (530, 1010), (1010, 1536))
# fruta: o círculo do corpo sem cabo nem folha (largura medida na metade de baixo)
for n, (r, c) in enumerate([(0, 0), (0, 1), (0, 2), (1, 0), (1, 1), (1, 2)]):
    y0, y1 = ((40, 450), (470, 890))[r]; im = sheet.crop((cols[c][0], y0, cols[c][1], y1)); im = im.crop(im.getbbox()); a = np.array(im)[..., 3] > 128
    h = a.shape[0]; low = a[h // 2:]; xs = np.where(low.any(0))[0]; d = xs[-1] - xs[0] + 1
    cx = (xs[0] + xs[-1]) / 2; cy = h - d / 2 * (.97 if n in (4, 5, 2) else 1)
    geo.append([cx / im.width, cy / h, d / 2 / im.width, im.height / im.width]); put(f"f{n}", im, 260, 90)
for n, box in enumerate([(100, 1020, 420, 1480), (500, 960, 940, 1480), (955, 885, 1536, 1490)]):
    im = sheet.crop(box); im = im.crop(im.getbbox()); geo.append([im.width, im.height]); put(f"tree{n}", im, 600)
put("crate", clean(Image.open(HERE / "arte/caixote.png")), 1136, 88)
put("bg", Image.open(HERE / "arte/fundo.png"), 2000, 80)
for n in ("idle_0", "idle_1", "joy", "open", "ouch", "dizzy"): ui("tiro_" + n, f"yard/rain/tiro_{n}.png", 388)
ui("pine", "yard/rain/bad_pinecone.png", 150); ui("leaf", "yard/rain/leaf_0.png", 60); ui("leaf1", "yard/rain/leaf_1.png", 60); ui("spark", "yard/rain/spark.png", 80)
ui("basket", "horta/basket.png", 214); ui("basket_front", "horta/basket_front.png", 214); ui("star_on", "cook_together/v3/star_on.png", 130); ui("star_off", "cook_together/v3/star_off.png", 130)
ui("rays", "missions/rays.png", 320); ui("apple", "bag/item_apple.png", 150); ui("banana", "bag/item_banana.png", 150); ui("out", "market/tab_out.png", 110); ui("hand", "cook_together/hand.png", 130); ui("gift", "missions/gift.png", 120)
font = base64.b64encode((ROOT / "tools/art/livro_receitas/prototipo/Fredoka.ttf").read_bytes()).decode()
h = (HERE / "pagina.html").read_text()
for k, v in {"/*FONTE*/": "@font-face{font-family:Fredoka;src:url(data:font/ttf;base64,%s) format('truetype');font-weight:300 700}" % font, "/*ARTE*/": "const ART=" + json.dumps(art) + ",GEO=" + json.dumps(geo) + ";", "/*JOGO*/": (HERE / "motor.js").read_text() + (HERE / "jogo.js").read_text()}.items(): h = h.replace(k, v)
Path(sys.argv[1]).write_text(h); print(round(len(h) / 1024), "KB", geo)
