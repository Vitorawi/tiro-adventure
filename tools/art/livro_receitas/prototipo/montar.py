#!/usr/bin/env python3
"""Monta o protótipo do Livro de receitas num arquivo só (livro.html). Os desenhos dos pratos (d_*.png) e dos
ingredientes (i_*.png) saem do próprio jogo por exportar_pratos.gd; passe a pasta deles como argumento."""
import base64
import io
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

import pratos

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
UI = ROOT / "game/assets/sprites/ui"
RAW = Path(sys.argv[1])
SHOTS = Path(sys.argv[2]) if len(sys.argv) > 2 else None
art = {}
KINDS = ("papinha", "petisco", "sopinha", "biscoito", "mingau")


def put(name, image, quality=88):
    out = io.BytesIO()
    image.save(out, "WEBP", quality=quality, method=5)
    art[name] = "data:image/webp;base64," + base64.b64encode(out.getvalue()).decode()


def fit(image, side):
    image = image.convert("RGBA")
    k = min(side / image.width, side / image.height)
    return image.resize((max(1, round(image.width * k)), max(1, round(image.height * k))), Image.LANCZOS)


def tight(image):
    image = image.convert("RGBA")
    return image.crop(image.getchannel("A").point(lambda a: 255 if a > 20 else 0).getbbox())


def pencil(image):
    """A mesma receita do lápis do Caderno: traço onde é mais escuro que a volta, sombra leve e contorno."""
    a = np.asarray(image, dtype=np.float32) / 255.0
    alpha = a[..., 3]
    gray = (a[..., :3] @ np.array([.299, .587, .114], dtype=np.float32)) * alpha + 1.0 - alpha
    wide = max(image.size) * 0.034
    def blur(m, r):
        return np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), dtype=np.float32) / 255
    far = blur(gray, wide * 0.8)
    near = blur(gray, 0.6)
    line = (1 - np.minimum(near / np.maximum(far, .004), 1)) * 2.3 - .05
    shade = np.maximum(0, .659 - gray) * .34
    rim = np.clip(alpha - blur(alpha, 2.2), 0, 1) * 1.5
    ink = np.clip(np.maximum(np.maximum(line, shade) * .9, rim), 0, 1) * alpha
    out = np.zeros(a.shape, np.uint8)
    out[..., 0], out[..., 1], out[..., 2] = 134, 84, 46
    out[..., 3] = (ink * 255).astype(np.uint8)
    return Image.fromarray(out)


def cookbook():
    """O livro em três fatias: só a do meio, lisa, estica para caber em cada celular. E a folha que vira."""
    sheet = Image.open(HERE.parent / "fonte/livro.webp").convert("RGBA")
    book = sheet.crop((18, 0, 1520, 860)).resize((1086, 622), Image.LANCZOS)
    for name, top, bottom in (("book_a", 0, 210), ("book_b", 210, 340), ("book_c", 340, 622)):
        put(name, book.crop((0, top, 1086, bottom)), 90)
    leaf = sheet.crop((772, 168, 1392, 702))
    put("leaf", leaf.resize((440, 380), Image.LANCZOS), 82)
    put("leaf_l", leaf.transpose(Image.FLIP_LEFT_RIGHT).resize((440, 380), Image.LANCZOS), 82)
    medal = fit(tight(sheet.crop((1306, 880, 1530, 1180))), 230)
    put("s_medalha", medal)
    put("u_medalha", pencil(medal), 70)


