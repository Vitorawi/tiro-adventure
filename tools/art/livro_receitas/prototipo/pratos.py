"""Os pratos do protótipo e o desenho deles por peças: a mesma conta de game/scripts/ui/dish_art.gd, guardando também
onde cada ingrediente cai (a máscara), para o pincel pintar um ingrediente de cada vez."""
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[4]
DISH = ROOT / "game/assets/sprites/ui/home/dish"
DATA = json.loads((ROOT / "game/data/dish_art.json").read_text())
ORDER = list(json.loads((ROOT / "game/data/dishes.json").read_text())["ingredients"])

# id: tipo, nome, ingredientes, estrelas de quem já conhece (0 = a lápis)
CATALOG = """
papinha_cenoura_batata|papinha|Papinha de cenoura e batata|cenoura batata|3
papinha_batata_ovo|papinha|Papinha de batata e ovo|batata ovo|2
papinha_abobora_batata|papinha|Papinha de abóbora e batata|batata abobora|1
papinha_de_peixe|papinha|Papinha de peixe|batata peixe|2
papinha_cenoura_ovo|papinha|Papinha de cenoura e ovo|cenoura ovo|0
papinha_cenoura_peixe|papinha|Papinha de cenoura e peixe|cenoura peixe|0
papinha_abobora_aveia|papinha|Papinha de abóbora com aveia|abobora aveia|0
papinha_roca|papinha|Papinha da roça|abobora milho ovo|0
papinha_cenoura_abobora|papinha|Papinha de cenoura e abóbora|cenoura abobora|0
papinha_cenoura_ovo_peixe|papinha|Papinha de cenoura, ovo e peixe|cenoura ovo peixe|0
papinha_do_lago|papinha|Papinha do lago|abobora peixe_grande|0
papinha_cremosa|papinha|Papinha cremosa|batata abobora leite|0
petisco_cenoura|petisco|Petisco de cenoura|cenoura|3
ovinho_cozido|petisco|Ovinho cozido|ovo|0
sweet_potato_chips|petisco|Chips de batata-doce|batata_doce|2
palitinho_da_horta|petisco|Palitinho da horta|cenoura abobrinha|1
salada_de_fruta|petisco|Salada de fruta|maca banana|0
milho_na_espiga|petisco|Milho na manteiga|milho leite|0
picole_banana_leite|petisco|Picolé de banana com leite|banana leite|0
espetinho_gelado|petisco|Espetinho gelado|maca melancia|0
sopinha_de_legumes|sopinha|Sopinha de legumes|cenoura batata abobora|2
canja_do_tiro|sopinha|Canja do Tiro|cenoura batata arroz|1
sopinha_cenoura_abobora_ovo|sopinha|Sopinha de cenoura, abóbora e ovo|cenoura abobora ovo|0
sopinha_peixe_grande|sopinha|Sopinha de peixe grande|cenoura batata_doce peixe_grande|0
sopinha_amarela|sopinha|Sopinha amarela|abobora batata_doce milho|0
sopinha_verdinha|sopinha|Sopinha verdinha|batata abobrinha arroz|0
caldinho_de_ovo|sopinha|Caldinho de ovo|batata abobrinha ovo|0
biscoito_de_aveia|biscoito|Biscoito de aveia|aveia|3
biscoito_aveia_abobora|biscoito|Biscoito de aveia e abóbora|aveia abobora|2
bolinho_peixe|biscoito|Bolinho de peixe|aveia peixe_grande|1
biscoito_leite|biscoito|Biscoitinho de leite|aveia leite|2
broinha_de_milho|biscoito|Broinha de milho|milho ovo|1
biscoito_de_arroz|biscoito|Biscoito de arroz|arroz banana|1
biscoito_aveia_maca|biscoito|Biscoito de aveia e maçã|aveia maca|0
mingau_aveia_banana|mingau|Mingau de aveia e banana|aveia banana|2
mingau_aveia_maca|mingau|Mingau de aveia e maçã|aveia maca|0
mingau_aveia_leite|mingau|Mingau de aveia com leite|aveia banana leite|0
arroz_doce|mingau|Arroz-doce do Tiro|arroz maca leite|0
mingau_rosa|mingau|Mingau rosa|arroz melancia|0
mingau_de_milho|mingau|Mingau de milho verde|milho batata_doce maca|0
sopinha_do_pescador|sopinha|Sopinha do pescador|cenoura batata peixe|s cenoura 2
nuvem_doce|mingau|Nuvem doce|arroz banana leite|s biscoito 0
banquete_da_vovo|sopinha|Banquete da vovó|abobora batata_doce peixe_grande|s sopinha 0
risotinho_do_lago|papinha|Risotinho do lago|abobrinha arroz peixe|s peixe 1
purezinho_real|papinha|Purezinho real|batata_doce ovo leite|s papinha 0
doce_de_roca_do_tiro|mingau|Doce de roça do Tiro|batata_doce aveia banana|s frutas 0
tesourinho|petisco|Tesourinho|milho ovo|s ovo 0
moqueca_da_lagoa|sopinha|Moqueca da lagoa|batata abobrinha peixe_grande|s abobora 0
arco_iris|petisco|Arco-íris|banana melancia|s petisco 0
curau_do_tiro|mingau|Curau do Tiro|milho banana|s mingau 1
sonho_do_tiro|biscoito|Sonho do Tiro|aveia melancia|s invencao 0
inv_papinha_abobrinha_ovo|papinha|Papinha da fazenda|abobrinha ovo|m 2
inv_papinha_batata_doce_milho|papinha|Papinha docinha|batata_doce milho|m 1
inv_mingau_arroz_banana|mingau|Mingau branquinho|arroz banana|m 1
""".strip().splitlines()


