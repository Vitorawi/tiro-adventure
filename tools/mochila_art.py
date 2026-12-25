"""Arte da Mochila nova: os cinco depósitos por dentro, as prateleiras e os itens grandes (requer Pillow).

Fontes geradas no Figma (arquivo "Tiro Adventure — Mochila", gpt-image-2.5-sunburst) em tools/art/mochila/fonte/:
  geladeira, silo, armazem, bau, mochila .png   cada depósito aberto, visto de frente, vazio
  prateleiras.png                               uma prateleira por depósito
  itens_1..3.png                                os itens que ainda eram pixel (grade 4x4, fundo branco)
Os outros itens saem de folhas que já existiam (fase1, horta, pesca).

Saída em game/assets/sprites/ui/bag/: depot_<id>.png (2x), shelf_<id>.png (2x), item_<id>.png (até 240 px) e a tabela
game/data/bag_art.json (cor de cada item na barra e quanto de cada desenho é abertura).

Uso: py -X utf8 -I tools/mochila_art.py [depositos] [prateleiras] [itens]    (sem argumento: tudo)
     ... --web <pasta>   grava também .webp para o protótipo
"""
import importlib.util
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageMath

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "tools/art/mochila/fonte"
SPR = ROOT / "game/assets/sprites"
OUT = SPR / "ui/bag"
WEB = Path(sys.argv[sys.argv.index("--web") + 1]) if "--web" in sys.argv else None
ASKED = [a for a in sys.argv[1:] if a in ("depositos", "prateleiras", "itens")] or ["depositos", "prateleiras", "itens"]

# Depósito: arquivo, abertura na fonte (x0, y0, x1, y1), trechos da largura e da altura que podem esticar sem
# deformar enfeite (rebite, cadeado, lâmpada, fivela).
DEPOTS = {
    "fridge": ("geladeira", (95, 90, 930, 1115), [(215, 395), (625, 800)], [(410, 500), (610, 730), (830, 930)]),
    "silo": ("silo", (130, 225, 887, 1095), [(150, 380), (640, 870)], [(290, 385), (490, 780)]),
    "warehouse": ("armazem", (108, 120, 916, 1135), [(170, 850)], [(180, 1030)]),
    "chest": ("bau", (100, 200, 922, 1065), [(200, 360), (665, 830)], [(310, 930)]),
    "special": ("mochila", (100, 190, 930, 1150), [(300, 430), (600, 730)], [(330, 430), (640, 780)]),
}
OPEN = (312, 430)  # abertura na tela de 360x780 (px lógicos); o motor estica no máximo uns 8% na altura
DEPOT_SCALE = 2
SHELVES = {"fridge": (15, 72, 1010, 206), "silo": (15, 222, 1010, 396), "warehouse": (15, 416, 1010, 578),
           "chest": (15, 598, 1010, 758), "special": (15, 782, 1010, 946)}
SHELF_W = 332 * 2  # o dobro do tamanho na tela, como os lugares
ITEM_PX = 240

NEW = {
    "itens_1": ["iron_band", "copper", "crystal", "brick", "fishing_line", "crate", "stool", "birdhouse", "garden_fence", "fabric",
                "treat_box", "accessory_set", "hardwood", "braided_toy", "picnic_pack", "lambari_crunch"],
    "itens_2": ["old_horseshoe", "hen_feather", "grandma_button", "old_coin", "lost_ball", "milk_tooth", "bone_keychain", "shiny_pebble",
                "dog_tag", "marble", "old_ticket", "silver_spoon", "pocket_watch", "pinecone", "creek_shell", "owl_feather"],
    "itens_3": ["fossil", "map_piece", "stick", "ribbon", "wildflower", "color_button", "yarn", "smooth_pebble", "river_shell", "wild_mint",
                "bird_feather", "golden_leaf", "moon_pebble", "stick_chew", "lantern", "herb_fish"],
}
HOLES = {"iron_band", "bone_keychain", "dog_tag", "stool", "picnic_pack", "lantern", "garden_fence", "pocket_watch", "ribbon", "wildflower"}
FASE1 = {
    "folha_1": ["", "", "", "", "", "", "", "", "", "", "courage_medal", "soft_brush", "", "", "", ""],
    "folha_2": ["", "", "basic_brush", "squeaky_ball", "", "", "", "first_leash"] + [""] * 8,
    "folha_3": ["egg", "milk", "", "", "", "", "", "fish_mash", "fish_stew", "golden_stew", "chew_ring", "herb_shampoo", "wood", "stone", "fiber", "plank"],
    "folha_4": ["stove_gift", "@fridge", "", "", "", "", "@silo", "@chest", "@warehouse", "", "", "bolt", "", "", "@special", ""],
    "folha_6": ["", "potato", "apple", "zucchini", "oat", "rice", "banana", "watermelon", "flour"] + [""] * 7,
}


