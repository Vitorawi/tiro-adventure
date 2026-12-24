"""Pratos montados por peças (docs/plans/cozinha/PRATOS_PECAS.md).

Recorta as folhas do Scenario (tools/art/pratos_pecas/fonte), pinta a comida rosa da base com a cor da mistura e põe os
ingredientes por cima.

  py -X utf8 -I tools/pratos_pecas_art.py --previa <saida.png>   folha de prévia
  py -X utf8 -I tools/pratos_pecas_art.py --instalar             grava as peças do jogo (idempotente); depois rode o --import

O jogo monta os pratos em game/scripts/ui/dish_art.gd a partir de game/assets/sprites/ui/home/dish/ e de
game/data/dish_art.json (os dois saem daqui: mude os números aqui e reinstale).
"""
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/art/pratos_pecas/fonte"
BASES = ["papinha", "sopinha", "mingau", "petisco", "biscoito", "gororoba"]
INGR = ["cenoura", "batata", "abobora", "abobrinha", "batata_doce", "aveia", "milho", "arroz", "ovo", "peixe", "maca",
        "banana", "melancia", "peixe_grande", "leite", "salsinha"]
# Cor que cada ingrediente dá à mistura, e quanto ele puxa.
COLOR = {"cenoura": ((244, 132, 40), 1.3), "batata": ((246, 214, 122), 1.0), "abobora": ((240, 150, 36), 1.4),
         "abobrinha": ((172, 200, 96), 1.2), "batata_doce": ((232, 142, 66), 1.2), "aveia": ((232, 206, 158), .9),
         "milho": ((250, 206, 70), 1.0), "arroz": ((246, 238, 220), .8), "ovo": ((252, 222, 120), .7),
         "peixe": ((226, 206, 178), .6), "maca": ((240, 220, 160), .8), "banana": ((250, 228, 150), 1.0),
         "melancia": ((242, 112, 104), 1.2), "peixe_grande": ((238, 164, 120), .8), "leite": ((255, 250, 238), .9)}
BAKED = (232, 150, 58)  # petisco e biscoito são assados: a cor puxa para o dourado
BAKED_TYPES = ["petisco", "biscoito"]
BAKED_MIX = .65
GOROROBA = (156, 148, 78)  # sem ingredientes à vista: um verde-barro
WET_TYPES = ["papinha", "sopinha", "mingau", "gororoba"]
GAMMA = 1.15  # sombra da comida na camada do jogo (a prévia usa .9/1.15/1.35 por canal)
SHADE = (62, 22, 0)  # cor da sombra da comida
PAD = .30  # folga acima do recipiente para o que passa da borda
SINK = .10  # quanto a peça desce depois de "afundada"
TALL = 1.12  # peça alta encolhe um pouco

SCALE = .62  # tamanho de trabalho (a base fica com ~260 px)


