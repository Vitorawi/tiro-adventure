"""Monta o protótipo do caderno do Tiro: recorta a arte, faz a versão a lápis e escreve os dados a partir do jogo.

Uso: python3 docs/plans/codex/prototipo/montar.py <pasta de saída>
"""
import base64
import functools
import json
import math
import sys
from io import BytesIO
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageFilter, ImageOps
from scipy import ndimage

RAIZ = Path(__file__).resolve().parents[4]
JOGO = RAIZ / "game"
UI = JOGO / "assets/sprites/ui"
FONTE = RAIZ / "tools/art/codex/fonte"
TINTA = (134, 84, 46)
CEL = 168
GRANDE, POR_FOLHA = 252, 64


def dados(nome: str):
    return json.loads((JOGO / "data" / f"{nome}.json").read_text(encoding="utf-8"))


ITENS, RECEITAS, CONFIG = dados("items"), dados("recipes"), dados("config")
PESCA, AMIGOS, PESSOAS = dados("fishing")["fish"], dados("friends")["friends"], dados("npcs")
ROUPAS = dados("collections")
ROUPAS = ROUPAS.get("items", ROUPAS)


# ---------------------------------------------------------------- arte

def lapis(im: Image.Image) -> Image.Image:
    """A mesma receita do Álbum: traço e sombra viram tinta marrom com transparência."""
    alfa = im.getchannel("A") if im.mode == "RGBA" else None
    fundo = Image.new("RGB", im.size, "white")
    fundo.paste(im, (0, 0), alfa)
    g = fundo.convert("L").filter(ImageFilter.GaussianBlur(0.8))
    b = ImageOps.invert(g).filter(ImageFilter.GaussianBlur(6))
    traco = Image.new("L", im.size)
    traco.putdata([max(0, min(255, int((255 - min(p * 255 / max(255 - q, 1), 255)) * 1.9 - 15)))
                   for p, q in zip(g.tobytes(), b.tobytes())])
    sombra = g.point(lambda v: max(0, int((168 - v) * 0.36)))
    tinta = ImageChops.lighter(traco, sombra).point(lambda v: int(v * 0.86))
    if alfa is not None:
        # O contorno segura o desenho das coisas claras (o cachorro branco, a pena, a lua).
        beira = ImageChops.subtract(alfa, alfa.filter(ImageFilter.MinFilter(5))).filter(ImageFilter.GaussianBlur(0.7))
        tinta = ImageChops.lighter(tinta, beira.point(lambda v: int(v * 0.72)))
        tinta = ImageChops.multiply(tinta, alfa)
    pronto = Image.new("RGBA", im.size, TINTA + (0,))
    pronto.putalpha(tinta)
    return pronto


def cabe(im: Image.Image, lado: int) -> Image.Image:
    caixa = im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    im = im.crop(caixa) if caixa else im
    k = min(lado / im.width, lado / im.height)
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)


def estica(im: Image.Image, w: int, h: int, canto: int) -> Image.Image:
    """As pontas ficam na proporção certa e só o miolo estica."""
    if not canto:
        canto = w // 6
    ponta = round(canto * im.height / h)
    pronto = Image.new("RGBA", (w, h))
    pronto.paste(im.crop((0, 0, ponta, im.height)).resize((canto, h), Image.LANCZOS), (0, 0))
    pronto.paste(im.crop((ponta, 0, im.width - ponta, im.height)).resize((w - 2 * canto, h), Image.LANCZOS), (canto, 0))
    pronto.paste(im.crop((im.width - ponta, 0, im.width, im.height)).resize((canto, h), Image.LANCZOS), (w - canto, 0))
    return pronto


