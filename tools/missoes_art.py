"""Arte das Missões novas (docs/plans/missoes): tudo recortado da arte em alta que o projeto já tem, sem gerar nada.

Saída em game/assets/sprites/ui/missions/:
  open_<x>.png    o que cada capítulo abre ("A lagoa abriu!"): na caixinha, na faixa e no meio da tela
  person_<npc>.png  a pessoa inteira, pelo contorno, para o meio da tela
  <desenho>.png   um desenho por objetivo ou prêmio (160 px); a tabela é game/data/quest_art.json
  talk_<npc>.png  o rosto na bolinha, para o passo "falar com ela"
  road_*.png, gift_*.png, stamp.png, mini_<n>.png  trilha, caixinha, carimbo e o Tirinho

Rodar: py -3 -X utf8 tools/missoes_art.py [opens] [people] [faces] [talks] [backdrop] [icons] [pieces]   (sem nada = tudo; "icons:fish,hen" = só esses)
Depois: importar no Godot e rodar tools/web_lossy_imports.py (a pasta está na lista ART).
"""
import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw, ImageFilter

Image.MAX_IMAGE_PIXELS = None
ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "tools/art"
SPRITES = ROOT / "game/assets/sprites"
OUT = SPRITES / "ui/missions"
CHECK = ROOT / "build/missoes_jogo"

ICON = 160
OPEN = 400
PERSON = 780


# --- Ferramentas -------------------------------------------------------------------------------

def rgba(path: Path) -> Image.Image:
    return Image.open(path).convert("RGBA")


def trim(im: Image.Image, cut: int = 24) -> Image.Image:
    box = im.getchannel("A").point(lambda v: 255 if v > cut else 0).getbbox()
    return im.crop(box) if box else im


def fit(im: Image.Image, box: int) -> Image.Image:
    """Encaixa num quadrado de lado `box` sem distorcer (a imagem sai justa, sem margem). Alfa pré-multiplicado: sem halo."""
    im = trim(im)
    scale = box / max(im.size)
    size = (max(1, round(im.width * scale)), max(1, round(im.height * scale)))
    return im.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


def crisp(im: Image.Image, radius: float = 1.6, percent: int = 70) -> Image.Image:
    alpha = im.getchannel("A")
    out = im.convert("RGB").filter(ImageFilter.UnsharpMask(radius, percent, 2)).convert("RGBA")
    out.putalpha(alpha)
    return out


_labels: dict[Path, tuple] = {}


