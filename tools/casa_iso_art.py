#!/usr/bin/env python3
"""Casa isométrica nova: recorta as folhas do Scenario e grava o cenário, os móveis e os enfeites.

Uso (na raiz do repositório):
    py -X utf8 tools/casa_iso_art.py            # grava em game/assets/sprites/areas/house/casa/

Fontes em tools/art/casa_iso/fonte/ (README lá). Medidas em "unidades" da sala; tudo sai em 2 px por
unidade (no jogo: "scale": 0.5). Coordenada do house.json = unidade contada do canto do fundo + (500, 300).
Depois de rodar: --import do Godot e a pasta em ART de tools/web_lossy_imports.py.
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageStat

from build_house import FEET, MARGIN

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools/art/casa_iso/fonte"
OUT = ROOT / "game/assets/sprites/areas/house/casa"
PX = 2  # pixels por unidade
WALL = 0.577  # inclinação das paredes da pintura (30 graus)
FLAT = 0.866  # largura de um desenho de frente quando vai para a parede
SHADOW = (58, 26, 10, 255)

# nome: (folha, célula em pixels da folha, altura em unidades, parede)
#   parede "" = objeto do chão; "left" sobe para a direita; "right" desce para a direita.
MOVEIS = "moveis_1.png"
ENFEITES = "enfeites_1.png"
PIECES: dict[str, tuple[str, tuple[int, int, int, int], float, str]] = {
    "fridge": (MOVEIS, (60, 20, 440, 620), 163, ""),
    "stove": (MOVEIS, (530, 20, 960, 580), 112, ""),
    "stove_on": (MOVEIS, (1030, 20, 1470, 580), 112, ""),
    "sofa": (MOVEIS, (1490, 60, 2048, 600), 141, ""),
    "dog_bed": (MOVEIS, (20, 640, 500, 1000), 70, ""),
    "chest": (MOVEIS, (540, 600, 990, 1040), 83, ""),
    "bowl": (MOVEIS, (1600, 700, 1980, 1000), 36, ""),
    "blender": (MOVEIS, (120, 1030, 400, 1480), 57, ""),
    "blender_on": (MOVEIS, (600, 1030, 900, 1490), 57, ""),
    "arrival_box": (ENFEITES, (30, 60, 500, 490), 68, ""),
    "laundry_basket": (ENFEITES, (540, 60, 980, 480), 58, ""),
    "toy_basket": (ENFEITES, (1060, 60, 1480, 470), 54, ""),
    "paw_rug": (ENFEITES, (1530, 110, 2040, 450), 60, ""),
    "named_bowl": (ENFEITES, (60, 620, 430, 900), 36, ""),
    "bed_soft": (ENFEITES, (480, 570, 1000, 960), 74, ""),
    "bed_luxe": (ENFEITES, (1050, 550, 1540, 950), 88, ""),
    "old_camera": (ENFEITES, (1560, 600, 1990, 940), 22, ""),
    "doormat": (ENFEITES, (1500, 1550, 2040, 1910), 62, ""),
    "height_chart": (ENFEITES, (180, 980, 330, 1430), 100, "left"),
    "memory_shelf": (ENFEITES, (480, 1130, 1000, 1350), 29, "right"),
    "photo_wall": (ENFEITES, (1000, 1080, 1540, 1360), 50, "right"),
    "gold_frame": (ENFEITES, (1590, 1040, 1980, 1420), 44, "right"),
    "big_portrait": (ENFEITES, (50, 1440, 450, 1970), 82, "right"),
    "star_garland": (ENFEITES, (480, 1560, 1050, 1810), 40, "left"),
}
# Virados para o outro lado: na sala, os dois olham para o tapete.
FLIPPED = ("sofa", "chest")
# Outro estado do mesmo móvel: sai na mesma escala e no mesmo lugar do principal (troca sem pular).
STATES = {"stove_on": "stove", "blender_on": "blender"}


def cut(sheet: Image.Image, cell: tuple[int, int, int, int]) -> Image.Image:
    """Recorta o maior desenho da célula (ignora poeira fraca e pedaços de vizinhos na beira)."""
    piece = sheet.crop(cell)
    alpha = piece.getchannel("A")
    box = alpha.point(lambda v: 255 if v > 24 else 0).getbbox()
    assert box, cell
    margin = 6
    box = (max(0, box[0] - margin), max(0, box[1] - margin), min(piece.width, box[2] + margin), min(piece.height, box[3] + margin))
    return piece.crop(box)


def scaled(piece: Image.Image, height_units: float) -> Image.Image:
    alpha = piece.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
    factor = height_units * PX / (alpha[3] - alpha[1])
    size = (max(1, round(piece.width * factor)), max(1, round(piece.height * factor)))
    return piece.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


def on_wall(piece: Image.Image, wall: str) -> Image.Image:
    """Desenho de frente deitado na parede: estreita e inclina as linhas horizontais."""
    slope = WALL if wall == "right" else -WALL
    width = max(1, round(piece.width * FLAT))
    flat = piece.convert("RGBa").resize((width, piece.height), Image.LANCZOS)
    rise = int(round(abs(slope) * width))
    offset = 0 if slope > 0 else -rise
    # saída (x, y) lê a entrada (x, y - slope*x - deslocamento)
    out = flat.transform((width, piece.height + rise), Image.AFFINE, (1, 0, 0, -slope, 1, offset), Image.BICUBIC)
    return out.convert("RGBA")


def short_shelf(piece: Image.Image) -> Image.Image:
    """Prateleira com mãos-francesas mais curtas: sobra parede para as fotos."""
    plank = round(piece.height * 0.42)
    legs = piece.crop((0, plank, piece.width, piece.height)).convert("RGBa").resize((piece.width, round((piece.height - plank) * 0.45)), Image.LANCZOS).convert("RGBA")
    out = Image.new("RGBA", (piece.width, plank + legs.height))
    out.paste(piece.crop((0, 0, piece.width, plank)), (0, 0))
    out.paste(legs, (0, plank))
    return out


def twice(piece: Image.Image) -> Image.Image:
    """Dois varais emendados no mesmo prego."""
    overlap = round(piece.width * 0.03)
    out = Image.new("RGBA", (piece.width * 2 - overlap, piece.height))
    out.alpha_composite(piece, (0, 0))
    out.alpha_composite(piece, (piece.width - overlap, 0))
    return out


def same_place(state: Image.Image, base: Image.Image) -> Image.Image:
    """Encaixa outro estado sobre o principal procurando o deslocamento de menor diferença na metade de baixo."""
    small_base = base.crop((0, base.height // 2, base.width, base.height))
    best = (1e18, 0, 0)
    for dy in range(-8, 9):
        for dx in range(-10, 11):
            shifted = Image.new("RGBA", base.size)
            shifted.paste(state, (dx, base.height - state.height + dy))
            part = shifted.crop((0, base.height // 2, base.width, base.height))
            diff = ImageChops.difference(part.convert("RGBa").resize((part.width // 2, part.height // 2)), small_base.convert("RGBa").resize((part.width // 2, part.height // 2)))
            score = sum(ImageStat.Stat(diff).sum)
            best = min(best, (score, dx, dy))
    _, dx, dy = best
    top = max(0, state.height - base.height - dy)
    left, right = max(0, -dx), max(0, state.width + dx - base.width)
    side = max(left, right)  # cresce igual dos dois lados: o meio da base continua no lugar
    out = Image.new("RGBA", (base.width + side * 2, base.height + top))
    out.alpha_composite(state, (side + dx, top + base.height - state.height + dy))
    return out


def grounded(piece: Image.Image, feet: list[tuple[float, float]]) -> Image.Image:
    """Sombra suave no chão, assada no desenho: o contorno dos pés escurece embaixo e escorre para a direita."""
    m = round(MARGIN * PX)
    size = (piece.width + 2 * m, piece.height + m)
    base = (size[0] / 2, piece.height)
    shade = Image.new("L", size)
    for grow, dx, dy, blur, power in ((1.06, 5.0, 2.5, 6.0, 78), (1.0, 1.0, 0.6, 2.2, 70)):
        cx = sum(x for x, _ in feet) / len(feet)
        cy = sum(y for _, y in feet) / len(feet)
        layer = Image.new("L", size)
        ImageDraw.Draw(layer).polygon([(base[0] + (cx + (x - cx) * grow + dx) * PX, base[1] + (cy + (y - cy) * grow + dy) * PX) for x, y in feet], fill=power)
        shade = ImageChops.lighter(shade, layer.filter(ImageFilter.GaussianBlur(blur)))
    out = Image.new("RGBA", size, SHADOW)
    out.putalpha(shade)
    out.alpha_composite(piece, (m, 0))
    return out


def hung(piece: Image.Image) -> Image.Image:
    """Sombrinha do que está pendurado: solta o desenho da parede sem mudar o tamanho."""
    alpha = piece.getchannel("A")
    moved = Image.new("L", piece.size)
    moved.paste(alpha, (3, 4))
    out = Image.new("RGBA", piece.size, SHADOW)
    out.putalpha(moved.filter(ImageFilter.GaussianBlur(2.2)).point(lambda v: v * 80 // 255))
    out.alpha_composite(piece)
    return out


def stick_chew() -> Image.Image:
    """Mordedor de graveto da prateleira: três gravetos do jogo amarrados com corda."""
    stick = Image.open(ROOT / "game/assets/sprites/ui/yard/ball/stick.png").convert("RGBA")
    canvas = Image.new("RGBA", (260, 260), (0, 0, 0, 0))
    for length, angle, dx in ((150, 62, 0), (150, -58, 0), (214, 8, 0)):
        piece = stick.resize((stick.width + 6, length), Image.LANCZOS).rotate(angle, Image.BICUBIC, expand=True)
        canvas.alpha_composite(piece, (130 + dx - piece.width // 2, 130 - piece.height // 2))
    rope = Image.new("RGBA", (74 * 4, 58 * 4), (0, 0, 0, 0))
    pen = ImageDraw.Draw(rope)
    for i, color in enumerate(("#f3e3bd", "#e9d3a2", "#f3e3bd")):
        y = 8 + i * 72
        pen.rounded_rectangle((8, y, 74 * 4 - 8, y + 74), 36, color, "#7a4a22", 11)
        for k in range(1, 5):
            pen.line((k * 56 + 14, y + 12, k * 56 - 10, y + 62), "#c9a466", 8)
    rope = rope.resize((74, 58), Image.LANCZOS).rotate(8, Image.BICUBIC, expand=True)
    canvas.alpha_composite(rope, (130 - rope.width // 2, 130 - rope.height // 2))
    piece = canvas.crop(canvas.getbbox())
    return piece.resize((round(piece.width * 80 / piece.height), 80), Image.LANCZOS)


def build() -> dict[str, Image.Image]:
    sheets = {name: Image.open(SRC / name).convert("RGBA") for name in (MOVEIS, ENFEITES)}
    result: dict[str, Image.Image] = {}
    for name, (sheet, cell, height, wall) in PIECES.items():
        piece = cut(sheets[sheet], cell)
        if name in FLIPPED:
            piece = piece.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        if name == "memory_shelf":
            piece = short_shelf(piece)
        elif name == "star_garland":
            piece = twice(piece)
        if name in STATES:
            height = PIECES[STATES[name]][2]
        piece = scaled(piece, height)
        result[name] = on_wall(piece, wall) if wall else piece
        if wall:
            result[name] = hung(result[name])
    for name, base in STATES.items():
        result[name] = same_place(result[name], result[base])
    for name in result:
        feet = FEET.get(STATES.get(name, "bowl" if name == "named_bowl" else name))
        if feet:
            result[name] = grounded(result[name], feet)
    result["stick_chew"] = stick_chew()
    return result


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    pieces = build()
    for name, image in pieces.items():
        image.save(OUT / f"{name}.png", optimize=True)
        print(f"{name:16s} {image.width / PX:6.1f} x {image.height / PX:6.1f} un")
    room = Image.open(SRC / "casa_grande_2.png").convert("RGB")
    room.save(OUT / "room.webp", quality=92, method=6)
    print("room", room.size, (OUT / "room.webp").stat().st_size // 1024, "KiB")


if __name__ == "__main__":
    main()
