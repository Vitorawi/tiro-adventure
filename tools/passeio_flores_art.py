# Arte da Rua das Flores (docs/plans/passeio_plataforma/04_TUTORIAL_NIVEIS_FLORES.md §4). Só Pillow.
# Fontes: tools/art/passeio_plataforma/fonte/flores_*.png  ->  game/assets/sprites/ui/leash/course/flores/
# (cracked_* e bee_* saem também na raiz de course/, para a praça). Medidas em leash_course_art.json
# com o prefixo "flores/". Rodar: py -X utf8 tools/passeio_flores_art.py  (não apaga o que a praça gravou).
import math
import random

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

import passeio_art as pa

K = pa.K
ROOT_OUT = pa.OUT
OUT = ROOT_OUT / "flores"
PREFIX = "flores/"
made: dict = {}


def save(name: str, img: Image.Image, root_too: bool = False, **anchors) -> None:
    pa.OUT = OUT
    pa.save(name, img, **anchors)
    made[PREFIX + name] = pa.meta.pop(name)
    if root_too:
        pa.OUT = ROOT_OUT
        pa.save(name, img, **anchors)
        made[name] = pa.meta.pop(name)


def pad(img: Image.Image, margin: int = 2) -> Image.Image:
    out = Image.new("RGBA", (img.width + margin * 2, img.height + margin * 2), (0, 0, 0, 0))
    out.paste(img, (margin, margin))
    return out


def trim(img: Image.Image) -> Image.Image:
    return img.crop(img.getchannel("A").point(lambda v: 255 if v > 6 else 0).getbbox())


def scaled(src: Image.Image, box, scale: float) -> Image.Image:
    return pa.resize(src.crop(box), scale)


def fill_holes(mask: Image.Image) -> Image.Image:
    big = Image.new("L", (mask.width + 2, mask.height + 2), 0)
    big.paste(mask, (1, 1))
    ImageDraw.floodfill(big, (0, 0), 128)
    return big.point(lambda v: 0 if v == 128 else 255).crop((1, 1, mask.width + 1, mask.height + 1))


# ---------------------------------------------------------------- terreno

PAVE_TOP, PAVE_BOTTOM = 304, 377      # linhas da fonte: topo andável e pé do calçamento
PSCALE = 0.78                         # calçamento de ~19 u
SOIL = 512
MORTAR = (168, 78, 32)
SPECKS = ((196, 98, 42), (146, 64, 26), (184, 90, 38))
STONE_RIM = (112, 46, 16)
SIDE_LINE = (62, 24, 8)
GUST = ((255, 168, 214, 70), (255, 196, 228, 120), (255, 255, 255, 170), (255, 186, 222, 130))


def paving_band(src: Image.Image) -> Image.Image:
    """Calçamento + hera: o muro de baixo sai, as trepadeiras ficam (encurtadas para caber na peça)."""
    w = src.width
    low = src.crop((0, PAVE_BOTTOM, w, 496))
    r, g, b, a = low.split()
    green = ImageChops.subtract(g, r.point(lambda v: int(v * 0.8))).point(lambda v: 255 if v > 0 else 0)
    green = ImageChops.multiply(green, g.point(lambda v: 255 if v > 45 else 0))
    white = ImageChops.multiply(b.point(lambda v: 255 if v > 170 else 0), g.point(lambda v: 255 if v > 190 else 0))
    core = ImageChops.multiply(ImageChops.lighter(green, white), a.point(lambda v: 255 if v > 128 else 0))
    specks = [c for c in pa.components(core) if c["area"] >= 40]
    core = pa.paint(core.size, specks)
    dark = low.convert("L").point(lambda v: 255 if v < 75 else 0)
    keep = ImageChops.lighter(core.filter(ImageFilter.MaxFilter(3)),
                              ImageChops.multiply(core.filter(ImageFilter.MaxFilter(9)), dark))
    low.putalpha(ImageChops.multiply(a, keep.filter(ImageFilter.GaussianBlur(0.6))))
    low = pa.resize(low, 1.0).resize((w, round(low.height * 0.6)), Image.LANCZOS)
    out = Image.new("RGBA", (w, 520), (0, 0, 0, 0))
    out.paste(src.crop((0, 0, w, PAVE_BOTTOM)), (0, 0))
    out.paste(low, (0, PAVE_BOTTOM))
    return out