def _components(path: Path) -> tuple:
    """Manchas ligadas da folha (alfa reduzido 4x): rótulo por ponto e a caixa de cada uma."""
    if path in _labels:
        return _labels[path]
    im = rgba(path)
    w, h = im.width // 4, im.height // 4
    alpha = im.getchannel("A").resize((w, h), Image.BOX)
    px = alpha.load()
    label = [0] * (w * h)
    boxes = [None]
    for start in range(w * h):
        if label[start] or px[start % w, start // w] <= 40:
            continue
        current = len(boxes)
        box = [w, h, 0, 0, 0]
        stack = [start]
        label[start] = current
        while stack:
            at = stack.pop()
            x, y = at % w, at // w
            box[0], box[1], box[2], box[3] = min(box[0], x), min(box[1], y), max(box[2], x), max(box[3], y)
            box[4] += 1
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                near = ny * w + nx
                if 0 <= nx < w and 0 <= ny < h and not label[near] and px[nx, ny] > 40:
                    label[near] = current
                    stack.append(near)
        boxes.append(box)
    _labels[path] = (im, w, h, label, boxes)
    return _labels[path]


def pick(sheet: str, x: float, y: float) -> Image.Image:
    """O desenho da folha em volta do ponto (x, y), em fração do lado maior. Leva junto as manchinhas de dentro da caixa dele."""
    im, w, h, label, boxes = _components(ART / sheet)
    big = max(im.size) / 4
    px, py = x * big, y * big

    def gap(box: list) -> float:
        dx = max(box[0] - px, 0, px - box[2])
        dy = max(box[1] - py, 0, py - box[3])
        return dx * dx + dy * dy - (0.001 * box[4] if dx == dy == 0 else 0)

    main = min(range(1, len(boxes)), key=lambda i: gap(boxes[i]) if boxes[i][4] > 60 else 1e9)
    x0, y0, x1, y1, _ = boxes[main]
    keep = {i for i, b in enumerate(boxes) if b and x0 - 2 <= (b[0] + b[2]) / 2 <= x1 + 2 and y0 - 2 <= (b[1] + b[3]) / 2 <= y1 + 2
            and (b[2] - b[0]) <= (x1 - x0) + 2 and (b[3] - b[1]) <= (y1 - y0) + 2}
    mask = Image.new("L", (w, h), 0)
    mask.putdata([255 if value in keep and value else 0 for value in label])
    mask = mask.filter(ImageFilter.MaxFilter(3)).resize((w * 4, h * 4), Image.NEAREST)
    full = Image.new("L", im.size, 0)
    full.paste(mask, (0, 0))
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.paste(im, (0, 0), full)
    return trim(out)


def cell(sheet: int, index: int) -> Image.Image:
    """Peça das folhas de ícones da primeira fase (4 x 4)."""
    return pick(f"fase1/fonte/folha_{sheet}.png", (index % 4 + 0.5) / 4, (index // 4 + 0.5) / 4)


def game(path: str) -> Image.Image:
    return rgba(SPRITES / path)


def save(im: Image.Image, name: str) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    im.save(OUT / f"{name}.png", optimize=True)
    print(f"{name:22} {im.width}x{im.height}")


# --- O que cada capítulo abre --------------------------------------------------------------------

def _wish() -> Image.Image:
    """Balão de pensamento com o coração: "O Tiro tem um desejo!"."""
    bubble = fit(cell(1, 4), OPEN)
    heart = fit(cell(1, 1), round(OPEN * 0.42))
    bubble.alpha_composite(heart, (round(bubble.width * 0.5 - heart.width / 2), round(bubble.height * 0.42 - heart.height / 2)))
    return bubble


OPENS = {
    "banca": lambda: cell(4, 5),
    "desejo": _wish,
    "galinheiro": lambda: rgba(ART / "sitio_vovo/figma2/galinheiro.png"),
    "palco": lambda: rgba(ART / "sitio_vovo/brincar/fonte2/palco_comprido.png"),
    "lagoa": lambda: pick("bolinha_v2/fonte/pecas.png", 0.222, 0.877),
    "pomar": lambda: rgba(ART / "sitio_vovo/feirante/fonte/macieira1.png"),
    "inventar": lambda: game("ui/recipe_book/rb_bowl_new.png") if (SPRITES / "ui/recipe_book/rb_bowl_new.png").exists() else pick("cozinha_v2/fonte/pecas_inventar.png", 0.10, 0.28),
    "carroca": lambda: rgba(ART / "sitio_vovo/feirante/fonte/barraca1.png"),
    "quintal": lambda: rgba(ART / "sitio_vovo/brincar/fonte2/quintal_comprido.png"),
    "mordedor": lambda: cell(3, 10),
    "coleira": lambda: pick("praca_e_mata/fonte/P2.png", 0.627, 0.63),
    "pipoca": lambda: pick("praca_e_mata/fonte/P4.png", 0.904, 0.123),
    "fred": lambda: pick("praca_e_mata/fonte/P4.png", 0.904, 0.38),
    "bancada": lambda: rgba(ART / "sitio_vovo/isometrico/scenario/pecas/bancada_hr.png"),
    "curral": lambda: rgba(ART / "sitio_vovo/figma2/cural.png"),
    "rola": lambda: game("dogs/tiro/puppy/game/roll_3.png"),
    "vila": lambda: game("ui/home/map_village.png"),
    "praca": lambda: game("ui/home/map_park.png"),
}


def opens() -> None:
    for name, source in OPENS.items():
        save(fit(source(), OPEN), "open_" + name)


# --- Pessoas -------------------------------------------------------------------------------------

PEOPLE = {"bloblo": (190, 600), "merchant": (455, 600), "lais": (800, 640), "artisan": (1090, 640), "nina": (1390, 600)}


def people() -> None:
    """Recorte pelo contorno (a folha do jogo tem os braços inteiros; `ui/stage/char_*` corta em colunas retas)."""
    im = rgba(ART / "estacoes_v3/fonte/personagens.png")
    w, h = im.size
    px = im.getchannel("A").load()
    for name, seed in PEOPLE.items():
        seen = bytearray(w * h)
        stack = [seed]
        seen[seed[1] * w + seed[0]] = 1
        while stack:
            x, y = stack.pop()
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if 0 <= nx < w and 0 <= ny < h and not seen[ny * w + nx] and px[nx, ny] > 244:
                    seen[ny * w + nx] = 1
                    stack.append((nx, ny))
        mask = Image.frombytes("L", (w, h), bytes(255 if s else 0 for s in seen))
        box = mask.getbbox()
        mask = mask.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.7))
        cut = im.copy()
        cut.putalpha(mask)
        cut = cut.crop((max(0, box[0] - 2), box[1] - 2, min(w, box[2] + 2), box[3]))
        size = (round(cut.width * PERSON / cut.height), PERSON)
        cut = cut.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")
        save(crisp(cut, 2.2, 80), "person_" + name)


# --- Um desenho por objetivo ou prêmio -------------------------------------------------------------

BROWN = (96, 52, 24, 255)


def _canvas() -> tuple[Image.Image, ImageDraw.ImageDraw]:
    im = Image.new("RGBA", (ICON * 4, ICON * 4), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def _chew_stick() -> Image.Image:
    """Graveto de mastigar: pau liso e claro, com um laço de barbante e as mordidinhas."""
    im, d = _canvas()
    d.rounded_rectangle((40, 250, 600, 390), 70, fill=BROWN)
    d.rounded_rectangle((58, 268, 582, 372), 52, fill=(226, 176, 116, 255))
    d.rounded_rectangle((66, 330, 574, 370), 20, fill=(203, 148, 90, 255))
    d.rounded_rectangle((84, 280, 470, 300), 10, fill=(247, 214, 166, 255))
    d.ellipse((520, 272, 578, 368), fill=(243, 208, 158, 255), outline=(178, 122, 70, 255), width=7)
    d.ellipse((538, 300, 562, 342), outline=(196, 142, 88, 255), width=6)
    for x, y in ((98, 262), (146, 258), (120, 384)):  # mordidinhas
        d.ellipse((x - 24, y - 20, x + 24, y + 20), fill=BROWN)
        d.ellipse((x - 14, y - (6 if y < 300 else 32), x + 14, y + (32 if y < 300 else 6)), fill=(247, 218, 172, 255))
    for x in (300, 322, 344):  # barbante
        d.rounded_rectangle((x, 246, x + 24, 394), 10, fill=(250, 238, 208, 255), outline=(150, 104, 60, 255), width=5)
    for sign in (-1, 1):  # laço
        d.ellipse((334 + sign * 62 - 54, 176, 334 + sign * 62 + 54, 250), outline=(150, 104, 60, 255), width=26)
        d.ellipse((334 + sign * 62 - 50, 180, 334 + sign * 62 + 50, 246), outline=(250, 238, 208, 255), width=16)
    d.ellipse((310, 206, 360, 256), fill=(250, 238, 208, 255), outline=(150, 104, 60, 255), width=6)
    return im.rotate(28, resample=Image.BICUBIC, expand=True)


def _pebbles() -> Image.Image:
    im, d = _canvas()
    for x0, y0, x1, y1, tone in ((60, 330, 340, 540, (150, 158, 170)), (300, 340, 590, 540, (172, 180, 190)), (190, 170, 460, 380, (190, 198, 206))):
        d.ellipse((x0, y0, x1, y1), fill=BROWN)
        d.ellipse((x0 + 16, y0 + 16, x1 - 16, y1 - 16), fill=tone + (255,))
        shade = tuple(round(c * 0.84) for c in tone) + (255,)
        d.chord((x0 + 16, y0 + 16, x1 - 16, y1 - 16), 20, 160, fill=shade)
        w, h = x1 - x0, y1 - y0
        d.ellipse((x0 + w * 0.2, y0 + h * 0.18, x0 + w * 0.48, y0 + h * 0.36), fill=(236, 241, 246, 255))
    return im


def _buttons() -> Image.Image:
    im, d = _canvas()
    for cx, cy, tone in ((210, 230, (222, 74, 70)), (430, 230, (74, 150, 222)), (320, 420, (250, 190, 62))):
        dark = tuple(round(c * 0.8) for c in tone) + (255,)
        light = tuple(min(255, round(c + (255 - c) * 0.45)) for c in tone) + (255,)
        d.ellipse((cx - 142, cy - 142, cx + 142, cy + 142), fill=BROWN)
        d.ellipse((cx - 126, cy - 126, cx + 126, cy + 126), fill=tone + (255,))
        d.ellipse((cx - 92, cy - 92, cx + 92, cy + 92), outline=dark, width=12)
        d.arc((cx - 112, cy - 112, cx + 112, cy + 112), 195, 270, fill=light, width=16)
        for hx, hy in ((-30, -30), (30, -30), (-30, 30), (30, 30)):
            d.ellipse((cx + hx - 17, cy + hy - 17, cx + hx + 17, cy + hy + 17), fill=BROWN)
    return im


def _ribbon() -> Image.Image:
    """Fita: um laço rosa com a borda dourada."""
    im, d = _canvas()
    gold, pink, dark = (244, 186, 74, 255), (238, 112, 146, 255), (206, 78, 116, 255)
    for sign in (-1, 1):
        def at(x: float, y: float) -> tuple[float, float]:
            return 320 + sign * x, y
        tail = [at(20, 300), at(150, 560), at(196, 498), at(262, 520), at(96, 280)]
        loop = [at(10, 270), at(120, 130), at(250, 96), at(300, 180), at(290, 330), at(200, 392), at(90, 350)]
        for shape, tone in ((tail, dark), (loop, pink)):
            d.line(shape + [shape[0], shape[1]], fill=BROWN, width=46, joint="curve")
            d.polygon(shape, fill=BROWN)
            d.line(shape + [shape[0], shape[1]], fill=gold, width=20, joint="curve")
            d.polygon(shape, fill=tone)
        d.polygon([at(60, 268), at(150, 210), at(214, 214), at(206, 286), at(140, 306)], fill=dark)
        d.line([at(96, 176), at(176, 132), at(238, 126)], fill=(255, 190, 208, 255), width=16, joint="curve")
    d.rounded_rectangle((258, 212, 382, 332), 40, fill=BROWN)
    d.rounded_rectangle((274, 228, 366, 316), 30, fill=pink, outline=gold, width=10)
    d.rounded_rectangle((290, 242, 330, 262), 9, fill=(255, 190, 208, 255))
    return im


def _feather() -> Image.Image:
    im, d = _canvas()
    side = [(300, 40), (400, 110), (440, 230), (420, 370), (340, 480), (320, 520), (270, 470), (200, 360), (190, 230), (230, 110)]
    d.line(side + [side[0], side[1]], fill=BROWN, width=36, joint="curve")
    d.polygon(side, fill=(134, 174, 204, 255))
    d.polygon([(300, 50), (392, 118), (428, 232), (408, 362), (336, 470), (318, 300)], fill=(168, 202, 226, 255))
    for x, y in ((212, 300), (430, 300)):  # falhas nas barbas
        d.polygon([(x - 26, y - 14), (x + (52 if x < 300 else -52), y + 22), (x - 26, y + 22)] if x < 300 else [(x + 26, y - 14), (x - 52, y + 22), (x + 26, y + 22)], fill=(0, 0, 0, 0))
    d.line([(304, 90), (318, 300), (322, 600)], fill=BROWN, width=30, joint="curve")
    d.line([(304, 96), (318, 300), (322, 590)], fill=(250, 240, 220, 255), width=14, joint="curve")
    return im.rotate(-32, resample=Image.BICUBIC, expand=True)


def _rod(y: float) -> Image.Image:
    """Vara de pescar em pé, na diagonal: deitada ela viraria um risco."""
    rod = pick("pesca_v2/fonte/objetos.png", 0.5, y)
    return rod.crop((0, 0, round(rod.width * 0.62), rod.height)).rotate(48, resample=Image.BICUBIC, expand=True)


def _small(name: str) -> Image.Image:
    """Ícone ilustrado que só existe em 64 px: amplia e devolve a nitidez."""
    return crisp(fit(game(f"ui/icons/{name}.png"), ICON), 1.6, 80)


ICONS = {
    # cuidados e casa
    "coin": lambda: cell(1, 0), "heart": lambda: cell(1, 1), "star": lambda: cell(1, 13), "wish": _wish, "photo": lambda: cell(1, 15),
    "bath": lambda: cell(2, 0), "ball": lambda: cell(2, 3), "shampoo": lambda: cell(3, 11), "house": lambda: cell(4, 12), "sprout": lambda: cell(4, 13),
    "bed": lambda: game("areas/house/apartment/dog_bed.png"), "bandana": lambda: pick("truques_v3/fonte/pecas2.png", 0.83, 0.5),
    # comida e itens
    "egg": lambda: cell(3, 0), "milk": lambda: cell(3, 1), "worm": lambda: cell(3, 5), "golden_worm": lambda: cell(3, 6), "fish_mash": lambda: cell(3, 7),
    "fish_stew": lambda: cell(3, 8), "golden_stew": lambda: cell(3, 9), "chew_ring": lambda: cell(3, 10), "wood": lambda: cell(3, 12), "stone": lambda: cell(3, 13),
    "fiber": lambda: cell(3, 14), "plank": lambda: cell(3, 15), "bolt": lambda: cell(4, 11), "pumpkin": lambda: cell(6, 0), "potato": lambda: cell(6, 1),
    "apple": lambda: cell(6, 2), "oat": lambda: cell(6, 4), "banana": lambda: cell(6, 6), "flour": lambda: cell(6, 8), "corn": lambda: _small("item_corn"),
    "strawberry": lambda: _small("item_strawberry"), "wheat": lambda: _small("item_wheat"), "sweet_potato": lambda: _small("item_sweet_potato"),
    "carrot": lambda: game("ui/home/farm_carrot.png"), "biscuit": lambda: pick("brincadeiras_v2/fonte/pecas.png", 0.14, 0.17),
    "dough": lambda: pick("pesca_v2/fonte/icones.png", 0.27, 0.12), "lure": lambda: pick("pesca_v2/fonte/icones.png", 0.43, 0.12),
    "leash": lambda: pick("praca_e_mata/fonte/P2.png", 0.627, 0.63), "stick": lambda: pick("praca_e_mata/fonte/P3.png", 0.123, 0.40),
    "chew_stick": _chew_stick, "pebble": _pebbles, "button": _buttons, "ribbon": _ribbon, "feather": _feather, "crate": lambda: game("ui/stage/prop_crate.png"), "note": lambda: game("ui/stage/prop_ticket.png"),
    "flowers": lambda: pick("passeio_plataforma/fonte/objetos.png", 0.635, 0.862), "bouquet": lambda: pick("passeio_plataforma/fonte/flores_objetos.png", 0.877, 0.635),
    # peixes e pesca
    "fish": lambda: cell(3, 2), "lambari": lambda: cell(3, 3), "golden_fish": lambda: cell(3, 4), "cara": lambda: cell(6, 9), "carp": lambda: cell(6, 10),
    "tambaqui": lambda: cell(6, 12), "pintado": lambda: cell(6, 15), "pond": lambda: OPENS["lagoa"](), "almanac": lambda: pick("pesca_v2/fonte/icones.png", 0.906, 0.874),
    "rod_reel": lambda: _rod(0.464), "rod_angler": lambda: _rod(0.585), "trophy": lambda: pick("bolinha_v2/fonte/pecas.png", 0.729, 0.886),
    # bichos, lugares e estações
    "hen": lambda: cell(5, 9), "cow": lambda: cell(5, 12), "stove": lambda: cell(4, 0), "fridge": lambda: cell(4, 1), "blender": lambda: cell(4, 2), "coop": lambda: cell(4, 3), "barn": lambda: cell(4, 4),
    "stall": lambda: cell(4, 5), "silo": lambda: cell(4, 6), "chest": lambda: cell(4, 7), "warehouse": lambda: cell(4, 8), "workbench": lambda: cell(4, 9),
    "cart": lambda: OPENS["carroca"](), "mill": lambda: rgba(ART / "sitio_vovo/figma2/moinho.png"), "dairy": lambda: rgba(ART / "sitio_vovo/figma2/lacticios.png"),
    "sign": lambda: pick("praca_e_mata/fonte/P5.png", 0.13, 0.86), "mound": lambda: pick("passeio_plataforma/fonte/objetos.png", 0.372, 0.628),
    "frisbee": lambda: pick("brincadeiras_v2/fonte/pega_pecas.png", 0.505, 0.138), "invent": lambda: OPENS["inventar"](), "book": lambda: game("ui/cook_v2/cv_book.png"),
    "plate": lambda: game("ui/stage/prop_plate.png"),
}


def icons(only: list[str]) -> None:
    for name, source in ICONS.items():
        if not only or name in only:
            save(fit(source(), ICON), name)


# --- Trilha, caixinha, carimbo e Tirinho -----------------------------------------------------------

def _plain(box: Image.Image, top: int) -> Image.Image:
    """Tapa os quatro furinhos com o papelão do lado (centros medidos na peça de 600x610)."""
    for x, y, radius in ((176, 416, 28), (424, 416, 28), (168, 512, 28), (428, 512, 28)):
        mask = Image.new("L", box.size, 0)
        ImageDraw.Draw(mask).ellipse((x - radius, top + y - radius, x + radius, top + y + radius), fill=255)
        shift = -58 if x > 300 else 58
        box.paste(box.transform(box.size, Image.AFFINE, (1, 0, shift, 0, 1, 0)), (0, 0), mask.filter(ImageFilter.GaussianBlur(3)))
    return box


def pieces() -> None:
    for name in ("bone", "bone_off"):
        save(trim(game(f"ui/leash/hud/{name}.png")), "road_" + name)
    # carimbo da patinha: o vermelho do almanaque da pesca vira só a tinta
    src = rgba(ART / "pesca_v2/fonte/almanaque_pecas.png").crop((1150, 450, 1510, 805))
    ink = Image.new("RGBA", src.size)
    a, b = src.load(), ink.load()
    for y in range(src.height):
        for x in range(src.width):
            r, g, bl, al = a[x, y]
            force = max(0.0, min(1.0, (r - max(g, bl) - 26) / 92)) * al / 255
            b[x, y] = (206, 38, 30, round(255 * force))
    save(fit(ink, 300), "stamp")
    # caixinha do capítulo: a da chegada do Tiro, sem os furinhos de respirar (aqui dentro não vem ninguém)
    import home_caixa_art as caixa
    src = rgba(caixa.SRC)
    crate = _plain(caixa.cut(caixa.frame(src, 4), (0, caixa.CUT, caixa.W, caixa.H)), caixa.TOP)
    lid = caixa.cut(caixa.frame(src, 0), (0, 0, caixa.W, caixa.LID))
    room = (0, caixa.TOP, caixa.W, caixa.H)
    save(crate.crop(room), "box_open")
    save(lid.crop(room), "box_lid")
    closed = crate.copy()
    closed.alpha_composite(lid)
    closed = closed.crop(closed.getchannel("A").point(lambda v: 255 if v > 30 else 0).getbbox())
    save(closed.resize((240, round(240 * closed.height / closed.width)), Image.LANCZOS), "gift")
    # Tirinho da trilha: abanando (0, 1), orgulhoso (2) e andando (3..8), todos no mesmo recorte
    names = ["greet_0", "greet_1", "proud"] + [f"walk_{i}" for i in range(6)]
    frames = [game(f"ui/leash/tiro_{n}.png") for n in names]
    boxes = [f.getbbox() for f in frames]
    box = (min(v[0] for v in boxes), min(v[1] for v in boxes), max(v[2] for v in boxes), max(v[3] for v in boxes))
    for i, frame in enumerate(frames):
        save(frame.crop(box), f"mini_{i}")


# Cabeça de cada pessoa no cartãozinho de baixo (tanque de 50x51 px): esquerda, topo e altura da pessoa, como no protótipo.
FACES = {"lais": (-17, 2, 95), "bloblo": (-18, 0, 91), "nina": (-4, 1, 88), "merchant": (-14, 2, 90), "artisan": (-15, 2, 88)}


def faces() -> None:
    """face_<pessoa>.png (4x): só o que aparece no cartão, para não carregar a pessoa inteira em alta."""
    for name, (left, top, height) in FACES.items():
        person = rgba(OUT / f"person_{name}.png")
        s = person.height / height
        view = Image.new("RGBA", (round(50 * s), round(51 * s)), (0, 0, 0, 0))
        view.paste(person, (round(left * s), round(top * s)))
        save(view.convert("RGBa").resize((200, 204), Image.LANCZOS).convert("RGBA"), "face_" + name)


def talks() -> None:
    """talk_<pessoa>.png: o desenho do passo "falar com ela": o rosto numa bolinha, como os rostos do mapa. E o sol de Hoje."""
    save(rgba(ART / "missoes/sol.png"), "sun")
    npcs = json.loads((ROOT / "game/data/npcs.json").read_text(encoding="utf-8"))
    big, side = 576, 144
    for name in [*FACES, "guide"]:
        light, dark = (ImageColor.getrgb(c) for c in npcs[name]["strip"]["tint"])
        disc = Image.new("RGBA", (big, big))
        draw = ImageDraw.Draw(disc)
        draw.ellipse((4, 4, big - 5, big - 5), fill=(106, 50, 20, 255))
        inner = Image.new("RGBA", (big, big))
        for y in range(big):
            k = y / (big - 1)
            ImageDraw.Draw(inner).line((0, y, big, y), fill=tuple(round(a + (b - a) * k) for a, b in zip(light, dark)) + (255,))
        if name == "guide":  # ainda é pixel: aumenta sem borrar
            face = rgba(SPRITES / "characters/npc_guide/portrait.png")
            face = face.crop(face.getbbox())
            face = face.resize((face.width * 8, face.height * 8), Image.NEAREST)
            inner.alpha_composite(face.crop((0, 0, min(face.width, big), min(face.height, big - 70))), ((big - min(face.width, big)) // 2, 70))
        else:
            face = rgba(OUT / f"face_{name}.png").convert("RGBa").resize((big, round(big * 204 / 200)), Image.LANCZOS).convert("RGBA")
            inner.alpha_composite(face.crop((0, 0, big, big)))
        mask = Image.new("L", (big, big))
        ImageDraw.Draw(mask).ellipse((24, 24, big - 25, big - 25), fill=255)
        disc.paste(inner, (0, 0), mask)
        save(disc.convert("RGBa").resize((side, side), Image.LANCZOS).convert("RGBA"), "talk_" + name)


def backdrop() -> None:
    """O quarto da home fora de foco (atrás de quem pede) e os raios de quando completou."""
    room = game("ui/home/home_room.png").convert("RGB")
    soft = Image.blend(room.filter(ImageFilter.GaussianBlur(7)), Image.new("RGB", room.size, (146, 84, 44)), 0.2)
    save(soft.resize((450, 806), Image.LANCZOS), "room_soft")
    save(rgba(ROOT / "tools/art/home/fonte/raios.webp").resize((400, 400), Image.LANCZOS), "rays")


def board(names: list[str], file: str, size: int, cols: int) -> None:
    rows = math.ceil(len(names) / cols)
    img = Image.new("RGB", (cols * size, rows * (size + 14)), (246, 232, 204))
    draw = ImageDraw.Draw(img)
    for i, name in enumerate(names):
        im = rgba(OUT / f"{name}.png")
        im.thumbnail((size - 10, size - 10), Image.LANCZOS)
        x, y = i % cols * size, i // cols * (size + 14)
        img.paste(im, (x + (size - im.width) // 2, y + 14 + (size - im.height) // 2), im)
        draw.text((x + 3, y + 1), name, fill=(90, 44, 18))
    CHECK.mkdir(parents=True, exist_ok=True)
    img.save(CHECK / file)


if __name__ == "__main__":
    what = sys.argv[1:] or ["opens", "people", "faces", "talks", "backdrop", "icons", "pieces"]
    if "opens" in what:
        opens()
        board(["open_" + n for n in OPENS], "arte_opens.png", 220, 6)
    if "people" in what:
        people()
        board(["person_" + n for n in PEOPLE], "arte_people.png", 300, 5)
    if "faces" in what:
        faces()
        board(["face_" + n for n in FACES], "arte_faces.png", 210, 5)
    if "talks" in what:
        talks()
        board(["talk_" + n for n in [*FACES, "guide"]], "arte_talks.png", 160, 6)
    if "backdrop" in what:
        backdrop()
    for group in what:
        if group.split(":")[0] == "icons":
            icons(group.split(":")[1].split(",") if ":" in group else [])
            board(list(ICONS), "arte_icons.png", 110, 12)
    if "pieces" in what:
        pieces()
        board(["road_bone", "road_bone_off", "stamp", "gift", "box_open", "box_lid"] + [f"mini_{i}" for i in range(9)], "arte_pieces.png", 120, 12)