@functools.lru_cache(maxsize=None)
def pedacos(arquivo: str, colunas: int, linhas: int) -> dict:
    """Cada mancha solta da folha vai para a casa onde está o centro dela: nada do vizinho entra no recorte."""
    im = Image.open(FONTE / arquivo).convert("RGBA")
    alfa = np.asarray(im)[:, :, 3] > 24
    rotulos, _total = ndimage.label(ndimage.binary_dilation(alfa, iterations=3))
    casas: dict = {}
    for n, corte in enumerate(ndimage.find_objects(rotulos), 1):
        y, x = corte
        c = int((x.start + x.stop) / 2 / im.width * colunas)
        l = int((y.start + y.stop) / 2 / im.height * linhas)
        casas.setdefault((c, l), []).append((n, corte))
    prontos = {}
    for casa, partes in casas.items():
        y0, y1 = min(p[1][0].start for p in partes), max(p[1][0].stop for p in partes)
        x0, x1 = min(p[1][1].start for p in partes), max(p[1][1].stop for p in partes)
        px = np.array(im)[y0:y1, x0:x1]
        px[~np.isin(rotulos[y0:y1, x0:x1], [p[0] for p in partes])] = 0
        prontos[casa] = Image.fromarray(px)
    return prontos


def grade(arquivo: str, colunas: int, linhas: int, c: int, l: int) -> Image.Image:
    return pedacos(arquivo, colunas, linhas)[(c, l)]


