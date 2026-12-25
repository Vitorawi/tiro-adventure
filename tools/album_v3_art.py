"""Arte do Álbum em tela cheia (caderno de fotos). Fontes em tools/art/album_v3/fonte/ (Figma, 25/12/2026).
  py -X utf8 tools/album_v3_art.py jogo       -> game/assets/sprites/ui/album/book/*.png e sketch/<id>.png
  py -X utf8 tools/album_v3_art.py prototipo  -> build/album_prototipo/img/*.webp
Depois do "jogo": --import do Godot (e tools/web_lossy_imports.py, que o deploy já roda)."""
import json, os, sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageMath, ImageOps

RAIZ = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
FONTE = os.path.join(RAIZ, "tools/art/album_v3/fonte")
ALBUM = os.path.join(RAIZ, "game/assets/sprites/ui/album")
PECAS = ["camera", "clover", "star", "star_off", "tape_red", "tape_green", "tape_yellow", "pin"]
MELHORAR = ["dish", "dish_luck", "dish_small", "wall_frame", "btn_ok", "btn_go", "tag", "burst"]  # melhorar.png (Scenario)


def pagina():
    """A folha do caderno com a altura do celular: dois vãos entre furos são repetidos, sem esticar os furos."""
    im = Image.open(os.path.join(FONTE, "pagina.png")).convert("RGB")
    a, b = 451, 594  # meio de dois vãos seguidos entre os furos
    faixa = im.crop((0, a, im.width, b))
    alto = im.height + 2 * (b - a)
    novo = Image.new("RGB", (im.width, alto))
    novo.paste(im.crop((0, 0, im.width, b)), (0, 0))
    novo.paste(faixa, (0, b))
    novo.paste(faixa, (0, b + (b - a)))
    novo.paste(im.crop((0, b, im.width, im.height)), (0, b + 2 * (b - a)))
    # emendas: mistura de 24 px para a fibra do papel não marcar
    for y in (b, b + (b - a)):
        for i in range(24):
            t = i / 24
            cima = novo.crop((0, y - 24 + i, im.width, y - 23 + i))
            orig = im.crop((0, min(im.height - 1, a - 24 + i), im.width, min(im.height, a - 23 + i)))
            novo.paste(Image.blend(cima, orig, t), (0, y - 24 + i))
    return novo


def conta(f, **imagens):
    """Conta pixel a pixel (Pillow puro), devolve um canal de 0 a 255."""
    r = ImageMath.lambda_eval(lambda v: v["convert"](v["max"](v["min"](f(v), 255.0), 0.0), "L"), **{k: i.convert("F") for k, i in imagens.items()})
    return r


