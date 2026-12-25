#!/usr/bin/env python3
"""Gera game/data/rooms/house.json (a Casa grande) a partir de medidas em unidades da pintura.

    py -X utf8 tools/build_house.py                     # grava o JSON do jogo
    py -X utf8 tools/build_house.py --out arquivo.json  # grava em outro lugar
    py -X utf8 tools/build_house.py --mock pasta        # desenha a Casa em PNG (sem o Godot) para conferir

Unidades: contadas do canto do fundo do chão, x para a direita, y para baixo. No JSON tudo é somado de
ORIGIN. A arte sai de tools/casa_iso_art.py em 2 px por unidade (por isso "scale": 0.5).
Parede da esquerda: base em y = -0.577 x. Parede da direita: y = +0.577 x. "a" = altura acima da base.
"""
from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ART = "res://assets/sprites/areas/house/casa/"
OLD = "res://assets/sprites/areas/house/"
GAME = ROOT / "game/data/rooms/house.json"
ORIGIN = (500, 300)
CONTENT = (1000, 900)
PAINT = (-515, -575, 1030, 1360)  # onde a pintura fica, em unidades
K = 0.577
MARGIN = 8  # sobra embaixo e dos lados dos desenhos do chão, onde fica a sombra assada


def at(x: float, y: float) -> list[int]:
    return [round(x + ORIGIN[0]), round(y + ORIGIN[1])]


def poly(points: list[tuple[float, float]], pos: tuple[float, float] = (0, 0)) -> list[list[int]]:
    return [at(pos[0] + x, pos[1] + y) for x, y in points]


def box(left, front, right):
    """Chão de um móvel de caixa: três cantos medidos no desenho (relativos ao meio da base)."""
    back = (left[0] + right[0] - front[0], left[1] + right[1] - front[1])
    return [left, back, right, front]


def oval(rx: float, ry: float, cy: float, cx: float = 0.0):
    return [(cx + rx * math.cos(math.tau * i / 8), cy + ry * math.sin(math.tau * i / 8)) for i in range(8)]


# Cantos no chão medidos nos recortes (relativos ao meio da base do desenho).
FEET = {
    "fridge": box((-41, -19), (-11, -2), (41, -25)),
    "stove": box((-39, -18), (-10, -1), (38, -22)),
    "sofa": box((-65, -41), (12, -3), (70, -31)),
    "chest": box((-40, -18), (-9, -2), (41, -22)),
    "arrival_box": box((-36, -20), (0, -2), (36, -20)),
    "dog_bed": oval(46, 21, -23),
    "bed_soft": oval(49, 23, -25),
    "bed_luxe": oval(46, 23, -27),
    "bowl": oval(21, 10, -11),
    "laundry_basket": oval(25, 13, -15),
    "toy_basket": oval(24, 13, -15),
}


def thing(id: str, pos: tuple[float, float], **extra) -> dict:
    data: dict = {"id": id}
    data.update(extra)
    data.setdefault("sprite", ART + id + ".png")
    data.setdefault("scale", 0.5)
    feet = FEET.get(data.pop("feet", id))
    # O desenho desce MARGIN (a sombra); sort_shift devolve a ordem por Y para a base de verdade.
    data["pos"] = at(pos[0], pos[1] + (MARGIN if feet else 0))
    if feet:
        data["sort_shift"] = MARGIN
        data["footprint"] = poly(feet, pos)
    for key in ("approach", "label_pos"):
        if key in data:
            data[key] = at(*data[key])
    return data


def reward(id: str, pos: tuple[float, float], **extra) -> dict:
    return thing(id, pos, action=f"house:{id}", requirements={"house": [id]}, touch_minimum=44, **extra)


def on_right(left: float, above: float, width: float) -> tuple[float, float]:
    """Meio da base de um desenho inclinado preso na parede da direita (borda esquerda em `left`, `above` acima da base)."""
    return (left + width / 2, K * (left + width) - above)


