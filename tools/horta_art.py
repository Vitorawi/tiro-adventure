"""Arte da horta nova (aprovada no protótipo em 24/12/2026): canteiro em camadas, plantas em quatro fases, legumes,
ferramentas e a madeira da caixa de sementes. Também grava game/data/farm_art.json com as medidas de cada desenho.

  py -X utf8 -I tools/horta_art.py            (tudo, ~20 s)
Depois: py -X utf8 tools/horta_ui_art.py  (cartões e marcas, usa o Chrome) e  godot --headless --path game --import

Fontes em tools/art/horta/fonte/ (folhas geradas no Figma, fundo transparente) e legumes que já existiam em outras folhas.
Medidas em px de tela no zoom inicial do Sítio (0,79): o jogo divide por `zoom` para chegar em unidades da sala."""
import json
import os
import re
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageOps, ImageStat

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ART = os.path.join(RAIZ, "tools", "art")
FONTE = os.path.join(ART, "horta", "fonte")
AREA = os.path.join(RAIZ, "game", "assets", "sprites", "areas", "farm", "horta")
UI = os.path.join(RAIZ, "game", "assets", "sprites", "ui", "horta")
DADOS = os.path.join(RAIZ, "game", "data", "farm_art.json")
PISO = 28  # alfa abaixo disto é a névoa que o gerador deixa em volta do desenho
CORRIDA = re.compile(b"\x01+")

# Uma planta só por canteiro, no centro. escala; tamanho do legume colhido; quanto a base desce do meio da terra em cada
# fase (o que é redondo encosta no chão pelo meio, não pela ponta); largura do montinho na frente do pé (0 = o legume já
# está no chão); cor atrás do legume no cartão.
PLANTAS = {
    "carrot": (.268, 42, [5, 6, 8, 9], [24, 30, 38, 38], "#ffc58a"),
    "potato": (.285, 36, [5, 6, 7, 12], [26, 32, 36, 0], "#ecd09a"),
    "zucchini": (.255, 40, [5, 6, 9, 12], [24, 30, 32, 0], "#c3e59c"),
    "pumpkin": (.248, 40, [5, 7, 10, 13], [24, 26, 0, 0], "#ffc07e"),
    "wheat": (.268, 40, [5, 6, 8, 9], [24, 30, 38, 44], "#ffe391"),
    "strawberry": (.266, 32, [5, 6, 8, 10], [26, 30, 34, 0], "#ffb9b0"),
    "corn": (.262, 42, [5, 6, 7, 8], [24, 30, 30, 32], "#ffe584"),
    "watermelon": (.25, 40, [5, 7, 10, 13], [24, 28, 0, 0], "#bfe8a0"),
    "sweet_potato": (.246, 40, [5, 6, 8, 13], [24, 30, 34, 0], "#e9bacb"),
    "herbs": (.264, 38, [5, 7, 8, 9], [24, 30, 36, 38], "#c6eab0"),
    "blueberry": (.262, 32, [5, 6, 8, 9], [24, 28, 34, 34], "#b9cbff"),
}
FOLHAS = {"plantas_1": ["carrot", "potato", "corn", "pumpkin"], "plantas_2": ["strawberry", "zucchini", "watermelon", "sweet_potato"],
          "plantas_3": ["wheat", "herbs", "blueberry"]}
MEIO = {"potato", "strawberry", "zucchini", "pumpkin", "watermelon", "sweet_potato"}  # na fase 4 o meio é o do desenho, não o do caule


def limpa(im, piso=PISO, topo=250):
    im = im.copy()
    im.putalpha(im.getchannel("A").point([0 if v < piso else min(255, int((v - piso) * 255 / (topo - piso))) for v in range(256)]))
    return im


