# Monta build/lab_briga/ (o que vai para a página do laboratório da briga): copia tools/lab_briga/*.html|js|css e
# converte a arte do jogo em webp, com tamanhos e âncoras em u (3 px = 1 u) em art.js.
# Rodar: py -X utf8 tools/lab_briga/preparar.py
import hashlib
import json
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "game" / "assets" / "sprites" / "ui"
LAKE = SRC / "lake"
OUT = ROOT / "build" / "lab_briga"
ART = OUT / "art"
META = json.loads((ROOT / "game" / "data" / "lake_art.json").read_text(encoding="utf-8"))
SHEET = ROOT / "tools" / "art" / "pesca_v2" / "fonte" / "duelo2.png"
PX = 3.0
out: dict = {}
CACHE = ROOT / "build" / "lab_briga_cache.json"
cache: dict = json.loads(CACHE.read_text(encoding="utf-8")) if CACHE.exists() else {}


def save(name: str, img: Image.Image, quality: int = 88, **anchors) -> None:
    img = img.convert("RGBa").convert("RGBA") if img.mode == "RGBA" else img
    key = hashlib.md5(img.tobytes() + str((img.size, quality)).encode()).hexdigest()     # só regrava o que mudou
    file = ART / f"{name}.webp"
    if cache.get(name) != key or not file.exists():
        img.save(file, quality=quality, method=5)
        cache[name] = key
    entry = {"w": round(img.width / PX, 2), "h": round(img.height / PX, 2)}
    entry.update({k: [round(v[0] / PX, 2), round(v[1] / PX, 2)] for k, v in anchors.items()})
    out[name] = entry


def from_game(name: str, new: str = "") -> None:
    meta = META.get(name, {})
    points = {k: v for k, v in meta.items() if isinstance(v, list) and k != "size"}
    save(new or name, Image.open(LAKE / f"{name}.png").convert("RGBA"), **points)


def gold_ring() -> None:
    img = Image.open(LAKE / "duel_ring_ok.png").convert("RGBA")
    a = img.getchannel("A")
    h, s, v = img.convert("RGB").convert("HSV").split()
    green = h.point(lambda q: 255 if 55 <= q <= 120 else 0)          # so o aro verde muda; corda e contorno ficam
    nh, ns, nv = h.point(lambda q: 34), s.point(lambda q: int(q * 0.86)), v.point(lambda q: min(255, int(q * 1.42)))
    h, s, v = (Image.composite(n, o, green) for n, o in ((nh, h), (ns, s), (nv, v)))
    img = Image.merge("HSV", (h, s, v)).convert("RGB").convert("RGBA")
    img.putalpha(a)
    m = META["duel_ring_ok"]
    save("duel_ring_gold", img, center=m["center"], loop=m["loop"])


def sheet_pieces() -> None:
    img = Image.open(SHEET).convert("RGBA")
    img.putalpha(img.getchannel("A").point(lambda q: max(0, min(255, round((q - 40) * 255 / 196)))))
    cells = {"raiva": (0, 0, 130), "vapor": (1, 0, 150), "fake": (2, 0, 264), "orbe": (3, 0, 90),
             "orbe_off": (0, 1, 90), "seta": (1, 1, 100), "seta_off": (2, 1, 100), "pedra": (3, 1, 300)}
    for name, (col, row, width) in cells.items():
        part = img.crop((col * 384, row * 512, col * 384 + 384, row * 512 + 512))
        part = part.crop(part.getchannel("A").getbbox())
        part = part.resize((width, round(part.height * width / part.width)), Image.LANCZOS)
        save(name, part)


