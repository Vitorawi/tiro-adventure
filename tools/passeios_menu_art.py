"""Cenas do menu de passeios (`ui/walks/scene_<rota>.webp`): cada caminho vira um rolo horizontal sem emenda,
mais a versão pequena do cartão (`card_<rota>.webp`, metade do tamanho e também sem emenda).
Volta na praça e Rua das Flores usam o cenário da corrida (`ui/leash/course/`): o céu vira a cena, e o fundo do meio
(`mid_<rota>.webp`) e o chão (`floor_<rota>.webp`) são camadas soltas, que passam em velocidades diferentes.

Uso: python3 tools/passeios_menu_art.py   (depois: Godot --import e tools/web_lossy_imports.py)
Também grava as patinhas dos níveis (`level_0..4.png`: bronze, prata, ouro, coroa e a que falta) e a caixa (`box.webp`).
Fontes: tools/art/passeios_menu/fonte/ (Scenario) e tools/art/praca_e_mata/fonte/P7_*_far.jpg.
"""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from praca_mata_art import seamless

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game/assets/sprites/ui/walks"
NEW = ROOT / "tools/art/passeios_menu/fonte"
OLD = ROOT / "tools/art/praca_e_mata/fonte"
SIZE = (1200, 440)
THUMB = (600, 220)
COURSE = ROOT / "game/assets/sprites/ui/leash/course"
MID_TALL = 262    # altura do fundo do meio, nos pontos da cena
FLOOR_ZOOM = 0.66
PAW = 132         # largura das patinhas dos níveis
BOX = (352, 530)  # tamanho da caixa no jogo (gravada com o dobro)

# rota: (arquivo, topo do recorte, altura do recorte). O caminho por onde eles andam fica no pé do recorte.
SCENES = {
    "forest_trail": (OLD / "P7_bosque_far.jpg", 180, 540),
    "sunset_walk": (OLD / "P7_porsol_far.jpg", 180, 540),
    "park_lookout": (OLD / "P7_mirante_far.jpg", 180, 540),
    "village_fair": (NEW / "feirinha.jpg", 130, 540),
    "creek_walk": (NEW / "prado.jpg", 115, 540),
    "bird_clearing": (NEW / "clareira.jpg", 130, 540),
    "hill_view": (NEW / "morro.jpg", 180, 540),
}

# rota da corrida: (pasta do cenário, topo do recorte do céu)
LAYERED = {"park_loop": (COURSE, 385), "flower_street": (COURSE / "flores", 330)}


def save(image: Image.Image, name: str) -> None:
    image.save(OUT / f"{name}.webp", quality=86, method=6)


def layers(route: str, folder: Path, top: int) -> Image.Image:
    """Grava o fundo do meio e o chão da corrida e devolve o céu no tamanho da cena."""
    mid = Image.open(folder / "mid.webp").convert("RGBA")
    mid = mid.crop((0, 3, mid.width, mid.height - 2))
    save(mid.resize((round(mid.width * MID_TALL / mid.height), MID_TALL), Image.LANCZOS), f"mid_{route}")
    floor = Image.open(folder / "ground_mid.png").convert("RGBA")
    save(floor.resize((round(floor.width * FLOOR_ZOOM), round(floor.height * FLOOR_ZOOM)), Image.LANCZOS), f"floor_{route}")
    sky = Image.open(folder / "sky.webp").convert("RGB")
    return sky.crop((0, top, sky.width, top + round(sky.width * SIZE[1] / SIZE[0]))).resize(SIZE, Image.LANCZOS)


