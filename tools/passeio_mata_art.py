# Arte da Trilha do Bosque (docs/plans/passeio_plataforma/06_TRILHA.md). Só Pillow.
# Fontes: tools/art/passeio_plataforma/fonte/mata_*.png  ->  game/assets/sprites/ui/leash/course/mata/
# Mesmos nomes de papel da rua (roof, balcony, awning, flower, boat, basket...), para a tela usar o mesmo código.
# Medidas em leash_course_art.json com o prefixo "mata/". Rodar: py -X utf8 tools/passeio_mata_art.py
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

import passeio_art as pa
import passeio_flores_art as fl

K = pa.K
OUT = pa.OUT / "mata"
fl.OUT, fl.PREFIX, fl.made = OUT, "mata/", {}
fl.MORTAR = (78, 36, 18)
fl.SPECKS = ((96, 48, 26), (62, 27, 13), (88, 42, 22))
fl.STONE_RIM = (48, 20, 9)
fl.SIDE_LINE = (40, 17, 8)
fl.GUST = ((190, 236, 130, 70), (214, 246, 160, 120), (255, 255, 255, 170), (246, 214, 120, 130))
save, scaled, on_canvas = fl.save, fl.scaled, fl.on_canvas


# ---------------------------------------------------------------- terreno

SURFACE_Y = 303                       # linha da fonte onde a pata pisa
MOSS_Y = 352                          # até aqui é só musgo; para baixo ficam a franja e as samambaias
SCALE = 0.86


def moss_band(src: Image.Image) -> Image.Image:
    low = src.crop((0, MOSS_Y, src.width, 460))
    r, g, _b, a = low.split()
    green = ImageChops.subtract(g, r).point(lambda v: 255 if v > 6 else 0)
    green = ImageChops.multiply(green, g.point(lambda v: 255 if v > 40 else 0))
    core = pa.paint(low.size, [c for c in pa.components(green) if c["area"] >= 60])
    dark = low.convert("L").point(lambda v: 255 if v < 52 else 0)
    keep = ImageChops.lighter(core.filter(ImageFilter.MaxFilter(5)),
                              ImageChops.multiply(core.filter(ImageFilter.MaxFilter(9)), dark))
    keep = keep.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.7))
    low.putalpha(ImageChops.multiply(a, keep))
    out = Image.new("RGBA", src.size, (0, 0, 0, 0))
    out.paste(src.crop((0, 0, src.width, MOSS_Y)), (0, 0))
    out.paste(low, (0, MOSS_Y))
    return out


def stones_of(src: Image.Image) -> list[Image.Image]:
    """Pedras inteiras da terra, cada uma com o seu contorno (raízes e pedaços cortados ficam de fora)."""
    crop = src.crop((50, 372, 2000, 590))
    r, g, _b, a = crop.split()
    m = crop.convert("L").point(lambda v: 255 if v > 58 else 0).filter(ImageFilter.MinFilter(5))
    vine = ImageChops.subtract(g, r).point(lambda v: 255 if v > 6 else 0).filter(ImageFilter.MaxFilter(9))
    m = ImageChops.multiply(m, ImageChops.invert(vine))
    out = []
    for c in pa.components(m):
        x0, y0, x1, y1 = c["box"]
        if c["area"] < 2200 or y0 < 4 or y1 > crop.height - 4:
            continue
        box = (x0 - 8, y0 - 8, x1 + 8, y1 + 8)
        own = fl.fill_holes(pa.paint(crop.size, [c]).crop(box))
        if sum(own.histogram()[128:]) < (x1 - x0) * (y1 - y0) * 0.7:
            continue
        part = crop.crop(box)
        ring = own.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(1.0))
        part.putalpha(ImageChops.multiply(part.getchannel("A"), ring))
        out.append(fl.trim(part))
    print("pedras", len(out))
    return out