def partes(im, corte=70):
    """Componentes ligados do alfa, por corridas de linha."""
    w, h = im.size
    px = im.getchannel("A").point([1 if v > corte else 0 for v in range(256)]).tobytes()
    pai, corr, ant = [], [], []

    def raiz(i):
        while pai[i] != i:
            pai[i] = pai[pai[i]]
            i = pai[i]
        return i
    for y in range(h):
        atual, k = [], 0
        for m in CORRIDA.finditer(px, y * w, (y + 1) * w):
            x0, x1, i = m.start() - y * w, m.end() - y * w, len(pai)
            pai.append(i)
            atual.append((x0, x1, i))
            corr.append((y, x0, x1, i))
            while k < len(ant) and ant[k][1] < x0:
                k += 1
            j = k
            while j < len(ant) and ant[j][0] <= x1:
                pai[raiz(i)] = raiz(ant[j][2])
                j += 1
        ant = atual
    grupos = {}
    for y, x0, x1, i in corr:
        grupos.setdefault(raiz(i), []).append((y, x0, x1))
    r = []
    for runs in grupos.values():
        n = sum(b - a for _, a, b in runs)
        if n > 30:
            r.append(dict(box=[min(a for _, a, _ in runs), runs[0][0], max(b for _, _, b in runs), runs[-1][0] + 1], n=n,
                          cx=sum((b - a) * (a + b) / 2 for _, a, b in runs) / n, cy=sum((b - a) * y for y, a, b in runs) / n, runs=runs))
    return r


def tira(im, ps, folga=4):
    """Recorta só estes componentes (o vizinho não entra), com a borda suave junto."""
    b = [min(p["box"][0] for p in ps) - folga, min(p["box"][1] for p in ps) - folga, max(p["box"][2] for p in ps) + folga, max(p["box"][3] for p in ps) + folga]
    b = [max(0, b[0]), max(0, b[1]), min(im.width, b[2]), min(im.height, b[3])]
    r = im.crop(b)
    m = Image.new("L", r.size, 0)
    d = ImageDraw.Draw(m)
    for p in ps:
        for y, x0, x1 in p["runs"]:
            d.line((x0 - b[0], y - b[1], x1 - 1 - b[0], y - b[1]), fill=255)
    r.putalpha(ImageChops.multiply(r.getchannel("A"), m.filter(ImageFilter.MaxFilter(5))))
    return r


def grava(im, pasta, nome):
    """Zera a cor dos pixels transparentes (senão a borda ganha um halo ao reduzir) e salva em PNG."""
    im = im.convert("RGBA")
    vivo = im.getchannel("A").filter(ImageFilter.MaxFilter(5)).point(lambda v: 255 if v else 0)
    base = Image.new("RGBA", im.size, (0, 0, 0, 0))
    base.paste(im, (0, 0), vivo)
    base.save(os.path.join(pasta, nome + ".png"), optimize=True)
    return base.size


def folha(nome):
    im = limpa(Image.open(os.path.join(FONTE, nome + ".png")).convert("RGBA"))
    cel = {}
    for p in partes(im):
        cel.setdefault((min(3, int(p["cy"] * 4 / im.height)), min(3, int(p["cx"] * 4 / im.width))), []).append(p)
    return im, cel


def base_x(im, linhas=9):
    """Meio do caule: centro do alfa nas últimas linhas."""
    w, h = im.size
    px = im.getchannel("A").crop((0, h - 4 - linhas, w, h - 4)).tobytes()
    s = n = 0
    for i, v in enumerate(px):
        s += v * (i % w)
        n += v
    return s / n if n else w / 2


def plantas():
    med = {}
    for nome_folha, nomes in FOLHAS.items():
        im, cel = folha(nome_folha)
        for r, nome in enumerate(nomes):
            med[nome] = []
            for c in range(4):
                p = tira(im, cel[(r, c)])
                w, h = grava(p, AREA, f"p_{nome}_{c + 1}")
                med[nome].append([w, h, round(w / 2 if c == 3 and nome in MEIO else base_x(p), 1)])
        if nome_folha == "plantas_3":
            for c, nome in enumerate(["carrot", "wheat", "herbs", "blueberry"]):
                grava(tira(im, cel[(3, c)]), UI, "v_" + nome)
    return med


