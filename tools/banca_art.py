"""Arte da banca nova (vender, comprar e carroça): fundos, toldo, balcão, cesta, sacola e itens.
  py -X utf8 -I tools/banca_art.py            (tudo, ~20 s)
Depois: godot --headless --path game --import

Fontes em tools/art/banca/fonte/ (geradas no Figma em 25/12/2026). `toldo_balcao` e `itens_1` vieram com fundo branco
(recorte aqui); as outras já têm transparência. Sai em game/assets/sprites/ui/market/ e os itens entram em
game/data/quest_art.json (`icons`), então qualquer tela que use QuestArt.item() ganha o desenho novo."""
import json
import os
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
FONTE = os.path.join(RAIZ, "tools", "art", "banca", "fonte")
SAI = os.path.join(RAIZ, "game", "assets", "sprites", "ui", "market")
DADOS = os.path.join(RAIZ, "game", "data", "quest_art.json")
PISO = 28       # alfa abaixo disto é a névoa que o gerador deixa em volta
ITEM = 168      # lado do item pronto (aparece com até 60 px na tela, 3x no celular)
FOLGA = 4       # borda vazia em volta de cada peça: a redução suave não corta a beirada

ITENS = {
    "itens_1": ["copper", "crystal", "brick", "fishing_line", "fabric", "stool", "birdhouse", "garden_fence",
                "hardwood", "treat_box", "accessory_set", "braided_toy", "picnic_pack", "lambari_crunch", "herb_fish", "yarn"],
    "itens_2": ["old_horseshoe", "hen_feather", "grandma_button", "old_coin", "lost_ball", "bone_keychain", "shiny_pebble", "dog_tag",
                "marble", "old_ticket", "silver_spoon", "pocket_watch", "pinecone", "creek_shell", "owl_feather", "fossil"],
    "itens_3": ["ribbon", "wildflower", "color_button", "smooth_pebble", "river_shell", "wild_mint", "bird_feather", "golden_leaf",
                "moon_pebble", "herbs", "rice", "oat",
                "@week_zucchini_seed", "@week_sweet_potato_seed", "@week_pumpkin_seed", "@week_watermelon_seed"],
    # "=" vale só na banca (o resto do jogo segue com o desenho pequeno de sempre); "-" não é usado.
    "itens_4": ["@cart_bow", "@cart_ball", "@week_plot", "@week_coop", "=puppy_shampoo", "=chew_ring", "=bait_dough", "=bait_lure",
                "=blueberry", "-", "-", "=zucchini", "=watermelon", "-", "-", "@piece_float"],
}
# Vãos por onde se vê o fundo branco (pontos dentro das folhas sem transparência).
VAOS = {"itens_4": [(348, 392), (150, 108), (184, 396)], "itens_1": [(352, 372), (424, 372), (368, 425), (345, 440), (440, 432), (868, 345), (935, 345), (868, 400), (868, 440), (935, 385),
        (118, 780), (815, 222)]}


def abre(nome, modo="RGBA"):
    return Image.open(os.path.join(FONTE, nome + ".png")).convert(modo)


def limpa(im):
    im = im.copy()
    im.putalpha(im.getchannel("A").point([0 if v < PISO else min(255, int((v - PISO) * 255 / (250 - PISO))) for v in range(256)]))
    return im


def sem_branco(im, vaos=(), limite=26):
    """Tira o fundo branco por preenchimento a partir da borda (e dos vãos). A beirada fica suave e sem halo claro."""
    im = im.convert("RGB")
    w, h = im.size
    tinta = im.copy()
    alvo = (255, 0, 255)
    sementes = [(x, y) for x in range(0, w, 16) for y in (0, h - 1)] + [(x, y) for y in range(0, h, 16) for x in (0, w - 1)] + list(vaos)
    for p in sementes:
        c = tinta.getpixel(p)
        if c != alvo and min(c) > 236:
            ImageDraw.floodfill(tinta, p, alvo, thresh=limite)
    r, g, b = tinta.split()
    fundo = ImageChops.multiply(ImageChops.multiply(r.point(lambda v: 255 if v == 255 else 0), g.point(lambda v: 255 if v == 0 else 0)),
                                b.point(lambda v: 255 if v == 255 else 0))
    # Perto do fundo a cor vem do contorno escuro (mínimo da vizinhança) e o alfa de quanto o ponto se afastou do branco.
    faixa = fundo.filter(ImageFilter.MaxFilter(5))
    escuro = im.filter(ImageFilter.MinFilter(5))
    luz, chao = im.convert("L"), escuro.convert("L")
    alfa = Image.new("L", im.size, 255)
    pl, pc, pa, pf, pb = luz.load(), chao.load(), alfa.load(), faixa.load(), fundo.load()
    for y in range(h):
        for x in range(w):
            if pb[x, y]:
                pa[x, y] = 0
            elif pf[x, y]:
                pa[x, y] = max(0, min(255, int((255 - pl[x, y]) * 255 / max(1, 255 - pc[x, y]) * 1.12)))
    cor = Image.composite(escuro, im, faixa)
    return Image.merge("RGBA", (*cor.split(), alfa))