def catalog():
    out = []
    for line in CATALOG:
        id_, type_, name, items, state = line.split("|")
        dish = {"id": id_, "type": type_, "name": name, "items": sorted(items.split(), key=ORDER.index)}
        kind, *rest = state.split()
        if kind == "s":
            dish.update(stars=0, known=False, secret=rest[0], pieces=int(rest[1]))
        elif kind == "m":
            dish.update(stars=int(rest[0]), known=True, mine=True)
        else:
            dish.update(stars=int(kind), known=kind != "0")
        out.append(dish)
    return out


FRAME = (208, 176)


def rules():
    """As regras de cada tipo de prato no jogo: quantos ingredientes, quais aceita e de quais precisa."""
    dishes = json.loads((ROOT / "game/data/dishes.json").read_text())
    out = {"category": {k: v["category"] for k, v in dishes["ingredients"].items()}, "types": {}}
    for id_, t in dishes["types"].items():
        out["types"][id_] = {"min": t["min"], "max": max([t["max"]] + [m for _, m in t.get("max_by_day", [])]), "allow": t["allow"], "need": t["need"]}
    return out


def _load(name):
    return Image.open(DISH / f"{name}.png").convert("RGBA")


def mix_color(type_, items):
    total, color = 0.0, np.zeros(3)
    for item in items:
        spec = DATA["ingredients"][item]
        color += np.array(spec["color"]) * spec["weight"]
        total += spec["weight"]
    color = color / total
    if type_ in DATA["baked"]["types"]:
        color += (np.array(DATA["baked"]["color"]) - color) * DATA["baked"]["mix"]
    return tuple(int(round(c)) for c in color)


def compose(type_, items):
    """(desenho, máscara RGB com a cobertura do 1º, 2º e 3º ingrediente), os dois na moldura FRAME."""
    wet = type_ in DATA["wet_types"]
    base, mask = _load("base_" + type_), _load("mask_" + type_)
    pad = int(base.height * DATA["pad"])
    canvas = Image.new("RGBA", (base.width, base.height + pad))
    tint = Image.new("RGBA", base.size, mix_color(type_, items) + (255,))
    tint.putalpha(mask.getchannel("A"))
    canvas.alpha_composite(tint, (0, pad))
    canvas.alpha_composite(base, (0, pad))
    x0, y0, x1, y1 = DATA["food_rects"][type_]
    y0, y1 = y0 + pad, y1 + pad
    table = DATA["spots"]["wet" if wet else "dry"]
    covers = [np.zeros((canvas.height, canvas.width), np.float32) for _ in range(3)]
    for i, (item, (fx, fy, fw)) in enumerate(zip(items, table[str(len(items))])):
        part = _load(f"ing_{item}_{'wet' if wet else 'dry'}")
        k = fw * DATA["bigger"].get(item, 1.0) * (x1 - x0) / max(part.width, part.height * DATA["tall"])
        part = part.resize((max(1, round(part.width * k)), max(1, round(part.height * k))), Image.LANCZOS)
        x, y = x0 + fx * (x1 - x0) - part.width / 2, y0 + fy * (y1 - y0) - part.height
        if wet:
            y += round(part.height * DATA["sink"])
        layer = Image.new("RGBA", canvas.size)
        layer.paste(part, (round(x), round(y)))
        canvas.alpha_composite(layer)
        alpha = np.asarray(layer.getchannel("A"), np.float32) / 255
        for cover in covers:
            cover *= 1 - alpha
        covers[i] = np.maximum(covers[i], alpha)
    # A mesma moldura para todos: a tigela tem sempre a mesma largura e fica apoiada na mesma linha.
    box = (0, canvas.height - FRAME[1], FRAME[0], canvas.height)
    masks = Image.merge("RGB", [Image.fromarray((c * 255).astype(np.uint8)) for c in covers])
    return canvas.crop(box), masks.crop(box)