def bowls():
    """As tigelas de cada tipo, da simples à do mestre: todas na mesma moldura, apoiadas na mesma linha."""
    sheet = Image.open(HERE.parent / "fonte/tigelas_mestre.webp").convert("RGBA")
    rows, columns = (0, 410, 785, 1165, 1555, 2000), (0, 365, 795, 1200, 1600)
    for r, kind in enumerate(KINDS):
        plain = tight(Image.open(UI / f"recipe_book/rb_bowl_{kind}.png"))
        steps = [plain.resize((315, round(plain.height * 315 / plain.width)), Image.LANCZOS)]
        steps += [tight(sheet.crop((columns[c], rows[r], columns[c + 1], rows[r + 1]))) for c in range(4)]
        for s, image in enumerate(steps):
            frame = Image.new("RGBA", (420, 360))
            image.thumbnail((420, 360), Image.LANCZOS)
            frame.alpha_composite(image, ((420 - image.width) // 2, 360 - image.height))
            frame = frame.resize((308, 264), Image.LANCZOS)
            put(f"e_{kind}_{s}", frame)
            put(f"v_{kind}_{s}", pencil(frame), 70)


def main():
    cookbook()
    bowls()
    dishes = pratos.catalog()
    for dish in dishes:
        image, mask = pratos.compose(dish["type"], dish["items"])
        size = fit(image, 272).size
        image = image.resize(size, Image.LANCZOS)
        put("d_" + dish["id"], image, 84)
        if not dish["known"]:
            put("p_" + dish["id"], pencil(image), 70)
            put("m_" + dish["id"], mask.resize(size, Image.LANCZOS), 72)
    # As peças: com elas a página monta sozinha qualquer combinação, como o jogo faz.
    for path in sorted(pratos.DISH.glob("*.png")):
        if path.stem.startswith(("base_", "mask_", "ing_")) and "gororoba" not in path.stem:
            put(path.stem, Image.open(path).convert("RGBA"), 88)
    for path in sorted(RAW.glob("i_*.png")):
        image = tight(Image.open(path))
        put(path.stem, fit(image, 112))
        put("u_" + path.stem[2:], pencil(fit(image, 112)), 70)
    # Só para mostrar o livro crescendo: três tipos e quatro ingredientes que ainda não existem.
    for name, path in {"bolo": "home/food_birthday_cake", "picole": "home/food_strawberry_pop", "suco": "home/food_strawberry_juice"}.items():
        image = fit(tight(Image.open(UI / f"{path}.png").convert("RGBA")), 224)
        put("z_" + name, image)
        put("q_" + name, pencil(image), 70)
    for name, item in {"trigo": "wheat", "morango": "strawberry", "mirtilo": "blueberry", "hortela": "wild_mint"}.items():
        image = fit(tight(Image.open(UI / f"bag/item_{item}.png").convert("RGBA")), 112)
        put("i_" + name, image)
        put("u_" + name, pencil(image), 70)
    # A prateleira dos tipos: só o miolo da tábua, que segue de um lado ao outro da tela.
    put("rack", Image.open(UI / "bag/shelf_silo.png").convert("RGBA").crop((120, 24, 552, 110)))
    simple = {
        "bg": ("cook_together/v3/kitchen.png", 0), "box": ("horta/box2.png", 0), "bar": ("home/home_tabbar.png", 0),
        "tab": ("recipe_book/rb_tab.png", 0),
        "tab_on": ("recipe_book/rb_tab_on.png", 0), "t_cook": ("kitchen/tab_cook.png", 0), "t_invent": ("kitchen/tab_invent.png", 0),
        "t_book": ("missions/book.png", 0), "t_skill": ("cook_v2/cv_chef_badge.png", 0), "t_out": ("kitchen/tab_out.png", 0),
        "star": ("horta/star.png", 80), "rays": ("missions/rays.png", 0),
        "ribbon": ("cook_v2/cv_ribbon_new.png", 0), "brush": ("notebook/part_brush.png", 0),
        **{"taste_" + t: (f"home/taste_{t}.png", 96) for t in ("favorite", "liked", "odd", "grimace")},
        "bloom": ("marks/bloom.png", 90),
        "heart": ("missions/heart.png", 70),
        "note_page": ("missions/note.png", 150), "steam": ("horta/spark.webp", 0),
    }
    for name, (path, side) in simple.items():
        image = Image.open(UI / path).convert("RGBA")
        if name == "bg":
            image = image.convert("RGB").resize((720, round(image.height * 720 / image.width)), Image.LANCZOS)
        put(name, fit(image, side) if side else image, 80 if name == "bg" else 90)
    if SHOTS:
        for name in ("cozinhar", "inventar"):
            if (SHOTS / f"{name}.png").exists():
                put("tela_" + name, Image.open(SHOTS / f"{name}.png").convert("RGB"), 82)
    font = base64.b64encode((HERE / "Fredoka.ttf").read_bytes()).decode()
    page = (HERE / "pagina.html").read_text()
    page = page.replace("/*FONTE*/", f"@font-face{{font-family:Fredoka;src:url(data:font/ttf;base64,{font});font-weight:300 700}}")
    page = page.replace("/*ARTE*/", "const ART=" + json.dumps(art) + ";const CATALOG=" + json.dumps(dishes, ensure_ascii=False) + ";const PARTS=" + json.dumps({**pratos.DATA, "frame": pratos.FRAME, "order": pratos.ORDER}) + ";const RULES=" + json.dumps(pratos.rules(), ensure_ascii=False) + ";").replace("/*LIVRO*/", (HERE / "livro.js").read_text())
    (HERE / "livro.html").write_text(page)
    print(len(art), "desenhos,", round(len(page) / 1e6, 2), "MB")


main()
