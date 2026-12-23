"""Moldura enxuta da cozinha: tira a placa de titulo de `cv_frame.png` e deixa so a viga de madeira e as folhas.

  py -X utf8 -I tools/cook_slim_frame_art.py   (depois: --import no Godot, mipmaps/generate=true)
Mesmo tamanho e mesmas bordas da peca original (so o alto muda), para usar as mesmas medidas do CookV2.
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
DIR = ROOT / "game/assets/sprites/ui/cook_v2"
X0, X1 = 150, 470      # colunas ocupadas pela placa (com a sombra)
SRC0, SRC1 = 108, 146  # trecho liso da viga, entre as folhas e a placa
BAND = 112             # linhas do alto refeitas

im = Image.open(DIR / "cv_frame.png").convert("RGBA")
src = im.crop((SRC0, 0, SRC1, BAND))
flip = src.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
x, k = X0, 0
while x < X1:
    piece = (flip if k % 2 == 0 else src).crop((0, 0, min(SRC1 - SRC0, X1 - x), BAND))
    im.paste(piece, (x, 0))
    x += piece.width
    k += 1
out = DIR / "cv_frame_slim.png"
im.save(out)
a = im.getchannel("A").point(lambda v: 255 if v > 200 else 0)
print(out.name, im.size, "borda", a.getbbox())
bg = Image.new("RGBA", im.size, (120, 170, 200, 255)); bg.alpha_composite(im)
bg.crop((0, 0, im.width, 220)).save(ROOT / "tools/art/cozinha_v3/previa_moldura.png")
