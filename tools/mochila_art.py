"""Arte da Mochila nova: os cinco depósitos por dentro, as prateleiras e os itens grandes (requer Pillow).

Fontes geradas no Figma (arquivo "Tiro Adventure — Mochila", gpt-image-2.5-sunburst) em tools/art/mochila/fonte/:
  geladeira, silo, armazem, bau, mochila .png   cada depósito aberto, visto de frente, vazio
  prateleiras.png                               uma prateleira por depósito
  itens_1..3.png                                os itens que ainda eram pixel (grade 4x4, fundo branco): os originais
  alta_*.webp                                   todos os itens em alta, já recortados (é daqui que eles saem)

Saída em game/assets/sprites/ui/bag/: depot_<id>.png (2x), shelf_<id>.png (2x), item_<id>.png (até 320 px) e a tabela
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
ITEM_PX = 320  # o destaque da Mochila tem uns 350 px de verdade no iPhone

# Itens em alta: folhas de quadradinhos de 400 px, na ordem dos nomes (colunas, nomes). Vieram dos recortes antigos (itens_1..3,
# fase1, horta, pesca, comidas), ampliados 4x no Scenario (recraft-crisp-upscale) porque estouravam na tela do celular.
CELL = 400
HIGH = {
    "alta_comidas": (5, ["dog_food", "carrot_snack", "bed_gift", "vegetable_soup", "apple_biscuit", "cheese", "strawberry_pop", "strawberry_juice",
      "sweet_potato_chips", "mint_snack", "blueberry_treat", "frozen_carrot", "puppy_mash", "corn_crunch", "growth_kibble",
      "egg_scramble", "cheese_bites", "milk_porridge", "birthday_cake"]),
    "alta_coisas_1": (7, ["bolt", "iron_band", "carrot", "pumpkin", "potato", "stove_gift", "wood", "stone", "copper", "crystal", "plank", "brick",
      "fishing_line", "crate", "stool", "birdhouse", "garden_fence", "fiber", "fabric", "apple", "herbs", "treat_box", "accessory_set",
      "wheat", "corn", "egg", "milk", "flour", "hardwood", "strawberry", "blueberry", "sweet_potato", "old_horseshoe", "hen_feather",
      "grandma_button", "old_coin", "lost_ball", "milk_tooth", "bone_keychain", "shiny_pebble", "dog_tag", "marble", "old_ticket"]),
    "alta_coisas_2": (7, ["silver_spoon", "pocket_watch", "pinecone", "creek_shell", "owl_feather", "fossil", "stick", "ribbon", "wildflower", "color_button",
      "yarn", "smooth_pebble", "river_shell", "wild_mint", "bird_feather", "golden_leaf", "moon_pebble", "braided_toy", "picnic_pack",
      "fish_mash", "fish_stew", "lambari_crunch", "squeaky_ball", "herb_shampoo", "chew_ring", "stick_chew", "soft_brush",
      "courage_medal", "basic_brush", "golden_worm", "golden_stew", "bait_worm", "bait_dough", "bait_lure", "herb_fish", "zucchini",
      "oat", "rice", "banana", "watermelon", "lantern", "first_leash"]),
}
# Desenhos que outras telas novas já tinham, tirados das folhas delas: os do Caderno (tools/caderno_art.py) e dois da banca
# (tools/banca_art.py: folha e lugar na grade de 4x4).
NOTEBOOK = ["map_piece_1", "map_piece_2", "map_piece_3", "map_piece_4", "carrot_seed", "week_bed_cloth", "week_lunchbox"]
STALL = {"pumpkin_seed": ("itens_3", 14), "puppy_shampoo": ("itens_4", 4)}
DEPOT_ICONS = {1: "fridge", 6: "silo", 7: "chest", 8: "warehouse", 14: "special"}  # lugar de cada depósito em pé na folha_4 da fase1


def tool(name: str):
    spec = importlib.util.spec_from_file_location(name, ROOT / f"tools/{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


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


def solid(image: Image.Image) -> Image.Image:
    """Sem a sombra do chão: na prateleira quem faz a sombra é a tela."""
    image = image.convert("RGBA")
    image.putalpha(image.getchannel("A").point(lambda v: max(0, min(255, (v - 150) * 5 // 2))))
    return image


def items(table: dict) -> None:
    table["items"] = {}
    table.pop("same", None)
    pieces = tool("fase1_art").pieces_by_cell(Image.open(ROOT / "tools/art/fase1/fonte/folha_4.png").convert("RGBA"))
    for at, name in DEPOT_ICONS.items():  # o depósito em pé, para a faixa e o cartão
        k = 200 / max(pieces[at].size)
        save(pieces[at].resize((round(pieces[at].width * k), round(pieces[at].height * k)), Image.LANCZOS), "icon_" + name)
    for file, (columns, names) in HIGH.items():
        sheet = Image.open(SRC / f"{file}.webp").convert("RGBA")
        for at, name in enumerate(names):
            x, y = at % columns * CELL, at // columns * CELL
            item(name, sheet.crop((x, y, x + CELL, y + CELL)), table)
    house = tool("casa_iso_art")
    sheet, cell = house.PIECES["dog_bed"][:2]
    item("bed_gift", solid(house.cut(Image.open(house.SRC / sheet), cell)), table)  # a caminha da Casa
    notebook, stall = tool("caderno_art"), tool("banca_art")
    cells = notebook.pedacos("faltavam.webp", 4, 4)
    for at, name in enumerate(NOTEBOOK):
        item(name, cells[(at % 4, at // 4)], table)
    for name, (sheet, at) in STALL.items():
        x, y = at % 4 * 256, at // 4 * 256
        near = (max(0, x - 8), max(0, y - 8), min(1024, x + 264), min(1024, y + 264))  # o desenho passa um pouco da casa dele
        art = stall.sem_branco(stall.abre(sheet, "RGB"), stall.VAOS[sheet]) if sheet in stall.VAOS else stall.limpa(stall.abre(sheet))
        item(name, stall.maior(art.crop(near)), table)
    items_json = json.loads((ROOT / "game/data/items.json").read_text(encoding="utf8"))
    for name in items_json:
        lake = SPR / f"ui/lake/{name}.png"
        if name in table["items"]:
            continue
        if name.startswith("fish_") and lake.is_file():  # cópia: a arte da lagoa só chega ao celular quando a pessoa pesca
            item(name, Image.open(lake), table)
        else:  # montado por peças (DishArt): só a cor
            for path in (SPR / f"ui/home/food_{name}.png", ROOT / str(items_json[name].get("icon", "")).replace("res://", "game/")):
                if path.is_file():
                    table["items"][name] = {"color": main_color(Image.open(path))}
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