def pecas():
    im = Image.open(os.path.join(FONTE, "pecas.png")).convert("RGBA")  # já vem transparente
    cw, ch = im.width // 4, im.height // 2
    saida = {}
    for i, nome in enumerate(PECAS):
        x, y = (i % 4) * cw, (i // 4) * ch
        p = im.crop((x, y, x + cw, y + ch))
        saida[nome] = p.crop(p.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox())
    return saida


def pecas_melhorar():
    """A página de melhorar e o quadro da Home: cada peça é o maior desenho da sua casa na grade 4×2."""
    im = Image.open(os.path.join(FONTE, "melhorar.png")).convert("RGBA")
    a = im.getchannel("A").point(lambda v: v if v > 24 else 0)  # tira a poeira quase invisível do fundo
    im.putalpha(a)
    cw, ch = im.width // 4, im.height // 2
    saida = {}
    for i, nome in enumerate(MELHORAR):
        x, y = (i % 4) * cw, (i // 4) * ch
        p = im.crop((x, y, x + cw, y + ch))
        p = p.crop(p.getchannel("A").point(lambda v: 255 if v > 120 else 0).getbbox())
        if nome.startswith("btn_"):  # a gotinha de brilho da esquerda parecia um ponto antes da palavra
            tapa = Image.new("L", p.size, 0)
            ImageDraw.Draw(tapa).ellipse((20, 60, 46, 86), fill=255)
            limpo = p.copy()
            limpo.paste(p.crop((46, 50, 78, 96)), (17, 50))
            p.paste(limpo, (0, 0), tapa.filter(ImageFilter.GaussianBlur(2.5)))
        saida[nome] = p
    return saida


def fotos():
    return [p["id"] for p in json.load(open(os.path.join(RAIZ, "game/data/album.json"), encoding="utf-8"))["photos"]]


def base(id):
    for c in (f"rarities/{id}/common.png", f"illustrated/{id}.png"):
        c = os.path.join(ALBUM, c)
        if os.path.exists(c): return Image.open(c).convert("RGB")
    return None


def rascunho(im, lado=(304, 256)):
    """A foto que falta: o desenho dela a lápis marrom, em papel transparente."""
    im = ImageOps.fit(im, (lado[0] * 2, lado[1] * 2), Image.LANCZOS)
    g = im.convert("L").filter(ImageFilter.GaussianBlur(1.2))
    b = ImageOps.invert(g).filter(ImageFilter.GaussianBlur(9))
    traco = conta(lambda v: (255.0 - v["min"](v["g"] * 255.0 / v["max"](255.0 - v["b"], 1.0), 255.0)) * 1.9 - 15.0, g=g, b=b)
    sombra = conta(lambda v: (150.0 - v["g"]) * 0.37, g=g)
    beira = Image.new("L", im.size, 0)  # some nas beiradas, como desenho no papel
    ImageDraw.Draw(beira).rounded_rectangle((26, 26, im.width - 27, im.height - 27), 40, fill=255)
    beira = beira.filter(ImageFilter.GaussianBlur(16))
    alfa = ImageChops.multiply(ImageChops.lighter(traco, sombra), beira).point(lambda v: int(v * 0.86))
    papel = Image.new("RGBA", im.size, (134, 84, 46, 0))
    papel.putalpha(alfa)
    return papel.resize(lado, Image.LANCZOS)


def filme(lado=(456, 384)):
    """A foto que ainda não foi revelada: papel fotográfico escuro, a patinha e um reflexo."""
    w, h = lado[0] * 2, lado[1] * 2
    topo, meio, fim = (111, 90, 75), (63, 47, 39), (92, 72, 60)
    im = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(im)
    for i in range(w + h):
        t = i / (w + h - 1)
        a, b, k = (topo, meio, t / 0.55) if t < 0.55 else (meio, fim, (t - 0.55) / 0.45)
        d.line([(i, 0), (i - h, h)], fill=tuple(round(a[c] + (b[c] - a[c]) * k) for c in range(3)), width=2)
    e, ox, oy, cor = 9.6, w / 2 - 20 * 9.6, h / 2 - 18 * 9.6, (138, 114, 98)
    for x, y, rx, ry in ((7, 15, 4.6, 6.2), (15.4, 7.4, 4.8, 6.8), (25, 7.4, 4.8, 6.8), (33.2, 15, 4.6, 6.2)):
        d.ellipse((ox + (x - rx) * e, oy + (y - ry) * e, ox + (x + rx) * e, oy + (y + ry) * e), fill=cor)
    d.ellipse((ox + 11 * e, oy + 16 * e, ox + 29 * e, oy + 33 * e), fill=cor)
    d.ellipse((ox + 8 * e, oy + 22 * e, ox + 21 * e, oy + 35 * e), fill=cor)
    d.ellipse((ox + 19 * e, oy + 22 * e, ox + 32 * e, oy + 35 * e), fill=cor)
    brilho = Image.new("L", (w, h), 0)
    ImageDraw.Draw(brilho).polygon([(w * 0.56, 0), (w * 0.72, 0), (w * 0.38, h), (w * 0.22, h)], fill=52)
    im.paste((255, 255, 255), (0, 0), brilho.filter(ImageFilter.GaussianBlur(34)))
    return im.resize(lado, Image.LANCZOS)


def salva_webp(im, nome, q=86, lado=None):
    if lado: im = im.resize((lado, round(im.height * lado / im.width)), Image.LANCZOS)
    im.save(os.path.join(RAIZ, "build/album_prototipo/img", nome + ".webp"), quality=q, method=6)


def prototipo(so_pecas=False):
    salva_webp(pagina(), "page", 88, 864)
    for n, p in pecas().items(): salva_webp(p, n, 90, {"camera": 260, "clover": 264, "star": 290, "star_off": 290, "pin": 130}.get(n, 180))
    for n, p in pecas_melhorar().items(): salva_webp(p, "m_" + n, 92)
    for i in range(1, 5): salva_webp(Image.open(f"{ALBUM}/frames/frame_{i}.png").convert("RGBA"), f"frame_{i}", 88)
    if so_pecas: return
    ids = "h_arrival f_bath h_first_night h_growth_puppy h_first_trick s_carrot_thief s_sprinkler p_ball_king h_week_group h_growth_teething s_foam_ghost p_curled s_begging p_ball_hug h_first_walk f_friend f_tooth f_rare s_hero_shadow h_growth_explorer".split()
    for id in ids:
        b = base(id)
        if b is None:
            print("sem arte:", id); continue
        salva_webp(rascunho(b), "d_" + id, 80)
        for k, chave in enumerate(["common", "shiny", "rare", "holographic"], 1):
            c = f"{ALBUM}/rarities/{id}/{chave}.png"
            im = Image.open(c).convert("RGB") if os.path.exists(c) else b
            if k == 1 or os.path.exists(c): salva_webp(ImageOps.fit(im, (560, 472), Image.LANCZOS), f"{id}_{k}", 80)


def respiro(p, folha=None):
    """Beirada transparente e medidas múltiplas de 8: sem ela o contorno da beirada some quando a peça é reduzida."""
    cheia = Image.new("RGBA", folha or (-(-(p.width + 6) // 8) * 8, -(-(p.height + 6) // 8) * 8), (0, 0, 0, 0))
    cheia.paste(p, ((cheia.width - p.width) // 2, (cheia.height - p.height) // 2))
    return cheia


def apagado(p):
    """A folha do trevo que ainda não acendeu: quase sem cor e mais clara."""
    from PIL import ImageEnhance
    a = p.getchannel("A")
    q = ImageEnhance.Contrast(ImageEnhance.Brightness(ImageEnhance.Color(p.convert("RGB")).enhance(0.16)).enhance(1.2)).enhance(0.8).convert("RGBA")
    q.putalpha(a)
    return q


def jogo():
    pasta = os.path.join(ALBUM, "book"); os.makedirs(pasta, exist_ok=True)
    pagina().save(os.path.join(pasta, "page.png"), optimize=True)
    filme().save(os.path.join(pasta, "film.png"), optimize=True)
    # O trevo grande aparece com 196 px e a estrela do prato com 88: estes dois vão quase no tamanho da fonte.
    for n, p in pecas().items():
        lado = {"camera": 260, "clover": 264, "pin": 120, "star": 264, "star_off": 264}.get(n, 180)
        p = p.resize((lado, round(p.height * lado / p.width)), Image.LANCZOS)
        # As duas estrelas ficam uma por cima da outra: mesma folha para as duas.
        respiro(p, (272, 264) if n.startswith("star") else None).save(os.path.join(pasta, n + ".png"), optimize=True)
        if n == "clover": respiro(apagado(p)).save(os.path.join(pasta, "clover_off.png"), optimize=True)
    novas = pecas_melhorar()
    for n, de in {"dish": "dish_small", "dish_luck": "dish_luck", "boost_ok": "btn_ok", "boost_go": "btn_go", "tag": "tag", "burst": "burst"}.items():
        respiro(novas[de]).save(os.path.join(pasta, n + ".png"), optimize=True)
    respiro(novas["wall_frame"]).save(os.path.join(RAIZ, "game/assets/sprites/ui/home/home_quadro.png"), optimize=True)
    pasta = os.path.join(ALBUM, "sketch"); os.makedirs(pasta, exist_ok=True)
    for id in fotos():
        b = base(id)
        if b is None: print("sem arte:", id); continue
        rascunho(b).save(os.path.join(pasta, id + ".png"), optimize=True)


if __name__ == "__main__":
    {"jogo": jogo, "prototipo": prototipo}[sys.argv[1]]()