def canteiro():
    """Inteiro, terra seca, terra molhada e a moldura da frente em verde (o tempo), todos na mesma janela."""
    W, H = 486, 340
    fonte = Image.open(os.path.join(FONTE, "canteiros.png")).convert("RGBA")
    janela = lambda dx, dy: limpa(fonte.crop((522 + dx, 109 + dy, 522 + dx + W, 109 + dy + H)), 20, 250)
    meio, seca_f, molhada = janela(0, 0), janela(-505, 0), janela(-505, 471)

    def poli(ps, sua):
        m = Image.new("L", (W * 4, H * 4), 0)
        ImageDraw.Draw(m).polygon([((px / 3 - 12) * 4, (py / 3 - 9) * 4) for px, py in ps], fill=255)  # pontos lidos na ampliação 3x
        return m.resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(sua))
    solo = poli([(745, 193), (789, 193), (1340, 524), (818, 844), (765, 828), (711, 844), (194, 524)], .8)
    duro = solo.point(lambda v: 255 if v > 250 else 0)
    mm, alvo = ImageStat.Stat(meio.convert("RGB"), duro).mean, (205, 160, 110)
    seca = Image.merge("RGB", [c.point([max(0, min(255, int(alvo[i] + (v - mm[i]) * .95))) for v in range(256)]) for i, c in enumerate(meio.convert("RGB").split())])
    lum = seca_f.convert("L")
    rach = ImageChops.subtract(lum.filter(ImageFilter.GaussianBlur(9)), lum).point([0 if v < 22 else min(255, int((v - 22) * 5)) for v in range(256)]).filter(ImageFilter.GaussianBlur(.5))
    seca = Image.composite(Image.new("RGB", seca.size, (110, 66, 34)), seca, rach.point(lambda v: int(v * .85)))

    def terra(rgb):
        r = rgb.convert("RGBA")
        r.putalpha(solo)
        return r
    lado = ImageChops.lighter(poli([(168, 537), (190, 545), (707, 862), (707, 957), (150, 612), (141, 585), (146, 556)], .6),
                              poli([(1363, 537), (1341, 545), (821, 862), (821, 957), (1381, 612), (1390, 585), (1385, 556)], .6))
    verde = ImageOps.colorize(ImageOps.autocontrast(meio.convert("L"), cutoff=2), "#2d6a10", "#f0ffb0", mid="#7fce31").convert("RGBA")
    verde.putalpha(ImageChops.multiply(lado, meio.getchannel("A")))
    for im, nome in ((meio, "bed"), (terra(seca), "soil_dry"), (terra(molhada.convert("RGB")), "soil_wet"), (verde, "rail")):
        grava(im.resize((W, int(H * .9)), Image.LANCZOS), AREA, nome)  # a folha desenhou o losango um pouco mais alto que o do Sítio
    s = Image.new("L", (588, 400), 0)
    ImageDraw.Draw(s).polygon([(294, 62), (520, 214), (294, 370), (68, 214)], fill=150)
    sombra = Image.new("RGBA", s.size, (96, 46, 12, 0))
    sombra.putalpha(s.filter(ImageFilter.GaussianBlur(13)))
    sombra.save(os.path.join(AREA, "bed_shadow.png"), optimize=True)
    pe = Image.new("L", (128, 48), 0)  # sombrinha do pé da planta
    ImageDraw.Draw(pe).ellipse((14, 6, 114, 42), fill=165)
    im = Image.new("RGBA", pe.size, (48, 20, 6, 0))
    im.putalpha(pe.filter(ImageFilter.GaussianBlur(6)))
    im.save(os.path.join(AREA, "foot_shadow.png"), optimize=True)
    return [W, int(H * .9)]


def ferramentas():
    im, cel = folha("ferramentas")
    for (r, c), pasta, nome in (((0, 0), UI, "can"), ((0, 2), UI, "basket"), ((1, 0), UI, "drop"), ((2, 2), AREA, "mound"), ((3, 0), AREA, "stake"), ((3, 1), UI, "star")):
        grava(tira(im, cel[(r, c)]), pasta, nome)
    for (r, c), pre, n in (((2, 3), "clod", 5), ((3, 3), "leaf", 3)):
        for i, q in enumerate(sorted(cel[(r, c)], key=lambda q: -q["n"])[:n]):
            grava(tira(im, [q]), UI, f"{pre}{i + 1}")
    # montinho na frente do caule: só a barra de baixo, na cor de cada chão
    lip = im.crop((528, 664, 752, 724))
    m = Image.new("L", (lip.width * 4, lip.height * 4), 0)
    ImageDraw.Draw(m).ellipse((24, 24, 872, 456), fill=255)
    lip.putalpha(ImageChops.multiply(lip.getchannel("A"), m.resize(lip.size, Image.LANCZOS).filter(ImageFilter.GaussianBlur(1))))
    a = lip.getchannel("A")
    med = ImageStat.Stat(lip.convert("RGB"), a.point(lambda v: 255 if v > 200 else 0)).mean
    for nome, cor, ct in (("mid", (134, 80, 42), .9), ("dry", (206, 160, 108), .8), ("wet", (70, 43, 32), .9)):
        r = Image.merge("RGB", [c.point([max(0, min(255, int(cor[i] + (v - med[i]) * ct))) for v in range(256)]) for i, c in enumerate(lip.convert("RGB").split())])
        r.putalpha(a)
        grava(r, AREA, "lip_" + nome)
    # cesto em duas camadas: o legume entra entre o fundo e a borda da frente
    b = Image.open(os.path.join(UI, "basket.png")).convert("RGBA")
    arco = [(0, 372), (34, 372), (58, 352), (108, 402), (150, 442), (200, 473), (300, 508), (430, 521), (560, 508), (660, 473), (706, 442), (752, 402), (800, 352), (824, 372), (856, 372), (856, 836), (0, 836)]
    m = Image.new("L", (b.width * 4, b.height * 4), 0)
    ImageDraw.Draw(m).polygon(arco, fill=255)
    fr = b.copy()
    fr.putalpha(ImageChops.multiply(b.getchannel("A"), m.resize(b.size, Image.LANCZOS)))
    grava(fr, UI, "basket_front")
    im, cel = folha("legumes_extra")
    grava(tira(im, cel[(3, 1)]), UI, "clock")
    grava(tira(im, cel[(3, 2)]), UI, "lock")
    s = Image.new("RGBA", (96, 64), (0, 0, 0, 0))  # sementinha
    ImageDraw.Draw(s).ellipse((10, 9, 86, 55), fill="#f3dfb4", outline="#5a2c12", width=9)
    grava(s.resize((48, 32), Image.LANCZOS), UI, "seed")
    return b.size