def region() -> None:
    """Cercado de corda com boias. O vermelho vira cortiça: vermelho na briga só quer dizer "não toque"."""
    img = Image.open(SHEET.parent / "regiao.png").convert("RGBA")
    img.putalpha(img.getchannel("A").point(lambda q: 0 if q < 24 else min(255, round((q - 24) * 255 / 220))))
    img = img.crop(img.getchannel("A").getbbox()).resize((1044, 660), Image.LANCZOS)
    a = img.getchannel("A")
    h, s, v = img.convert("RGB").convert("HSV").split()
    red = Image.merge("RGB", (h, s, v)).split()
    mask = Image.new("L", img.size)
    mask.putdata([255 if (q < 12 or q > 240) and w > 120 else 0 for q, w in zip(red[0].getdata(), red[1].getdata())])
    cork = (Image.new("L", img.size, 19), s.point(lambda q: int(q * 0.66)), v.point(lambda q: int(q * 0.86)))
    img2 = Image.merge("HSV", tuple(Image.composite(n, o, mask) for n, o in zip(cork, (h, s, v)))).convert("RGB").convert("RGBA")
    img2.putalpha(a)
    save("regiao", img2, 86, center=(522, 330))


def faces() -> None:
    """Os peixes de frente, encarando (chamar o peixe), os olhos no escuro e a migalha."""
    img = Image.open(SHEET.parent / "encarando.png").convert("RGBA")
    img.putalpha(img.getchannel("A").point(lambda q: max(0, min(255, round((q - 16) * 255 / 230)))))
    rows, cols = (0, 438, 867, 1292, 1536), (0, 665, 1350, 2048)
    cells = [("frente_lambari", 96), ("frente_tilapia", 116), ("frente_carpa", 114), ("frente_pacu", 118), ("frente_tambaqui", 126), ("frente_cascudo", 118),
             ("frente_traira", 106), ("frente_pintado", 116), ("frente_poraque", 112), ("olhos_fechados", 0), ("olhos_abertos", 0), ("migalha", 14)]
    for i, (name, tall) in enumerate(cells):
        part = img.crop((cols[i % 3], rows[i // 3], cols[i % 3 + 1], rows[i // 3 + 1]))
        part = part.crop(part.getchannel("A").point(lambda q: 255 if q > 30 else 0).getbbox())
        k = tall * PX / part.height if tall else 92 * PX / part.width
        part = part.resize((round(part.width * k), round(part.height * k)), Image.LANCZOS)
        save(name, part, center=(part.width / 2, part.height / 2))


def scenery() -> None:
    shore = Image.open(LAKE / "shore.webp").convert("RGB").crop((0, 0, 1536, 890))
    unit = 330 / 890
    w = 1536 * unit
    x = (360 - w) * 0.72
    left = -x / unit
    part = shore.crop((round(left), 0, round(left + 360 / unit), 890)).resize((1080, 990), Image.LANCZOS)
    save("margem", part, 82)
    water = Image.open(LAKE / "water.webp").convert("RGB")
    for name, top in (("agua_raso", 0), ("agua_meio", 860), ("agua_fundo", 1500)):
        save(name, water.crop((0, top, 1024, top + 1560)).resize((1080, 1645), Image.LANCZOS), 78)
    save("agua", water.crop((51, 0, 973, 3072)).resize((1080, 3600), Image.LANCZOS), 80)          # a lagoa inteira: 360 x 1200 u, 0 = superfície
    pier = Image.new("RGBA", (480, 270), (0, 0, 0, 0))                 # 160 x 90 u; fim do deque em (125, 25)
    jet = Image.open(LAKE / "jetty.png").convert("RGBA")
    ex, ey = META["jetty"]["end"]
    pier.alpha_composite(jet.crop((ex - 375, 0, jet.width, jet.height)), (0, 75 - ey)) if ex >= 375 else None
    save("pier", pier, 90, end=(375, 75))


# O rabo de cada pose vira peça solta, para abanar: contorno (px da arte) que separa o rabo do corpo. Os dois últimos pontos são o corte.
TAILS = {
    "watch": [(0, 150), (146, 150), (155, 214), (141, 271)],
    "wag": [(0, 95), (163, 95), (162, 148), (170, 185), (139, 221)],
    "curious": [(0, 179), (148, 179), (153, 221), (141, 277)],
    "alert": [(0, 140), (137, 140), (157, 196), (129, 243)],
    "sad": [(0, 196), (157, 196), (162, 229), (154, 287)],
    "proud": [(0, 152), (139, 152), (151, 208), (133, 268)],
    "joy": [(0, 94), (188, 94), (203, 130), (213, 156), (172, 189)],
    "pull_0": [(0, 60), (152, 60), (152, 110), (160, 147), (129, 180)],
    "pull_1": [(0, 55), (149, 55), (149, 110), (156, 146), (119, 170)],
    "pull_2": [(0, 80), (164, 80), (156, 130), (161, 164), (119, 196)],
    "pull_3": [(0, 65), (182, 65), (178, 100), (174, 130), (176, 150), (140, 179)],
    "super": [(0, 70), (145, 70), (163, 110), (174, 147), (117, 199)],
    "drag": [(0, 110), (107, 110), (107, 137), (92, 149), (89, 168), (50, 192)],
}


def puppy() -> None:
    """Cada pose do Tiro em duas peças: corpo sem rabo (`tiro_*`) e rabo (`rabo_*`, gira no `pivot`, preso em `at` do corpo)."""
    for pose, shape in TAILS.items():
        img = Image.open(LAKE / f"tiro_{pose}.png").convert("RGBA")
        meta = META[f"tiro_{pose}"]
        a = img.getchannel("A")
        up, low = shape[-2], shape[-1]
        cut = Image.new("L", (img.width * 4, img.height * 4), 0)
        ImageDraw.Draw(cut).polygon([(x * 4, y * 4) for x, y in [*shape, (0, low[1])]], fill=255)
        cut = cut.resize(img.size, Image.LANCZOS)
        body = img.copy()
        body.putalpha(ImageChops.multiply(a, ImageChops.invert(cut)))
        # o rabo entra um pouco por baixo do corpo, para a emenda nunca abrir quando ele gira
        dx, dy = low[1] - up[1], up[0] - low[0]
        n = (dx * dx + dy * dy) ** 0.5
        deep = [(x + dx / n * 16, y + dy / n * 16) for x, y in (up, low)]
        wide = Image.new("L", (img.width * 4, img.height * 4), 0)
        ImageDraw.Draw(wide).polygon([(x * 4, y * 4) for x, y in [*shape[:-2], up, *deep, low, (0, low[1])]], fill=255)
        tail = img.copy()
        tail.putalpha(ImageChops.multiply(a, wide.resize(img.size, Image.LANCZOS)))
        box = tail.getchannel("A").getbbox()
        px, py = (up[0] + low[0]) / 2 + dx / n * 6, (up[1] + low[1]) / 2 + dy / n * 6
        save(f"tiro_{pose}", body, feet=meta["feet"], mouth=meta["mouth"], pivot=(px, py))
        save(f"rabo_{pose}", tail.crop(box), pivot=(px - box[0], py - box[1]))


# A linha do meio de cada vara (px da arte): endireitada aqui para a curva nascer só no desenho. O molinete fica pendurado.
ROD_AXIS = {
    "worm": ("rod_bamboo_rod", [(0, 33), (60, 32), (150, 31), (200, 26), (240, 23), (300, 20), (460, 19), (620, 18), (700, 17), (1103, 17)]),
    "dough": ("rod_reel_rod", [(0, 43), (60, 41), (112, 39), (190, 35), (256, 31), (540, 31), (700, 33), (860, 34), (1103, 38)]),
    "lure": ("rod_angler_rod", [(0, 30), (60, 29), (100, 27), (130, 26), (180, 25), (380, 24), (460, 25), (620, 26), (780, 27), (1103, 30)]),
}


def rods() -> None:
    for bait, (name, axis) in ROD_AXIS.items():
        img = Image.open(LAKE / f"{name}.png").convert("RGBA")
        flat = Image.new("RGBA", (img.width, 140), (0, 0, 0, 0))
        for x in range(img.width):
            i = next(k for k in range(1, len(axis)) if x <= axis[k][0])
            (x0, y0), (x1, y1) = axis[i - 1], axis[i]
            flat.paste(img.crop((x, 0, x + 1, img.height)), (x, 40 - round(y0 + (y1 - y0) * (x - x0) / (x1 - x0))))
        flat = flat.convert("RGBa").resize((736, round(140 * 736 / img.width)), Image.LANCZOS).convert("RGBA")
        save(f"vara_{bait}", flat, 90, tip=(733, 40 * 736 / img.width))


# Peças de madeira do jogo (cook_v2): nome novo, arquivo, caixa desenhada (sem a sobra em volta) e borda que não estica.
WOOD = {
    "caixa": ("cv_plank", (7, 2, 404, 149), 34), "cartao": ("cv_card", (4, 1, 219, 274), 32), "cartao_on": ("cv_card_on", (4, 4, 222, 285), 36),
    "pilula": ("cv_pill_neutral", (1, 2, 156, 79), 38), "certo": ("cv_check", (1, 2, 140, 142), 0), "disco": ("cv_tab", (2, 2, 200, 200), 0), "disco_on": ("cv_tab_on", (0, 0, 210, 211), 0),
    "fechar": ("cv_close", (2, 3, 147, 147), 0), "verde": ("cv_button_green", (1, 1, 459, 112), 56), "amarelo": ("cv_button_yellow", (0, 2, 444, 113), 56),
}


def wood() -> None:
    for name, (src, box, margin) in WOOD.items():
        img = Image.open(SRC / "cook_v2" / f"{src}.png").convert("RGBA").crop(box)
        save(name, img, 90, **({"margins": (margin, margin)} if margin else {}))


def windows() -> None:
    """Janelinhas da água de cada fundo, para os cartões das iscas e os cartões das ajudas."""
    for name, box in {"raso": (70, 40, 560, 470), "meio": (400, 60, 890, 490), "fundo": (430, 70, 920, 500)}.items():
        img = Image.open(LAKE / f"vignette_{name}.webp").convert("RGBA").crop(box)
        back = Image.new("RGBA", img.size, (24, 96, 140, 255))
        back.alpha_composite(img)
        save(f"janela_{name}", back.convert("RGB").resize((342, 300), Image.LANCZOS), 84)


def main() -> None:
    ART.mkdir(parents=True, exist_ok=True)
    for name in ["hold", "duel_paw_red", "duel_paw_tired", "duel_ring", "duel_ring_ok", "duel_goal", "duel_stump", "duel_rail",
                 "duel_knob", "hand", "mark_x", "mark_ok", "bubble", "bubbles", "splash", "spark", "mud", "paw_on", "paw_off",
                 "bait_worm", "bait_dough", "bait_lure", "card", "card_gold", "rod_holder"]:
        from_game(name)
    puppy()
    rods()
    wood()
    windows()
    for help_id in ["float", "sinker", "tiny_hook", "glow", "swivel", "steel_line"]:
        from_game("piece_" + help_id, "ajuda_" + help_id)
    for fish, src in {"lambari": "fish_lambari", "tilapia": "fish_tilapia", "carpa": "fish_carp", "pacu": "fish_pacu", "tambaqui": "fish_tambaqui",
                      "cascudo": "fish_cascudo", "traira": "fish_traira", "pintado": "fish_pintado", "poraque": "fish_poraque"}.items():
        from_game(src, "peixe_" + fish)
        from_game(src + "_pull", "peixe_" + fish + "_forca")
    save("moeda", Image.open(SRC / "icons" / "coin.png").convert("RGBA"))
    gold_ring()
    sheet_pieces()
    region()
    faces()
    scenery()
    for old in ART.glob("*.webp"):
        if old.stem not in out:
            old.unlink()
    CACHE.write_text(json.dumps(cache), encoding="utf-8")
    (OUT / "art.js").write_text("self.ARTE = " + json.dumps(out, ensure_ascii=False) + ";\n", encoding="utf-8")
    for f in Path(__file__).parent.iterdir():
        if f.name in ("index.html", "tela.js", "ajudas.js", "motor.js", "lago.js", "tiro.js", "banca.js", "demos.js", "lagoa.js"):
            shutil.copy2(f, OUT / f.name)
    size = sum(f.stat().st_size for f in OUT.rglob("*") if f.is_file())
    print(f"{len(out)} peças, {size / 1024:.0f} KB em {OUT}")


if __name__ == "__main__":
    main()
