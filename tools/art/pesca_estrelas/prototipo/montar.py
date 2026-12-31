#!/usr/bin/env python3
"""Monta o protótipo "Lagoa das estrelas": a pesca de verdade do laboratório (tools/lab_briga) + a trilha das estrelas por cima.
python3 montar.py  ->  /tmp/pesca_estrelas (página pronta para publicar)"""
import json, re, shutil, subprocess, sys
from pathlib import Path
from PIL import Image
ROOT = Path("/home/user/tiro-adventure"); HERE = Path(__file__).resolve().parent
OUT = Path("/tmp/pesca_estrelas"); UI = ROOT / "game/assets/sprites/ui"; LAKE = UI / "lake"
LAB = ROOT / "build/lab_briga"
subprocess.run([sys.executable, str(ROOT / "tools/lab_briga/preparar.py")], check=True)
if OUT.exists(): shutil.rmtree(OUT)
shutil.copytree(LAB, OUT); ART = OUT / "art"
arte = json.loads((OUT / "art.js").read_text()[len("self.ARTE = "):].rstrip().rstrip(";"))
meta = json.loads((ROOT / "game/data/lake_art.json").read_text()); PX = 3.0

def save(name, img, quality=86, **pts):
    img.save(ART / f"{name}.webp", quality=quality, method=5)
    arte[name] = {"w": round(img.width / PX, 2), "h": round(img.height / PX, 2), **{k: [round(v[0] / PX, 2), round(v[1] / PX, 2)] for k, v in pts.items()}}

def hue(img, turn, sat=1.25, val=1.06):
    """Cor de peixe brilhante: gira a cor, sem mexer no preto e no branco."""
    a = img.getchannel("A"); h, s, v = img.convert("RGB").convert("HSV").split()
    h = h.point(lambda q: (q + turn) % 256); s = s.point(lambda q: min(255, int(q * sat + 26))); v = v.point(lambda q: min(255, int(q * val)))
    out = Image.merge("HSV", (h, s, v)).convert("RGB").convert("RGBA"); out.putalpha(a); return out

def pts(name): return {k: v for k, v in meta.get(name, {}).items() if isinstance(v, list) and k != "size"}
GAME = dict(lambari="lambari", tilapia="tilapia", barrigudinho="barrigudinho", cara="cara", mandi="mandi", piau="piau", golden="golden", curimbata="curimbata", matrinxa="matrinxa", tucunare="tucunare", aruana="aruana", pirarara="pirarara")
TURN = dict(lambari=95, tilapia=150, barrigudinho=120, cara=135, mandi=150, piau=70, curimbata=120, matrinxa=110, tucunare=130, aruana=140, pirarara=165)
TURN_LAB = dict(carpa=170, pacu=125, tambaqui=140, cascudo=130, traira=95, pintado=190, poraque=110)   # estes vêm prontos do laboratório
def rosa(img):   # o curimbatá é cinza: trocar o matiz não aparece, então ele ganha cor
    h = Image.merge('RGB', [c.point(lambda v, m=m: min(255, round(v * m))) for c, m in zip(img.convert('RGB').split(), (1.22, 0.74, 1.12))]); h.putalpha(img.getchannel('A')); return h
SCALE = dict(golden=0.62)
for new, src in GAME.items():
    for tail, to in (("", ""), ("_pull", "_forca")):
        img = Image.open(LAKE / f"fish_{src}{tail}.png").convert("RGBA"); p = pts(f"fish_{src}{tail}"); k = SCALE.get(new, 1)
        if k != 1: img = img.resize((round(img.width * k), round(img.height * k)), Image.LANCZOS); p = {a: [c * k for c in b] for a, b in p.items()}
        save(f"peixe_{new}{to}", img, **p)
        if new in TURN: save(f"brilho_{new}{to}", rosa(img) if new == "curimbata" else hue(img, TURN[new]), **p)
    face = Image.open(LAKE / f"face_{src}.png").convert("RGBA"); face.thumbnail((330, 330))
    save(f"frente_{new}", face, center=(face.width / 2, face.height / 2))
for new, turn in TURN_LAB.items():
    for to in ("", "_forca"):
        hue(Image.open(ART / f"peixe_{new}{to}.webp").convert("RGBA"), turn).save(ART / f"brilho_{new}{to}.webp", quality=86, method=5); arte[f"brilho_{new}{to}"] = arte[f"peixe_{new}{to}"]
def plain(name, path, side=None):
    img = Image.open(path).convert("RGBA")
    if side: img.thumbnail((side, side), Image.LANCZOS)
    save(name, img)
for n in ("lily", "rocks", "rock_cave", "boulder", "net", "knots", "ruler", "marker", "badge_moon", "badge_sun", "rare_3", "trophy", "chest_closed", "chest_open", "bait_worm", "golden_worm", "float_stars", "anger", "wood_pill", "book"):
    plain("e_" + n, LAKE / f"{n}.png")