def stones_of(src: Image.Image) -> list[Image.Image]:
    """Pedras soltas do muro, cada uma com o seu contorno."""
    crop = src.crop((50, 385, 2000, 578))
    r, g, _b, a = crop.split()
    m = crop.convert("L").point(lambda v: 255 if v > 125 else 0).filter(ImageFilter.MinFilter(3))
    green = ImageChops.subtract(g, r.point(lambda v: int(v * 0.8))).point(lambda v: 255 if v > 0 else 0)
    vine = green.filter(ImageFilter.MaxFilter(11))
    m = ImageChops.multiply(m, ImageChops.invert(vine))
    out = []
    for c in pa.components(m):
        x0, y0, x1, y1 = c["box"]
        if c["area"] < 1500 or y0 < 3 or y1 > crop.height - 3:
            continue
        box = (x0 - 7, y0 - 7, x1 + 7, y1 + 7)
        own = fill_holes(pa.paint(crop.size, [c]).crop(box))
        area = sum(own.histogram()[128:])
        if area < (x1 - x0) * (y1 - y0) * 0.72 or vine.crop(box).getbbox() and ImageChops.multiply(vine.crop(box), own).getbbox():
            continue
        ring = own.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(1.0))
        part = crop.crop(box)
        part.putalpha(ImageChops.multiply(part.getchannel("A"), ring))
        out.append(trim(part))
    return out


def soil_tile(stones: list[Image.Image]) -> Image.Image:
    """Muro que repete nos dois eixos: fiadas de pedras inteiras sobre o rejunte."""
    rnd = random.Random(11)
    tile = Image.new("RGB", (SOIL, SOIL), MORTAR)
    d = ImageDraw.Draw(tile)
    for _ in range(1500):
        x, y, rr = rnd.randrange(SOIL), rnd.randrange(SOIL), rnd.choice((2, 3, 3, 4, 5))
        col = rnd.choice(SPECKS)
        for ox in (-SOIL, 0, SOIL):
            for oy in (-SOIL, 0, SOIL):
                d.ellipse([x - rr + ox, y - rr + oy, x + rr + ox, y + rr + oy], fill=col)
    tile = tile.convert("RGBA")
    rows = [66, 58, 72, 62, 68, 56, 70, 60]     # soma 512
    order = list(range(len(stones)))
    rnd.shuffle(order)
    at, y = 0, 0
    for row, height in enumerate(rows):
        chosen, total = [], 0.0
        while True:
            st = stones[order[at % len(order)]]
            at += 1
            ratio = max(0.8, min(1.9, st.width / st.height))
            width = height * ratio
            if total + width > SOIL and chosen:
                if SOIL - total > width * 0.55:
                    chosen.append((st, width))
                    total += width
                break
            chosen.append((st, width))
            total += width
        fit = SOIL / total
        x = (row * 137) % SOIL
        for st, width in chosen:
            wpx = width * fit
            lift = rnd.randint(-2, 2)
            img = pa.resize(st.resize((round(wpx) * 2, (height + 3) * 2), Image.LANCZOS), 0.5)
            if rnd.random() < 0.5:
                img = img.transpose(Image.FLIP_LEFT_RIGHT)
            rim = Image.new("RGBA", (img.width + 4, img.height + 4), STONE_RIM + (0,))
            silhouette = pad(img, 2).getchannel("A").filter(ImageFilter.MaxFilter(3))
            rim.putalpha(silhouette.point(lambda v: int(v * 0.85)))
            rim.alpha_composite(img, (2, 2))
            pa.stamp_wrap(tile, rim, round(x) - 3, y - 3 + lift)
            x += wpx
        y += height
    tile.putalpha(255)
    return tile


def side_column(stones: list[Image.Image]) -> Image.Image:
    """Beirada ESQUERDA do muro: pedras empilhadas alinhadas em x=16, repete em y (512)."""
    ss_w, edge = pa.WALL_W, pa.WALL_EDGE
    rnd = random.Random(5)
    out = Image.new("RGBA", (ss_w, SOIL), (0, 0, 0, 0))
    mortar = Image.new("RGBA", (ss_w, SOIL), MORTAR + (255,))
    ramp = Image.new("L", (ss_w, 1))
    ramp.putdata([0 if x < edge + 4 else (255 if x <= 40 else int(255 * max(0, 1 - (x - 40) / 30))) for x in range(ss_w)])
    mortar.putalpha(ramp.resize(mortar.size))
    out.alpha_composite(mortar)
    line = Image.new("RGBA", (ss_w, SOIL), (0, 0, 0, 0))
    ImageDraw.Draw(line).rectangle([edge + 1, 0, edge + 6, SOIL], fill=SIDE_LINE + (255,))
    out.alpha_composite(line)
    heights = [70, 58, 66, 60, 72, 56, 64, 66]
    y = 0
    picks = [s for s in stones if s.width / s.height < 1.6] or stones
    for i, h in enumerate(heights):
        st = picks[(i * 3 + 1) % len(picks)]
        w = rnd.randint(44, 53) if i % 2 else rnd.randint(52, 56)
        img = pa.resize(st.resize((w * 2, (h + 3) * 2), Image.LANCZOS), 0.5)
        for oy in (-SOIL, 0, SOIL):
            out.paste(img, (edge - 1, y - 1 + oy), img)
        y += h
    return out