def cut(sheet, cols, rows, names, scale=SCALE):
    im = Image.open(SRC / sheet).convert("RGBA")
    w, h = im.width / cols, im.height / rows
    out = {}
    for k, n in enumerate(names):
        c = im.crop((round(k % cols * w), round(k // cols * h), round((k % cols + 1) * w), round((k // cols + 1) * h)))
        box = c.getchannel("A").point(lambda a: 255 if a > 40 else 0).getbbox()
        c = c.crop(box)
        out[n] = c.resize((round(c.width * scale), round(c.height * scale)), Image.LANCZOS)
    return out


def food_mask(im):
    """Comida rosa da base. O rosa forte marca onde ela está; em volta dele valem também os brilhos e os contornos fracos."""
    def level(lo, span):
        out = Image.new("L", im.size)
        out.putdata([round(max(0, min(1, ((min(r, b) - g) / max(r, g, b, 1) - lo) / span)) * a) for r, g, b, a in im.get_flattened_data()])
        return out
    sure = level(.2, .1).point(lambda v: 255 if v > 127 else 0).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(15))
    return ImageChops.multiply(level(.03, .07), sure)


def mix(kind, items):
    if kind == "gororoba":
        return GOROROBA
    tot = sum(COLOR[i][1] for i in items)
    c = [sum(COLOR[i][0][k] * COLOR[i][1] for i in items) / tot for k in range(3)] if items else BAKED
    if kind in BAKED_TYPES:
        c = [c[k] * (1 - BAKED_MIX) + BAKED[k] * BAKED_MIX for k in range(3)]
    return c


def paint(im, color):
    m = food_mask(im)
    px, mk = list(im.get_flattened_data()), list(m.get_flattened_data())
    lum = lambda p: p[0] * .35 + p[1] * .4 + p[2] * .25
    mid = sorted(lum(p) for p, v in zip(px, mk) if v > 230)
    mid = mid[len(mid) // 2]
    res = []
    for p, v in zip(px, mk):
        if v == 0:
            res.append(p); continue
        s, t = lum(p) / mid, v / 255
        d, w = min(s, 1), max(0, min(.7, (s - 1.06) * 1.1))
        new = [(color[k] * d ** (.9, 1.15, 1.35)[k]) * (1 - w) + 255 * w for k in range(3)]
        res.append(tuple(round(p[k] * (1 - t) + new[k] * t) for k in range(3)) + (p[3],))
    out = Image.new("RGBA", im.size); out.putdata(res)
    return out, m


# (x, base, largura) em fração da área da comida; de trás para a frente.
BIGGER = {"peixe": 1.28, "abobora": 1.08}  # peças compridas precisam de mais largura para ler igual às outras
SPOTS = {0: [], 1: [(.5, .84, .58)], 2: [(.30, .70, .47), (.69, .88, .47)],
         3: [(.50, .54, .42), (.25, .84, .42), (.75, .86, .42)]}
# Pratinhos secos (petisco, biscoito): as peças ficam nas beiradas, deixando as bolinhas/ossos à mostra.
DRY_SPOTS = {0: [], 1: [(.74, 1.0, .50)], 2: [(.22, .98, .46), (.78, 1.0, .46)]}


def sink(p):
    """Afunda: a base da peça some numa curva, como se a comida subisse em volta."""
    w, h = p.size
    keep = Image.new("L", (w * 3, h * 3))
    dk = ImageDraw.Draw(keep)
    dk.rectangle((0, 0, w * 3, h * 2.4), fill=255)
    dk.ellipse((0, h * 2.1, w * 3 - 1, h * 2.7), fill=255)
    keep = keep.resize((w, h), Image.LANCZOS).filter(ImageFilter.GaussianBlur(.8))
    out = p.copy()
    out.putalpha(ImageChops.multiply(p.getchannel("A"), keep))
    return out


def dish(kind, items, bases, pieces, garnish=False):
    base, m = paint(bases[kind], mix(kind, items))
    x0, y0, x1, y1 = m.point(lambda v: 255 if v > 127 else 0).getbbox()
    fw, fh = x1 - x0, y1 - y0
    pad = int(base.height * PAD)
    out = Image.new("RGBA", (base.width, base.height + pad))
    out.paste(base, (0, pad))
    wet = kind in WET_TYPES
    spots = SPOTS[len(items)]
    if not wet:
        spots = DRY_SPOTS[len(items)]
    todo = list(zip(items, spots))
    if garnish:
        todo.insert(0, ("salsinha", (.5, .42, .24)))
    for name, (fx, fy, size) in todo:
        p = pieces[name]
        k = size * BIGGER.get(name, 1) * fw / max(p.width, p.height * TALL)
        p = p.resize((round(p.width * k), round(p.height * k)), Image.LANCZOS)
        px, py = round(x0 + fx * fw - p.width / 2), round(pad + y0 + fy * fh - p.height)
        # sombra na comida
        sh = Image.new("RGBA", out.size)
        ImageDraw.Draw(sh).ellipse((px + p.width * .02, py + p.height * .72, px + p.width * .98, py + p.height * 1.08), fill=(70, 30, 8, 120))
        sh = sh.filter(ImageFilter.GaussianBlur(base.width * .012))
        inside = Image.new("L", out.size); inside.paste(m if wet else bases[kind].getchannel("A"), (0, pad))
        sh.putalpha(ImageChops.multiply(sh.getchannel("A"), inside))
        out.alpha_composite(sh)
        if wet:
            p = sink(p)
            py += round(p.height * SINK)
        out.alpha_composite(p, (px, py))
    return out.crop(out.getchannel("A").getbbox())


CATEGORY = {"papinha": (["cenoura"], 0), "sopinha": (["cenoura", "abobrinha"], 0), "mingau": (["aveia"], 0),
            "petisco": ([], 0), "biscoito": ([], 0)}
TEST = [("Papinha: cenoura + ovo", "papinha", ["cenoura", "ovo"]), ("Papinha: batata + peixe", "papinha", ["batata", "peixe"]),
        ("Papinha: abóbora, milho, leite", "papinha", ["abobora", "milho", "leite"]),
        ("Papinha: abobrinha + arroz", "papinha", ["abobrinha", "arroz"]),
        ("Sopinha: cenoura, batata, abobrinha", "sopinha", ["cenoura", "batata", "abobrinha"]),
        ("Sopinha: batata-doce, abóbora, peixão", "sopinha", ["batata_doce", "abobora", "peixe_grande"]),
        ("Mingau: aveia + banana", "mingau", ["aveia", "banana"]), ("Mingau: arroz, maçã, leite", "mingau", ["arroz", "maca", "leite"]),
        ("Petisco: batata-doce", "petisco", ["batata_doce"]), ("Petisco: melancia + leite", "petisco", ["melancia", "leite"]),
        ("Biscoito: aveia + maçã", "biscoito", ["aveia", "maca"]), ("Biscoito: milho + ovo", "biscoito", ["milho", "ovo"])]


def preview(path):
    bases, pieces = cut("bases.png", 3, 2, BASES), cut("ingredientes.png", 4, 4, INGR)
    W, C = 1080, 270
    s = Image.new("RGB", (W, 2080), (250, 240, 222)); d = ImageDraw.Draw(s)
    f = lambda n: ImageFont.truetype("C:/Windows/Fonts/segoeuib.ttf", n)
    ink = (92, 52, 20)
    def put(im, cx, cy, box):
        t = im.copy(); t.thumbnail((box, box), Image.LANCZOS); s.paste(t, (round(cx - t.width / 2), round(cy - t.height / 2)), t)
    d.text((30, 20), "Categorias: antes (realistas)", font=f(30), fill=ink)
    d.text((30, 280), "Categorias: novas, em desenho", font=f(30), fill=ink)
    for k, (n, (it, g)) in enumerate(CATEGORY.items()):
        cx = 108 + k * 216
        put(Image.open(ROOT / f"game/assets/sprites/ui/recipe_book/rb_bowl_{n}.png").convert("RGBA"), cx, 160, 170)
        put(dish(n, it, bases, pieces, bool(g)), cx, 420, 180)
        d.text((cx, 520), n.capitalize(), font=f(24), fill=ink, anchor="mt")
    d.text((30, 590), "Pratos montados com as peças", font=f(30), fill=ink)
    y = 640
    for k, (t, kind, it) in enumerate(TEST):
        cx, cy = 180 + (k % 3) * 360, y + 130 + (k // 3) * 310
        im = dish(kind, it, bases, pieces); put(im, cx, cy, 250)
        d.text((cx, cy + 118), t, font=f(18), fill=ink, anchor="mt")
    y = 1890
    d.text((30, y), "No tamanho da bandeja do jogo", font=f(26), fill=ink)
    for k, (t, kind, it) in enumerate(TEST):
        put(dish(kind, it, bases, pieces), 60 + k * 87, y + 110, 76)
    s.save(path)


# --- Instalação no jogo --------------------------------------------------------------------------------------------

OUT = ROOT / "game/assets/sprites/ui/home/dish"
BOOK = ROOT / "game/assets/sprites/ui/recipe_book"
DATA = ROOT / "game/data/dish_art.json"
BASE_W = 208
PIECE_MAX = 120
CATEGORY_W = 320
SHADOW_INNER, SHADOW_PAD, SHADOW_BLUR = (192, 64), 16, 6
# A sombra cobre esta caixa da peça, em fração da largura e da altura dela.
SHADOW_BOX = (.02, .72, .96, .36)

PIECE_IMPORT = """[remap]

importer="image"
type="Image"

[deps]

source_file="res://{}"

[params]

"""


def save_piece(im, name):
    """Peça lida como `Image` (sem textura na GPU): o `.import` usa o importador de imagem."""
    path = OUT / f"{name}.png"
    im.save(path)
    imp = path.with_name(path.name + ".import")
    if not imp.exists() or 'importer="image"' not in imp.read_text(encoding="utf-8"):
        imp.write_text(PIECE_IMPORT.format(path.relative_to(ROOT / "game").as_posix()), encoding="utf-8", newline="\n")


def base_layers(im):
    """(camada de cima, máscara da comida). A camada tem o recipiente opaco e, na comida, só sombra e brilho com alfa."""
    m = food_mask(im)
    px, mk = list(im.get_flattened_data()), list(m.get_flattened_data())
    lum = lambda p: p[0] * .35 + p[1] * .4 + p[2] * .25
    mid = sorted(lum(p) for p, v in zip(px, mk) if v > 230)
    mid = mid[len(mid) // 2]
    res = []
    for p, v in zip(px, mk):
        if v == 0:
            res.append(p)
            continue
        s, t = lum(p) / mid, v / 255
        d, w = min(s, 1), max(0, min(.7, (s - 1.06) * 1.1))
        a, shade = (w, (255, 255, 255)) if w > 0 else (1 - d ** GAMMA, SHADE)
        alpha = 1 - (1 - a) * t  # o que sobra da cor que entra por baixo é (1 - a) * t
        if alpha <= 0:
            res.append((0, 0, 0, 0))
            continue
        rgb = [(p[k] * (1 - t) + shade[k] * a * t) / alpha for k in range(3)]
        res.append(tuple(max(0, min(255, round(c))) for c in rgb) + (round(alpha * p[3]),))
    out = Image.new("RGBA", im.size)
    out.putdata(res)
    return out, m


def shadow():
    w, h = SHADOW_INNER[0] + 2 * SHADOW_PAD, SHADOW_INNER[1] + 2 * SHADOW_PAD
    a = Image.new("L", (w, h))
    ImageDraw.Draw(a).ellipse((SHADOW_PAD, SHADOW_PAD, w - SHADOW_PAD, h - SHADOW_PAD), fill=120)
    out = Image.new("RGBA", (w, h), (70, 30, 8, 0))
    out.putalpha(a.filter(ImageFilter.GaussianBlur(SHADOW_BLUR)))
    return out


def resized(im, width):
    return im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)


def mystery(bases):
    """Tigela bege com "?" marrom (receita por descobrir), no mesmo desenho das outras."""
    base = bases["mingau"]
    painted, m = paint(base, (244, 226, 190))
    px, mk = list(painted.get_flattened_data()), list(m.get_flattened_data())
    res = []
    for p, v in zip(px, mk):
        r, g, b, a = p
        if v > 127 or b <= r + 12:
            res.append(p)
            continue
        light = (r * .35 + g * .4 + b * .25) / 165  # o azul vira bege com a mesma luz e sombra
        tone = [max(0, min(255, round(c * light ** k))) for c, k in zip((226, 190, 138), (.85, 1.0, 1.15))]
        res.append((*tone, a))
    bowl = Image.new("RGBA", painted.size)
    bowl.putdata(res)
    x0, y0, x1, y1 = m.point(lambda v: 255 if v > 127 else 0).getbbox()
    pad = int(base.height * PAD)
    out = Image.new("RGBA", (bowl.width, bowl.height + pad))
    out.paste(bowl, (0, pad))
    font = ImageFont.truetype(str(ROOT / "game/assets/fonts/Fredoka.ttf"), round((y1 - y0) * 1.35))
    try:
        font.set_variation_by_name("Bold")
    except OSError:
        pass
    ImageDraw.Draw(out).text(((x0 + x1) / 2, pad + (y0 + y1) / 2 - (y1 - y0) * .12), "?", font=font, anchor="mm",
                             fill=(122, 70, 28, 255), stroke_width=max(3, base.width // 40), stroke_fill=(255, 246, 224, 255))
    return out.crop(out.getchannel("A").getbbox())


def json_text(value, indent=0):
    """JSON de 2 espaços com listas de números e textos numa linha só."""
    import json
    if isinstance(value, dict):
        pad = " " * (indent + 2)
        rows = [f"{pad}{json.dumps(k)}: {json_text(v, indent + 2)}" for k, v in value.items()]
        return "{\n" + ",\n".join(rows) + "\n" + " " * indent + "}"
    return json.dumps(value, ensure_ascii=False)


def install():
    OUT.mkdir(parents=True, exist_ok=True)
    bases, pieces = cut("bases.png", 3, 2, BASES), cut("ingredientes.png", 4, 4, INGR)
    rects = {}
    for kind in BASES:
        layer, m = base_layers(bases[kind])
        layer = resized(layer, BASE_W)
        m = m.point(lambda v: 255 if v > 0 else 0).resize(layer.size, Image.BILINEAR)
        mask = Image.new("RGBA", layer.size, (255, 255, 255, 0))
        mask.putalpha(m.point(lambda v: 255 if v > 0 else 0))
        save_piece(layer, f"base_{kind}")
        save_piece(mask, f"mask_{kind}")
        rects[kind] = list(m.point(lambda v: 255 if v > 127 else 0).getbbox())
    for name in COLOR:
        p = pieces[name]
        k = PIECE_MAX / max(p.size)
        p = p.resize((round(p.width * k), round(p.height * k)), Image.LANCZOS)
        save_piece(p, f"ing_{name}_dry")
        save_piece(sink(p), f"ing_{name}_wet")
    save_piece(shadow(), "shadow")

    big = cut("bases.png", 3, 2, BASES, .82)
    big_pieces = cut("ingredientes.png", 4, 4, INGR, .82)
    for kind, (items, garnish) in CATEGORY.items():
        resized(dish(kind, items, big, big_pieces, bool(garnish)), CATEGORY_W).save(BOOK / f"rb_bowl_{kind}.png")
    resized(mystery(big), CATEGORY_W).save(BOOK / "rb_bowl_new.png")

    spots = lambda table: {str(n): [list(s) for s in v] for n, v in table.items() if n > 0}
    data = {
        "schema": 1,
        "ingredients": {k: {"color": list(c), "weight": w} for k, (c, w) in COLOR.items()},
        "baked": {"color": list(BAKED), "mix": BAKED_MIX, "types": BAKED_TYPES},
        "gororoba": {"color": list(GOROROBA)},
        "wet_types": WET_TYPES,
        "spots": {"wet": spots(SPOTS), "dry": spots(DRY_SPOTS)},
        "bigger": BIGGER,
        "pad": PAD,
        "sink": SINK,
        "tall": TALL,
        "shadow": {"box": list(SHADOW_BOX), "grow": [round(1 + 2 * SHADOW_PAD / s, 4) for s in SHADOW_INNER]},
        "food_rects": rects,
        "override_art": ["mashed_potato", "pumpkin_mash"],
    }
    DATA.write_text(json_text(data) + "\n", encoding="utf-8", newline="\n")
    print("peças em", OUT, "e", DATA)


if __name__ == "__main__":
    if "--instalar" in sys.argv:
        install()
    else:
        preview(sys.argv[sys.argv.index("--previa") + 1])
