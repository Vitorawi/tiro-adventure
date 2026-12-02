"""Recorta as peças do Livro de receitas novo (requer Pillow).

Fontes geradas no Figma (modelo gpt-image-2.5-sunburst) em tools/art/receitas_v2/fonte/:
  pecas_ui.png       cartão, cartão escolhido, aba redonda, aba escolhida, pílula larga, segmento,
                     trilho e preenchimento da barra, X de madeira, chapéu de cozinheiro
  pecas_tigelas.png  uma tigela por tipo de prato (papinha, sopinha, mingau, petisco, biscoito) e a
                     tigela da receita nova

O fundo branco vira transparente por preenchimento a partir da borda de cada peça (o branco de dentro,
como o da tigela de louça ou o do chapéu, fica). A borda ganha alfa suave pela distância ao branco e a
cor é "despremultiplicada" do branco, para não sobrar halo claro. Saída em
game/assets/sprites/ui/recipe_book/rb_<nome>.png (depois: --import e mipmaps/generate=true).

Uso: py -X utf8 -I tools/recipe_book_art.py
"""
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageMath

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / 'tools/art/receitas_v2/fonte'
OUT = ROOT / 'game/assets/sprites/ui/recipe_book'

# nome: (arquivo, (x0, y0, x1, y1) da região na fonte, limiar do branco, largura máxima da saída)
PIECES = {
    'card': ('pecas_ui.png', (140, 30, 495, 465), 40, 0),
    'card_on': ('pecas_ui.png', (515, 20, 895, 475), 110, 0),
    'tab': ('pecas_ui.png', (210, 485, 465, 740), 40, 0),
    'tab_on': ('pecas_ui.png', (540, 480, 815, 750), 110, 0),
    'pill': ('pecas_ui.png', (60, 750, 965, 925), 40, 0),
    'segment': ('pecas_ui.png', (325, 920, 700, 1052), 60, 0),
    'track': ('pecas_ui.png', (95, 1052, 925, 1128), 40, 0),
    'fill': ('pecas_ui.png', (95, 1132, 925, 1210), 60, 0),
    'close': ('pecas_ui.png', (255, 1245, 485, 1475), 40, 0),
    'chef_hat': ('pecas_ui.png', (510, 1220, 805, 1500), 22, 0),
    'bowl_papinha': ('pecas_tigelas.png', (20, 40, 500, 480), 30, 320),
    'bowl_sopinha': ('pecas_tigelas.png', (530, 40, 1010, 480), 22, 320),
    'bowl_mingau': ('pecas_tigelas.png', (1040, 40, 1520, 480), 30, 320),
    'bowl_petisco': ('pecas_tigelas.png', (20, 540, 500, 1000), 30, 320),
    'bowl_biscoito': ('pecas_tigelas.png', (530, 540, 1010, 1000), 30, 320),
    'bowl_new': ('pecas_tigelas.png', (1040, 560, 1520, 1000), 26, 320),
}
PAD = 6
FLOOR = 6


def cut(image: Image.Image, box: tuple, limit: int) -> Image.Image:
    region = image.crop(box).convert('RGB')
    canvas = Image.new('RGB', (region.width + PAD * 2, region.height + PAD * 2), (255, 255, 255))
    canvas.paste(region, (PAD, PAD))
    # Distância ao branco: o maior "quanto falta para 255" entre os três canais.
    inverted = ImageChops.invert(canvas)
    r, g, b = inverted.split()
    dist = ImageChops.lighter(ImageChops.lighter(r, g), b)
    flood = dist.point(lambda v: min(v, 254))
    ImageDraw.floodfill(flood, (0, 0), 255, thresh=limit)
    outside = flood.point(lambda v: 255 if v == 255 else 0)
    # Fora: alfa pela distância ao branco (0 no branco, 255 a partir do limiar). Dentro: opaco.
    # O branco da fonte tem ruído de 1–3 tons: abaixo de FLOOR é fundo puro.
    ramp = dist.point(lambda v: max(0, min(255, int((v - FLOOR) * 255 / max(limit - FLOOR, 1)))))
    alpha = Image.composite(ramp, Image.new('L', canvas.size, 255), outside)
    # Despremultiplica do branco onde o alfa é parcial: c = 255 - (255 - c) * 255 / a.
    channels = []
    for channel in canvas.split():
        fixed = ImageMath.lambda_eval(
            lambda e: e['convert'](255 - (255 - e['c']) * 255 / e['max'](e['a'], 1), 'L'),
            c=channel, a=alpha)
        channels.append(Image.composite(fixed, channel, outside))
    piece = Image.merge('RGBA', (*channels, alpha))
    bbox = alpha.point(lambda v: 255 if v > 8 else 0).getbbox()
    return piece.crop(bbox) if bbox else piece


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    sources: dict[str, Image.Image] = {}
    for name, (file, box, limit, max_width) in PIECES.items():
        if file not in sources:
            sources[file] = Image.open(SRC / file)
        piece = cut(sources[file], box, limit)
        if max_width and piece.width > max_width:
            height = round(piece.height * max_width / piece.width)
            piece = piece.resize((max_width, height), Image.LANCZOS)
        piece.save(OUT / ('rb_%s.png' % name))
        print('%-14s %4d x %-4d' % (name, piece.width, piece.height))


if __name__ == '__main__':
    main()