def terrain() -> None:
    src = pa.load("flores_terreno.png")
    band = paving_band(src)
    top = PAVE_TOP - 40 / PSCALE
    height = 150
    full = pa.resize(band.crop((0, round(top), band.width, round(top + height / PSCALE))), PSCALE)
    full = full.crop((0, 0, full.width, height))
    solid = full.getchannel("A").point(lambda v: 255 if v > 3 else 0)
    crumbs = [c for c in pa.components(solid) if c["area"] < 200]
    full.putalpha(ImageChops.multiply(full.getchannel("A"), ImageChops.invert(pa.paint(full.size, crumbs).filter(ImageFilter.MaxFilter(3)))))
    start = round(38 * PSCALE) - 6
    end = round(2012 * PSCALE) + 6
    strip = full.crop((start, 0, end, height))
    surface, soil_top = 40, 80
    shade = Image.new("RGBA", strip.size, (60, 22, 4, 0))
    off = Image.new("L", strip.size, 0)
    solid = strip.getchannel("A").point(lambda v: 255 if v > 200 else 0)
    off.paste(solid.crop((0, 0, strip.width, height - 11)), (0, 11))
    shade.putalpha(off.filter(ImageFilter.GaussianBlur(5)).point(lambda v: int(v * 0.55)))
    mid_w, blend, cap, x0 = 768, 84, 264, 300
    gl, gm, gr = pa.three(strip, x0, mid_w, cap, blend)
    sl, sm, sr = pa.three(shade, x0, mid_w, cap, blend)

    def compose(fg, sh, name, **anchors):
        piece = sh.copy()
        below = Image.new("L", piece.size, 0)
        lo = anchors.get("edge", 0) + 4 if name == "ground_left" else 0
        hi = anchors.get("edge", 0) - 4 if name == "ground_right" else piece.width
        below.paste(255, (lo, soil_top, hi, piece.height))
        piece.putalpha(ImageChops.multiply(piece.getchannel("A"), below))
        piece.alpha_composite(fg)
        save(name, piece, surface=surface, soil_top=soil_top, **anchors)

    compose(gl, sl, "ground_left", edge=16)
    compose(gm, sm, "ground_mid")
    compose(gr, sr, "ground_right", edge=245, overlap=pa.OVERLAP)

    stones = stones_of(src)
    small = [pa.resize(s, PSCALE) for s in stones]
    soil = soil_tile(small)
    pa.OUT = OUT
    pa.save("soil", pa.shared_palette([soil])[0])
    made[PREFIX + "soil"] = pa.meta.pop("soil")
    left = side_column(small)
    save("soil_left", left, edge=pa.WALL_EDGE, fill_inset=pa.WALL_INSET)
    save("soil_right", left.transpose(Image.FLIP_LEFT_RIGHT), edge=pa.WALL_W - pa.WALL_EDGE, fill_inset=pa.WALL_INSET)

    # coluna de cantaria (apoio de telhado/sacada altos): capitel + fuste que repete
    stone = src.crop((1071, 302, 1163, 376))
    cell = Image.new("L", (stone.width * 4, stone.height * 4), 0)
    ImageDraw.Draw(cell).rounded_rectangle([2, 2, cell.width - 3, cell.height - 3], radius=56, fill=255)
    cell = cell.resize(stone.size, Image.LANCZOS)
    stone.putalpha(ImageChops.multiply(stone.getchannel("A"), cell))
    edge_img = Image.new("RGBA", stone.size, (80, 36, 12, 255))
    edge_img.putalpha(stone.getchannel("A"))
    inner = pa.resize(stone, 1.0).resize((stone.width - 6, stone.height - 6), Image.LANCZOS)
    edge_img.alpha_composite(inner, (3, 3))

    def block(w, h, flip=False):
        img = pa.resize(edge_img.resize((w * 2, h * 2), Image.LANCZOS), 0.5)
        return img.transpose(Image.FLIP_LEFT_RIGHT) if flip else img

    mid = Image.new("RGBA", (42, 62), (90, 42, 14, 0))
    mid.paste((110, 52, 20, 255), (6, 0, 36, 62))
    for y, flip in ((0, False), (31, True)):
        mid.alpha_composite(block(36, 32, flip), (3, y))
    mid.alpha_composite(block(36, 32, True).crop((0, 31, 36, 32)), (3, 0))
    save("post_mid", mid)
    post = Image.new("RGBA", (54, 204), (0, 0, 0, 0))
    y = 24
    while y < post.height:
        post.alpha_composite(mid.crop((0, 0, 42, min(62, post.height - y))), (6, y))
        y += 62
    post.alpha_composite(block(50, 28), (2, 2))
    save("post", post, top=(27, 2))


# ---------------------------------------------------------------- plataformas