def terrain() -> None:
    src = pa.load("mata_terreno.png")
    height, surface, soil_top = 160, 40, 80
    top = SURFACE_Y - surface / SCALE
    full = pa.resize(moss_band(src).crop((0, round(top), src.width, round(top + height / SCALE))), SCALE)
    full = full.crop((0, 0, full.width, height))
    strip = full.crop((round(36 * SCALE) - 16, 0, round(2012 * SCALE) + 19, height))
    shade = Image.new("RGBA", strip.size, (34, 14, 5, 0))
    off = Image.new("L", strip.size, 0)
    off.paste(strip.getchannel("A").point(lambda v: 255 if v > 200 else 0).crop((0, 0, strip.width, height - 11)), (0, 11))
    shade.putalpha(off.filter(ImageFilter.GaussianBlur(5)).point(lambda v: int(v * 0.6)))
    fg, sh = pa.three(strip, 330, 768, 264, 84), pa.three(shade, 330, 768, 264, 84)
    for name, front, back, lo, hi, extra in (("ground_left", fg[0], sh[0], 20, 264, {"edge": 16}),
                                             ("ground_mid", fg[1], sh[1], 0, 768, {}),
                                             ("ground_right", fg[2], sh[2], 0, 241, {"edge": 245, "overlap": pa.OVERLAP})):
        below = Image.new("L", back.size, 0)
        below.paste(255, (lo, soil_top, hi, height))
        piece = back.copy()
        piece.putalpha(ImageChops.multiply(piece.getchannel("A"), below))
        piece.alpha_composite(front)
        save(name, piece, surface=surface, soil_top=soil_top, **extra)

    small = [pa.resize(s, SCALE) for s in stones_of(src)]
    pa.OUT = OUT
    pa.save("soil", pa.shared_palette([fl.soil_tile(small)])[0])
    fl.made["mata/soil"] = pa.meta.pop("soil")
    left = fl.side_column(small)
    save("soil_left", left, edge=pa.WALL_EDGE, fill_inset=pa.WALL_INSET)
    save("soil_right", left.transpose(Image.FLIP_LEFT_RIGHT), edge=pa.WALL_W - pa.WALL_EDGE, fill_inset=pa.WALL_INSET)

    # estaca: o próprio poste do toldo (cabeça serrada + casca lisa espelhada, que repete)
    sheet = pa.load("mata_plataformas.png")
    bark = sheet.crop((138, 664, 214, 706))
    bark = pa.resize(bark, 54 / bark.width).crop((0, 0, 54, 30))
    bark.putalpha(bark.getchannel("A").resize((54, 1), Image.BOX).resize((54, 30)))
    mid = Image.new("RGBA", (54, 60), (0, 0, 0, 0))
    mid.paste(bark, (0, 0))
    mid.paste(bark.transpose(Image.FLIP_TOP_BOTTOM), (0, 30))
    save("post_mid", mid)
    post = Image.new("RGBA", (54, 204), (0, 0, 0, 0))
    for y in range(16, 204, 60):
        post.paste(mid, (0, y))
    head = sheet.crop((146, 455, 200, 482))
    post.alpha_composite(head.resize((54, 27), Image.LANCZOS), (0, 0))
    save("post", post, top=(27, 2))


# ---------------------------------------------------------------- plataformas

def grown(img: Image.Image, y: int, extra: int, posts: list) -> Image.Image:
    """Alonga só os postes (faixas de x) a partir da linha `y`; o pano fica como está."""
    out = Image.new("RGBA", (img.width, img.height + extra), (0, 0, 0, 0))
    out.paste(img, (0, 0))
    for x0, x1 in posts:
        out.paste((0, 0, 0, 0), (x0, y, x1, out.height))
        out.paste(img.crop((x0, y - 4, x1, y)).resize((x1 - x0, extra), Image.BILINEAR), (x0, y))
        out.paste(img.crop((x0, y, x1, img.height)), (x0, y + extra))
    return out


def posts(s: float, origin: int, *ranges) -> list:
    return [(max(0, round((a - origin) * s)), round((b - origin) * s)) for a, b in ranges]