def aperta(im, folga=0, corte=40):
    caixa = im.getchannel("A").point(lambda v: 255 if v > corte else 0).getbbox()
    im = im.crop(caixa)
    if not folga:
        return im
    novo = Image.new("RGBA", (im.width + folga * 2, im.height + folga * 2))
    novo.paste(im, (folga, folga))
    return novo


def cabe(im, lado):
    """Peça dentro de um quadrado de `lado`, centrada, com folga."""
    im = aperta(im)
    s = min((lado - FOLGA * 2) / im.width, (lado - FOLGA * 2) / im.height)
    im = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
    q = Image.new("RGBA", (lado, lado))
    q.paste(im, ((lado - im.width) // 2, (lado - im.height) // 2))
    return q


def maior(im):
    """Só a peça maior da célula (some pedacinho de vizinho que entrou no recorte)."""
    a = im.getchannel("A").point(lambda v: 255 if v > 60 else 0)
    w, h = a.size
    melhor, vistos, cor = [], a.copy(), 0
    px = vistos.load()
    for y in range(0, h, 3):
        for x in range(0, w, 3):
            if px[x, y] == 255:
                cor += 1
                ImageDraw.floodfill(vistos, (x, y), min(cor, 250))
    hist = vistos.histogram()
    partes = sorted(((hist[i], i) for i in range(1, 251) if hist[i]), reverse=True)
    if len(partes) < 2:
        return im
    # Fica tudo que é grande ou que não encosta na beirada da célula (pedrinhas soltas do mesmo desenho).
    fica = {partes[0][1]}
    for n, i in partes[1:]:
        bx = vistos.point(lambda v, i=i: 255 if v == i else 0).getbbox()
        if bx[0] > 2 and bx[1] > 2 and bx[2] < w - 2 and bx[3] < h - 2:
            fica.add(i)
    mascara = vistos.point(lambda v: 255 if v in fica else 0).filter(ImageFilter.MaxFilter(5))
    im = im.copy()
    im.putalpha(ImageChops.multiply(im.getchannel("A"), mascara))
    return im


def grava(im, nome, webp=False):
    os.makedirs(SAI, exist_ok=True)
    if webp:
        im.convert("RGB").save(os.path.join(SAI, nome + ".webp"), quality=90, method=6)
    else:
        im.save(os.path.join(SAI, nome + ".png"), optimize=True)
    print(f"{nome:28s} {im.size}")


def vermelho(im):
    """Toldo do Feirante: o mesmo desenho, verde virando vermelho (a madeira e o creme ficam)."""
    h, s, v = im.convert("RGB").convert("HSV").split()
    ph, ps, pv = h.load(), s.load(), v.load()
    for y in range(im.height):
        for x in range(im.width):
            if 75 <= ph[x, y] <= 130 and ps[x, y] > 60:
                ph[x, y] = 1
                pv[x, y] = min(255, int(pv[x, y] * 1.5))
                ps[x, y] = min(255, int(ps[x, y] * 1.22))
    novo = Image.merge("HSV", (h, s, v)).convert("RGB")
    return Image.merge("RGBA", (*novo.split(), im.getchannel("A")))


def cena():
    # Fundos: só a parte que aparece atrás da pessoa (o resto fica debaixo do balcão).
    for nome in ["sitio", "vila"]:
        im = abre(nome, "RGB").crop((0, 0, 864, 1210))
        grava(im, "bg_" + nome, webp=True)
    folha = abre("toldo_balcao", "RGB")
    # Toldo: 1160 px do meio (a tela mais larga mostra ~1130), com a manchinha laranja do canto de fora.
    toldo = sem_branco(folha.crop((0, 0, 1536, 300)), limite=30).crop((188, 0, 1348, 272))
    # Tamanho: cerca de 2,5 px por ponto da tela de 360, o bastante para celular bom sem pesar à toa (pedido do Vitor).
    encolhe = lambda im: im.resize((round(im.width * 0.8), round(im.height * 0.8)), Image.LANCZOS)
    grava(encolhe(toldo), "awning_green")
    grava(encolhe(vermelho(toldo)), "awning_red")
    # Balcão: tampo com a beirada e, separada, a frente de tábuas que se repete para baixo.
    grava(folha.crop((318, 541, 1218, 757)).convert("RGBA"), "counter_top")
    sombra = folha.crop((318, 757, 1218, 806)).convert("RGBA")
    grava(sombra, "counter_shade")
    tabua_a, tabua_b = folha.crop((318, 806, 1218, 902)), folha.crop((318, 902, 1218, 1019))
    frente = Image.new("RGB", (900, 96 + 117))
    frente.paste(tabua_a, (0, 0))
    frente.paste(tabua_b, (0, 96))
    grava(frente.convert("RGBA"), "counter_front")


def pecas():
    folha = limpa(abre("pecas"))
    cesta = aperta(maior(folha.crop((0, 120, 545, 450))), FOLGA)
    grava(cesta, "basket")
    # Frente da cesta (corda e trançado), para cobrir o pé dos itens.
    m = Image.new("L", cesta.size, 0)
    w, h = cesta.size
    curva = [(-4, .40), (.03, .42), (.075, .485), (.13, .535), (.2, .58), (.3, .625), (.4, .65), (.5, .66), (.6, .65), (.7, .625), (.8, .58), (.87, .535), (.925, .485), (.97, .42), (1.04, .40)]
    pts = [(max(0, min(w, x * w)) if x > -1 else 0, y * h) for x, y in curva]
    ImageDraw.Draw(m).polygon(pts + [(w, h), (0, h)], fill=255)
    frente = cesta.copy()
    frente.putalpha(ImageChops.multiply(cesta.getchannel("A"), m.filter(ImageFilter.GaussianBlur(1))))
    grava(frente, "basket_front")
    sacola = aperta(maior(folha.crop((570, 10, 985, 500))), FOLGA)
    grava(sacola.resize((round(sacola.width * 0.56), round(sacola.height * 0.56)), Image.LANCZOS), "bag")
    for nome, caixa in {"tab_buy": (1010, 20, 1536, 490), "tab_sell": (20, 530, 530, 970), "tab_out": (1020, 560, 1536, 930)}.items():
        grava(cabe(maior(folha.crop(caixa)), 120), nome)


def papel():
    """Papel creme de esticar (placa e balão) e o rabinho do balão, no traço dos cartões das sementes."""
    horta = os.path.join(RAIZ, "game", "assets", "sprites", "ui", "horta")
    for nome, arquivo in {"paper": "card", "paper_gold": "card_want"}.items():
        c = Image.open(os.path.join(horta, arquivo + ".png")).convert("RGBA")
        w, h = c.size
        # O miolo do cartão encolhe: um NinePatch com miolo grande embaça a borda quando a peça é baixa.
        def aperta_eixo(im, tamanho, alto):
            lado = im.height if alto else im.width
            corte = lambda a, b: im.crop((0, a, im.width, b) if alto else (a, 0, b, im.height))
            novo = Image.new("RGBA", (im.width, tamanho) if alto else (tamanho, im.height))
            meio = corte(80, lado - 80).resize((im.width, tamanho - 160) if alto else (tamanho - 160, im.height), Image.LANCZOS)
            for peca, onde in [(corte(0, 80), 0), (meio, 80), (corte(lado - 80, lado), tamanho - 80)]:
                novo.paste(peca, (0, onde) if alto else (onde, 0))
            return novo
        meio = aperta_eixo(aperta_eixo(c, 200, True), 200, False)
        grava(meio, nome)
    notinha()
    k = 4
    w, h = 72, 84
    im = Image.new("RGBA", (w * k, h * k))
    d = ImageDraw.Draw(im)
    borda, creme = Image.open(os.path.join(horta, "card.png")).convert("RGBA").getpixel((30, 186)), (255, 244, 224, 255)

    def curva(a, b, c, n=24):
        return [((1 - t) ** 2 * a[0] + 2 * t * (1 - t) * b[0] + t * t * c[0], (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * b[1] + t * t * c[1])
                for t in [i / n for i in range(n + 1)]]
    fora = curva((w, 6), (34, 26), (3, 60)) + curva((3, 60), (40, 66), (w, 78))
    dentro = curva((w, 15), (40, 32), (12, 58)) + curva((12, 58), (43, 60), (w, 70))
    d.polygon([(x * k, y * k) for x, y in fora], fill=borda)
    d.polygon([(x * k, y * k) for x, y in dentro], fill=creme)
    grava(im.resize((w, h), Image.LANCZOS), "tail")


def notinha():
    """Notinha da venda: papel creme de largura fixa (164 + 6 de cada lado, x3), cantos redondos em cima e picote embaixo."""
    k, w, h = 2, 528, 240
    im = Image.new("RGBA", (w * k, h * k))
    x0, x1, y0, y1, dentes = 18, w - 18, 18, h - 18, 12
    passo = (x1 - x0) / dentes

    def forma(m, cor):  # m = quanto a forma encolhe para dentro (o traço é a diferença)
        camada = Image.new("RGBA", im.size)
        d = ImageDraw.Draw(camada)
        base = y1 - 20
        d.rounded_rectangle([(x0 + m) * k, (y0 + m) * k, (x1 - m) * k, (y0 + 90) * k], 30 * k - m * k, fill=cor)
        d.rectangle([(x0 + m) * k, (y0 + 45) * k, (x1 - m) * k, (base - m) * k], fill=cor)
        for i in range(dentes):
            a, b = x0 + i * passo, x0 + (i + 1) * passo
            a, b = (a + m if i == 0 else a), (b - m if i == dentes - 1 else b)
            meio = x0 + (i + 0.5) * passo
            d.polygon([(a * k, (base - m - 1) * k), (b * k, (base - m - 1) * k), (b * k, (base - m) * k), (meio * k, (y1 - m * 1.25) * k), (a * k, (base - m) * k)], fill=cor)
        return camada
    sombra = forma(0, (60, 26, 6, 95))
    im.alpha_composite(sombra.transform(im.size, Image.AFFINE, (1, 0, 0, 0, 1, -8 * k)).filter(ImageFilter.GaussianBlur(5 * k)))
    im.alpha_composite(forma(0, (120, 66, 30, 255)))
    im.alpha_composite(forma(7, (255, 244, 224, 255)))
    grava(im.resize((w, h), Image.LANCZOS), "note")


def itens():
    dados = json.load(open(DADOS, encoding="utf-8"))
    jogo = json.load(open(os.path.join(RAIZ, "game", "data", "items.json"), encoding="utf-8"))
    jogo = jogo.get("items", jogo)
    novos = {}
    for folha, nomes in ITENS.items():
        im = sem_branco(abre(folha, "RGB"), VAOS[folha]) if folha in VAOS else limpa(abre(folha))
        for n, nome in enumerate(nomes):
            if nome == "-":
                continue
            cx, cy = 128 + (n % 4) * 256, 128 + (n // 4) * 256
            lado = 166 if folha == "itens_4" else 136
            peca = cabe(maior(im.crop((max(0, cx - lado), max(0, cy - lado), min(1024, cx + lado), min(1024, cy + lado)))), ITEM)
            if nome.startswith("@"):
                grava(peca, "pack_" + nome[1:])
                continue
            if nome.startswith("="):
                grava(peca, nome[1:])
                continue
            arquivo = os.path.splitext(os.path.basename(jogo[nome]["icon"]))[0]
            antes = dados["icons"].get(arquivo, "")
            if antes and not antes.startswith("market/") and nome != "treat_box":
                continue  # já tem desenho aprovado nas Missões: fica o de lá
            grava(peca, nome)
            if nome != "treat_box":  # nas Missões esse ícone é o bilhete das encomendas; a caixa vale só na banca
                novos[arquivo] = "market/" + nome
    dados["icons"].update(novos)
    with open(DADOS, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(dados, ensure_ascii=False, indent=2) + "\n")
    print(len(novos), "itens no quest_art.json")


if __name__ == "__main__":
    cena()
    pecas()
    papel()
    itens()