def parts3(name: str, strip: Image.Image, x0: int, width: int, cap: int, blend: int, surface: float,
           root_too: bool = False, solid_right: bool = False) -> None:
    left, mid, right = pa.three(strip, x0, width, cap, blend)
    if solid_right:
        right = strip.crop((strip.width - cap, 0, strip.width, strip.height))
    save(f"{name}_left", left, root_too, surface=surface)
    save(f"{name}_mid", mid, root_too, surface=surface)
    save(f"{name}_right", right, root_too, surface=surface, overlap=pa.OVERLAP)


def roof(strip: Image.Image, surface: float) -> None:
    """Corta nos vales entre as telhas (período 40,75 px): as três partes emendam sem mistura nenhuma."""
    h = strip.height
    row = strip.convert("RGBA").crop((0, round(h * 0.42), strip.width, round(h * 0.58))).resize((strip.width, 1), Image.BOX)
    light = [sum(row.getpixel((x, 0))[:2]) if row.getpixel((x, 0))[3] > 200 else 9999 for x in range(strip.width)]

    def valley(target: int) -> int:
        return min(range(target - 20, target + 21), key=lambda x: light[x])

    cap, width = valley(90), 162
    mid = strip.crop((cap, 0, valley(cap + width), h)).resize((width, h), Image.LANCZOS)
    last = valley(strip.width - cap)
    right = strip.crop((last, 0, strip.width, h)).resize((cap, h), Image.LANCZOS)
    save("roof_left", strip.crop((0, 0, cap, h)), surface=surface)
    save("roof_mid", mid, surface=surface)
    save("roof_right", pa.feather_left(right, 4), surface=surface, overlap=pa.OVERLAP)


def on_canvas(img: Image.Image, size, at) -> Image.Image:
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    out.alpha_composite(img, (round(at[0]), round(at[1])))
    return out