def platforms() -> None:
    src = pa.load("mata_plataformas.png")

    # copa de folhas sobre viga
    s = 0.533
    leaf = on_canvas(scaled(src, (32, 196, 858, 340), s), (445, 72), (2, 1))
    fl.parts3("roof", leaf, 90, 162, 90, 40, 7)

    # ponte de tábuas: três tábuas inteiras repetem, pontas com musgo e cogumelos
    s, cap, surface = 0.52, 122, 23
    joints = (1089, 1291)
    top = 207 - surface / s
    whole = src.crop((0, round(top), src.width, round(top + 149 / s)))
    mid = pa.resize(whole.crop((joints[0], 0, joints[1], whole.height)), s)
    ImageDraw.Draw(mid).rectangle([0, 60, mid.width, 200], fill=(0, 0, 0, 0))   # só as tábuas repetem
    left = pa.resize(whole.crop((joints[0] - round(cap / s), 0, joints[0], whole.height)), s).crop((0, 0, cap, 149))
    right = pa.resize(whole.crop((joints[1], 0, src.width, whole.height)), s)
    right = on_canvas(right, (cap, 149), (0, 0))
    save("balcony_left", left, surface=surface)
    save("balcony_mid", mid.crop((0, 0, mid.width, 149)), surface=surface)
    save("balcony_right", right, surface=surface, overlap=pa.OVERLAP)

    # rede listrada: as duas na MESMA tela, postes no mesmo lugar e alongados até o chão
    s_up = 250 / 660
    s_dn = s_up * 504 / 452
    up = grown(scaled(src, (98, 454, 760, 722), s_up), 82, 30, posts(s_up, 98, (138, 217), (636, 728)))
    dn = scaled(src, (870, 466, 1468, 722), s_dn)
    dn = grown(dn, 87, up.height - dn.height, posts(s_dn, 870, (908, 987), (1350, 1440)))
    w, h = 262, up.height + 2
    foot = (w / 2, h - 1)
    save("awning", on_canvas(up, (w, h), (w / 2 - (434 - 98) * s_up, 1)), surface=1 + (500 - 454) * s_up, foot=foot)
    save("awning_down", on_canvas(dn, (w, h), (w / 2 - (1166 - 870) * s_dn, 1)), surface=1 + (584 - 466) * s_dn, foot=foot)

    # cogumelo-mola: chapéu com a mesma largura nos dois, base no mesmo ponto
    s_up, s_dn = 256 / 575, 256 / 585
    up, dn = scaled(src, (139, 777, 718, 1182), s_up), scaled(src, (870, 945, 1459, 1182), s_dn)
    size = (262, up.height + 6)
    foot = (131, size[1] - 4)
    by_up, by_dn = (1172 - 777) * s_up, (1172 - 945) * s_dn
    save("flower", on_canvas(up, size, (131 - (429 - 139) * s_up, foot[1] - by_up)),
         surface=foot[1] - by_up + (794 - 777) * s_up, foot=foot)
    save("flower_down", on_canvas(dn, size, (131 - (1164 - 870) * s_dn, foot[1] - by_dn)),
         surface=foot[1] - by_dn + (974 - 945) * s_dn, foot=foot)

    # tronco que boia
    s = 0.33
    log = fl.pad(scaled(src, (51, 1316, 824, 1588), s))
    save("boat", log, surface=2 + (1408 - 1316) * s, foot=(log.width / 2, log.height - 2))

    # ninho de cipó pendurado
    s = 0.35
    nest = fl.pad(scaled(src, (859, 1202, 1477, 1748), s))
    save("basket", nest, surface=2 + (1506 - 1202) * s, knot=(2 + (1163 - 859) * s, 2 + 14 * s),
         foot=(nest.width / 2, nest.height - 2))

    # pilha de toras: duas toras e a tábua de cima repetem; samambaia nas duas pontas
    cell = src.crop((229, 1770, 491, 1952))
    cell = cell.resize((163 * 2, 113 * 2), Image.LANCZOS)
    cell = pa.resize(cell, 0.5)
    sheet = pa.load("mata_objetos.png")
    fern = fl.trim(pa.cut_parts(sheet, pa.grid(*sheet.size, 4, 4), 20)[11]["img"])
    fern = pa.resize(fern, 60 / fern.width)
    for suffix, side in (("left", -1), ("mid", 0), ("right", 1)):
        piece = cell.copy()
        if side:
            x = 0 if side < 0 else piece.width - 3
            ImageDraw.Draw(piece).rectangle([x, 4, x + 2, 32], fill=(46, 22, 9, 255))
            tuft = fern if side < 0 else fern.transpose(Image.FLIP_LEFT_RIGHT)
            piece.alpha_composite(tuft, (0 if side < 0 else piece.width - tuft.width, piece.height - tuft.height))
        extra = {"overlap": 0} if side > 0 else {}
        save(f"crates_{suffix}", piece, surface=2, foot=(piece.width / 2, piece.height - 1), **extra)

    # tábua rachada: ponta 91, miolo 214 (rachadura dos dois lados), pisa em 26
    s, surface = 0.474, 26
    strip = on_canvas(scaled(src, (842, 1780, 1498, 1948), s), (311, 95), (0, surface - (1832 - 1780) * s))
    x_mid = round((1034 - 842) * s)
    half = strip.crop((x_mid, 0, x_mid + 107, 95))
    mid = Image.new("RGBA", (214, 95), (0, 0, 0, 0))
    mid.paste(half, (0, 0))
    mid.paste(half.transpose(Image.FLIP_LEFT_RIGHT), (107, 0))
    save("cracked_left", strip.crop((x_mid - 91, 0, x_mid, 95)), surface=surface)
    save("cracked_mid", mid, surface=surface)
    save("cracked_right", strip.crop((311 - 91, 0, 311, 95)), surface=surface, overlap=pa.OVERLAP)