def legumes():
    """Os que já existiam em outras folhas do jogo, inteiros."""
    def celula(arq, box, nome, piso=PISO, topo=250, gira=0, come=0):
        im = limpa(Image.open(os.path.join(ART, arq)).convert("RGBA").crop(box), piso, topo)
        r = tira(im, [max(partes(im), key=lambda p: p["n"])])
        if come:
            r.putalpha(r.getchannel("A").filter(ImageFilter.MinFilter(2 * come + 1)).filter(ImageFilter.GaussianBlur(.8)))
            r = r.crop(r.getchannel("A").getbbox())
        if gira:
            r = r.rotate(gira, Image.BICUBIC, expand=True)
            r = r.crop(r.getchannel("A").getbbox())
        r.thumbnail((230, 230), Image.LANCZOS)
        grava(r, UI, "v_" + nome)
    celula("fase1/fonte/folha_6.png", (384, 0, 768, 384), "potato")
    celula("fase1/fonte/folha_6.png", (1152, 0, 1536, 384), "zucchini")
    celula("cozinha_v3/fonte/ingredientes.png", (0, 0, 480, 512), "pumpkin")
    celula("cozinha_v3/fonte/ingredientes.png", (930, 512, 1536, 1024), "corn", gira=48)
    celula("cozinha_v3/fonte/legumes.png", (0, 730, 1000, 1152), "sweet_potato", gira=28)
    celula("chuva_v3/fonte/pecas.png", (0, 960, 512, 1536), "strawberry", 236, 252, come=4)
    p = limpa(Image.open(os.path.join(FONTE, "plantas_2.png")).convert("RGBA"))  # melancia: o círculo da planta pronta
    cx, cy, r = 888.5, 628.5, 88.5
    m = Image.new("L", (p.width * 2, p.height * 2), 0)
    ImageDraw.Draw(m).ellipse(((cx - r) * 2, (cy - r) * 2, (cx + r) * 2, (cy + r) * 2), fill=255)
    p.putalpha(ImageChops.multiply(p.getchannel("A"), m.resize(p.size, Image.LANCZOS)))
    grava(p.crop((int(cx - r - 2), int(cy - r - 2), int(cx + r + 3), int(cy + r + 3))), UI, "v_watermelon")