def paws() -> None:
    """Patinhas dos níveis: todas com a mesma largura e o pé na base; a do nível 10 é mais alta por causa da coroa."""
    sheet = Image.open(NEW / "niveis.png").convert("RGBA")
    wide, tall = sheet.width // 3, sheet.height // 2 - 45  # a coroa passa do meio da folha
    for name, (col, row) in {0: (0, 0), 1: (1, 0), 2: (2, 0), 3: (1, 1), 4: (0, 1)}.items():
        cell = sheet.crop((col * wide, row * tall, (col + 1) * wide, sheet.height if row else tall))
        solid = cell.getchannel("A").point(lambda a: 255 if a > 40 else 0)
        ImageDraw.floodfill(solid, (wide // 2, tall * 7 // 10), 128)  # só a patinha: os brilhos soltos ficam de fora
        keep = solid.point(lambda a: 255 if a == 128 else 0).filter(ImageFilter.MaxFilter(5))
        cell.putalpha(ImageChops.multiply(cell.getchannel("A"), keep))
        cell = cell.crop(cell.getbbox())
        cell.resize((PAW, round(cell.height * PAW / cell.width)), Image.LANCZOS).save(OUT / f"level_{name}.png")


def rounded(size: tuple[int, int], inset: float, radius: float) -> Image.Image:
    """Máscara de cantos redondos, desenhada 4 vezes maior para a beira sair lisa."""
    big = Image.new("L", (size[0] * 4, size[1] * 4))
    ImageDraw.Draw(big).rounded_rectangle((inset * 4, inset * 4, (size[0] - inset) * 4 - 1, (size[1] - inset) * 4 - 1), radius * 4, 255)
    return big.resize(size, Image.LANCZOS)


def box() -> None:
    """A caixa do menu: a madeira da caixa de sementes, sem esticar, numa moldura gordinha e bem redonda."""
    size = (BOX[0] * 2, BOX[1] * 2)
    seeds = Image.open(ROOT / "game/assets/sprites/ui/horta/box2.png").convert("RGB")
    tall = 152
    planks = [seeds.crop((80, top, 976, top + 226)).resize((size[0], tall), Image.LANCZOS) for top in (52, 284, 536)]
    wood = Image.new("RGB", size)
    seam = ImageDraw.Draw(wood)
    for i in range(size[1] // tall + 1):
        wood.paste(planks[i % 3], (0, i * tall))
        seam.rectangle((0, i * tall - 3, size[0], i * tall), (112, 58, 30))
        seam.rectangle((0, i * tall + 1, size[0], i * tall + 2), (196, 128, 82))
    result = Image.new("RGBA", size)

    def fill(paint, inset: float, radius: float) -> None:
        layer = paint if isinstance(paint, Image.Image) else Image.new("RGB", size, paint)
        piece = layer.convert("RGBA")
        piece.putalpha(rounded(size, inset, radius))
        result.alpha_composite(piece)

    rim = Image.new("RGB", (1, size[1]))
    for y in range(size[1]):
        t = y / size[1]
        rim.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip((176, 92, 50), (122, 54, 26))))
    fill((70, 26, 10), 0, 92)
    fill((214, 138, 84), 4, 88)                       # fio de luz da beira
    fill(rim.resize(size), 7, 85)
    fill((70, 26, 10), 20, 72)
    hole = rounded(size, 23, 69)
    soft = ImageChops.multiply(hole, hole.filter(ImageFilter.GaussianBlur(16)).point(lambda a: max(0, a * 2 - 255)))
    fill((112, 60, 32), 23, 69)
    wood.putalpha(soft)
    result.alpha_composite(wood)
    save(result, "box")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    paws()
    box()
    for route, (folder, top) in LAYERED.items():
        image = layers(route, folder, top)
        save(image, f"scene_{route}")
        save(image.resize(THUMB, Image.LANCZOS), f"card_{route}")
    for route, (source, top, height) in SCENES.items():
        image = seamless(Image.open(source).convert("RGB"))
        image = image.crop((0, top, image.width, top + height)).resize(SIZE, Image.LANCZOS)
        save(image, f"scene_{route}")
        save(image.resize(THUMB, Image.LANCZOS), f"card_{route}")  # abrir o menu não carrega as nove cenas inteiras


if __name__ == "__main__":
    main()
