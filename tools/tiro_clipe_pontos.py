#!/usr/bin/env python3
"""Pontos do chapeu, da bandana e da boca em cada quadro dos clipes do Tiro (fonte/clipes/pontos.json).

Entrada: a medida da cabeca por quadro (angulo, escala, x e y do meio da cabeca na tela de 960 px), vinda do rastreio, mais os
quadros em que ele esta de lado, de costas ou deitado, marcados a mao. `tiro_jogo_art.py` leva os pontos para o jogo.
Uso: python3 tools/tiro_clipe_pontos.py <medidas.json>
"""
import json
import math
import sys
from pathlib import Path

FOLDER = Path(__file__).resolve().parent / "art" / "tiro" / "jogo" / "fonte" / "clipes"
HAT, MOUTH, NECK = -136.0, 106.0, 147.0   # do meio da cabeca, no Tiro sentado de frente


def lerp(a, b, t):
    return a + (b - a) * t


def front(row: list, drop: float) -> dict:
    """De frente: tudo anda junto com a cabeca. `drop` = quanto ela desce ate ele estar deitado (0 = nunca deita)."""
    angle, k, x, y = row
    r = math.radians(angle)
    at = lambda d: [round(x - d * k * math.sin(r)), round(y + d * k * math.cos(r))]
    t = min(max((y - 500) / 200, 0), 1) * drop
    neck = at(lerp(NECK, 108, t))
    return {"hat": [*at(HAT), angle, k], "mouth": at(MOUTH), "neck": [*neck, round(angle * 0.5, 1), 1, round(lerp(1, 0.42, t), 2)]}


def hand(hat, mouth, neck, back=False) -> dict:
    out = {"hat": [*hat, 1.0], "mouth": list(mouth or hat[:2]), "neck": list(neck)}
    return {**out, "back": True} if back else out


L, R, B = (20, .62, 1), (-20, .62, 1), (0, .95, 1)
SPIN = {
    3: hand((317, 388, -4), (341, 624), (385, 668, 10, .85, 1)), 4: hand((310, 372, -4), (300, 620), (350, 655, 15, .7, 1)),
    5: hand((273, 356, -4), (217, 612), (353, 636, *L)), 6: hand((241, 370, -4), (190, 615), (331, 636, *L)),
    7: hand((239, 370, -4), (163, 622), (309, 640, *L)), 8: hand((257, 370, -4), (177, 630), (331, 636, *L)),
    9: hand((285, 362, -4), (185, 606), (355, 632, *L)), 10: hand((313, 364, -2), None, (363, 540, *B), True),
    11: hand((371, 360, 0), None, (421, 545, *B), True), 12: hand((379, 362, 0), None, (419, 552, *B), True),
    13: hand((467, 364, 0), None, (462, 560, 0, 1.1, 1), True), 14: hand((495, 364, 0), None, (500, 560, 0, 1.1, 1), True),
    15: hand((563, 372, 0), None, (543, 552, *B), True), 16: hand((621, 370, 2), None, (591, 548, *B), True),
    17: hand((669, 366, 4), (759, 592), (599, 632, *R)), 18: hand((697, 366, 4), (787, 612), (617, 632, *R)),
    19: hand((655, 366, 4), (755, 606), (605, 642, *R)), 20: hand((643, 364, 4), (697, 614), (603, 650, -15, .75, 1)),
    21: hand((631, 366, 3), (641, 614), (601, 660, -10, .85, 1)), 22: hand((579, 370, 2), (585, 620), (569, 660, -5, 1, 1)),
}
ROLL = {
    0: hand((458, 299, 0), (458, 571), (458, 611, 0, 1, 1)), 1: hand((454, 295, 3), (424, 541), (434, 601, 2, 1, 1)),
    2: hand((384, 415, 6), (328, 661), (348, 700, 4, 1, .5)), 3: hand((344, 461, 3), (318, 701), (334, 732, 2, 1, .42)),
    4: hand((428, 401, -6), (422, 651), (432, 688, -8, 1, .5)), 5: hand((258, 491, -42), (408, 671), (452, 706, -42, 1, .7)),
    6: hand((184, 561, -68), (404, 635), (480, 651, -70, 1, .75)), 7: hand((172, 591, -75), (398, 641), (470, 661, -74, 1, .75)),
    8: hand((164, 591, -75), (398, 641), (466, 661, -74, 1, .75)), 9: hand((364, 461, 0), (362, 711), (368, 741, 0, 1, .42)),
    10: hand((428, 317, 4), (408, 575), (412, 621, 2, 1, 1)), 11: hand((454, 295, 2), (440, 541), (444, 601, 1, 1, 1)),
    12: hand((478, 321, 0), (478, 571), (484, 621, 0, 1, 1)),
}


def main() -> None:
    rows = json.loads(Path(sys.argv[1]).read_text())
    plan = json.loads((FOLDER / "clipes.json").read_text())
    out = {}
    for clip, info in plan.items():
        fixed = {"spin": SPIN, "roll": ROLL}.get(clip, {})
        out[clip] = [fixed[i] if i in fixed else front(rows[clip][i], {"lie": 1.0, "hop": 0.5, "sit": 0.5}.get(clip, 0.0))
                     for i in range(len(info["quadros"]))]
    text = json.dumps(out).replace('}], "', '}],\n "').replace('}, {"hat', '},\n  {"hat')
    (FOLDER / "pontos.json").write_text(text + "\n")


if __name__ == "__main__":
    main()
