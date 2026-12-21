"""Monta a foto "A turma completa" do Álbum (a_whole_turma.png, 768x768) sem arte nova: fundo da Praça
(tools/art/praca_e_mata/fonte/P7_praca_far.jpg) + os seis amigos sentados (ui/leash/friend_<id>_sit.png) + o Tiro.
Uso: py -X utf8 -I tools/turma_photo.py [saida.png]"""
import sys
from PIL import Image, ImageDraw, ImageFilter

ROOT = __file__.replace("\\", "/").rsplit("/tools/", 1)[0]
LEASH = ROOT + "/game/assets/sprites/ui/leash/"
OUT = sys.argv[1] if len(sys.argv) > 1 else ROOT + "/game/assets/sprites/ui/album/illustrated/a_whole_turma.png"
SIZE = 768

bg = Image.open(ROOT + "/tools/art/praca_e_mata/fonte/P7_praca_far.jpg").convert("RGBA")
side = bg.height
left = (bg.width - side) // 2 + 60
bg = bg.crop((left, 0, left + side, side)).resize((SIZE, SIZE), Image.LANCZOS)


def sprite(name, scale):
    im = Image.open(LEASH + name).convert("RGBA")
    box = im.getbbox()
    im = im.crop(box)
    return im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)


def put(canvas, im, foot_x, foot_y):
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    w = int(im.width * 0.8)
    ImageDraw.Draw(shadow).ellipse((foot_x - w // 2, foot_y - 10, foot_x + w // 2, foot_y + 12), fill=(30, 50, 20, 110))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(5)))
    canvas.alpha_composite(im, (foot_x - im.width // 2, foot_y - im.height))


# (arquivo, escala, x dos pés, y dos pés): fundo atrás, frente depois (cada fila da esquerda para a direita)
ROWS = [
    [("friend_fred_sit.png", 1.45, 170, 500), ("friend_nuvem_sit.png", 1.4, 385, 492), ("friend_pipoca_sit.png", 1.4, 600, 500)],
    [("friend_pacoca_sit.png", 1.5, 120, 705), ("tiro_proud.png", 1.1, 295, 712), ("friend_mel_sit.png", 1.5, 470, 708), ("friend_bolota_sit.png", 1.35, 650, 705)],
]
for row in ROWS:
    for name, scale, x, y in row:
        put(bg, sprite(name, scale), x, y)
bg.convert("RGB").save(OUT)
print("OK", OUT)