def platforms() -> None:
    src = pa.load("flores_plataformas.png")

    roof(pad(trim(scaled(src, (36, 182, 866, 320), 81 / 151))), 2 + round((199 - 190) * 81 / 151))

    # sacada: vigota lisa no meio (espelhada para emendar), flores e mísulas nas pontas
    s = 0.52
    whole = scaled(src, (876, 160, 1492, 446), s)
    cap = 122
    plain = whole.crop((round((1108 - 876) * s), 0, round((1270 - 876) * s), whole.height))
    mid = Image.new("RGBA", (plain.width * 2, whole.height), (0, 0, 0, 0))
    mid.paste(plain, (0, 0))
    mid.paste(plain.transpose(Image.FLIP_LEFT_RIGHT), (plain.width, 0))
    surface = round((204 - 160) * s)
    left = whole.crop((0, 0, cap, whole.height))
    left.paste(pa.seam_blend(left.crop((cap - 16, 0, cap, whole.height)), mid.crop((mid.width - 16, 0, mid.width, whole.height))), (cap - 16, 0))
    right = whole.crop((whole.width - cap, 0, whole.width, whole.height))
    right.paste(pa.seam_blend(mid.crop((0, 0, 16, whole.height)), right.crop((0, 0, 16, whole.height))), (0, 0))
    save("balcony_left", left, surface=surface)
    save("balcony_mid", mid, surface=surface)
    save("balcony_right", pa.feather_left(right), surface=surface, overlap=pa.OVERLAP)

    # toldo: as duas imagens na MESMA tela (postes e pés no mesmo lugar), largura 256 como o da praça
    s_up = 250 / 556
    s_dn = s_up * 430 / 362
    up = scaled(src, (144, 476, 700, 750), s_up)
    dn = scaled(src, (914, 505, 1396, 750), s_dn)
    h = up.height + 12
    w = 262
    mid_up, mid_dn = (427 - 144) * s_up, (1155 - 914) * s_dn
    foot = (w / 2, h - 1)
    save("awning", on_canvas(up, (w, h), (w / 2 - mid_up, h - (750 - 476) * s_up)),
         surface=h - (750 - 486) * s_up, foot=foot)
    save("awning_down", on_canvas(dn, (w, h), (w / 2 - mid_dn, h - (750 - 505) * s_dn)),
         surface=h - (750 - 570) * s_dn, foot=foot)

    # girassol-mola: face da flor com a mesma largura nos dois; base no mesmo ponto
    s_up = 252 / 432
    s_dn = s_up * 242 / 272
    up = scaled(src, (220, 792, 656, 1170), s_up)
    dn = scaled(src, (914, 938, 1396, 1170), s_dn)
    cx_up, by_up = (441 - 220) * s_up, (1163 - 792) * s_up
    cx_dn, by_dn = (1158 - 914) * s_dn, (1160 - 938) * s_dn
    half = math.ceil(max(cx_up, up.width - cx_up, cx_dn, dn.width - cx_dn)) + 2
    size = (half * 2, math.ceil(by_up) + 8)
    foot = (half, size[1] - 4)
    save("flower", on_canvas(up, size, (half - cx_up, foot[1] - by_up)),
         surface=foot[1] - by_up + (868 - 792) * s_up, foot=foot)
    save("flower_down", on_canvas(dn, size, (half - cx_dn, foot[1] - by_dn)),
         surface=foot[1] - by_dn + (996 - 938) * s_dn, foot=foot)

    # barquinho: inteiro (~70 u de convés) e três partes (só o convés liso repete)
    s = 0.33
    boat = pad(trim(scaled(src, (62, 1340, 862, 1586), s)))
    surface = 2 + round((1437 - 1346) * s)
    save("boat", boat, surface=surface, foot=(boat.width / 2, boat.height - 2))
    cap = round((318 - 68) * s) + 2
    parts3("boat", boat, cap, 90, cap, 14, surface)

    # cesta de roldana
    s = 0.37
    basket = pad(trim(scaled(src, (908, 1192, 1456, 1736), s)))
    b0 = (914, 1198)
    save("basket", basket, surface=2 + (1500 - b0[1]) * s, knot=(2 + (1181 - b0[0]) * s, 2 + (1208 - b0[1]) * s),
         foot=(basket.width / 2, basket.height - 2))
    rope(src)

    # caixotes: metade de baixo do caixote do meio + a mesma espelhada = topo plano e limpo
    half_img = src.crop((273, 1875, 566, 1949))
    half_img = half_img.crop((0, 0, half_img.width, half_img.getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox()[3]))
    crate = Image.new("RGBA", (half_img.width, half_img.height * 2), (0, 0, 0, 0))
    crate.paste(half_img.transpose(Image.FLIP_TOP_BOTTOM), (0, 0))
    crate.paste(half_img, (0, half_img.height))
    crate = pad(trim(pa.resize(crate, 0.55)), 1)
    sheet = pa.load("flores_objetos.png")
    bloom = trim(pa.cut_parts(sheet, pa.grid(*sheet.size, 4, 4), 20)[11]["img"])
    bloom = pa.resize(bloom, 58 / bloom.width)
    for suffix, side in (("left", -1), ("mid", 0), ("right", 1)):
        piece = crate.copy()
        if side:
            tuft = bloom if side < 0 else bloom.transpose(Image.FLIP_LEFT_RIGHT)
            piece.alpha_composite(tuft, (0 if side < 0 else piece.width - tuft.width, piece.height - tuft.height))
        extra = {"overlap": 0} if side > 0 else {}
        save(f"crates_{suffix}", piece, surface=2, foot=(piece.width / 2, piece.height - 1), **extra)

    # tábua rachada (mesma medida da tábua da praça: ponta 91, miolo 214, surface 26)
    s = 0.5
    whole = scaled(src, (835, 1778, 1487, 1934), s)
    surface = 26
    strip = on_canvas(whole, (whole.width, 95), (0, surface - (1832 - 1778) * s))
    cap = 91
    a = strip.crop((round((1165 - 835) * s), 0, round((1165 - 835) * s) + 107, 95))
    mid = Image.new("RGBA", (214, 95), (0, 0, 0, 0))
    mid.paste(a, (0, 0))
    mid.paste(a.transpose(Image.FLIP_LEFT_RIGHT), (107, 0))
    left = strip.crop((0, 0, cap, 95))
    left.paste(pa.seam_blend(left.crop((cap - 20, 0, cap, 95)), mid.crop((194, 0, 214, 95))), (cap - 20, 0))
    right = strip.crop((strip.width - cap, 0, strip.width, 95))
    right.paste(pa.seam_blend(mid.crop((0, 0, 20, 95)), right.crop((0, 0, 20, 95))), (0, 0))
    save("cracked_left", left, True, surface=surface)
    save("cracked_mid", mid, True, surface=surface)
    save("cracked_right", pa.feather_left(right), True, surface=surface, overlap=pa.OVERLAP)


def rope(src: Image.Image) -> None:
    """Corda que repete na vertical, tirada de um dos braços da cesta."""
    alpha = src.getchannel("A")

    def centre(y):
        xs = [x for x in range(1030, 1175) if alpha.getpixel((x, y)) > 200]
        return sum(xs) / len(xs)

    y0, y1 = 1325, 1425
    x0, x1 = centre(y0), centre(y1)
    angle = math.degrees(math.atan2(x0 - x1, y1 - y0))
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    patch = src.crop((round(cx) - 90, cy - 90, round(cx) + 90, cy + 90)).convert("RGBa")
    patch = patch.rotate(angle, Image.BICUBIC).convert("RGBA")     # anti-horário: o topo vai para o meio
    strip = patch.crop((90 - 13, 90 - 62, 90 + 13, 90 + 62))
    strip = pa.resize(strip, 0.55)
    turned = strip.transpose(Image.ROTATE_90)
    tile = pa.tile_x(turned, 1, turned.width - 16, 14, 2).transpose(Image.ROTATE_270)
    tile = trim_x(tile)
    out = Image.new("RGBA", (tile.width + 4, tile.height), (0, 0, 0, 0))
    out.paste(tile, (2, 0))
    save("rope", out)