NOVOS = {}
for i, nome in enumerate(["map_piece_1", "map_piece_2", "map_piece_3", "map_piece_4", "carrot_seed", "week_bed_cloth", "week_lunchbox",
                          "gororoba", "egg_mash", "banana_mash", "oat_biscuit", "@greenhouse", "@bosque", "@caverna", "@prado", "@sewing"]):
    NOVOS[nome] = ("faltavam.webp", 4, 4, i % 4, i // 4)
for i, nome in enumerate(["plaid_bow", "flower_clip", "bow_tie", "sailor_scarf", "explorer_backpack", "star_glasses", "glow_collar", "red_scarf",
                          "blue_collar", "yellow_bow", "rain_coat", "topknot_bow", "flower_crown", "shell_collar", "knit_sweater", "feather_hat"]):
    NOVOS["#" + nome] = ("roupas.webp", 4, 4, i % 4, i // 4)
if (FONTE / "roupas_2.webp").exists():
    for i, nome in enumerate(["farm_ribbon", "trail_bandana", "cook_apron", "explorer_charm", "garden_hat", "artisan_outfit", "merchant_apron",
                              "miner_helmet", "clean_bow", "heart_collar", "digger_bandana", "park_bow", "explorer_hat", "walker_bandana",
                              "golden_cape", "caramel_bandana", "community_ribbon", "friends_scarf", "week_chef_hat"]):
        NOVOS["#" + nome] = ("roupas_2.webp", 4, 5, i % 4, i // 4)
OUTROS = {"bed_gift": "missions/bed.png", "pumpkin_seed": "market/pack_week_pumpkin_seed.png"}


def desenho(id_: str) -> Image.Image:
    if id_ in NOVOS:
        return grade(*NOVOS[id_])
    if id_ in OUTROS:
        return Image.open(UI / OUTROS[id_]).convert("RGBA")
    if id_.startswith("@"):
        return Image.open(UI / "missions" / f"{id_[1:]}.png").convert("RGBA")
    if id_.startswith("!"):
        return Image.open(UI / "leash" / f"friend_{id_[1:]}_sit.png").convert("RGBA")
    if id_.startswith("&"):
        return Image.open(JOGO / CONFIG["animals"][id_[1:]]["sprite"][6:]).convert("RGBA")
    for lugar in (f"bag/item_{id_}.png", f"market/{id_}.png", f"missions/{id_}.png", f"lake/{id_}.png", f"home/food_{id_}.png"):
        if (UI / lugar).exists():
            return Image.open(UI / lugar).convert("RGBA")
    return Image.open(JOGO / ITENS[id_]["icon"][6:]).convert("RGBA")


# ---------------------------------------------------------------- páginas

FALTA = {"wood": "Bosque", "hardwood": "Bosque", "stone": "Bosque", "copper": "Caverna", "crystal": "Caverna", "fiber": "Prado"}
# Prato de cozinha não entra no caderno (pedido do Vitor): quem cuida deles é o Livro de receitas.
PRATOS = {r["output"] for r in RECEITAS.values() if r.get("output") and (r["station"] in ("stove", "blender") or ITENS[r["output"]].get("feed"))}
PRATOS -= {"bait_dough", "herb_shampoo"}
PAGINAS = {
    "horta": ["Horta", "Ir à horta", [["Canteiros", ["carrot", "potato", "pumpkin", "zucchini", "corn", "wheat", "strawberry", "watermelon", "sweet_potato"]],
                                          ["Pomar e estufa", ["apple", "banana", "herbs", "blueberry"]]]],
    "cozinha": ["Receitas", "Abrir as receitas", []],
    "criacoes": ["Criações", "Ver os bichos", [["Galinheiro", ["egg", "&chicken_white", "&chicken_brown", "&chicken_black"]],
                                               ["Curral", ["milk", "&cow_white", "&cow_brown", "&cow_spotted"]]]],
    "lagoa": ["Lagoa", "Ir pescar", [["No raso", [f for f, v in PESCA.items() if v["zone"] == "raso"]],
                                     ["No meio", [f for f, v in PESCA.items() if v["zone"] == "meio"]],
                                     ["No fundo", [f for f, v in PESCA.items() if v["zone"] == "fundo"]],
                                     ["Iscas e linha", ["bait_worm", "bait_dough", "bait_lure", "golden_worm", "fishing_line"]]]],
    "bancada": ["Bancada", "Ir à bancada", [["Feito à mão", ["plank", "brick", "stick", "crate", "stool", "birdhouse", "garden_fence", "braided_toy", "stick_chew", "soft_brush", "lantern"]]]],
    "natureza": ["Natureza", "Ir buscar", [["Bosque, Caverna e Prado", ["wood", "hardwood", "stone", "copper", "crystal", "fiber"]]]],
    "passeios": ["Passeios", "Ir passear", [["Achados do caminho", ["ribbon", "wildflower", "color_button", "yarn", "smooth_pebble", "river_shell", "wild_mint", "bird_feather", "golden_leaf", "moon_pebble"]]]],
    "vila": ["Vila", "Ir à Vila", [["Moinho, queijaria e ateliê", ["flour", "cheese", "fabric", "accessory_set"]],
                                        ["Mesa de costura", ["#topknot_bow", "#flower_crown", "#shell_collar", "#knit_sweater", "#feather_hat", "#golden_cape"]]]],
    "feira": ["Feira", "Ir às compras", [["Na banca", ["oat", "rice", "dog_food", "carrot_seed", "pumpkin_seed", "bolt", "iron_band"]]]],
    "tesouros": ["Tesouros", "Ir farejar", [["Sítio e Praça", ["old_horseshoe", "hen_feather", "grandma_button", "old_coin", "lost_ball", "bone_keychain", "shiny_pebble", "dog_tag"]],
                                            ["Vila e Natureza", ["marble", "old_ticket", "silver_spoon", "pocket_watch", "pinecone", "creek_shell", "owl_feather", "fossil"]],
                                            ["Mapa rasgado", ["map_piece_1", "map_piece_2", "map_piece_3", "map_piece_4"]]]],
    "presentes": ["Presentes", "Ver o Tiro", [["Do Tiro", ["chew_ring", "basic_brush", "first_leash", "courage_medal", "squeaky_ball", "puppy_shampoo", "herb_shampoo", "bed_gift", "week_bed_cloth", "week_lunchbox", "stove_gift", "milk_tooth"]]]],
    "amigos": ["Amigos", "Ir à Praça", [["Os cachorros", ["!pipoca", "!fred", "!mel", "!bolota", "!pacoca", "!nuvem"]],
                                            ["As pessoas", ["@face_lais", "@face_bloblo", "@face_merchant", "@face_nina", "@talk_guide", "@face_artisan"]]]],
}
# De onde vem: [lugar, o que precisa, segundos, quanto rende]
LUGARES = {"garden": ["Canteiro", "@sprout", "horta"], "orchard": ["Pomar", "apple", "horta"], "greenhouse": ["Estufa", "@greenhouse", "horta"],
           "stove": ["Fogão", "@stove", "cozinha"], "blender": ["Liquidificador", "@blender", "cozinha"], "workbench": ["Bancada", "@workbench", "bancada"],
           "atelier": ["Ateliê", "accessory_set", "vila"], "chicken_coop": ["Galinheiro", "@coop", "criacoes"], "cow_barn": ["Curral", "@barn", "criacoes"],
           "mill": ["Moinho", "@mill", "vila"], "dairy": ["Queijaria", "@dairy", "vila"], "sewing": ["Costura", "@sewing", "vila"],
           "pond": ["Lagoa", "@pond", "lagoa"], "stall": ["Banca", "@stall", "feira"], "cart": ["Carroça", "@cart", "feira"],
           "bosque": ["Bosque", "@bosque", "natureza"], "caverna": ["Caverna", "@caverna", "natureza"], "prado": ["Prado", "@prado", "natureza"],
           "leash": ["Passeio", "@leash", "passeios"], "mound": ["Faro do Tiro", "@mound", "tesouros"], "praca": ["Praça", "@open_praca", "amigos"]}
CULTURAS = {"carrot": (60, 2), "potato": (300, 3), "pumpkin": (600, 4), "zucchini": (480, 3), "watermelon": (1200, 3), "wheat": (600, 4),
            "corn": (1200, 6), "strawberry": (900, 4), "sweet_potato": (7200, 6)}
ONDE_PASSEIO = {"stick": "Volta na praça", "ribbon": "Rua das flores", "wildflower": "Rua das flores", "color_button": "Feirinha da Vila",
                "yarn": "Feirinha da Vila", "smooth_pebble": "Caminho do Prado", "river_shell": "Caminho do Prado", "wild_mint": "Clareira",
                "bird_feather": "Clareira", "golden_leaf": "Mirante do morro", "moon_pebble": "Pôr do sol"}
MUNDO_ACHADO = dict([(i, "No Sítio") for i in ["old_horseshoe", "hen_feather", "grandma_button", "old_coin", "map_piece_1", "milk_tooth", "golden_worm"]]
                    + [(i, "Na Praça") for i in ["lost_ball", "bone_keychain", "shiny_pebble", "dog_tag", "map_piece_2"]]
                    + [(i, "Na Vila") for i in ["marble", "old_ticket", "silver_spoon", "pocket_watch", "map_piece_3"]]
                    + [(i, "Na Natureza") for i in ["pinecone", "creek_shell", "owl_feather", "fossil", "map_piece_4"]])
COMPRA = {"oat": 4, "rice": 4, "dog_food": 10, "carrot_seed": 0, "pumpkin_seed": 6, "bait_worm": 6, "fishing_line": 60}
CARROCA = {"puppy_shampoo": 30, "squeaky_ball": 35, "#yellow_bow": 45}
DE_QUEM = {"chew_ring": "bloblo", "basic_brush": "lais", "first_leash": "lais", "courage_medal": "lais", "bed_gift": "lais",
           "week_bed_cloth": "bloblo", "week_lunchbox": "bloblo", "stove_gift": "bloblo", "bolt": "bloblo", "iron_band": "merchant"}


def caminhos(id_: str) -> list:
    lista = []
    if id_ in CULTURAS:
        lista.append(["garden", {}, *CULTURAS[id_], ""])
    if id_ in ("apple", "banana"):
        lista.append(["orchard", {}, 7200, 2, ""])
    if id_ in ("herbs", "blueberry"):
        lista.append(["greenhouse", {}, 7200 if id_ == "herbs" else 14400, 6, ""])
    for receita in RECEITAS.values():
        saida = receita.get("output") or "#" + str(receita.get("output_collection", ""))
        if saida == id_ and id_ not in PRATOS:
            lista.append([receita["station"], receita["inputs"], receita["seconds"], receita.get("qty", 1), ""])
    if id_ in FALTA:
        lista.append([FALTA[id_].lower(), {}, 900, 4, ""])
    if id_ in PESCA:
        peixe = PESCA[id_]
        isca = "golden_worm" if id_ == "fish_golden" else {"raso": "bait_worm", "meio": "bait_dough", "fundo": "bait_lure"}[peixe["zone"]]
        hora = {"morning": "Só de manhã", "night": "Só de noite"}.get(peixe.get("hour"), "")
        lista.append(["pond", {isca: 1}, 0, 1, hora])
    if id_ in ONDE_PASSEIO:
        lista.append(["leash", {}, 0, 1, ONDE_PASSEIO[id_]])
    if id_ in MUNDO_ACHADO:
        lista.append(["mound", {}, 0, 1, MUNDO_ACHADO[id_]])
    if id_ in COMPRA:
        lista.append(["stall", {"@coin": COMPRA[id_]} if COMPRA[id_] else {}, 0, 1, ""])
    if id_ in CARROCA:
        lista.append(["cart", {"@coin": CARROCA[id_]}, 0, 1, ""])
    if id_ in DE_QUEM:
        lista.append(["=" + DE_QUEM[id_], {}, 0, 1, ""])
    if id_.startswith("&"):
        abrigo = CONFIG["animals"][id_[1:]]["station"]
        preco = (30 if abrigo == "chicken_coop" else 80) + CONFIG["animals"][id_[1:]]["price_extra"]
        lista.append([abrigo, {"@coin": preco}, 0, 1, ""])
    if id_.startswith("!"):
        lista.append(["praca", {}, 0, 1, ""])
    return lista


def nome(id_: str) -> str:
    if id_[0] == "#":
        return ROUPAS[id_[1:]]["name"]
    if id_[0] == "&":
        return CONFIG["animals"][id_[1:]]["name"]
    if id_[0] == "!":
        return AMIGOS[id_[1:]]["name"]
    if id_[0] == "@":
        return {"@coin": "Moedas", "@face_bloblo": "Vovó Bloblo", "@face_lais": "Laís", "@face_merchant": "Feirante", "@face_nina": "Nina",
                "@talk_guide": "Guia", "@face_artisan": "Artesã"}.get(id_, "")
    return {"gororoba": "Gororoba", "map_piece_1": "Pedaço 1", "map_piece_2": "Pedaço 2", "map_piece_3": "Pedaço 3", "map_piece_4": "Pedaço 4"}.get(id_, ITENS[id_]["name"])


# Um jogador de exemplo, no capítulo 8.
TEM = {"carrot": 7, "potato": 4, "pumpkin": 2, "zucchini": 0, "corn": 9, "egg": 3, "apple": 5, "oat": 2, "rice": 0, "dog_food": 1, "bait_worm": 6,
       "fish_lambari": 2, "fish_cara": 1, "fish_barrigudinho": 0, "old_horseshoe": 1, "hen_feather": 1,
       "grandma_button": 1, "map_piece_1": 1, "&chicken_white": 2, "&chicken_brown": 1, "carrot_seed": 0, "pumpkin_seed": 0, "bed_gift": 0,
       "week_bed_cloth": 0, "stove_gift": 0, "squeaky_ball": 1, "puppy_shampoo": 0, "basic_brush": 1, "milk_tooth": 1, "bolt": 2,
       "@face_lais": 0, "@face_bloblo": 0, "@face_merchant": 0, "#yellow_bow": 1, "week_lunchbox": 0, "@coin": 146}
LARGURAS: dict = {}
NOVIDADES = {"banana": 2, "fish_tilapia": 1, "&chicken_black": 1}


def main() -> None:
    saida = Path(sys.argv[1])
    (saida / "arte").mkdir(parents=True, exist_ok=True)
    cenas = ["horta", "cozinha", "criacoes", "lagoa", "bancada", "natureza"], ["passeios", "vila", "feira", "tesouros", "presentes", "amigos"]
    for arquivo, nomes in zip(("cenas_a.webp", "cenas_b.webp"), cenas):
        folha = Image.open(FONTE / arquivo).convert("RGB")
        w, h = folha.width / 2, folha.height / 3
        for i, id_ in enumerate(nomes):
            c, l = i % 2, i // 2
            im = folha.crop((round(c * w) + 14, round(l * h) + 14, round((c + 1) * w) - 14, round((l + 1) * h) - 14)).resize((720, 468), Image.LANCZOS)
            im.save(saida / "arte" / f"{id_}.webp", quality=82, method=4)
            lapis(im).save(saida / "arte" / f"{id_}_l.webp", quality=60, alpha_quality=55, method=4)

    ids = []
    for _titulo, _ir, folhas in PAGINAS.values():
        for _nome, lista in folhas:
            ids += [i for i in lista if i not in ids]
    roupas = ["#" + r for r in ROUPAS if "#" + r in NOVOS]
    ids += [i for i in roupas if i not in ids]
    extras = [v[1] for v in LUGARES.values()] + ["@coin", "@heart", "@face_lais", "@face_bloblo", "@face_merchant", "@face_nina", "@face_artisan", "vegetable_soup"]
    ids += [i for i in extras if i not in ids]
    nos, usos = {}, {}
    for i in list(ids):
        for modo in caminhos(i):
            for j in modo[1]:
                if j not in ids:
                    ids.append(j)
    for i in ids:
        if i[0] == "@" and not nome(i):
            continue
        modos = caminhos(i)
        for modo in modos:
            for j in modo[1]:
                if j != "@coin" and i not in usos.setdefault(j, []):
                    usos[j].append(i)
        nos[i] = {"n": nome(i), "de": modos}
    for i in nos:
        lista = [j for j in usos.get(i, []) if j not in PRATOS]
        if any(i in r["inputs"] and r.get("output") in PRATOS for r in RECEITAS.values()):
            lista.insert(0, "*cozinhar")
        if lista:
            nos[i]["vira"] = lista
    for i in nos:
        if ITENS.get(i, {}).get("feed"):
            nos[i]["come"] = 1
    onde = {}
    for p, (_t, _g, folhas) in PAGINAS.items():
        for f, (_n, lista) in enumerate(folhas):
            for i in lista:
                onde[i] = [p, f]
    for i in roupas:
        onde.setdefault(i, ["", 0])
    for i, lugar in onde.items():
        nos[i]["p"] = lugar

    colunas = 14
    linhas = math.ceil(len(ids) / colunas)
    cor = Image.new("RGBA", (colunas * CEL, linhas * CEL))
    risco = Image.new("RGBA", cor.size, TINTA + (0,))
    for k, i in enumerate(ids):
        im = cabe(desenho(i), CEL - 14)
        quadro = Image.new("RGBA", (CEL, CEL))
        quadro.alpha_composite(im, ((CEL - im.width) // 2, (CEL - im.height) // 2))
        canto = (k % colunas * CEL, k // colunas * CEL)
        cor.paste(quadro, canto)
        risco.paste(lapis(quadro), canto)
    cor.save(saida / "arte/itens.webp", quality=86, method=4)
    risco.save(saida / "arte/itens_l.webp", quality=60, alpha_quality=55, method=4)

    # A figura do meio do caminho é grande: tem folha própria, carregada só quando aparece.
    for folha_ in range(math.ceil(len(ids) / POR_FOLHA)):
        parte = ids[folha_ * POR_FOLHA:(folha_ + 1) * POR_FOLHA]
        im = Image.new("RGBA", (8 * GRANDE, math.ceil(len(parte) / 8) * GRANDE))
        for k, i in enumerate(parte):
            fig = cabe(desenho(i), GRANDE - 21)
            im.paste(fig, (k % 8 * GRANDE + (GRANDE - fig.width) // 2, k // 8 * GRANDE + (GRANDE - fig.height) // 2))
        im.save(saida / f"arte/g{folha_}.webp", quality=80, alpha_quality=70, method=4)

    for p in ("caderno", "tiro", "ajuda", "pincel", "adesivo", "pata"):
        k = ["caderno", "tiro", "ajuda", "sair", "lupa", "lapis", "pincel", "selo", "fita", "adesivo", "pata", "respingos"].index(p)
        cabe(grade("pecas.webp", 4, 3, k % 4, k // 4), 200).save(saida / "arte" / f"p_{p}.webp", quality=86)
    for truque in ("sit", "paw", "lie_down", "roll", "spin", "talk"):
        quadros = [Image.open(UI / f"trick/anim/{truque}_{q}.png").convert("RGBA") for q in range(6)]
        w = max(q.width for q in quadros)
        fita = Image.new("RGBA", (w * 6, 300))
        for q, im in enumerate(quadros):
            fita.alpha_composite(im, (q * w + (w - im.width) // 2, 300 - im.height))
        fita.save(saida / "arte" / f"t_{truque}.webp", quality=88)
        LARGURAS[truque] = w
    mini = [Image.open(UI.parent / f"dogs/tiro/puppy/map/tirinho_{q}.png").convert("RGBA") for q in range(9)]
    fita = Image.new("RGBA", (sum(m.width for m in mini), 170))
    for q, im in enumerate(mini):
        fita.alpha_composite(im, (q * 199, 170 - im.height))
    fita.resize((fita.width * 2 // 3, 113), Image.LANCZOS).save(saida / "arte/mini.webp", quality=88)
    for rosto in ("lais", "bloblo", "merchant", "nina"):
        Image.open(UI / f"missions/talk_{rosto}.png").convert("RGBA").save(saida / "arte" / f"r_{rosto}.webp", quality=88)
    for reacao in ("favorite", "liked", "odd", "grimace"):
        cabe(Image.open(UI / f"home/taste_{reacao}.png").convert("RGBA"), 96).save(saida / "arte" / f"g_{reacao}.webp", quality=88)
    cabe(Image.open(UI / "cook_together/hand.png").convert("RGBA"), 200).save(saida / "arte/mao.webp", quality=88)
    cantinho(saida / "arte")
    pecas_do_jogo(saida / "arte")

    pacote = {"atlas": {"ids": ids, "col": colunas, "lin": linhas}, "nos": nos, "lugares": LUGARES,
              "paginas": {k: {"t": v[0], "ir": v[1], "f": v[2]} for k, v in PAGINAS.items()},
              "tem": TEM, "novos": NOVIDADES, "roupas": roupas, "truques": LARGURAS}
    (saida / "dados.js").write_text("window.D=" + json.dumps(pacote, ensure_ascii=False, separators=(",", ":")) + ";\n", encoding="utf-8")
    for solto in ("index.html", "estilo.css", "app.js"):
        if (Path(__file__).parent / solto).exists():
            (saida / solto).write_text((Path(__file__).parent / solto).read_text(encoding="utf-8"), encoding="utf-8")
    print(len(ids), "desenhos;", len(nos), "nós;", sum(f.stat().st_size for f in saida.rglob("*") if f.is_file()) // 1024, "KB")


def cantinho(arte: Path) -> None:
    """O canto de leitura: a sala fica presa em cima, a mesa sobe ou desce com a altura do celular."""
    quarto = Image.open(FONTE / "cantinho.webp").convert("RGB")
    quarto.crop((0, 0, 1024, 944)).resize((800, 738), Image.LANCZOS).save(arte / "sala.webp", quality=80, method=4)
    # A mesa nasceu laranja demais: um pouco do marrom da caixa de sementes por cima.
    mesa = quarto.crop((0, 948, 1024, 2180)).resize((800, 963), Image.LANCZOS)
    mesa = Image.blend(mesa, ImageChops.multiply(mesa, Image.new("RGB", mesa.size, (214, 176, 168))), 0.75)
    # E depois menos avermelhada, da família do marrom das outras telas.
    h, sat, val = mesa.convert("HSV").split()
    mesa = Image.merge("HSV", (h.point(lambda v: v + 4 if v < 128 else (v + 4) % 256), sat.point(lambda v: int(v * 0.8)), val.point(lambda v: min(255, int(v * 1.04))))).convert("RGB")
    mesa.save(arte / "mesa.webp", quality=74, method=4)
    livro = Image.open(FONTE / "livro_redondo.webp").convert("RGBA").crop((13, 100, 1525, 920))
    livro.resize((1080, round(820 * 1080 / 1512)), Image.LANCZOS).save(arte / "livro.webp", quality=88, method=4)
    for lado, x0, x1 in (("e", 128, 768), ("d", 768, 1412)):
        Image.open(FONTE / "livro_redondo.webp").convert("RGB").crop((x0, 133, x1, 747)).resize((460, 440), Image.LANCZOS).save(arte / f"papel_{lado}.webp", quality=84)
    # O Tiro que lê: oito poses alinhadas pelas patas, para trocar sem pular.
    folha = np.array(Image.open(FONTE / "tiro_leitor.webp").convert("RGBA"))
    rotulos, _n = ndimage.label(folha[:, :, 3] > 24)
    patas = [(81, 556), (592, 556), (1103, 556), (1614, 556), (81, 1068), (591, 1068), (1104, 1068), (1618, 1068)]
    fita = Image.new("RGBA", (580 * 8, 480))
    for k, (x, y) in enumerate(patas):
        partes = np.unique(rotulos[y - 60:y - 6, x + 20:x + 350])
        # Cada pose é uma mancha só: a orelha do vizinho não entra no quadro.
        limpo = folha.copy()
        limpo[~np.isin(rotulos, partes[partes > 0])] = 0
        x0, y0 = max(0, x - 102), max(0, y - 472)
        pose = Image.fromarray(limpo).crop((x0, y0, min(folha.shape[1], x + 478), y))
        fita.paste(pose, (k * 580 + x0 - (x - 102), 480 - pose.height))
    fita.resize((330 * 8, 273), Image.LANCZOS).save(arte / "leitor.webp", quality=88, method=4)


def pecas_do_jogo(arte: Path) -> None:
    """As mesmas peças das telas que já estão no jogo: caixa de sementes, cozinha, Álbum, home e Missões."""
    for peca, arquivo, largura in (("caixa", "horta/box2", 1056), ("disco", "recipe_book/rb_tab", 200), ("disco_on", "recipe_book/rb_tab_on", 240),
                                   ("bilhete", "kitchen/note", 181), ("sair", "kitchen/tab_out", 150), ("presente", "missions/gift", 150),
                                   ("brilho", "horta/spark", 66), ("moldura", "home/home_nova_care_frame", 0)):
        fonte = UI / f"{arquivo}.png"
        im = Image.open(fonte if fonte.exists() else fonte.with_suffix(".webp")).convert("RGBA")
        if largura and largura < im.width:
            im = im.resize((largura, im.height * largura // im.width), Image.LANCZOS)
        im.save(arte / f"u_{peca}.webp", quality=90)
    for peca, arquivo, w, h, canto in (("barra", "home/home_tabbar", 366, 81, 0), ("ir", "album/book/boost_go", 150, 40, 24), ("ir_g", "album/book/boost_go", 216, 48, 26)):
        estica(Image.open(UI / f"{arquivo}.png").convert("RGBA"), w * 3, h * 3, canto * 3).save(arte / f"u_{peca}.webp", quality=90)
    cabe(Image.open(FONTE / "bloom.png").convert("RGBA"), 96).save(arte / "flor.webp", quality=90)


def fonte_css(saida: Path) -> None:
    from fontTools import subset
    from fontTools.ttLib import TTFont
    letras = "".join(chr(c) for c in range(32, 127)) + "áàâãéêíóôõúüçÁÀÂÃÉÊÍÓÔÕÚÇ×·…→"
    regras = []
    for familia, faixa in (("Fredoka", "300 700"), ("Nunito", "200 1000")):
        f = TTFont(JOGO / f"assets/fonts/{familia}.ttf")
        s = subset.Subsetter()
        s.populate(text=letras)
        s.subset(f)
        f.flavor = "woff2"
        b = BytesIO()
        f.save(b)
        regras.append(f"@font-face{{font-family:{familia};font-weight:{faixa};src:url(data:font/woff2;base64,{base64.b64encode(b.getvalue()).decode()}) format('woff2')}}")
    (saida / "fontes.css").write_text("\n".join(regras), encoding="utf-8")


if __name__ == "__main__":
    main()
    fonte_css(Path(sys.argv[1]))
