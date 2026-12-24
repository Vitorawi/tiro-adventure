"""Peças do quarto da home: quarto limpo (sem o quadro pequeno e sem a planta do móvel), o comedouro de duas tigelas
(sol e lua) embaixo da janela, na diagonal da parede, e os desenhos dos dois botões da direita: o caderninho e as fotos do
Álbum (a carta da frente tem um vão, onde o jogo põe a foto escolhida).
Fontes do Scenario (gpt-image-2.5-sunburst, 24/12/2026) em tools/art/home/fonte/.
Rodar: py -X utf8 -I tools/home_quarto_art.py [--saida pasta] ; depois --import e tools/web_lossy_imports.py."""
import math
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "tools/art/home/fonte"
OUT = ROOT / "game/assets/sprites/ui/home"
if "--saida" in sys.argv:
    OUT = Path(sys.argv[sys.argv.index("--saida") + 1]).resolve()
K = 2.56            # px da fonte por px do quarto (recorte 500,300,900,950 do home_room)
CROP = (500, 300, 900, 950)
ZONES = [(622, 325, 790, 560), (676, 595, 868, 752)]  # quadro e topo do móvel (px do quarto)
AA = 4
SHADOW = (92, 44, 14)
INK = (92, 44, 18)     # contorno dos desenhos dos botões, o mesmo dos ícones das abas


def poly_mask(size, points, radius=0):
    big = Image.new("L", (size[0] * AA, size[1] * AA), 0)
    ImageDraw.Draw(big).polygon([(x * AA, y * AA) for x, y in points], fill=255)
    if radius:  # cantos arredondados
        big = big.filter(ImageFilter.GaussianBlur(radius * AA)).point(lambda v: 255 if v > 127 else 0)
    return big.resize(size, Image.LANCZOS)


def shadowed(image, offset, blur, strength, pad):
    """O desenho com uma sombra macia por baixo; `pad` = folga (px) em volta."""
    size = (image.width + pad * 2, image.height + pad * 2)
    alpha = Image.new("L", size, 0)
    alpha.paste(image.getchannel("A"), (pad + offset[0], pad + offset[1]))
    alpha = alpha.filter(ImageFilter.GaussianBlur(blur)).point(lambda v: round(v * strength))
    result = Image.merge("RGBA", [Image.new("L", size, c) for c in SHADOW] + [alpha])
    result.alpha_composite(image, (pad, pad))
    return result


def write(image, name):
    image.save(OUT / f"home_{name}.png")
    print(name, image.size)


def room():
    base = Image.open(SRC / "quarto_antes.png").convert("RGB")
    clean = Image.open(SRC / "quarto_limpo.png").convert("RGB").resize((CROP[2] - CROP[0], CROP[3] - CROP[1]), Image.LANCZOS)
    layer = base.copy()
    layer.paste(clean, CROP[:2])
    mask = Image.new("L", base.size, 0)
    draw = ImageDraw.Draw(mask)
    for zone in ZONES:
        draw.rectangle(zone, fill=255)
    write(Image.composite(layer, base, mask.filter(ImageFilter.GaussianBlur(5))), "room")


# Contorno do caderninho (px da fonte 1024x1664), por fora da linha escura do desenho.
BOOK = [(716, 797), (722, 791), (930, 794), (942, 803), (958, 806), (967, 815), (936, 1138), (926, 1148), (716, 1140),
        (706, 1130), (672, 1126), (665, 1117)]
RIBBON = [(684, 1124), (712, 1128), (703, 1157), (692, 1148), (676, 1156)]


def outlined(image, radius):
    """O desenho com um contorno escuro e redondo em volta, para ler pequeno em cima do creme."""
    pad = radius + 4
    big = Image.new("RGBA", (image.width + pad * 2, image.height + pad * 2))
    big.paste(image, (pad, pad), image)
    alpha = big.getchannel("A").point(lambda v: 255 if v > 110 else 0)
    edge = alpha.filter(ImageFilter.GaussianBlur(radius * 0.62)).point(lambda v: min(255, max(0, (v - 14) * 6)))
    base = Image.new("RGBA", big.size, INK + (0,))
    base.putalpha(ImageChops.lighter(edge, alpha))
    base.alpha_composite(big)
    return base.crop(base.getbbox())


