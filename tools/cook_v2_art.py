"""Recorta as peças da cozinha nova (fogão v2) (requer Pillow).

Fontes geradas no Scenario (modelo gpt-image-2.5-sunburst, referência = proposta_b2_2.png aprovada pelo
Vitor em 02/12/2026) em tools/art/cozinha_v2/fonte/:
  pecas_moldura.png  fundo branco: moldura vazia com folhas e placa, prateleira da fila, tábua do
                     detalhe, X de madeira
  pecas_ui.png       fundo transparente: espaços da fila, selos, bolinhas de tipo, seta, barra de
                     filtro, cartões de prato, ✓ / !, barra de rolagem, cartão de ingrediente,
                     pílulas e os dois botões grandes

Fundo branco: vira transparente por preenchimento a partir da borda (mesmo método de
tools/recipe_book_art.py). Fundo transparente: só limpa o alfa (abaixo de 8 = 0, acima de 240 = 255).
Saída em game/assets/sprites/ui/cook_v2/cv_<nome>.png (depois: --import e mipmaps/generate=true).

Uso: py -X utf8 -I tools/cook_v2_art.py
"""
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageMath

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / 'tools/art/cozinha_v2/fonte'
OUT = ROOT / 'game/assets/sprites/ui/cook_v2'

# nome: (arquivo, (x0, y0, x1, y1) da região na fonte, limiar do branco; 0 = fonte já transparente)
PIECES = {
    'frame': ('pecas_moldura.png', (0, 50, 630, 1462), 40),
    'shelf': ('pecas_moldura.png', (611, 242, 1022, 390), 40),
    'plank': ('pecas_moldura.png', (610, 534, 1022, 698), 40),
    'close': ('pecas_moldura.png', (734, 874, 894, 1034), 40),
    'slot': ('pecas_ui.png', (38, 50, 254, 262), 0),
    'slot_free': ('pecas_ui.png', (294, 54, 502, 258), 0),
    'slot_locked': ('pecas_ui.png', (538, 54, 754, 262), 0),
    'ready_pill': ('pecas_ui.png', (782, 122, 990, 202), 0),
    'tab': ('pecas_ui.png', (82, 278, 294, 490), 0),
    'tab_on': ('pecas_ui.png', (378, 278, 594, 490), 0),
    'arrow': ('pecas_ui.png', (722, 294, 902, 474), 0),
    'filter': ('pecas_ui.png', (38, 502, 654, 610), 0),
    'filter_on': ('pecas_ui.png', (658, 502, 986, 610), 0),
    'card': ('pecas_ui.png', (50, 626, 278, 914), 0),
    'card_on': ('pecas_ui.png', (338, 626, 566, 918), 0),
    'check': ('pecas_ui.png', (626, 698, 782, 854), 0),
    'alert': ('pecas_ui.png', (818, 698, 974, 854), 0),
    'scroll_track': ('pecas_ui.png', (94, 926, 166, 1346), 0),
    'scroll_thumb': ('pecas_ui.png', (298, 950, 366, 1118), 0),
    'scroll_up': ('pecas_ui.png', (542, 950, 638, 1018), 0),
    'scroll_down': ('pecas_ui.png', (542, 1066, 638, 1138), 0),
    'ingredient': ('pecas_ui.png', (246, 1154, 426, 1334), 0),
    'pill_ok': ('pecas_ui.png', (482, 1210, 706, 1302), 0),
    'pill_missing': ('pecas_ui.png', (758, 1210, 982, 1302), 0),
    'button_green': ('pecas_ui.png', (42, 1354, 514, 1482), 0),
    'button_yellow': ('pecas_ui.png', (526, 1354, 982, 1482), 0),
    # aba Inventar (pecas_inventar.png, fundo transparente)
    'tag_legume': ('pecas_inventar.png', (12, 168, 180, 254), 0),
    'tag_grain': ('pecas_inventar.png', (178, 168, 344, 254), 0),
    'tag_fruit': ('pecas_inventar.png', (342, 168, 508, 254), 0),
    'tag_protein': ('pecas_inventar.png', (506, 168, 672, 254), 0),
    'tag_dairy': ('pecas_inventar.png', (670, 168, 838, 254), 0),
    'tag_free': ('pecas_inventar.png', (838, 168, 1008, 254), 0),
    'mystery_bowl': ('pecas_inventar.png', (26, 326, 300, 584), 0),
    'ribbon_new': ('pecas_inventar.png', (320, 400, 652, 536), 0),
    'pill_neutral': ('pecas_inventar.png', (666, 422, 830, 510), 0),
    'pill_gold': ('pecas_inventar.png', (834, 422, 1004, 510), 0),
    'button_locked': ('pecas_inventar.png', (126, 642, 898, 792), 0),
    'tray': ('pecas_inventar.png', (20, 862, 1006, 1060), 0),
    'card_out': ('pecas_inventar.png', (370, 1110, 658, 1394), 0),
    # livro de receitas (pecas_livro.png, fundo transparente)
    'bar_trough': ('pecas_livro.png', (26, 80, 1000, 212), 0),
    'bar_fill': ('pecas_livro.png', (206, 280, 820, 394), 0),
    'page': ('pecas_livro.png', (248, 454, 484, 724), 0),
    'page_empty': ('pecas_livro.png', (544, 454, 778, 728), 0),
    'chef_badge': ('pecas_livro.png', (402, 758, 622, 976), 0),
}
# Retângulos pintados de branco antes de recortar (a moldura encosta na prateleira e na tábua).
ERASE = {
    'frame': [(608, 236, 1024, 392), (608, 530, 1024, 702)],
}
# Colunas copiadas da vizinha da esquerda (tira o divisor do meio da barra de filtro: o jogo desenha
# um divisor por opção).
CLONE_COLUMNS = {
    'filter': (340, 356, 14),
}
# Peças espelhadas: fica a metade esquerda (colunas 0..centro) e a direita vira o espelho dela.
# A moldura veio com a placa ~6 px para a direita da madeira; espelhada fica simétrica.
MIRROR = {
    'frame': 308,
}
PAD = 6
FLOOR = 6