def trim_x(img: Image.Image) -> Image.Image:
    box = img.getchannel("A").point(lambda v: 255 if v > 10 else 0).getbbox()
    return img.crop((box[0], 0, box[2], img.height))


# ---------------------------------------------------------------- objetos

def objects() -> None:
    src = pa.load("flores_objetos.png")
    names = ["rose_pot", "snail_0", "snail_1", "barrel", "laundry", "flower_hanging", "shop_sign", "bee_0",
             "bee_1", "sprinkler_0", "sprinkler_1", "flowers", "lavender", "gust", "petals", "vent"]
    parts = dict(zip(names, pa.cut_parts(src, pa.grid(*src.size, 4, 4), 20)))

    def size_of(n, axis):
        b = parts[n]["box"]
        return (b[2] - b[0]) if axis == "w" else (b[3] - b[1])

    def standing(n, axis, units):
        img = pa.resize(parts[n]["img"], units * K / size_of(n, axis))
        return pad(img), (img.width / 2 + 2, img.height + 1)

    for n, units in (("rose_pot", 42), ("flowers", 40), ("lavender", 40)):
        img, foot = standing(n, "h", units)
        save(n, img, foot=foot)
    img, foot = standing("vent", "w", 40)
    s = (img.width - 4) / parts["vent"]["img"].width
    save("vent", img, foot=(2 + (1315 - parts["vent"]["origin"][0]) * s, foot[1]))

    # caracóis na mesma tela, pé comum
    s = 30 * K / size_of("snail_0", "h")
    frames = []
    for n in ("snail_0", "snail_1"):
        img = pa.resize(parts[n]["img"], s)
        frames.append({"img": img, "anchor": (img.width / 2, img.height - 1)})
    _, pivot, canvases = pa.place_all(frames)
    for n, (canvas, _o) in zip(("snail_0", "snail_1"), canvases):
        save(n, canvas, foot=pivot)

    barrel(src)
    laundry(parts["laundry"])

    s = 80 * K / size_of("flower_hanging", "h")
    img = pa.resize(parts["flower_hanging"]["img"], s)
    top_x = (681 - parts["flower_hanging"]["origin"][0]) * s
    out = on_canvas(img, (img.width + 4, img.height + 2), (2, 0))
    save("flower_hanging", out, top=(top_x + 2, 0), foot=(out.width / 2, out.height - 2))
    sign(parts["shop_sign"])

    # abelhas na mesma tela, presas pelo olho
    eyes = {"bee_0": (1306, 612), "bee_1": (146, 963)}
    s = 36 * K / size_of("bee_1", "w")
    frames = []
    for n in eyes:
        img = pa.resize(parts[n]["img"], s)
        o = parts[n]["origin"]
        frames.append({"img": img, "anchor": ((eyes[n][0] - o[0]) * s, (eyes[n][1] - o[1]) * s)})
    size, pivot, canvases = pa.place_all(frames)
    for n, (canvas, _o) in zip(eyes, canvases):
        save(n, canvas, True, center=(size[0] / 2, size[1] / 2), eye=pivot)

    # regador + água: os dois quadros presos pelo bico
    nozzle = {"sprinkler_0": (553, 915), "sprinkler_1": (930, 930)}
    s = 64 * K / size_of("sprinkler_0", "w")
    frames = []
    for n in nozzle:
        img = pa.resize(parts[n]["img"], s)
        o = parts[n]["origin"]
        frames.append({"img": img, "anchor": ((nozzle[n][0] - o[0]) * s, (nozzle[n][1] - o[1]) * s)})
    size, pivot, canvases = pa.place_all(frames)
    for n, (canvas, _o) in zip(nozzle, canvases):
        save(n, canvas, center=(size[0] / 2, size[1] / 2), nozzle=pivot)

    petals = parts["petals"]["img"]
    comps = sorted((c for c in pa.components(petals.getchannel("A").point(lambda v: 255 if v > 40 else 0)) if c["area"] > 900),
                   key=lambda c: (c["box"][1], c["box"][0]))[:5]
    singles = []
    for i, c in enumerate(comps):
        mask = pa.paint(petals.size, [c]).filter(ImageFilter.MaxFilter(5))
        one = petals.copy()
        one.putalpha(ImageChops.multiply(petals.getchannel("A"), mask))
        one = trim(one)
        singles.append(one)
        small = pa.resize(one, 9 * K / max(one.size))
        canvas = pad(small)
        save(f"petal_{i}", canvas, center=(canvas.width / 2, canvas.height / 2))
    gust(singles)


