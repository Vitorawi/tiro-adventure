"""Arte dos lugares da tela do crescer (`GrowthPlaces`), montada com a arte que o jogo já tem.

Cada lugar tem um fundo macio (desfocado e clareado, para não brigar com os desenhos dos pedidos) e um chão nítido,
onde as coisas ficam em pé. A tela não pode usar direto a arte dos minijogos (ela é baixada sob demanda, ver
`data/packs.json`), então o que ela precisa é copiado daqui para `ui/growth/`.

Uso: python3 tools/crescer_lugares_art.py    (depois: godot --headless --path game --import)
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

UI = Path(__file__).resolve().parent.parent / "game/assets/sprites/ui"
OUT = UI / "growth"
BACK = (640, 400)  # fundo macio: não precisa de mais que isso
WIDE = 900  # chão nítido: 2,2 px por unidade no painel mais largo
random.seed(7)


def abrir(nome):
    return Image.open(UI / nome)


def recorte(im, x0, y0, x1, y1, tamanho):
    w, h = im.size
    return im.convert("RGB").crop((int(x0 * w), int(y0 * h), int(x1 * w), int(y1 * h))).resize(tamanho, Image.LANCZOS)


def macio(im, cor, mistura, borrao, cor_viva=0.95):
    """Profundidade de campo: desfoca, clareia na direção da cor do lugar e some um pouco mais embaixo."""
    im = ImageEnhance.Color(im.filter(ImageFilter.GaussianBlur(borrao))).enhance(cor_viva)
    folha = Image.new("RGB", im.size, cor)
    mapa = Image.linear_gradient("L").resize(im.size).point(lambda v: int(255 * (mistura + (0.22 * v / 255))))
    return Image.composite(folha, im, mapa)


def salvar(im, nome, qualidade=88):
    destino = OUT / nome
    if destino.suffix == ".webp":
        im.save(destino, quality=qualidade, method=6)
    else:
        im.save(destino)
    print(nome, im.size, destino.stat().st_size // 1024, "KB")


# --- Fundos -----------------------------------------------------------------------------------------------------

def fundos():
    cozinha = recorte(abrir("cook_together/v3/kitchen.png"), 0, 0.0, 1, 0.29, BACK)
    salvar(macio(cozinha, (255, 240, 214), 0.34, 5), "back_cozinha.webp")
    quintal = recorte(abrir("trick/play/field_aula.webp"), 0, 0.14, 1, 0.42, BACK)
    salvar(macio(quintal, (240, 250, 214), 0.36, 5), "back_quintal.webp")
    palco = recorte(abrir("trick/play/field_show.webp"), 0.17, 0.30, 0.83, 0.48, BACK)
    salvar(macio(palco, (255, 222, 200), 0.30, 6), "back_palco.webp")
    praca = recorte(abrir("leash/bg_park_loop_far.webp"), 0.06, 0.02, 0.80, 0.66, BACK)
    salvar(macio(praca, (232, 248, 244), 0.34, 5), "back_praca.webp")
    casa = recorte(abrir("missions/room_soft.png"), 0, 0.02, 1, 0.36, BACK)
    salvar(macio(casa, (255, 244, 226), 0.24, 3, 1.15), "back_casa.webp")
    festa = Image.new("RGB", BACK, (255, 214, 228))
    raios(festa)
    salvar(festa, "back_presente.webp")
    dia = macio(recorte(abrir("day/day.webp"), 0, 0.12, 1, 0.74, BACK), (255, 246, 214), 0.26, 4)
    noite = macio(recorte(abrir("day/night.webp"), 0, 0.12, 1, 0.74, BACK), (150, 160, 232), 0.20, 4, 1.05)
    salvar(meio_a_meio(dia, noite), "back_dia.webp")


def campo():
    """O gramado da página inteira: a cidadezinha enevoada em cima e a grama clareando até sumir atrás dos painéis."""
    origem = abrir("yard/ball/field.webp").convert("RGB")
    largo, alto = 720, 1840
    im = origem.resize((largo, round(origem.height * largo / origem.width)), Image.LANCZOS)
    folha = Image.new("RGB", (largo, alto), im.getpixel((largo // 2, im.height - 40)))
    folha.paste(im, (0, 0))
    claro = Image.new("L", (1, alto))
    for y in range(alto):
        claro.putpixel((0, y), int(255 * (0.10 + 0.52 * min(1.0, max(0.0, (y - 560) / 420)))))
    folha = Image.composite(Image.new("RGB", folha.size, (246, 248, 214)), folha, claro.resize(folha.size))
    salvar(folha, "meadow.webp", 86)


def meio_a_meio(dia, noite):
    """O dia à esquerda e a noite à direita, com a emenda inclinada e macia."""
    w, h = dia.size
    mapa = Image.new("L", (w, h))
    ImageDraw.Draw(mapa).polygon([(w * 0.56, 0), (w, 0), (w, h), (w * 0.44, h)], fill=255)
    return Image.composite(noite, dia, mapa.filter(ImageFilter.GaussianBlur(w * 0.018)))


def raios(im):
    """Fundo de presente: raios claros saindo do centro e confete bem suave."""
    w, h = im.size
    camada = Image.new("L", (w, h))
    lapis = ImageDraw.Draw(camada)
    centro = (w / 2, h * 0.52)
    for i in range(12):
        a, b = math.tau * i / 12, math.tau * (i + 0.5) / 12
        lapis.polygon([centro, (centro[0] + 900 * math.cos(a), centro[1] + 900 * math.sin(a)),
                       (centro[0] + 900 * math.cos(b), centro[1] + 900 * math.sin(b))], fill=120)
    im.paste((255, 238, 243), (0, 0), camada.filter(ImageFilter.GaussianBlur(5)))
    brilho = Image.new("L", (w, h))
    ImageDraw.Draw(brilho).ellipse([w * 0.18, -h * 0.1, w * 0.82, h * 1.1], fill=190)
    im.paste((255, 247, 238), (0, 0), brilho.filter(ImageFilter.GaussianBlur(60)))
    for _ in range(26):
        x, y, r = random.uniform(0, w), random.uniform(0, h), random.uniform(5, 9)
        cor = random.choice([(255, 196, 120), (150, 208, 240), (250, 168, 196), (176, 222, 150)])
        pinta = Image.new("L", (w, h))
        ImageDraw.Draw(pinta).rounded_rectangle([x, y, x + r * 1.7, y + r], 3, fill=150)
        im.paste(cor, (0, 0), pinta.rotate(random.uniform(0, 180), center=(x, y)))


# --- Chãos ------------------------------------------------------------------------------------------------------

def tabua(altura, tinta=None, forca=0.0):
    """A bancada da banca em tira: tampo claro, frente mais escura e contorno."""
    im = abrir("market/counter_top.png").convert("RGB").resize((WIDE, altura), Image.LANCZOS)
    if tinta:
        im = Image.blend(im, ImageChops.multiply(im, Image.new("RGB", im.size, tinta)), forca)
    return im


def chaos():
    prateleira = tabua(62)
    lapis = ImageDraw.Draw(prateleira)
    lapis.rectangle([0, 0, WIDE, 4], fill=(120, 62, 22))
    lapis.rectangle([0, 57, WIDE, 62], fill=(104, 50, 16))
    salvar(prateleira, "ground_cozinha.webp", 90)
    palco = tabua(190, (255, 206, 190), 0.5)
    ImageDraw.Draw(palco).rectangle([0, 0, WIDE, 5], fill=(112, 48, 22))
    salvar(palco, "ground_palco.webp", 88)
    grama(1.0, (196, 236, 96), 0.42, "ground_quintal.png")
    grama(1.0, (150, 214, 120), 0.30, "ground_praca.png")
    dia = recorte(abrir("day/day.webp"), 0, 0.75, 1, 0.98, (WIDE, 200))
    noite = recorte(abrir("day/night.webp"), 0, 0.75, 1, 0.98, (WIDE, 200))
    noite = Image.blend(noite, Image.new("RGB", noite.size, (150, 150, 236)), 0.22)
    deck = meio_a_meio(dia, noite)
    ImageDraw.Draw(deck).rectangle([0, 0, WIDE, 5], fill=(98, 50, 30))
    salvar(deck, "ground_dia.webp", 88)
    casa = tabua(190, (255, 236, 214), 0.4)
    ImageDraw.Draw(casa).rectangle([0, 0, WIDE, 5], fill=(134, 78, 36))
    salvar(casa, "ground_casa.webp", 88)
    toalha()


def grama(_escala, cor, forca, nome):
    """Gramado do passeio com a beirada de cima em tufinhos e contorno, como a grama do resto do jogo."""
    alto, topo = 200, 26
    textura = abrir("leash/bg_park_loop_ground.webp").convert("RGB").crop((0, 0, WIDE, 256)).resize((WIDE, alto + topo), Image.LANCZOS)
    textura = Image.blend(textura, Image.new("RGB", textura.size, cor), forca)
    k = 3
    corte = Image.new("L", (WIDE * k, (alto + topo) * k))
    lapis = ImageDraw.Draw(corte)
    lapis.rectangle([0, topo * k, WIDE * k, (alto + topo) * k], fill=255)
    x = -10.0
    while x < WIDE + 10:
        largo, alta = random.uniform(11, 20), random.uniform(8, 21)
        tomba = random.uniform(-6, 6)
        lapis.polygon([(x * k, (topo + 2) * k), ((x + largo / 2 + tomba) * k, (topo - alta) * k), ((x + largo) * k, (topo + 2) * k)], fill=255)
        x += largo * 0.62
    corte = corte.resize((WIDE, alto + topo), Image.LANCZOS)
    contorno = corte.filter(ImageFilter.MaxFilter(5))
    fim = Image.new("RGBA", (WIDE, alto + topo), (58, 104, 24, 0))
    fim.putalpha(contorno)
    fim.paste(textura, (0, 0), corte)
    # Luz na pontinha dos tufos.
    luz = ImageChops.subtract(corte, ImageChops.offset(corte, 0, 7))
    fim.paste((236, 252, 168), (0, 0), luz.point(lambda v: v // 2))
    salvar(fim, nome)


def toalha():
    """Mesa de presente: toalha rosa com barrado em ondas."""
    alto, k = 200, 3
    im = Image.new("RGBA", (WIDE * k, alto * k))
    lapis = ImageDraw.Draw(im)
    lapis.rectangle([0, 0, WIDE * k, alto * k], fill=(244, 150, 184, 255))
    passo = 60
    for i in range(-1, WIDE // passo + 2):
        x = i * passo
        lapis.ellipse([x * k, 20 * k, (x + passo) * k, 76 * k], fill=(196, 84, 126, 255))
        lapis.ellipse([(x + 3) * k, 17 * k, (x + passo - 3) * k, 72 * k], fill=(255, 246, 248, 255))
        lapis.ellipse([(x + 24) * k, 54 * k, (x + 36) * k, 66 * k], fill=(244, 150, 184, 255))
    lapis.rectangle([0, 0, WIDE * k, 46 * k], fill=(255, 246, 248, 255))
    lapis.rectangle([0, 0, WIDE * k, 5 * k], fill=(150, 58, 96, 255))
    salvar(im.resize((WIDE, alto), Image.LANCZOS).convert("RGB"), "ground_presente.webp", 90)


# --- Enfeites ---------------------------------------------------------------------------------------------------

def enfeites():
    sanefa()
    for origem, nome, largo in [("leash/course/flowers.png", "deco_flowers.png", 171)]:
        im = abrir(origem).convert("RGBA")
        salvar(im.resize((largo, round(im.height * largo / im.width)), Image.LANCZOS), nome)
    praca = abrir("leash/bg_park_loop_mid.png").convert("RGBA")
    peca(praca, (0.952, 0, 1, 1), "deco_lamp.png")


def peca(im, area, nome):
    w, h = im.size
    pedaco = im.crop((int(area[0] * w), int(area[1] * h), int(area[2] * w), int(area[3] * h)))
    caixa = pedaco.getbbox()
    if caixa: salvar(pedaco.crop(caixa), nome)


def sanefa():
    """Cortininha xadrez da cozinha, com a beirada em ondas."""
    alto, k, casa, onda = 84, 3, 15, 75
    pano = Image.new("RGB", (WIDE * k, alto * k), (255, 248, 238))
    listras = Image.new("RGB", pano.size, (255, 255, 255))
    lapis = ImageDraw.Draw(listras)
    for x in range(0, WIDE, casa * 2):
        lapis.rectangle([x * k, 0, (x + casa) * k, alto * k], fill=(250, 190, 176))
    deitadas = Image.new("RGB", pano.size, (255, 255, 255))
    lapis = ImageDraw.Draw(deitadas)
    for y in range(0, alto, casa * 2):
        lapis.rectangle([0, y * k, WIDE * k, (y + casa) * k], fill=(250, 190, 176))
    pano = ImageChops.multiply(ImageChops.multiply(pano, listras), deitadas)
    corte = Image.new("L", pano.size)
    lapis = ImageDraw.Draw(corte)
    lapis.rectangle([0, 0, WIDE * k, 46 * k], fill=255)
    dobras = Image.new("L", pano.size)
    risco = ImageDraw.Draw(dobras)
    for i in range(WIDE // onda + 1):
        lapis.ellipse([i * onda * k, 14 * k, (i + 1) * onda * k, 78 * k], fill=255)
        risco.polygon([((i * onda - 2) * k, 0), ((i * onda + 2) * k, 0), ((i * onda + 7) * k, 60 * k), ((i * onda - 7) * k, 60 * k)], fill=110)
    pano.paste((150, 60, 44), (0, 0), dobras.filter(ImageFilter.GaussianBlur(9)))
    contorno = corte.filter(ImageFilter.MaxFilter(13))
    fim = Image.new("RGBA", pano.size, (142, 58, 34, 0))
    fim.putalpha(contorno)
    fim.paste(pano, (0, 0), corte)
    salvar(fim.resize((WIDE, alto), Image.LANCZOS), "deco_curtain.png")


def brilho(lado=512, raios=14):
    """Raios macios de luz atrás do próximo Tiro (o de `ui/fx/rays.png` é de pixel e fica riscado neste tamanho)."""
    import numpy as np
    y, x = np.mgrid[0:lado, 0:lado].astype(np.float32)
    x = (x - lado / 2 + 0.5) / (lado / 2)
    y = (y - lado / 2 + 0.5) / (lado / 2)
    longe = np.sqrt(x * x + y * y)
    volta = np.arctan2(y, x)
    onda = np.clip(np.cos(volta * raios) * 1.6 + 0.35, 0, 1)
    some = np.clip(1 - longe, 0, 1) ** 1.25
    miolo = np.exp(-(longe / 0.42) ** 2) * 0.75
    alfa = np.clip(onda * some * 0.62 + miolo, 0, 1)
    folha = np.zeros((lado, lado, 4), np.uint8)
    folha[..., :3] = (255, 246, 196)
    folha[..., 3] = (alfa * 255).astype(np.uint8)
    Image.fromarray(folha, "RGBA").save(OUT / "glow.png")


def nuvem():
    """Nuvenzinha do sonho dele (também usada em Dia e noite)."""
    fonte = Path(__file__).resolve().parent / "art/trilha/fonte/nuvem.png"
    salvar(Image.open(fonte).convert("RGBA").crop((10, 40, 1014, 708)).resize((756, 503), Image.LANCZOS), "cloud.png")


def coisas():
    """Desenhos dos pedidos que só existiam em pixel: a escova (a mesma do show) e o lacinho de topete, cor de vinho."""
    escova = Image.open(UI / "trick/play/brush.png").convert("RGBA")
    escova.thumbnail((176, 176), Image.LANCZOS)
    salvar(escova, "thing_brush.png")
    laco = Image.open(UI / "market/pack_cart_bow.png").convert("RGBA")
    h, sat, v = laco.convert("RGB").convert("HSV").split()
    h = h.point(lambda t: (t - 26) % 256)  # do amarelo para o vermelho
    v = v.point(lambda t: int(t * 0.86))
    vinho = Image.merge("HSV", (h, sat, v)).convert("RGBA")
    vinho.putalpha(laco.getchannel("A"))
    salvar(vinho, "thing_bow.png")


def a_lapis(folha):
    """O mesmo desenho só no traço, para a tela do crescer."""
    from PIL import ImageChops, ImageOps
    alfa = folha.getchannel("A")
    papel = Image.new("RGB", folha.size, (190, 140, 96))
    papel.paste(folha.convert("RGB"), (0, 0), alfa)
    cinza = ImageOps.autocontrast(papel.convert("L"), cutoff=1).point(lambda v: 70 + int(v * 0.72))
    cinza = cinza.filter(ImageFilter.GaussianBlur(1.0))
    claro = cinza.filter(ImageFilter.GaussianBlur(7))
    # o traço é onde o desenho é mais escuro que o que está em volta
    traco = ImageChops.subtract(claro, cinza).point(lambda v: min(255, max(0, int(v * 7.5 - 26))))
    sombra = cinza.point(lambda v: max(0, int((190 - v) * 0.42)))
    dentro = alfa.filter(ImageFilter.MinFilter(7)).filter(ImageFilter.GaussianBlur(1.0))
    beira = ImageChops.multiply(alfa, ImageChops.invert(dentro)).point(lambda v: min(255, int(v * 1.25)))
    tinta = ImageChops.lighter(ImageChops.lighter(traco, sombra), beira)
    lapis = Image.composite(Image.new("RGB", folha.size, (118, 72, 42)), Image.new("RGB", folha.size, (255, 249, 234)), tinta)
    lapis = lapis.convert("RGBA")
    lapis.putalpha(alfa)
    return lapis


def tiros():
    """Os três Tiros sentados (`dog_<corpo>.png`) no mesmo tamanho e com os pés na mesma linha, e cada um a lápis
    (`dog_<corpo>_pencil.png`): o próximo começa só no lápis e ganha cor conforme os pedidos ficam prontos."""
    fonte = Path(__file__).resolve().parent / "art/crescer_tiros"
    for corpo in ("puppy", "young", "adult"):
        im = Image.open(fonte / (corpo + ".png")).convert("RGBA")
        if corpo == "puppy":  # veio do boneco do jogo, com uma sombra clara embaixo
            im.putalpha(im.getchannel("A").point(lambda v: max(0, min(255, int((v - 90) * 1.55)))))
        im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())
        im = im.resize((round(im.width * 480 / im.height), 480), Image.LANCZOS)
        folha = Image.new("RGBA", (400, 488), (120, 72, 40, 0))
        folha.alpha_composite(im, ((400 - im.width) // 2, 5))
        salvar(folha, "dog_%s.png" % corpo)
        lapis = a_lapis(folha)
        salvar(lapis, "dog_%s_pencil.png" % corpo)


if __name__ == "__main__":
    campo()
    fundos()
    chaos()
    enfeites()
    brilho()
    coisas()
    nuvem()
    tiros()