def cut_white(image: Image.Image, box: tuple, limit: int) -> Image.Image:
    region = image.crop(box).convert('RGB')
    canvas = Image.new('RGB', (region.width + PAD * 2, region.height + PAD * 2), (255, 255, 255))
    canvas.paste(region, (PAD, PAD))
    inverted = ImageChops.invert(canvas)
    r, g, b = inverted.split()
    dist = ImageChops.lighter(ImageChops.lighter(r, g), b)
    flood = dist.point(lambda v: min(v, 254))
    ImageDraw.floodfill(flood, (0, 0), 255, thresh=limit)
    outside = flood.point(lambda v: 255 if v == 255 else 0)
    ramp = dist.point(lambda v: max(0, min(255, int((v - FLOOR) * 255 / max(limit - FLOOR, 1)))))
    alpha = Image.composite(ramp, Image.new('L', canvas.size, 255), outside)
    channels = []
    for channel in canvas.split():
        fixed = ImageMath.lambda_eval(
            lambda e: e['convert'](255 - (255 - e['c']) * 255 / e['max'](e['a'], 1), 'L'),
            c=channel, a=alpha)
        channels.append(Image.composite(fixed, channel, outside))
    piece = Image.merge('RGBA', (*channels, alpha))
    bbox = alpha.point(lambda v: 255 if v > 8 else 0).getbbox()
    return piece.crop(bbox) if bbox else piece


def cut_alpha(image: Image.Image, box: tuple) -> Image.Image:
    piece = image.crop(box).convert('RGBA')
    r, g, b, a = piece.split()
    a = a.point(lambda v: 0 if v <= 8 else (255 if v >= 240 else v))
    piece = Image.merge('RGBA', (r, g, b, a))
    bbox = a.point(lambda v: 255 if v > 8 else 0).getbbox()
    return piece.crop(bbox) if bbox else piece


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    sources: dict[str, Image.Image] = {}
    for name, (file, box, limit) in PIECES.items():
        if file not in sources:
            sources[file] = Image.open(SRC / file)
        image = sources[file]
        if name in ERASE:
            image = image.copy()
            draw = ImageDraw.Draw(image)
            for rect in ERASE[name]:
                draw.rectangle(rect, fill=(255, 255, 255, 255))
        if name in CLONE_COLUMNS:
            image = image.copy()
            x0, x1, shift = CLONE_COLUMNS[name]
            strip = image.crop((x0 - shift, box[1], x1 - shift, box[3]))
            image.paste(strip, (x0, box[1]))
        piece = cut_white(image, box, limit) if limit else cut_alpha(image, box)
        if name in MIRROR:
            c = MIRROR[name]
            half = piece.crop((0, 0, c + 1, piece.height))
            piece = Image.new('RGBA', (2 * (c + 1), piece.height))
            piece.paste(half, (0, 0))
            piece.paste(half.transpose(Image.FLIP_LEFT_RIGHT), (c + 1, 0))
        piece.save(OUT / ('cv_%s.png' % name))
        print('%-14s %4d x %-4d' % (name, piece.width, piece.height))


if __name__ == '__main__':
    main()