def button_book():
    source = Image.open(SRC / "quarto_quadro_livro.png").convert("RGBA")
    source.putalpha(ImageChops.lighter(poly_mask(source.size, BOOK, 4), poly_mask(source.size, RIBBON)))
    piece = source.crop(source.getbbox())
    alpha = piece.getchannel("A")
    color = piece.convert("RGB")
    for kind, amount in ((ImageEnhance.Brightness, 1.16), (ImageEnhance.Color, 1.22), (ImageEnhance.Contrast, 1.08)):
        color = kind(color).enhance(amount)
    piece = Image.merge("RGBA", (*color.split(), alpha))
    piece = outlined(piece.resize((round(piece.width * 0.76), round(piece.height * 0.76)), Image.LANCZOS), 9)
    write(piece.resize((round(piece.width * 160 / piece.height), 160), Image.LANCZOS), "lado_livro")


def rounded(size, radius, fill):
    big = Image.new("RGBA", (size[0] * AA, size[1] * AA))
    ImageDraw.Draw(big).rounded_rectangle([0, 0, size[0] * AA - 1, size[1] * AA - 1], radius * AA, fill=fill)
    return big.resize(size, Image.LANCZOS)


def print_card(width, height, hole=None):
    """Foto instantânea de papel creme; `hole` = vão transparente (x, y, largura, altura)."""
    edge = 9
    image = Image.new("RGBA", (width + edge * 2, height + edge * 2))
    image.alpha_composite(rounded(image.size, 16, INK + (255,)))
    image.alpha_composite(rounded((width, height), 9, (255, 248, 230, 255)), (edge, edge))
    image.alpha_composite(rounded((width, 12), 6, (236, 208, 164, 255)), (edge, edge + height - 12))
    if hole:
        x, y, w, h = hole
        cut = Image.new("L", image.size, 0)
        ImageDraw.Draw(cut).rounded_rectangle([edge + x, edge + y, edge + x + w, edge + y + h], 5, fill=255)
        image.putalpha(ImageChops.subtract(image.getchannel("A"), cut))
        ImageDraw.Draw(image).rounded_rectangle([edge + x - 3, edge + y - 3, edge + x + w + 3, edge + y + h + 3], 7, outline=(150, 96, 52, 255), width=4)
    return image


def button_photos():
    write(print_card(150, 172).rotate(-11, Image.BICUBIC, expand=True), "lado_foto_tras")
    write(print_card(170, 196, (14, 14, 142, 136)), "lado_foto_frente")


def cleaned(path):
    """Tira os restos quase invisíveis que ficam longe do desenho."""
    image = Image.open(path).convert("RGBA")
    alpha = image.getchannel("A").point(lambda v: 0 if v < 24 else v)
    core = alpha.point(lambda v: 255 if v > 200 else 0).filter(ImageFilter.MaxFilter(9))
    image.putalpha(ImageChops.multiply(alpha, core))
    return image


def cloth(area, seed):
    """Só o paninho (com o contorno escuro) da foto de frente: enche a partir do meio até o contorno."""
    piece = cleaned(SRC / "comedouro_coberto.png").crop(area)
    red = piece.getchannel("R")
    wall = red.point(lambda v: 0 if v < 150 else 255)
    ImageDraw.floodfill(wall, seed, 128)
    inside = wall.point(lambda v: 255 if v == 128 else 0)
    dark = red.point(lambda v: 255 if v < 170 else 0)
    ring = ImageChops.multiply(inside.filter(ImageFilter.MaxFilter(15)), dark)
    mask = ImageChops.lighter(inside, ring).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    piece.putalpha(ImageChops.multiply(mask, piece.getchannel("A")))
    return piece.crop(piece.getbbox())


# Medalhões da peça diagonal (px da fonte 1536x1024): centro, raio e quanto sobem por px (a frente é inclinada).
MEDALS = {"sol": (553, 735, 88, 80), "lua": (1204, 604, 88, 80)}
SLOPE = -0.2


