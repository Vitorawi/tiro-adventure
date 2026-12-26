"""Junta o protótipo num arquivo só (arte e código dentro): python3 juntar.py saida.html"""
import base64, json, pathlib, re, sys
AQUI = pathlib.Path(__file__).parent
b64 = lambda p: base64.b64encode(p.read_bytes()).decode()
html = (AQUI / "index.html").read_text()
arte = {p.stem: "data:image/webp;base64," + b64(p) for p in sorted((AQUI / "art").glob("*.webp"))}
js = (AQUI / "mapa.js").read_text().replace('i.src = "art/" + n + ".webp"', "i.src = ARTE[n]")
html = html.replace("url(art/Fredoka.ttf)", "url(data:font/ttf;base64," + b64(AQUI / "art/Fredoka.ttf") + ")")
html = html.replace('<script src="mapa.js"></script>', "<script>const ARTE = " + json.dumps(arte) + ";</script>\n<script>\n" + js + "</script>")
assert "art/" not in re.sub(r"base64,[A-Za-z0-9+/=]+", "", html).replace("art/1", "")
pathlib.Path(sys.argv[1]).write_text(html)
