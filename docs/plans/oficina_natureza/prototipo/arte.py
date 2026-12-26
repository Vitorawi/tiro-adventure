"""Prepara as imagens do protótipo (oficina e Bosque) a partir da arte que o jogo já tem.

Uso: python3 docs/plans/oficina_natureza/prototipo/arte.py
Nada é gerado por IA aqui: só recorte, junção e a versão "a lápis" de cada peça.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps
from scipy import ndimage

RAIZ = Path(__file__).resolve().parents[4]
FONTE = RAIZ / "tools/art"
UI = RAIZ / "game/assets/sprites/ui"
JOGO = RAIZ / "game/assets/sprites"
SAIDA = Path(__file__).resolve().parent / "img"


def grava(im, nome, q=84):
    im.save(SAIDA / f"{nome}.webp", quality=q, method=5, alpha_quality=92)


def cabe(im, lado):
    k = lado / max(im.size)
    if k >= 1:
        return im
    return im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)


def sem_branco(im):
    """Tira o fundo branco ligado à borda, sem comer o branco de dentro do desenho."""
    im = im.convert("RGB")
    borda = ImageOps.expand(im, 2, (255, 255, 255))
    marca = borda.copy()
    ImageDraw.floodfill(marca, (0, 0), (255, 0, 255), thresh=46)
    a = np.asarray(marca)
    fora = (a[..., 0] == 255) & (a[..., 1] == 0) & (a[..., 2] == 255)
    alfa = Image.fromarray(np.where(fora, 0, 255).astype("uint8"))
    alfa = alfa.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    borda.putalpha(alfa)
    return borda


def celula(folha, col, lin, cols=4, lins=4):
    im = Image.open(FONTE / folha)
    w, h = im.width / cols, im.height / lins
    c = im.crop((round(col * w), round(lin * h), round((col + 1) * w), round((lin + 1) * h)))
    if im.mode != "RGBA" or np.asarray(im.getchannel("A")).min() > 250:
        c = sem_branco(c)
    return limpa(c)


def limpa(c):
    """Fica só com o desenho da célula: pedacinho de vizinho que entrou pela borda cai fora."""
    a = np.asarray(c.getchannel("A")) > 40
    partes, quantas = ndimage.label(a, structure=np.ones((3, 3)))
    if quantas > 1:
        areas = ndimage.sum(a, partes, range(1, quantas + 1))
        fica = np.zeros_like(a)
        for i, caixa in enumerate(ndimage.find_objects(partes)):
            encosta = caixa[0].start < 3 or caixa[1].start < 3 or caixa[0].stop > a.shape[0] - 3 or caixa[1].stop > a.shape[1] - 3
            if areas[i] == areas.max() or (areas[i] > areas.max() * 0.004 and not encosta):
                fica |= partes == i + 1
        folga = ndimage.binary_dilation(fica, iterations=2)
        alfa = np.asarray(c.getchannel("A")) * folga
        c = c.copy()
        c.putalpha(Image.fromarray(alfa.astype("uint8")))
        a = fica
    linhas, colunas = np.where(a.any(1))[0], np.where(a.any(0))[0]
    return c.crop((colunas[0], linhas[0], colunas[-1] + 1, linhas[-1] + 1))


def lapis(im):
    """A mesma peça desenhada a lápis num papel creme: contorno, dobras e um hachurado leve."""
    base = im.convert("RGBA")
    alfa = base.getchannel("A")
    chapa = Image.new("RGB", base.size, (255, 246, 224))
    chapa.paste(base.convert("RGB"), mask=alfa)
    cinza = np.asarray(chapa.convert("L").filter(ImageFilter.GaussianBlur(0.9))).astype("float32")
    gy, gx = np.gradient(cinza)
    dobra = np.clip(np.hypot(gx, gy) / 26.0, 0, 1)
    traco = np.clip((96 - cinza) / 60.0, 0, 1)
    alto, largo = cinza.shape
    yy, xx = np.mgrid[0:alto, 0:largo]
    risco = (np.sin((xx + yy) * 0.62) > 0.35) * np.clip((165 - cinza) / 165.0, 0, 1) * 0.42
    grao = np.random.default_rng(7).normal(1.0, 0.16, cinza.shape)
    forca = np.clip(np.maximum(np.maximum(dobra * 0.85, traco * 0.95), risco) * grao, 0, 1)
    papel = np.array([255, 246, 224], "float32")
    tinta = np.array([104, 78, 56], "float32")
    cor = papel + (tinta - papel) * forca[..., None]
    saida = Image.fromarray(cor.clip(0, 255).astype("uint8")).convert("RGBA")
    saida.putalpha(alfa)
    return saida


def cenas():
    for nome in ("oficina", "atelie", "costura", "moinho"):
        im = Image.open(FONTE / f"estacoes_v3/fonte/cena_{nome}.png").convert("RGB")
        im = im.crop((300, 0, 1536, 1024))
        grava(im, f"cena_{nome}", 78)


PECAS = {
    "brick": ("banca/fonte/itens_1.png", 2, 0),
    "fishing_line": ("banca/fonte/itens_1.png", 3, 0),
    "fabric": ("banca/fonte/itens_1.png", 0, 1),
    "stool": ("banca/fonte/itens_1.png", 1, 1),
    "birdhouse": ("banca/fonte/itens_1.png", 2, 1),
    "garden_fence": ("banca/fonte/itens_1.png", 3, 1),
    "hardwood": ("banca/fonte/itens_1.png", 0, 2),
    "accessory_set": ("banca/fonte/itens_1.png", 2, 2),
    "braided_toy": ("banca/fonte/itens_1.png", 3, 2),
    "copper": ("banca/fonte/itens_1.png", 0, 0),
    "crystal": ("banca/fonte/itens_1.png", 1, 0),
    "yarn": ("banca/fonte/itens_1.png", 3, 3),
    "topknot": ("banca/fonte/itens_4.png", 0, 0),
    "bait_lure": ("banca/fonte/itens_4.png", 3, 1),
    "lantern": ("mochila/fonte/itens_3.png", 2, 3),
}
DO_JOGO = {
    "plank": "missions/plank.png", "stick": "missions/stick.png", "chew": "missions/chew_stick.png",
    "wood": "missions/wood.png", "stone": "missions/stone.png", "fiber": "missions/fiber.png",
    "rod_reel": "missions/rod_reel.png", "flour": "missions/flour.png", "wheat": "missions/wheat.png",
    "pebble": "market/shiny_pebble.png",
}


def pecas():
    todas = {n: celula(*v) for n, v in PECAS.items()}
    for n, f in DO_JOGO.items():
        todas[n] = limpa(Image.open(UI / f).convert("RGBA"))
    folha = Image.open(FONTE / "estacoes_v3/fonte/pecas.png").convert("RGBA")
    todas["crate"] = limpa(folha.crop((1040, 560, 1536, 1024)))
    for n, im in todas.items():
        im = cabe(im, 230)
        grava(im, f"i_{n}", 88)
        grava(lapis(im), f"p_{n}", 86)


COPIAS = { "raspas": "stage/prop_shavings.png", "gruta": "lake/rock_cave.png",
    "cesto": "horta/basket.png", "cesto_frente": "horta/basket_front.png", "estrela": "horta/star.png",
    "folha1": "horta/leaf1.png", "folha2": "horta/leaf2.png", "fechar": "horta/close.png",
    "vovo": "missions/person_bloblo.png", "artesa": "missions/person_artisan.png", "nina": "missions/person_nina.png",
    "r_vovo": "missions/face_bloblo.png", "r_feirante": "missions/face_merchant.png", "r_nina": "missions/face_nina.png",
    "moeda": "missions/coin.png", "mao": "lake/hand.png", "cad_corpo": "home/lock_body.png",
    "cad_arco": "home/lock_bow.png", "brilho": "home/lock_glint.png", "barra": "home/home_tabbar.png",
    "b_verde": "home/mission_claim.png", "engrenagem": "home/home_settings.png",
    "aba_tiro": "home/home_tab_pet.png", "aba_mapa": "home/home_tab_map.png", "aba_missoes": "home/home_tab_tasks.png",
    "aba_mochila": "home/home_tab_bag.png", 
    "sair": "market/tab_out.png",  "mochila": "home/home_tab_bag.png",
    "bilhete": None, "bilhete_ouro": None,
    # a régua, a caixa e os cartões das telas novas
    "caixa": "horta/box2.png", "cartao": "horta/card.png", "cartao_ouro": "horta/card_want.png",
    "disco": "recipe_book/rb_tab.png", "disco_on": "recipe_book/rb_tab_on.png",
    "soquete": "home/home_tab_socket.png", "rotulo": "home/home_tab_label.png", "placa_volta": "pen/sign_back.png",
    "pedreira": "lake/rocks.png", "pedra_grande": "lake/boulder.png",
}
# desenhos de outras frentes, só no protótipo
FRENTES = Path("/mnt/project-files")
def frentes():
    for n in ("capim", "arvore_verde", "margaridas", "buxo_grande"):
        grava(cabe(Image.open(FRENTES / f"praca/arte/pecas/{n}.png").convert("RGBA"), 420), n, 88)
    lug = Image.open(FRENTES / "mapa/arte/lugares_1.png").convert("RGBA").crop((0, 500, 505, 965))
    grava(cabe(lug.crop(lug.getbbox()), 300), "ic_natureza", 88)
    nuv = Image.open(FRENTES / "mapa/arte/nuvens_1.png").convert("RGBA")
    c = Image.open(SAIDA / "c_parado.webp").convert("RGBA"); c = c.crop((40, 0, 225, 165)); grava(c.crop(c.getbbox()), "c_cara", 90)
    for i, q in enumerate([(570, 100, 1030, 440), (1070, 160, 1500, 430), (570, 610, 1090, 900)]):
        c = nuv.crop(q); grava(cabe(c.crop(c.getbbox()), 460), f"nuvem{i+1}", 86)



def copias():
    for n, f in COPIAS.items():
        if f is None:
            f = UI / "kitchen" / {"bilhete": "note.png", "bilhete_ouro": "note_gold.png"}[n]
        else:
            f = UI / f
        im = Image.open(f).convert("RGBA")
        grava(cabe(im, 620 if n in ("vovo", "artesa", "nina") else 1080), n, 88)


NOVAS = RAIZ / "tools/art/oficina_natureza/fonte"
# folha -> nomes na ordem de leitura (linha por linha), quantos por linha, tamanho no protótipo
FOLHAS = {
    "coisas_bosque": (["galhos", "tronco", "riacho", "carvalho", "toca", "pilha"], 3, 420),
    "castor": (["c_parado", "c_corre", "c_ergue", "c_bate", "c_leva", "c_festa", "c_dorme", "c_acena"], 4, 380),
    "oficina_pecas": (["papel", "martelo", "serrote", "agulha", "naveta", "colher", "d_bancada", "d_atelie", "d_costura",
                       "d_moinho", "d_queijaria", "d_liquidificador"], 4, 330),
    "itens_oficina": (["i_lantern", "i_brush", "i_sinker", "i_swivel", "i_steel_line", "i_float", "i_popsicle", "i_juice",
                       "i_frozen_carrot", "i_sweater", "i_shell_collar", "i_flower_crown", "i_hat", "i_cape", "i_topknot", "i_flour"], 4, 230),
}


def soltos(folha, quantos):
    """Separa os desenhos pelo contorno: pedacinho solto (lasca, folha) vai com o desenho mais perto."""
    a = np.asarray(folha.getchannel("A")) > 50
    partes, n = ndimage.label(a, structure=np.ones((3, 3)))
    areas = ndimage.sum(a, partes, range(1, n + 1))
    grandes = sorted(np.argsort(areas)[::-1][:quantos])
    longe = np.stack([ndimage.distance_transform_edt(partes[::4, ::4] != g + 1) for g in grandes])
    caixas = ndimage.find_objects(partes)
    dono = np.zeros(n + 1, int) - 1
    for i in range(n):
        if areas[i] < 30:
            continue
        cy, cx = [(c.start + c.stop) // 8 for c in caixas[i]]
        cy, cx = min(cy, longe.shape[1] - 1), min(cx, longe.shape[2] - 1)
        dono[i + 1] = grandes.index(i) if i in grandes else int(longe[:, cy, cx].argmin())
    mapa = dono[partes]
    saida = []
    for k in range(quantos):
        fica = ndimage.binary_dilation(mapa == k, iterations=2) & ((mapa == k) | (partes == 0))
        im = folha.copy()
        im.putalpha(Image.fromarray((np.asarray(folha.getchannel("A")) * fica).astype("uint8")))
        ys, xs = np.where(mapa == k)
        saida.append((im.crop((xs.min() - 2, ys.min() - 2, xs.max() + 3, ys.max() + 3)), xs.mean(), ys.mean()))
    return saida


def novas():
    for nome, (nomes, cols, lado) in FOLHAS.items():
        pecas_ = soltos(Image.open(NOVAS / f"{nome}.png").convert("RGBA"), len(nomes))
        pecas_.sort(key=lambda p: p[2])
        ordem = []
        for i in range(0, len(pecas_), cols):
            ordem += sorted(pecas_[i:i + cols], key=lambda p: p[1])
        # o castor guarda a mesma escala em todas as poses
        escala = lado / max(max(p[0].size) for p in ordem) if nome == "castor" else None
        for n, (im, _x, _y) in zip(nomes, ordem):
            im = im.resize((round(im.width * escala), round(im.height * escala)), Image.LANCZOS) if escala else cabe(im, lado)
            grava(im, n, 88)
            if n.startswith("i_"):
                grava(lapis(im), "p_" + n[2:], 86)
    grava(Image.open(NOVAS / "cena_bosque.png").convert("RGB"), "bosque", 82)


MOCHILA = ["wildflower", "ribbon", "river_shell", "color_button", "bird_feather", "golden_leaf", "moon_pebble", "bolt", "shiny_pebble"]


def materiais():
    """Materiais pequenos que a Mochila já tem desenhados."""
    for n in MOCHILA:
        im = Image.open(UI / f"bag/item_{n}.png").convert("RGBA")
        im = cabe(im.crop(im.getbbox()), 150)
        grava(im, "i_" + n, 88)
        grava(lapis(im), "p_" + n, 86)


def extras():
    """Botão laranja sem franja (o verde com outra cor), rosto do Tiro e o Sítio em volta da bancada."""
    verde = Image.open(UI / "home/mission_claim.png").convert("RGBA")
    a = np.asarray(verde).astype("float32") / 255.0
    cor = colors_hsv(a[..., :3])
    v = cor[..., 2]
    cheio = np.clip((v - 0.3) / 0.12, 0, 1) * np.clip((cor[..., 1] - 0.2) / 0.2, 0, 1)
    cor[..., 0] = 0.062 + 0.05 * np.clip((v - 0.5) / 0.4, 0, 1)
    cor[..., 1] = np.where(cor[..., 1] < 0.2, cor[..., 1], np.clip(0.8 + 0.18 * cor[..., 1], 0, 1))
    cor[..., 2] = np.clip(v + cheio * (0.3 - 0.18 * np.clip((v - 0.4) / 0.4, 0, 1)), 0, 1)
    rgb = hsv_rgb(cor)
    laranja = np.dstack([rgb, a[..., 3:]]) * 255
    grava(Image.fromarray(laranja.clip(0, 255).astype("uint8"), "RGBA"), "b_laranja", 90)

    folha = Image.open(FONTE / "brincadeiras_v2/fonte/menu_truques.png").convert("RGBA")
    w, h = folha.size
    tiro = limpa(folha.crop((0, 0, w // 4, h // 2)))
    tiro = tiro.crop((0, 0, tiro.width, round(tiro.height * 0.6)))
    grava(cabe(tiro, 200), "r_tiro", 88)

    mapa = Image.open(JOGO / "areas/farm/figma_cena.webp").convert("RGBA")
    for nome, pos in (("figma_galinheiro", (1338, 477)), ("figma_bancada", (1341, 670))):
        peca = Image.open(JOGO / f"areas/farm/{nome}.png").convert("RGBA")
        mapa.alpha_composite(peca, (round(pos[0] - peca.width / 2), pos[1] - peca.height))
    corte = mapa.crop((961, 60, 1721, 1711)).convert("RGB")
    grava(corte, "sitio", 80)
    print("sitio", corte.size)


def colors_hsv(rgb):
    alto = rgb.max(-1)
    baixo = rgb.min(-1)
    d = alto - baixo
    seg = np.where(d == 0, 1, d)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    h = np.where(alto == r, ((g - b) / seg) % 6, np.where(alto == g, (b - r) / seg + 2, (r - g) / seg + 4)) / 6
    return np.dstack([h, np.where(alto == 0, 0, d / np.where(alto == 0, 1, alto)), alto])


def hsv_rgb(hsv):
    h, s, v = hsv[..., 0:1], hsv[..., 1:2], hsv[..., 2:3]
    k = (h + np.array([1.0, 2 / 3, 1 / 3])) % 1.0
    return v * (1 - s + s * np.clip(np.abs(k * 6 - 3) - 1, 0, 1))


if __name__ == "__main__":
    SAIDA.mkdir(exist_ok=True)
    cenas()
    pecas()
    copias()
    frentes()
    extras()
    novas()
    materiais()