for n in ("star_on", "star_off"): plain("e_" + n, UI / f"cook_together/v3/{n}.png", 120)
for n in ("coin", "rays"): plain("e_" + n, UI / f"missions/{n}.png", 420)
for n in ("lambari", "tilapia"): pass
r = Image.open(LAKE / "ruler.png").convert("RGBA"); r = r.crop((0, 0, 210, r.height)).rotate(28, expand=True, resample=Image.BICUBIC); save("e_ruler_icon", r)
_t = Image.open(UI / "growth/dog_puppy.png").convert("RGBA"); _t.crop((50, 0, 350, 260)).resize((150, 130)).save("/tmp/rosto.png")
plain("tiro_rosto", Path("/tmp/rosto.png")); plain("tiro_inteiro", UI / "growth/dog_puppy.png")
plain("e_vovo", UI / "missions/face_bloblo.png", 150)
for bait, rod in dict(worm="bamboo", dough="reel", lure="angler").items():   # só o cabo da vara, inclinado: é o que se reconhece pequeno
    img = Image.open(LAKE / f"rod_{rod}_rod.png").convert("RGBA").crop((0, 0, 480, 200)).rotate(48, expand=True, resample=Image.BICUBIC)
    img = img.crop(img.getbbox()); img.thumbnail((230, 230), Image.LANCZOS); save(f"vara_h_{bait}", img)
if (UI / "path/frame.png").exists(): plain("e_frame", UI / "path/frame.png")
(OUT / "art.js").write_text("self.ARTE = " + json.dumps(arte, ensure_ascii=False) + ";\n")

# --- emendas no laboratório: peixes que só existem no jogo, uma isca só, e o fim de cada pescaria vai para as estrelas
TELA_JS = (HERE / "tela_cresce.js").read_text()
def patch(file, pairs):
    p = OUT / file; t = p.read_text()
    for a, b in pairs:
        assert a in t, (file, a); t = t.replace(a, b, 1)
    p.write_text(t)
patch("tela.js", [
    ("const WATER = {", "const WATER = { barrigudinho: 'raso', cara: 'raso', mandi: 'raso', piau: 'raso', golden: 'raso', curimbata: 'meio', matrinxa: 'meio', tucunare: 'fundo', aruana: 'fundo', pirarara: 'fundo',"),
    ("function showResult() {", "function showResult() {\n  if (self.Estrelas) return self.Estrelas.fim(duel, called);"),
    ("function menu() {", "function menu() {\n  if (self.Estrelas) queueMicrotask(() => self.Estrelas.voltou());"),
    ("  if (byHand) return;", "  if (byHand || (self.Estrelas && self.Estrelas.aberto)) { last = now; return; }"),
    ("self.Lab = {", "self.Lab = {\n  IMG, get grow() { return grow; },"),
    # o peixe cresce na briga: tamanho.js olha cada passo, e a tela mostra o tamanho e as estrelas na hora
    ("function stepOnce() {\n  duel.step();", TELA_JS + "function stepOnce() {\n  duel.step(); growStep();"),
    ("  drops(from.x, from.y, 10, 80);\n}", "  drops(from.x, from.y, 10, 80);\n  growReset(); if (from.perfect) { grow.k += 0.04; growCm = growCmOf(grow.k); }\n  self.Estrelas?.apresenta(duel);\n}"),
    ("smooth(0, 1, fx.enter.t)) : fishScale();", "smooth(0, 1, fx.enter.t)) * growScale() : fishScale() * growScale();"),
    ("  drawScore(dt);", "  drawScore(dt); drawGrow(dt);"),
])
t = (OUT / "tela.js").read_text()
a, b = t.index("  // placa do nome, com uma bolinha por rodada"), t.index("  if (d.help && ready(HELPS[d.help].art))")
(OUT / "tela.js").write_text(t[:a] + "  drawSize(top);\n" + t[b:])
patch("lagoa.js", [("const SIZE = {", "const SIZE = { barrigudinho: 0.5, cara: 0.64, mandi: 0.7, piau: 0.68, golden: 0.78, curimbata: 0.7, matrinxa: 0.7, tucunare: 0.72, aruana: 0.74, pirarara: 0.74,")])
patch("banca.js", [("const ORDER = ['worm', 'dough', 'lure'];", "const ORDER = self.ISCAS = ['worm'];"), ("for (const id of ORDER) guests[id]", "for (const id of ['worm', 'dough', 'lure']) guests[id]"), ("const FISH_W = {", "const FISH_W = { barrigudinho: 34, cara: 42, mandi: 46, piau: 44, golden: 46,")])
fish = json.loads((ROOT / "game/data/fishing.json").read_text())["fish"]
plan = json.loads((HERE / "estrelas.json").read_text())
for f in plan["fish"]:
    d = fish["fish_" + f.get("game", f["id"])]; f.update(cm=d["cm"], nick=d["nick"], says=d["says"], tip=d["tip_call"], win=d["tip_fight"], fact=d["fact"])