def on_left(left: float, above: float, width: float) -> tuple[float, float]:
    return (left + width / 2, -K * left - above)


# Janelas das três fotos no desenho de frente (centro x, centro y, largura, altura, giro em graus), em pixels do PNG.
PHOTO_SLOTS = [[42.3, 64.2, 43, 43, 5.6], [104.2, 67.2, 42.5, 42.5, 0], [166.6, 62.8, 42.5, 42.5, -6]]

STOVE = (-113, 105)
FRIDGE = (-189, 143)
SOFA = (212, 352)
BED = (-192, 292)
CHEST = (-207, 396)
BOWL = (112, 184)
BLENDER = (103, 23)
BOX = (8, 226)


def room() -> dict:
    trophies = [("legend_barriguda", 280, 118), ("legend_relampago", 324, 143), ("legend_vovo", 368, 168)]
    objects = [
        thing("doormat", (-284, 214), decoration=True, sort_shift=60),
        reward("paw_rug", (-95, 266), sort_shift=60),
        reward("star_garland", on_left(-466, 156, 200)),
        reward("height_chart", (-255, 151), decor="chart", wall="left", ruler=[4, 201, 54]),
        reward("memory_shelf", on_right(276, 101, 100), decor="shelf", wall="right", shelf=[20, 11, 212]),
        reward("photo_wall", on_right(278, 143, 90), decor="wall", wall="right", slots=PHOTO_SLOTS),
        reward("big_portrait", on_right(388, 106, 57)),
        *[thing(f"trophy_{name}", (x, y), decoration=True, decor="trophy", touch_minimum=44, action=f"house:trophy_{name}",
                requirements={"house": [f"trophy_{name}"]}, sprite=f"{OLD}trophy_{name}.png", scale=0.15) for name, x, y in trophies],
        reward("gold_frame", (406, 188), decor="frame", wall="right", slots=[[46.5, 44.8, 58, 55, 0]]),
        thing("fridge", FRIDGE, action="place:fridge", label="Geladeira", label_pos=(-189, -30), upgrade="fridge", approach=(-150, 172)),
        thing("stove", STOVE, action="place:stove", station="stove", label="Fogão", label_pos=(-113, -14), upgrade="stove",
              busy_sprite=ART + "stove_on.png", busy_steam=at(-121, 16), approach=(-78, 132)),
        thing("chest", CHEST, action="place:chest", label="Baú", label_pos=(CHEST[0], CHEST[1] - 90), upgrade="chest", approach=(-175, 405)),
        thing("bowl", BOWL, action="place:bowl", touch_minimum=44, hidden_by=["named_bowl"], approach=(72, 176)),
        thing("named_bowl", BOWL, action="place:bowl", touch_minimum=44, decoration=True, upgrade="named_bowl", feet="bowl", approach=(72, 176)),
        thing("sofa", SOFA, action="place:sofa", upgrade="sofa", approach=(170, 356)),
        # As caminhas melhores (e a tigela com nome) se compram pelo painel do lugar: "decoration" tira o "+" delas.
        thing("dog_bed", BED, action="place:bed", upgrade="dog_bed", hidden_by=["bed_soft", "bed_luxe"], approach=(-129, 288)),
        thing("bed_soft", BED, action="place:bed", upgrade="bed_soft", decoration=True, hidden_by=["bed_luxe"], approach=(-129, 288)),
        thing("bed_luxe", BED, action="place:bed", upgrade="bed_luxe", decoration=True, approach=(-129, 288)),
        reward("arrival_box", BOX),
        reward("laundry_basket", (-392, 290)),
        reward("toy_basket", (118, 440)),
        thing("blender", BLENDER, action="place:blender", label="Liquidificador", label_pos=(BLENDER[0], BLENDER[1] - 64), upgrade="blender", station="blender",
              touch_minimum=44, busy_sprite=ART + "blender_on.png", busy_shake=True, approach=(66, 118), z_index=1),
    ]
    x0, y0, w, h = PAINT
    return {
        "background": ART + "room.webp",
        "background_size": list(CONTENT),
        "background_bleed": [-x0 - ORIGIN[0], -y0 - ORIGIN[1], x0 + w + ORIGIN[0] - CONTENT[0], y0 + h + ORIGIN[1] - CONTENT[1]],
        "backdrop": {"sky": ["#c0e2f3", "#c0e2f3"], "ground": "#8e796b", "clouds": False},
        "framing": "content_width",
        "framing_width": 410,
        "view_center": at(-50, 130),
        "zoom_cover": True,
        "zoom_cover_inset": [84, 84],
        "depth_sort": True,
        "floor": poly([(0, 14), (446, 271), (0, 529), (-446, 271)]),
        "obstacles": [
            {"id": "counter", "polygon": poly([(-106, 38), (-66, 64), (0, 32), (67, 66), (110, 40), (0, -24)])},
            {"id": "table", "polygon": poly([(84, 80), (190, 133), (232, 110), (118, 56)])},
            {"id": "sideboard", "polygon": poly([(238, 188), (400, 273), (432, 254), (270, 160)])},
            {"id": "plant_left", "polygon": poly(oval(27, 15, 0), (-440, 260))},
            {"id": "plant_right", "polygon": poly(oval(27, 15, 0), (442, 260))},
        ],
        "zones": [{
            "id": "door", "action": "place:door", "label": "Sítio", "label_pos": at(-312, -30),
            "requirements": {"quests": ["growth_1_puppy"]},
            "polygon": poly([(-361, 25), (-265, -28), (-265, 141), (-361, 195)]),
        }],
        "objects": objects,
        "spots": [
            {"pos": at(-40, 330), "do": "lie", "face": "se"},
            {"pos": at(52, 372), "do": "sit", "face": "sw"},
            {"pos": at(-62, 205), "do": "sniff", "face": "ne"},
            {"pos": at(-296, 238), "do": "sit", "face": "nw"},
            {"pos": at(332, 296), "do": "look", "face": "ne"},
            {"pos": at(118, 236), "do": "sit", "face": "sw"},
            {"pos": at(-60, 420), "do": "lie", "face": "se"},
        ],
        "points": {
            "dog_start": at(-15, 372),
            "npc_lais": at(-78, 230),
            "door_in": at(-286, 226),
            "bowl": at(72, 172),
            "sleep": at(SOFA[0] - 34, SOFA[1] - 52),
            "sleep_approach": at(170, 356),
            "bed_sleep": at(BED[0], BED[1] - 20),
            "bed_approach": at(-129, 288),
            "friend_visit": at(60, 330),
        },
        "dog_scale": 1.35,
        "navigation_margin": 8,
        "floor_squash": 0.577,
        "iso_figures": True,
    }


def dumps(data: dict) -> str:
    """JSON de 2 espaços com as listas de coordenadas numa linha só (padrão do repositório)."""
    def value(v, pad: str) -> str:
        flat = json.dumps(v, ensure_ascii=False)
        if not isinstance(v, (dict, list)) or len(flat) <= 100 or (isinstance(v, list) and v and isinstance(v[0], list)):
            return flat
        inner = pad + "  "
        if isinstance(v, dict):
            return "{\n" + ",\n".join(f"{inner}{json.dumps(k, ensure_ascii=False)}: {value(x, inner)}" for k, x in v.items()) + "\n" + pad + "}"
        return "[\n" + ",\n".join(inner + value(x, inner) for x in v) + "\n" + pad + "]"
    return value(data, "") + "\n"


def main() -> None:
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--out", type=Path, default=GAME)
    options = args.parse_args()
    text = dumps(room())
    json.loads(text)
    options.out.write_text(text, encoding="utf-8", newline="\n")
    print(options.out, len(text), "bytes")


if __name__ == "__main__":
    main()