def symbol(kind, lit):
    """Sol ou lua no medalhão: entalhado na madeira ou aceso em dourado. Desenhado grande e reduzido."""
    side = 220
    q = 4
    image = Image.new("RGBA", (side * q, side * q), (0, 0, 0, 0))
    pen = ImageDraw.Draw(image)
    c = side * q / 2
    r = 84 * q
    if lit:
        pen.ellipse([c - r, c - r, c + r, c + r], fill=(255, 196, 66, 255), outline=(104, 50, 16, 255), width=9 * q)
        pen.arc([c - r + 13 * q, c - r + 13 * q, c + r - 13 * q, c + r - 13 * q], 200, 300, fill=(255, 236, 170, 255), width=7 * q)
        ink = (122, 58, 14, 255)
    else:
        ink = (112, 56, 24, 235)
    if kind == "sol":
        s = 27 * q
        pen.ellipse([c - s, c - s, c + s, c + s], fill=ink)
        for i in range(8):
            a = i * math.pi / 4
            for step in range(12):
                d = s * (1.42 + 0.62 * step / 11)
                w = 6.5 * q
                x, y = c + math.cos(a) * d, c + math.sin(a) * d
                pen.ellipse([x - w, y - w, x + w, y + w], fill=ink)
    else:
        s = 52 * q
        moon = Image.new("L", image.size, 0)
        cut = ImageDraw.Draw(moon)
        cut.ellipse([c - s - 4 * q, c - s, c + s - 4 * q, c + s], fill=255)
        cut.ellipse([c - s * 0.30, c - s * 1.22, c + s * 1.52, c + s * 0.60], fill=0)
        image.paste(Image.new("RGBA", image.size, ink), (0, 0), moon)
    return image.resize((side, side), Image.LANCZOS)


def on_medal(canvas, kind, lit):
    x, y, rx, ry = MEDALS[kind]
    mark = symbol(kind, lit)
    width, height = round(mark.width * rx / 84), round(mark.height * ry / 84)
    mark = mark.resize((width, height), Image.LANCZOS)
    # acompanha a inclinação da frente do comedouro
    grow = round(abs(SLOPE) * width)
    tall = Image.new("RGBA", (width, height + grow * 2), (0, 0, 0, 0))
    tall.paste(mark, (0, grow))
    tall = tall.transform(tall.size, Image.AFFINE, (1, 0, 0, -SLOPE, 1, SLOPE * width / 2), Image.BICUBIC)
    canvas.alpha_composite(tall, (round(x - width / 2), round(y - tall.height / 2)))


# Onde cada paninho cai na peça diagonal: (esquerda, topo, largura, altura) em px da fonte.
CLOTHS = {"sol": (168, 246, 604, 346), "lua": (792, 132, 574, 334)}


def feeder():
    base = cleaned(SRC / "comedouro_diagonal.png")
    on_medal(base, "sol", False)
    on_medal(base, "lua", False)
    left = cloth((150, 180, 768, 520), (310, 160))
    right = cloth((768, 180, 1386, 520), (300, 160))
    size = (1536, 1100)
    layers = {}
    ground = Image.new("RGBA", size, (0, 0, 0, 0))
    ground.alpha_composite(base)
    # Sombra no chão: acompanha o pé inclinado, mais forte perto da madeira.
    shade = Image.new("L", size, 0)
    ImageDraw.Draw(shade).polygon([(60, 640), (250, 968), (1500, 716), (1530, 640), (1420, 560), (300, 800)], fill=150)
    shade = shade.filter(ImageFilter.GaussianBlur(24))
    under = Image.merge("RGBA", [Image.new("L", size, c) for c in SHADOW] + [shade.point(lambda v: round(v * 0.62))])
    under.alpha_composite(ground)
    layers["nova_comedouro"] = under
    for kind, piece in (("sol", left), ("lua", right)):
        x, y, w, h = CLOTHS[kind]
        layer = Image.new("RGBA", size, (0, 0, 0, 0))
        layer.alpha_composite(piece.resize((w, h), Image.LANCZOS), (x, y))
        layers[f"nova_comedouro_pano_{kind}"] = layer
        lit = Image.new("RGBA", size, (0, 0, 0, 0))
        on_medal(lit, kind, True)
        layers[f"nova_comedouro_aceso_{kind}"] = lit
    box = under.getbbox()
    for layer in layers.values():
        other = layer.getbbox()
        box = (min(box[0], other[0]), min(box[1], other[1]), max(box[2], other[2]), max(box[3], other[3]))
    width = 340
    height = round((box[3] - box[1]) * width / (box[2] - box[0]))
    print("comedouro: caixa na fonte", box, "| madeira (px da saída)", [round((39 - box[0]) * width / (box[2] - box[0]), 1), round((1493 - box[0]) * width / (box[2] - box[0]), 1)])
    for name, layer in layers.items():
        write(layer.crop(box).resize((width, height), Image.LANCZOS), name)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    room()
    button_book()
    button_photos()
    feeder()