# ---------------------------------------------------------------- objetos

def objects() -> None:
    src = pa.load("mata_objetos.png")
    names = ["thorns", "armadillo_0", "armadillo_1", "log", "moss", "honey", "house", "bee_0", "bee_1",
             "owl_0", "owl_1", "flowers", "lavender", "wind", "petals", "vent"]
    parts = dict(zip(names, pa.cut_parts(src, pa.grid(*src.size, 4, 4), 20)))

    def shrink(name, axis, units):
        img = parts[name]["img"]
        return pa.resize(img, units * K / (img.width if axis == "w" else img.height))

    for n, units in (("thorns", 42), ("flowers", 40), ("lavender", 40)):
        img = shrink(n, "h", units)
        save(n, fl.pad(img), foot=(img.width / 2 + 2, img.height + 1))
    img = shrink("vent", "w", 44)
    s = img.width / parts["vent"]["img"].width
    save("vent", fl.pad(img), foot=(2 + (1340 - parts["vent"]["origin"][0]) * s, img.height + 1))

    s = 30 * K / parts["armadillo_0"]["img"].height
    together(parts, s, {"armadillo_0": (433 + 163, 333), "armadillo_1": (813 + 163, 333)}, "foot")
    # corujas presas pelo meio dos olhos
    s = 56 * K / parts["owl_1"]["img"].width
    together(parts, s, {"owl_0": (534, 966), "owl_1": (910, 966)}, "eye")

    log(src)
    moss(parts["moss"])
    img = shrink("honey", "h", 80)
    top_x = (665 - parts["honey"]["origin"][0]) * img.height / parts["honey"]["img"].height
    save("honey", on_canvas(img, (img.width + 4, img.height + 2), (2, 0)), top=(top_x + 2, 0),
         foot=(img.width / 2 + 2, img.height))
    house(parts["house"])

    petals = parts["petals"]["img"]
    comps = sorted((c for c in pa.components(petals.getchannel("A").point(lambda v: 255 if v > 40 else 0)) if c["area"] > 900),
                   key=lambda c: (c["box"][1], c["box"][0]))[:5]
    singles = []
    for i, c in enumerate(comps):
        one = petals.copy()
        one.putalpha(ImageChops.multiply(petals.getchannel("A"), pa.paint(petals.size, [c]).filter(ImageFilter.MaxFilter(5))))
        one = fl.trim(one)
        singles.append(one)
        canvas = fl.pad(pa.resize(one, 11 * K / max(one.size)))
        save(f"petal_{i}", canvas, center=(canvas.width / 2, canvas.height / 2))
    fl.gust(singles)


def together(parts: dict, s: float, points: dict, anchor: str) -> None:
    """Quadros da mesma animação na mesma tela, presos pelo ponto dado (coordenadas da fonte)."""
    frames = []
    for n, (x, y) in points.items():
        ox, oy = parts[n]["origin"]
        frames.append({"img": pa.resize(parts[n]["img"], s), "anchor": ((x - ox) * s, (y - oy) * s)})
    size, pivot, canvases = pa.place_all(frames)
    for n, (canvas, _o) in zip(points, canvases):
        save(n, canvas, center=(size[0] / 2, size[1] / 2), **{anchor: pivot})


def log(src: Image.Image) -> None:
    """Tora vista de frente, redonda de verdade para rolar girando: casca desenhada + os anéis da fonte."""
    big = 408
    out = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(out)
    d.ellipse([0, 0, big - 1, big - 1], fill=(40, 18, 8, 255))
    d.ellipse([10, 10, big - 11, big - 11], fill=(112, 64, 32, 255))
    for i in range(0, 360, 24):
        d.arc([22, 22, big - 23, big - 23], i, i + 13, fill=(74, 40, 19, 255), width=12)
    for start in (200, 20):
        d.arc([10, 10, big - 11, big - 11], start, start + 62, fill=(122, 164, 40, 255), width=22)
    d.ellipse([42, 42, big - 43, big - 43], fill=(48, 22, 9, 255))
    face = src.crop((1238, 119, 1398, 325)).resize((308, 308), Image.LANCZOS)
    mask = Image.new("L", face.size, 0)
    ImageDraw.Draw(mask).ellipse([0, 0, 307, 307], fill=255)
    out.paste(face, (50, 50), mask)
    img = fl.pad(pa.resize(out, 34 * K / big))
    c = img.width / 2
    save("log", img, center=(c, c), foot=(c, img.height - 2))


