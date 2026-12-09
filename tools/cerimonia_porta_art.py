"""Recorta a arte da cerimônia "Marca na porta" (Scenario) para game/assets/sprites/ui/ceremony/.
Uso: py -X utf8 -I tools/cerimonia_porta_art.py   (depois: godot --import e mipmaps/generate=true nos .import)
Fonte: tools/art/cerimonia_porta/fonte/fundo.png e pecas.png (fundo transparente com halos)."""
import os
from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTE = os.path.join(RAIZ, "tools", "art", "cerimonia_porta", "fonte")
SAIDA = os.path.join(RAIZ, "game", "assets", "sprites", "ui", "ceremony")
os.makedirs(SAIDA, exist_ok=True)

# Fundo: cena opaca reduzida (~1,5x a tela), em WebP para não pesar no PCK.
fundo = Image.open(os.path.join(FONTE, "fundo.png")).convert("RGB")
w = 720
fundo = fundo.resize((w, round(fundo.height * w / fundo.width)), Image.LANCZOS)
fundo.save(os.path.join(SAIDA, "door_bg.webp"), quality=90, method=6)

# Peças: caixas à mão (em volta de cada componente), depois aparado pelo alfa e reduzido.
PECAS = {
    "hand": ((690, 60, 1510, 660), 460),
    "paw": ((100, 560, 350, 800), 96),
    "leaf_1": ((480, 560, 680, 840), 72),
    "leaf_2": ((780, 570, 990, 820), 72),
    "leaf_3": ((1050, 560, 1210, 830), 72),
    "heart_big": ((100, 840, 340, 1050), 80),
    "heart_small": ((415, 890, 570, 1040), 56),
    "spark_big": ((680, 830, 910, 1070), 80),
    "spark_small": ((1005, 870, 1175, 1050), 56),
    "burst": ((160, 1060, 540, 1450), 420),
    "tag": ((690, 1160, 1440, 1400), 300),
}
pecas = Image.open(os.path.join(FONTE, "pecas.png")).convert("RGBA")
# A caixa da mão pega a ponta das folhas de baixo: apaga essa faixa antes de recortar (a manga fica em x > 1215).
from PIL import ImageDraw
ImageDraw.Draw(pecas).rectangle((690, 520, 1215, 700), fill=(0, 0, 0, 0))
for nome, (caixa, largura) in PECAS.items():
    recorte = pecas.crop(caixa)
    corte = recorte.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
    recorte = recorte.crop(corte)
    altura = round(recorte.height * largura / recorte.width)
    recorte = recorte.resize((largura, altura), Image.LANCZOS)
    recorte.save(os.path.join(SAIDA, nome + ".png"), optimize=True)
    if nome == "hand":
        # Ponta do lápis = pixel opaco mais à esquerda (fração do recorte).
        a = recorte.getchannel("A")
        melhor = None
        for x in range(recorte.width):
            for y in range(recorte.height):
                if a.getpixel((x, y)) > 200:
                    melhor = (x, y); break
            if melhor: break
        print("ponta do lapis:", melhor, "de", recorte.size, "=", melhor[0] / recorte.width, melhor[1] / recorte.height)
    print(nome, recorte.size)

# Placa de madeira das janelas v2: recorte da placa do topo de cv_frame (game/assets/sprites/ui/cook_v2/cv_frame.png).
frame = Image.open(os.path.join(RAIZ, "game", "assets", "sprites", "ui", "cook_v2", "cv_frame.png")).convert("RGBA")
placa = frame.crop((158, 0, 460, 96))
# O creme do miolo que aparece nos cantos de baixo vira transparente (a madeira é bem mais escura).
pixels = placa.load()
for y in range(placa.height):
    for x in range(placa.width):
        r, g, b, a = pixels[x, y]
        if a and min(r, g, b) >= 190 and r >= 235:
            pixels[x, y] = (r, g, b, 0)
placa.save(os.path.join(SAIDA, "plaque.png"), optimize=True)
print("plaque", placa.size)