def caixa(nome, wd, hd, tabuas, K=3):
    """Madeira da caixa de sementes: a mesma textura da barra de abas, em tábuas, com borda grossa."""
    tex = Image.open(os.path.join(RAIZ, "game", "assets", "sprites", "ui", "home", "home_tabbar.png")).convert("RGBA").resize((1080, 311), Image.LANCZOS).crop((70, 28, 1010, 262)).convert("RGB")
    w, h = wd * K, hd * K
    im = Image.new("RGBA", (w, h))

    def rr(box, r):
        m = Image.new("L", (w * 2, h * 2), 0)
        ImageDraw.Draw(m).rounded_rectangle([v * 2 for v in box], r * 2, fill=255)
        return m.resize((w, h), Image.LANCZOS)

    def cola(cor, box, r):
        im.paste(cor if isinstance(cor, Image.Image) else Image.new("RGBA", (w, h), cor), (0, 0), rr(box, r))
    cola("#43180a", (0, 0, w - 1, h - 1), 30 * K)
    g = Image.new("RGBA", (1, h))
    for y in range(h):
        g.putpixel((0, y), tuple(int(a + (b - a) * y / h) for a, b in zip((168, 88, 48), (112, 48, 22))) + (255,))
    cola(g.resize((w, h)), (2 * K, 2 * K, w - 1 - 2 * K, h - 1 - 3 * K), 28 * K)
    b = ImageChops.subtract(rr((4 * K, 3 * K, w - 1 - 4 * K, h - 1 - 6 * K), 26 * K), rr((4 * K, 5 * K, w - 1 - 4 * K, h - 1), 26 * K))
    im.paste(Image.new("RGBA", (w, h), "#e09a63"), (0, 0), b.point(lambda v: int(v * .8)))
    x0, y0, x1, y1 = 11 * K, 10 * K, w - 1 - 11 * K, h - 1 - 14 * K
    cola("#43180a", (x0 - 2 * K, y0 - 2 * K, x1 + 2 * K, y1 + 2 * K), 21 * K)
    chao, H = Image.new("RGBA", (w, h)), (y1 - y0) / tabuas
    for i in range(tabuas):
        t = tex.resize((x1 - x0 + 1, round(H) + 1), Image.LANCZOS)
        if i % 2:
            t = t.transpose(Image.FLIP_LEFT_RIGHT)
        if i % 3 == 2:
            t = t.transpose(Image.FLIP_TOP_BOTTOM)
        chao.paste(ImageEnhance.Brightness(t).enhance((.86, .82, .88, .84)[i % 4]), (x0, round(y0 + i * H)))
    d = ImageDraw.Draw(chao)
    for i in range(1, tabuas):
        y = round(y0 + i * H)
        d.rectangle((x0, y - K, x1, y), fill="#6a2f14")
        d.rectangle((x0, y + 1, x1, y + K // 2 + 1), fill="#d79a66")
    cola(chao, (x0, y0, x1, y1), 19 * K)
    s = ImageChops.subtract(rr((x0, y0, x1, y1), 19 * K), rr((x0 + 3 * K, y0 + 7 * K, x1 - 3 * K, y1 - K), 17 * K).filter(ImageFilter.GaussianBlur(4 * K)))
    im.paste(Image.new("RGBA", (w, h), "#3b1406"), (0, 0), s.point(lambda v: int(v * .62)))
    im.save(os.path.join(UI, nome + ".png"), optimize=True)


def main():
    for pasta in (AREA, UI):
        os.makedirs(pasta, exist_ok=True)
    med = plantas()
    cant = canteiro()
    cesto = ferramentas()
    legumes()
    for nome, h, t in (("box1", 162, 2), ("box2", 276, 3), ("box3", 318, 4)):
        caixa(nome, 352, h, t)
    dados = {
        "schema": 1,
        "zoom": 0.79,
        "stages": [0.12, 0.38, 0.68, 1.0],
        "stage_scale": [1.22, 1.06, 1.0, 1.0],
        "drop_lift": [15, 22, 31, 38, 0],
        "bed": cant,
        "basket": list(cesto),
        "crops": {k: {"scale": v[0], "veg": v[1], "base": v[2], "lip": v[3], "tint": v[4], "stages": med[k]} for k, v in PLANTAS.items()},
    }
    texto = json.dumps(dados, ensure_ascii=False, indent=2)
    texto = re.sub(r"\[\s+([-0-9.,\s]+?)\s+\]", lambda m: "[" + re.sub(r"\s+", " ", m.group(1)) + "]", texto)  # listas de números numa linha só
    open(DADOS, "w", encoding="utf-8", newline="\n").write(texto + "\n")
    n = sum(len([f for f in os.listdir(p) if f.endswith(".png")]) for p in (AREA, UI))
    kb = sum(os.path.getsize(os.path.join(p, f)) for p in (AREA, UI) for f in os.listdir(p) if f.endswith(".png")) // 1024
    print("ok", n, "imagens", kb, "KB; canteiro", cant, "cesto", cesto)


if __name__ == "__main__":
    main()