def moss(part: dict) -> None:
    """Cortina de musgo: só os dois postes crescem, para o musgo ficar na altura de quem passa abaixado."""
    img, grow, cut = part["img"], 118, 300
    out = Image.new("RGBA", (img.width, img.height + grow), (0, 0, 0, 0))
    out.paste(img, (0, 0))
    for x0, x1 in ((0, 66), (408, 480)):
        post = img.crop((x0, 0, x1, img.height))
        out.paste((0, 0, 0, 0), (x0, cut, x1, out.height))
        out.paste(post.crop((0, cut - 4, x1 - x0, cut)).resize((x1 - x0, grow), Image.BILINEAR), (x0, cut))
        out.paste(post.crop((0, cut, x1 - x0, img.height)), (x0, cut + grow))
    s = 96 * K / img.width
    small = fl.pad(pa.resize(out, s))
    save("moss", small, foot=(small.width / 2, small.height - 2), hem=2 + img.height * s)


def house(part: dict) -> None:
    """Casinha com luz: sai o galho e as cordas sobem até o braço do poste."""
    img, (ox, oy) = part["img"], part["origin"]
    cut = 512 - oy
    img = img.copy()
    img.paste((0, 0, 0, 0), (0, 0, 900 - ox, 556 - oy))          # resto do galho à esquerda das cordas
    body = img.crop((0, cut, img.width, img.height))
    comps = pa.components(body.getchannel("A").point(lambda v: 255 if v > 0 else 0))
    body.putalpha(ImageChops.multiply(body.getchannel("A"), pa.paint(body.size, [max(comps, key=lambda c: c["area"])])))
    left = body.getchannel("A").getbbox()[0]
    body = fl.trim_x(body)
    ropes, step, links = [(908 - ox - left, 936 - ox - left), (1032 - ox - left, 1060 - ox - left)], 24, 9
    out = Image.new("RGBA", (body.width, body.height + step * links), (0, 0, 0, 0))
    out.paste(body, (0, step * links))
    for x0, x1 in ropes:
        for i in range(links):
            out.alpha_composite(body.crop((x0, 0, x1, step)), (x0, i * step))
    s = 52 * K / body.width
    canvas = pa.resize(out, s)
    canvas = on_canvas(canvas, (canvas.width + 4, canvas.height + 2), (2, 0))
    save("house", canvas, top=(2 + sum(sum(r) for r in ropes) / 4 * s, 0), foot=(canvas.width / 2, canvas.height - 2))


# ---------------------------------------------------------------- fundos

HAZE = (232, 244, 216)                # névoa clara da mata


def backgrounds() -> None:
    sky = Image.open(pa.SRC / "mata_longe.png").convert("RGBA")
    sky = sky.resize((round(sky.width * 1400 / sky.height), 1400), Image.LANCZOS)
    tile = pa.tile_x(sky, 0, sky.width - fl.SKY_BLEND, fl.SKY_BLEND, 28).convert("RGB")
    tile.save(OUT / "sky.webp", quality=86, method=6)
    top = tile.crop((0, 0, tile.width, 4)).resize((1, 1), Image.BOX).getpixel((0, 0))
    fl.made["mata/sky"] = {"size": list(tile.size), "file": "mata/sky.webp", "top_color": "#%02x%02x%02x" % top}

    mid = pa.resize(pa.load("mata_meio.png").crop((0, 398, 2048, 1008)), 0.62)
    blend = 110
    tile = pa.tile_x(mid, 0, mid.width - blend, blend - 1, 3)
    alpha = tile.getchannel("A")
    rgb = ImageEnhance.Contrast(tile.convert("RGB")).enhance(0.92)
    tile = Image.blend(rgb, Image.new("RGB", rgb.size, HAZE), 0.26).convert("RGBA")
    tile.putalpha(alpha)
    tile = tile.crop((0, 0, tile.width, alpha.getbbox()[3]))
    tile.save(OUT / "mid.webp", quality=88, method=6)
    fl.made["mata/mid"] = {"size": list(tile.size), "file": "mata/mid.webp", "foot": [tile.width // 2, tile.height],
                           "px_per_unit": 2}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for step in (terrain, platforms, objects, backgrounds):
        step()
        print(step.__name__, "ok", flush=True)
    pa.meta.clear()
    pa.meta.update(fl.made)
    pa.write_meta(owned=lambda key: key.startswith("mata/"))
    files = [p for p in OUT.iterdir() if p.suffix in (".png", ".webp")]
    print(f"{len(fl.made)} imagens, {sum(p.stat().st_size for p in files) / 1048576:.2f} MB")


if __name__ == "__main__":
    main()