def barrel(src: Image.Image) -> None:
    """Visto pela tampa (redondo de verdade, para rolar girando): tampa da fonte + aro de ferro desenhado."""
    face = src.crop((1248, 150, 1352, 318))
    lid = face.resize((400, 400), Image.LANCZOS)
    big = 408
    out = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(out)
    d.ellipse([0, 0, big - 1, big - 1], fill=(52, 24, 10, 255))
    d.ellipse([10, 10, big - 11, big - 11], fill=(92, 88, 92, 255))
    d.ellipse([18, 18, big - 19, big - 19], fill=(124, 116, 114, 255))
    d.ellipse([32, 32, big - 33, big - 33], fill=(84, 78, 80, 255))
    d.ellipse([46, 46, big - 47, big - 47], fill=(58, 28, 10, 255))
    d.ellipse([56, 56, big - 57, big - 57], fill=(214, 140, 56, 255))
    d.ellipse([72, 72, big - 73, big - 73], fill=(128, 66, 24, 255))
    inner = 248
    wood = lid.crop((50, 50, 350, 350)).resize((inner, inner), Image.LANCZOS)
    mask = Image.new("L", (inner, inner), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, inner - 1, inner - 1], fill=255)
    wood.putalpha(mask)
    out.alpha_composite(wood, ((big - inner) // 2, (big - inner) // 2))
    for i in range(6):
        t = math.tau * (i + 0.5) / 6
        x, y = big / 2 + math.cos(t) * 177, big / 2 + math.sin(t) * 177
        d.ellipse([x - 13, y - 13, x + 13, y + 13], fill=(46, 36, 34, 255))
        d.ellipse([x - 8, y - 9, x + 7, y + 6], fill=(186, 176, 168, 255))
    img = pa.resize(out, 34 * K / big)
    canvas = pad(img)
    c = canvas.width / 2
    save("barrel", canvas, center=(c, c), foot=(c, canvas.height - 2))


def laundry(part: dict) -> None:
    """Varal: os postes ganham um trecho para a roupa ficar na altura de quem passa abaixado."""
    img = part["img"]
    ox, oy = part["origin"]
    cut = 697 - oy                       # abaixo da roupa: só os dois postes
    grow = 90
    out = Image.new("RGBA", (img.width, img.height + grow), (0, 0, 0, 0))
    out.paste(img.crop((0, 0, img.width, cut)), (0, 0))
    seg = img.crop((0, cut - 6, img.width, cut))
    posts = Image.new("RGBA", seg.size, (0, 0, 0, 0))
    for x0, x1 in ((40, 100), (475, 535)):
        posts.paste(seg.crop((x0 - ox, 0, x1 - ox, 6)), (x0 - ox, 0))
    out.paste(posts.resize((img.width, grow), Image.BILINEAR), (0, cut))
    out.paste(img.crop((0, cut, img.width, img.height)), (0, cut + grow))
    s = 96 * K / img.width
    small = pad(pa.resize(out, s))
    save("laundry", small, foot=(small.width / 2, small.height - 2), hem=2 + (690 - oy) * s)


def sign(part: dict, name: str = "shop_sign") -> None:
    """Placa de flor: sai a haste de parede e as correntes sobem até o alto."""
    img = part["img"]
    ox, oy = part["origin"]
    cut = 500 - oy                        # logo abaixo da haste
    body = img.crop((0, cut, img.width, img.height))
    comps = pa.components(body.getchannel("A").point(lambda v: 255 if v > 0 else 0))
    big = [c for c in comps if c["area"] >= max(x["area"] for x in comps) * 0.2]
    body.putalpha(ImageChops.multiply(body.getchannel("A"), pa.paint(body.size, big)))
    left = body.getchannel("A").point(lambda v: 255 if v > 10 else 0).getbbox()[0]
    body = trim_x(body)
    chains = [(922 - ox - left, 952 - ox - left), (1043 - ox - left, 1074 - ox - left)]
    period_top, period_bottom = 500 - oy - cut, 534 - oy - cut
    links = 6
    step = period_bottom - period_top
    out = Image.new("RGBA", (body.width, body.height + step * links), (0, 0, 0, 0))
    out.paste(body, (0, step * links))
    for x0, x1 in chains:
        link = body.crop((x0, period_top, x1, period_bottom))
        for i in range(links):
            out.alpha_composite(link, (x0, i * step))
    s = 52 * K / body.width
    small = pa.resize(out, s)
    canvas = on_canvas(small, (small.width + 4, small.height + 2), (2, 0))
    top_x = 2 + sum(sum(c) / 2 for c in chains) / 2 * s
    save(name, canvas, top=(top_x, 0), foot=(canvas.width / 2, canvas.height - 2))


def gust(singles: list[Image.Image]) -> None:
    """Redemoinho de vento com pétalas; 100% periódico na vertical."""
    w, h, ss = 132, 480, 3
    ribbon = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    for amp, phase, width, color in ((24, 0.0, 62, GUST[0]), (24, 0.0, 28, GUST[1]),
                                     (24, 0.0, 5, GUST[2]), (36, 1.1, 8, GUST[3])):
        layer = Image.new("RGBA", ribbon.size, (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        for y in range(0, h * ss, 2):
            t = math.tau * y / (h * ss / 2)
            x = w * ss / 2 + math.sin(t + phase) * amp * ss
            r = width * ss / 2 * (0.55 + 0.45 * math.sin(t * 2 + phase * 2) ** 2)
            d.ellipse([x - r, y - r, x + r, y + r], fill=color)
        for y in (-h * ss, 0, h * ss):
            ribbon.alpha_composite(layer.crop((0, max(0, -y), w * ss, min(h * ss, h * ss - y))), (0, max(0, y)))
    wrapped = Image.new("RGBA", (w * ss, h * ss * 3), (0, 0, 0, 0))
    for i in range(3):
        wrapped.paste(ribbon, (0, h * ss * i))
    wrapped = wrapped.convert("RGBa").filter(ImageFilter.GaussianBlur(4))
    tile = wrapped.crop((0, h * ss, w * ss, h * ss * 2)).resize((w, h), Image.LANCZOS).convert("RGBA")
    rnd = random.Random(3)
    for i in range(11):
        petal = singles[i % len(singles)]
        petal = pa.resize(petal, rnd.uniform(22, 33) / max(petal.size))
        petal = petal.convert("RGBa").rotate(rnd.uniform(-70, 70), Image.BICUBIC, expand=True).convert("RGBA")
        y = i * h // 11 + rnd.randint(-8, 8)
        x = w / 2 + math.sin(math.tau * y / (h / 2)) * 24 + (26 if i % 2 else -26) + rnd.randint(-8, 8)
        x = max(3, min(w - petal.width - 3, x - petal.width / 2))
        for oy in (-h, 0, h):
            tile.paste(petal, (round(x), y + oy), petal)
    save("gust", tile, center=(w / 2, h / 2))


# ---------------------------------------------------------------- fundos

SKY_BLEND = 280
HAZE = (255, 238, 224)  # névoa quente, de fim de manhã


def backgrounds() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    sky = Image.open(pa.SRC / "flores_longe.png").convert("RGBA")
    sky = sky.resize((round(sky.width * 1400 / sky.height), 1400), Image.LANCZOS)
    tile = pa.tile_x(sky, 0, sky.width - SKY_BLEND, SKY_BLEND, 28).convert("RGB")
    tile.save(OUT / "sky.webp", quality=86, method=6)
    top = tile.crop((0, 0, tile.width, 4)).resize((1, 1), Image.BOX).getpixel((0, 0))
    made["flores/sky"] = {"size": list(tile.size), "file": "flores/sky.webp", "top_color": "#%02x%02x%02x" % top}

    mid = pa.load("flores_meio.png").crop((0, 338, 2048, 1016))
    s = 0.56
    mid = pa.resize(mid, s)
    period, blend = round(1923 * s), 2048 * s - round(1923 * s)
    blend = int(blend) - 1
    tile = pa.tile_x(mid, 0, period, blend, 3)
    alpha = tile.getchannel("A")
    crumbs = [c for c in pa.components(alpha.point(lambda v: 255 if v > 30 else 0)) if c["area"] < 2500]
    if crumbs:
        tile.putalpha(ImageChops.multiply(alpha, ImageChops.invert(pa.paint(tile.size, crumbs).filter(ImageFilter.MaxFilter(7)))))
    # névoa: menos saturação e contraste, puxado para um creme quente
    alpha = tile.getchannel("A")
    rgb = ImageEnhance.Color(tile.convert("RGB")).enhance(1.05)
    rgb = ImageEnhance.Contrast(rgb).enhance(0.90)
    rgb = Image.blend(rgb, Image.new("RGB", rgb.size, HAZE), 0.34)
    tile = rgb.convert("RGBA")
    tile.putalpha(alpha)
    box = alpha.getbbox()
    tile = tile.crop((0, box[1], tile.width, box[3]))
    tile.convert("RGBa").convert("RGBA").save(OUT / "mid.webp", quality=88, method=6)
    made["flores/mid"] = {"size": list(tile.size), "file": "flores/mid.webp", "foot": [tile.width // 2, tile.height],
                          "px_per_unit": 2}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for step in (terrain, platforms, objects, backgrounds):
        step()
        print(step.__name__, "ok", flush=True)
    pa.meta.clear()
    pa.meta.update(made)
    pa.write_meta(owned=lambda key: pa.foreign(key) and not key.startswith("mata/"))
    files = list(OUT.glob("*.png")) + list(OUT.glob("*.webp")) + list(ROOT_OUT.glob("cracked_*.png")) + list(ROOT_OUT.glob("bee_*.png"))
    total = sum(p.stat().st_size for p in files)
    print(f"{len(made)} imagens, {len(files)} arquivos, {total / 1024 / 1024:.2f} MB")


if __name__ == "__main__":
    main()