shutil.copy(ROOT / "tools/art/livro_receitas/prototipo/Fredoka.ttf", OUT / "Fredoka.ttf")
for f in ("estrelas.js", "estrelas.css", "tamanho.js"): shutil.copy(HERE / f, OUT / f)
h = (OUT / "index.html").read_text()
h = re.sub(r"<title>.*?</title>", "<title>Pesca: o peixe cresce</title>", h)
h = re.sub(r'<meta name="claude:search" content="[^"]*">', '<meta name="claude:search" content="Protótipo de um jogo de pesca para celular em pé: uma lagoa ilustrada que desce do raso ao fundo. Você escolhe a vara e até onde a linha desce; os peixes são sombras que ganham cor quando são pegos. Cada peixe tem três estrelas de desafio; juntar estrelas abre águas mais fundas, varas novas e peixes raros. A pescaria é jogada com um dedo.">', h)
h = re.sub(r'<link[^>]*(fonts\.g)[^>]*>\s*', "", h)
h = re.sub(r"(?m)^  button(\W)", r"  :where(body > :not(#lagoa-mapa):not(#provas)) button\1", h)
h = h.replace('<script src="motor.js"></script>', '<script src="motor.js"></script>\n<script src="tamanho.js"></script>'); assert "tamanho.js" in h
h = h.replace("</head>", '<link rel="stylesheet" href="estrelas.css">\n</head>')
h = h.replace("</body>", '<div id="lagoa-mapa"></div>\n<script>self.PLANO = ' + json.dumps(plan, ensure_ascii=False) + ';</script>\n<script src="estrelas.js"></script>\n</body>')
(OUT / "index.html").write_text(h)
used = set(arte)
for f in ART.glob("*.webp"):
    if f.stem not in used: f.unlink()
print(len(list(OUT.rglob("*"))), "arquivos", round(sum(f.stat().st_size for f in OUT.rglob("*") if f.is_file()) / 1024), "KB")

# --- tudo num arquivo só (a página publicada): as imagens vão em texto e viram endereços na abertura
import base64
b64 = lambda p: base64.b64encode(p.read_bytes()).decode()
h = (OUT / "index.html").read_text()
pack = {f.stem: b64(f) for f in sorted(ART.glob("*.webp"))}
boot = "self.ART_URL = {}; for (const [n, d] of Object.entries(" + json.dumps(pack) + ")) { const t = atob(d), a = new Uint8Array(t.length); for (let i = 0; i < t.length; i++) a[i] = t.charCodeAt(i); ART_URL[n] = URL.createObjectURL(new Blob([a], { type: 'image/webp' })); }\ndocument.querySelectorAll('img[src^=\"art/\"]').forEach((i) => { i.src = ART_URL[i.getAttribute('src').slice(4, -5)]; });\n"
def js(name):
    t = (OUT / name).read_text().replace("</script", "<\\/script")
    t = t.replace("`art/${name}.webp${attempt ? `?r=${attempt}` : ''}`", "ART_URL[name]").replace("`art/${name}.webp`", "ART_URL[name]").replace("const art = (n) => `art/${n}.webp`;", "const art = (n) => ART_URL[n];").replace('src="art/vara_dough.webp"', 'src="${ART_URL.vara_dough}"')
    assert "art/" not in re.sub(r"//.*", "", t).replace("art/tiro", ""), (name, [l for l in t.splitlines() if "art/" in l][:3])
    return (boot if name == "art.js" else "") + t
h = re.sub(r'<script src="([\w.]+)"></script>', lambda m: "<script>\n" + js(m[1]) + "</script>", h)
css = (OUT / "estrelas.css").read_text().replace("url(Fredoka.ttf)", "url(data:font/ttf;base64," + b64(OUT / "Fredoka.ttf") + ")")
h = h.replace('<link rel="stylesheet" href="estrelas.css">', "<style>" + css + "</style>")
h = re.sub(r"url\(art/(\w+)\.webp\)", lambda m: "url(data:image/webp;base64," + pack[m[1]] + ")", h)
head, tail = h.split("<script>\n" + boot[:20], 1)
head = re.sub(r'src="art/(\w+)\.webp"', lambda m: 'src="data:image/webp;base64,' + pack[m[1]] + '"', head)
h = head + "<script>\n" + boot[:20] + tail
print("sobras:", set(re.findall(r'url\(art/[^)]*\)', h)))
(HERE / "lagoa_das_estrelas.html").write_text(h)
print(round((HERE / "lagoa_das_estrelas.html").stat().st_size / 1024), "KB")