def tool(name: str):
    spec = importlib.util.spec_from_file_location(name, ROOT / f"tools/{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def punch(piece: Image.Image) -> Image.Image:
    """Abre os furos brancos de dentro da peça (argola, vão da cerca, alça)."""
    solid = Image.new("RGB", piece.size, (0, 0, 0))
    solid.paste(piece, (0, 0), piece.getchannel("A"))
    r, g, b = ImageChops.invert(solid).split()
    dist = ImageChops.lighter(ImageChops.lighter(r, g), b).point(lambda v: min(v, 254))
    px = dist.load()
    for y in range(0, dist.height, 3):
        for x in range(0, dist.width - 6, 3):
            if px[x, y] <= 5 and px[x + 3, y] <= 5 and px[x + 6, y] <= 5:
                ImageDraw.floodfill(dist, (x, y), 255, thresh=26)
    hole = dist.point(lambda v: 255 if v == 255 else 0)
    result = piece.copy()
    result.putalpha(ImageChops.subtract(piece.getchannel("A"), hole))
    return result


def cut(image: Image.Image, limit: int = 30) -> tuple:
    """Fundo branco vira transparente a partir da borda."""
    pad, floor = 6, 7
    canvas = Image.new("RGB", (image.width + pad * 2, image.height + pad * 2), (255, 255, 255))
    canvas.paste(image.convert("RGB"), (pad, pad))
    r, g, b = ImageChops.invert(canvas).split()
    dist = ImageChops.lighter(ImageChops.lighter(r, g), b)
    flood = dist.point(lambda v: min(v, 254))
    ImageDraw.floodfill(flood, (0, 0), 255, thresh=limit)
    outside = flood.point(lambda v: 255 if v == 255 else 0)
    ramp = dist.point(lambda v: max(0, min(255, int((v - floor) * 255 / max(limit - floor, 1)))))
    alpha = Image.composite(ramp, Image.new("L", canvas.size, 255), outside)
    channels = []
    for channel in canvas.split():
        fixed = ImageMath.lambda_eval(lambda e: e["convert"](255 - (255 - e["c"]) * 255 / e["max"](e["a"], 1), "L"), c=channel, a=alpha)
        channels.append(Image.composite(fixed, channel, outside))
    piece = Image.merge("RGBA", (*channels, alpha))
    box = alpha.point(lambda v: 255 if v > 10 else 0).getbbox()
    return piece.crop(box), (box[0] - pad, box[1] - pad)


def stretch(image: Image.Image, zones: list, scale: float, target: float, horizontal: bool, a: float, b: float) -> tuple:
    """Redimensiona um eixo: `scale` em tudo, e só as `zones` crescem até o trecho a..b medir `target`."""
    soft = sum(z1 - z0 for z0, z1 in zones)
    extra = (target - (b - a - soft) * scale) / soft
    length = image.width if horizontal else image.height
    marks = [0.0]
    for z in zones:
        marks += list(z)
    marks.append(float(length))
    parts, at, out = [], 0.0, {}
    for i in range(len(marks) - 1):
        m0, m1 = marks[i], marks[i + 1]
        factor = extra if any(abs(z[0] - m0) < 0.5 and abs(z[1] - m1) < 0.5 for z in zones) else scale
        parts.append((m0, m1, round(at), round(at + (m1 - m0) * factor)))
        out[m0] = (at, factor)
        at += (m1 - m0) * factor
    size = (round(at), image.height) if horizontal else (image.width, round(at))
    result = Image.new("RGBA", size, (0, 0, 0, 0))
    for m0, m1, t0, t1 in parts:
        if t1 <= t0:
            continue
        # um pouquinho de folga de cada lado para a emenda não aparecer
        box = (m0, 0, m1, image.height) if horizontal else (0, m0, image.width, m1)
        want = (t1 - t0, image.height) if horizontal else (image.width, t1 - t0)
        result.paste(image.resize(want, Image.LANCZOS, box=box), (t0, 0) if horizontal else (0, t0))

    def place(v: float) -> float:
        for m0, m1, _, _ in parts:
            if m0 <= v <= m1:
                return out[m0][0] + (v - m0) * out[m0][1]
        return at
    return result, place(a), place(b)


def save(image: Image.Image, name: str, quality: int = 86) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    image.save(OUT / f"{name}.png", optimize=True)
    if WEB:
        WEB.mkdir(parents=True, exist_ok=True)
        image.save(WEB / f"{name}.webp", quality=quality, method=5)


def depots(table: dict) -> None:
    for name, (file, (x0, y0, x1, y1), wide, tall) in DEPOTS.items():
        art, (ox, oy) = cut(Image.open(SRC / f"{file}.png"), 40)
        zones_x = [(a - ox, b - ox) for a, b in wide]
        zones_y = [(a - oy, b - oy) for a, b in tall]
        scale = 0.36 * DEPOT_SCALE
        art, ax, bx = stretch(art, zones_x, scale, OPEN[0] * DEPOT_SCALE, True, x0 - ox, x1 - ox)
        art, ay, by = stretch(art, zones_y, scale, OPEN[1] * DEPOT_SCALE, False, y0 - oy, y1 - oy)
        s = float(DEPOT_SCALE)
        table["depots"][name] = {"size": [round(art.width / s, 1), round(art.height / s, 1)], "open": [round(ax / s, 1), round(ay / s, 1), round(bx / s, 1), round(by / s, 1)]}
        save(art, "depot_" + name, 80)
        print(name, art.size, table["depots"][name])


def shelves(table: dict) -> None:
    sheet = Image.open(SRC / "prateleiras.png")
    for name, box in SHELVES.items():
        art, _ = cut(sheet.crop(box), 40)
        art = art.resize((SHELF_W, round(art.height * SHELF_W / art.width)), Image.LANCZOS)
        table["shelves"][name] = [round(art.width / 3, 1), round(art.height / 3, 1)]
        save(art, "shelf_" + name)
        print("prateleira", name, art.size)


def main_color(image: Image.Image) -> str:
    """Cor viva que mais aparece (sem o contorno escuro nem o brilho branco): a fatia do item na barra."""
    small = image.convert("RGBA").resize((48, 48), Image.LANCZOS)
    votes: dict = {}
    for r, g, b, a in small.get_flattened_data():
        top, low = max(r, g, b), min(r, g, b)
        if a < 200 or top < 95:
            continue
        key = (r // 32, g // 32, b // 32)
        weight = 1.0 + (top - low) / 60.0
        old = votes.setdefault(key, [0.0, 0.0, 0.0, 0.0])
        old[0] += weight
        old[1] += r * weight
        old[2] += g * weight
        old[3] += b * weight
    if not votes:
        return "#c9a06a"
    n, r, g, b = max(votes.values(), key=lambda v: v[0])
    return "#%02x%02x%02x" % (int(r / n), int(g / n), int(b / n))


def item(name: str, image: Image.Image, table: dict) -> None:
    image = image.convert("RGBA")
    box = image.getchannel("A").point(lambda v: 255 if v > 16 else 0).getbbox()
    image = image.crop(box)
    k = min(1.0, ITEM_PX / max(image.size))
    if k < 1.0:
        image = image.resize((round(image.width * k), round(image.height * k)), Image.LANCZOS)
    save(image, "item_" + name)
    table["items"][name] = {"size": list(image.size), "color": main_color(image)}


def items(table: dict) -> None:
    fase1 = tool("fase1_art")
    for file, names in NEW.items():
        sheet = Image.open(SRC / f"{file}.png")
        clean, (x, y) = cut(sheet, 26)
        whole = Image.new("RGBA", sheet.size, (0, 0, 0, 0))
        whole.paste(clean, (x, y))
        for name, piece in zip(names, fase1.pieces_by_cell(whole)):
            item(name, punch(piece) if name in HOLES else piece, table)
    for file, names in FASE1.items():
        pieces = fase1.pieces_by_cell(Image.open(ROOT / f"tools/art/fase1/fonte/{file}.png").convert("RGBA"))
        for name, piece in zip(names, pieces):
            if name.startswith("@"):  # o depósito em pé, para a faixa e o cartão
                k = 200 / max(piece.size)
                save(piece.resize((round(piece.width * k), round(piece.height * k)), Image.LANCZOS), "icon_" + name[1:])
            elif name:
                item(name, piece, table)
    for path in sorted((SPR / "ui/horta").glob("v_*.png")):
        item(path.stem[2:], Image.open(path), table)
    for name in ("bait_worm", "bait_dough", "bait_lure", "golden_worm"):
        item(name, Image.open(SPR / f"ui/lake/{name}.png"), table)
    items_json = json.loads((ROOT / "game/data/items.json").read_text(encoding="utf8"))
    for name in items_json:  # o que já é ilustrado e grande o bastante: só a cor
        if name in table["items"]:
            continue
        lake = SPR / f"ui/lake/{name}.png"
        if name.startswith("fish_") and lake.is_file():
            item(name, Image.open(lake), table)
            continue
        for path in (SPR / f"ui/home/food_{name}.png", ROOT / str(items_json[name].get("icon", "")).replace("res://", "game/")):
            if path.is_file():
                art = Image.open(path).convert("RGBA")
                box = art.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox() or (0, 0, *art.size)
                table["items"][name] = {"color": main_color(art), "trim": [box[0], box[1], box[2] - box[0], box[3] - box[1]]}
                break
    print(len(table["items"]), "itens")


def main() -> None:
    path = ROOT / "game/data/bag_art.json"
    table = json.loads(path.read_text(encoding="utf8")) if path.is_file() else {"depots": {}, "shelves": {}, "items": {}}
    if "depositos" in ASKED:
        depots(table)
    if "prateleiras" in ASKED:
        shelves(table)
    if "itens" in ASKED:
        items(table)
    path.write_text(json.dumps(table, ensure_ascii=False, indent=1) + "\n", encoding="utf8", newline="\n")


main()
