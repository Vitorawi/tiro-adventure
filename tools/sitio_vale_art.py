#!/usr/bin/env python3
"""O que fica em volta do Sítio: o vale atrás (céu, serra, campos, rio) e o campo da frente, perto de quem olha.

  python3 -I tools/sitio_vale_art.py        (depois tools/build_farm.py e godot --headless --path game --import)

Fontes do Scenario em tools/art/sitio_opus/fonte/: `vale.webp` e `campo_frente.webp` (as duas pinturas) e `frente.webp` (o galho).
A pintura cobre 2440 unidades da sala de largura; a base dela encosta no alto do Sítio, onde o chão de verdade aparece aos
poucos. O céu vai sem nuvens e as nuvens vão sozinhas (a diferença entre os dois), para elas passarem andando. O mapa
pequeno diz ao shader o que é água (vermelho), folha que balança (verde) e céu (azul). As pás do moinho saem da pintura e
viram uma peça que gira.
O campo da frente entra por cima do chão do Sítio a partir de `CAMPO_SOLTO`: ali a cor da pintura é a da grama do jogo.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
FONTE = ROOT / "tools/art/sitio_opus/fonte"
OUT = ROOT / "game/assets/sprites/areas/farm/sitio"
DADOS = ROOT / "tools/art/sitio_opus/planta/sitio_vale.json"

LARGO = 2440  # unidades da sala
CANTO = (-230, -1500)
BASE = 60  # até onde a pintura desce, em unidades da sala
ESCALA = 2304 / LARGO  # pontos da pintura por unidade
SOL = (252, 340)  # em pontos da pintura
# o campo da frente: canto e tamanho na sala, e onde ele aparece aos poucos
CAMPO, CAMPO_SOLTO = (-150, 1220, 2280, 760), (1315, 1365)
TOM = np.array([.9155, .9741, .8255])  # quanto falta para a pintura ter a cor da grama do jogo, lá no alto dela
COPAS = [(1322, 1365, 78, 58), (1268, 1360, 52, 44)]  # árvores pintadas que passam da emenda: meio e meia medida
# a linha das montanhas, em pontos da pintura
SERRA = [(0, 358), (60, 352), (150, 372), (260, 368), (400, 372), (470, 352), (530, 345), (600, 360), (640, 344), (720, 350), (800, 360), (900, 322), (1010, 305), (1100, 322),
         (1200, 342), (1240, 330), (1330, 345), (1440, 360), (1500, 345), (1600, 328), (1700, 345), (1800, 352), (1870, 335), (1960, 300), (2050, 278), (2130, 296), (2180, 300), (2240, 282), (2303, 292)]
# as pás do moinho, num recorte de cinco vezes a pintura a partir de MOINHO
MOINHO, CUBO = (1840, 360), (435, 418)
PAS = [[(252, 232), (325, 165), (425, 305), (462, 380), (440, 400), (365, 368)], [(625, 185), (692, 248), (565, 378), (470, 410), (455, 385), (525, 300)],
       [(230, 548), (375, 445), (350, 420), (365, 405), (440, 440), (432, 475), (288, 615)], [(455, 440), (500, 425), (560, 495), (670, 590), (598, 648), (495, 520)]]

TELHADO = [(400, 455), (408, 375), (440, 332), (480, 318), (565, 350), (643, 450)]
TORRE = [(394, 450), (640, 450), (642, 745), (352, 745)]


def ceu_limpo(im: Image.Image) -> np.ndarray:
    """O céu sem nuvens nem sol: a curva suave de cor que passa por trás deles (um quarto do tamanho)."""
    w, h = im.width // 4, 400 // 4
    a = np.asarray(im.crop((0, 0, im.width, 400)).resize((w, h), Image.BOX)).astype(np.float64) / 255
    yy, xx = np.mgrid[0:h, 0:w]
    x, y, sol = xx / (w / 2) - 1, yy / (h / 2) - 1, np.hypot(xx - SOL[0] / 4, yy - SOL[1] / 4)
    curvas = np.stack([x ** i * y ** j for i in range(5) for j in range(6) if i + j <= 6] + [np.exp(-sol / r) for r in (12, 30, 60, 110)], -1)
    vale = (yy < np.interp(np.arange(w) * 4, *zip(*SERRA)) / 4 - 3) & (sol > 12)
    out = np.zeros_like(a)
    for c in range(3):
        peso = np.ones(vale.sum())
        for _ in range(25):  # o que foge da curva é nuvem, e vai pesando menos
            k = np.linalg.lstsq(curvas[vale] * peso[:, None], a[..., c][vale] * peso, rcond=None)[0]
            peso = 1 / (1 + ((curvas[vale] @ k - a[..., c][vale]) / .025) ** 2)
        out[..., c] = curvas @ k
    return np.clip(out, 0, 1)


def macio(m: np.ndarray, raio: float) -> np.ndarray:
    """Desfoque de um quadro de números, primeiro de lado e depois de alto a baixo."""
    n = round(raio * 3)
    sino = np.exp(-(np.arange(-n, n + 1) / raio) ** 2 / 2)
    for _ in range(2):
        beira = np.pad(m, ((n, n), (0, 0)), "edge")
        m = sum(k * beira[i:i + m.shape[0]] for i, k in enumerate(sino / sino.sum())).T
    return m


def sem_pas(im: Image.Image) -> tuple[Image.Image, Image.Image]:
    """Tira as pás da pintura e devolve também só elas, com fundo transparente e o cubo no meio."""
    lado = 5
    caixa = (MOINHO[0], MOINHO[1], MOINHO[0] + 220, MOINHO[1] + 180)
    parte = im.crop(caixa)
    mascara = Image.new("L", (220 * lado, 180 * lado), 0)
    d = ImageDraw.Draw(mascara)
    for pa in PAS:
        d.polygon(pa, fill=255)
    d.ellipse((CUBO[0] - 48, CUBO[1] - 48, CUBO[0] + 48, CUBO[1] + 48), fill=255)
    pequena = mascara.resize(parte.size, Image.BOX)
    furo = np.asarray(pequena.filter(ImageFilter.MaxFilter(5))) > 20
    # o remendo não mistura as três coisas que as pás tapavam: a serra atrás, o telhado e a parede da torre
    chapa = Image.new("L", mascara.size, 0)
    ImageDraw.Draw(chapa).polygon(TORRE, fill=2)
    ImageDraw.Draw(chapa).polygon(TELHADO, fill=1)
    onde = np.asarray(chapa.resize(parte.size, Image.NEAREST))
    cheio = np.asarray(parte).astype(np.float64)
    for grupo in (0, 1, 2):
        dentro = onde == grupo
        peso = (dentro & ~furo).astype(np.float64)
        for raio in (1.5, 3, 6, 12, 24):
            p = macio(peso, raio)
            cor = np.stack([macio(cheio[..., c] * peso, raio) for c in range(3)], -1) / np.maximum(p, 1e-6)[..., None]
            novo = dentro & (peso == 0) & (p > .03)
            cheio[novo] = cor[novo]
            peso[novo] = 1
    limpa = im.copy()
    limpa.paste(Image.fromarray(np.uint8(np.clip(cheio, 0, 255))), caixa[:2])
    pas = parte.convert("RGBA")
    pas.putalpha(mascara.filter(ImageFilter.GaussianBlur(3)).resize(parte.size, Image.BOX))
    cx, cy = round(CUBO[0] / lado), round(CUBO[1] / lado)
    return limpa, pas.crop((cx - 60, cy - 60, cx + 60, cy + 60))


def recortes(folha: Image.Image) -> dict[str, Image.Image]:
    """As peças da frente, uma por mancha da folha."""
    pontos = np.asarray(folha.getchannel("A").resize((256, 256), Image.BOX)) > 6
    dono = np.zeros(pontos.shape, int)
    achadas = []
    for y, x in zip(*np.nonzero(pontos)):
        if dono[y, x]:
            continue
        n = len(achadas) + 1
        pilha, cx = [(y, x)], [256, 256, 0, 0, 0]
        dono[y, x] = n
        while pilha:
            j, i = pilha.pop()
            cx = [min(cx[0], i), min(cx[1], j), max(cx[2], i), max(cx[3], j), cx[4] + 1]
            for b, a in ((j + 1, i), (j - 1, i), (j, i + 1), (j, i - 1)):
                if 0 <= b < 256 and 0 <= a < 256 and pontos[b, a] and not dono[b, a]:
                    dono[b, a] = n
                    pilha.append((b, a))
        achadas.append(cx)
    altas = sorted((c for c in achadas if c[4] > 400), key=lambda c: c[1])
    assert len(altas) == 6, altas
    grandes = [c for fila in (altas[:2], altas[2:4], altas[4:]) for c in sorted(fila)]
    k = folha.width / 256
    return {nome: folha.crop((int(c[0] * k), int(c[1] * k), int((c[2] + 1) * k), int((c[3] + 1) * k)))
            for nome, c in zip(("canto_e", "canto_d", "mato_a", "mato_b", "galho", "flores"), grandes)}


def reduz(im: Image.Image, k: float) -> Image.Image:
    return im.convert("RGBa").resize((round(im.width * k), round(im.height * k)), Image.LANCZOS).convert("RGBA")


def malha(lado: int = 256, celas: int = 8) -> Image.Image:
    """A rede de luz do fundo da água, que se repete sem emenda: clara onde duas células se encostam."""
    acaso = np.random.default_rng(3).uniform(.12, .88, (celas, celas, 2))
    y, x = (np.mgrid[0:lado, 0:lado] + .5) / lado * celas
    perto, depois = np.full(x.shape, 9.), np.full(x.shape, 9.)
    for j in range(-1, 2):
        for i in range(-1, 2):
            cx, cy = np.floor(x) + i, np.floor(y) + j
            ponto = acaso[cy.astype(int) % celas, cx.astype(int) % celas]
            d = np.hypot(cx + ponto[..., 0] - x, cy + ponto[..., 1] - y)
            depois = np.where(d < perto, perto, np.minimum(depois, d))
            perto = np.minimum(perto, d)
    rede = 1 - np.clip((depois - perto) / .11, 0, 1)
    return Image.fromarray(np.uint8(rede * rede * (3 - 2 * rede) * 255))


def campo() -> dict:
    """A pintura do campo da frente, em três pedaços, e o mapa dela: água (vermelho), folha (verde), já inteira (azul)."""
    im = Image.open(FONTE / "campo_frente.webp").convert("RGB")
    k = im.width / CAMPO[2]
    y = np.arange(im.height) / k + CAMPO[1]
    w = 1 - np.clip((y - 1330) / 330, 0, 1)
    w = (w * w * (3 - 2 * w))[:, None]
    certa = Image.new("RGB", im.size)
    for topo in range(0, im.height, 256):
        faixa = np.asarray(im.crop((0, topo, im.width, topo + 256)), np.float32)
        capim = np.clip((faixa[..., 1:2] / (faixa[..., 0:1] + 1) - .80) / .10, 0, 1)  # só a grama muda de cor, a estrada não
        certa.paste(Image.fromarray(np.uint8(faixa * (1 + (TOM - 1) * w[topo:topo + 256, None] * capim))), (0, topo))
    pedacos = []
    for i in range(3):
        x0, x1 = max(0, i * im.width // 3 - 6), min(im.width, (i + 1) * im.width // 3 + 6)
        certa.crop((x0, 0, x1, im.height)).save(OUT / f"campo_{i}.webp", quality=92, method=5)
        pedacos.append([round(x0 / im.width, 6), round((x1 - x0) / im.width, 6)])
    meia = im.resize((im.width // 4, im.height // 4), Image.BOX)
    r, g, b = (np.asarray(c).astype(int) for c in meia.split())
    agua = (b > r + 14) & (g > r + 14) & (b > 80) & (np.arange(meia.width) > meia.width * .66)
    folha = (g > r * .84) & (g > b + 24)
    solta = np.clip((np.arange(meia.height) * 4 / k + CAMPO[1] - CAMPO_SOLTO[0]) / (CAMPO_SOLTO[1] - CAMPO_SOLTO[0]), 0, 1)
    solta = np.repeat((solta * solta * (3 - 2 * solta))[:, None], meia.width, 1)
    yy, xx = np.mgrid[0:meia.height, 0:meia.width] * 4 / k
    for x, alto, a, c in COPAS:
        d = np.hypot((xx + CAMPO[0] - x) / a, (yy + CAMPO[1] - alto) / c)
        solta = np.maximum(solta, np.clip((1.04 - d) / .1, 0, 1))
    como = lambda m: Image.fromarray(np.uint8(m * 255))
    Image.merge("RGB", (como(agua).filter(ImageFilter.MedianFilter(5)).filter(ImageFilter.GaussianBlur(1.2)), como(folha).filter(ImageFilter.MedianFilter(3)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(3)),
                        como(solta))).save(OUT / "campo_mapa.png")
    return {"box": list(CAMPO), "tiles": pedacos}


def main() -> None:
    malha().save(OUT / "agua_malha.png")
    im = Image.open(FONTE / "vale.webp").convert("RGB")
    im = im.crop((0, 0, im.width, round((BASE - CANTO[1]) * ESCALA)))
    limpa, pas = sem_pas(im)
    pedacos = []
    # em três pedaços, com uma sobrinha de cada lado: um por vez, nenhum para a tela ao carregar
    largo_px = im.width // 3
    for i in range(3):
        x0, x1 = max(0, i * largo_px - 6), min(im.width, (i + 1) * largo_px + 6)
        limpa.crop((x0, 0, x1, im.height)).save(OUT / f"vale_{i}.webp", quality=93, method=5)
        pedacos.append([round(x0 / im.width, 6), round((x1 - x0) / im.width, 6)])

    ceu = ceu_limpo(im)
    Image.fromarray(np.uint8(ceu * 255 + .5)).save(OUT / "vale_ceu.png")
    largo = np.asarray(Image.fromarray(np.uint8(ceu * 255 + .5)).resize((im.width // 2, 200), Image.BICUBIC)).astype(np.float64)
    pintado = np.asarray(im.crop((0, 0, im.width, 400)).resize((im.width // 2, 200), Image.BOX)).astype(np.float64)
    yy, xx = np.mgrid[0:200, 0:im.width // 2]
    serra = np.interp(np.arange(im.width // 2) * 2, *zip(*SERRA)) / 2
    so = np.clip((serra - 6 - yy) / 10, 0, 1) * np.clip((np.hypot(xx - SOL[0] / 2, yy - SOL[1] / 2) - 22) / 16, 0, 1)
    nuvens = (pintado - largo) * so[..., None]
    # meio-tom = nada; o que é mais claro ou mais escuro que o céu fica dos dois lados dele
    Image.fromarray(np.uint8(np.clip(nuvens / 255 / .743 * 255 + 128, 0, 255))).save(OUT / "vale_nuvens.webp", quality=92, method=5)

    meia = im.resize((im.width // 2, im.height // 2), Image.BOX)
    r, g, b = (np.asarray(c).astype(int) for c in meia.split())
    linhas = np.arange(meia.height)[:, None]
    agua = (b > r + 30) & (b > 95) & (g > r + 10) & (linhas > 310)
    folha = (g > b + 22) & (g > r * .84) & (r < 175) & (linhas > 215)
    ar = np.clip((serra - 2 - linhas) / 10, 0, 1)
    como = lambda m: Image.fromarray((m * 255).astype(np.uint8))
    mapa = Image.merge("RGB", (como(agua).filter(ImageFilter.MedianFilter(3)).filter(ImageFilter.GaussianBlur(1)), como(folha).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(4)), como(ar)))
    mapa.resize((576, round(576 * im.height / im.width)), Image.BOX).save(OUT / "vale_mapa.png")

    pecas = {n: reduz(p, .62) for n, p in recortes(Image.open(FONTE / "frente.webp").convert("RGBA")).items() if n == "galho"} | {"pas": pas}
    x = y = linha = 0
    onde, folha_w = {}, 640
    for nome in sorted(pecas, key=lambda n: -pecas[n].height):
        w, h = pecas[nome].size
        if x + w + 8 > folha_w:
            x, y, linha = 0, y + linha, 0
        onde[nome] = [x + 4, y + 4, w, h]
        x, linha = x + w + 8, max(linha, h + 8)
    folha = Image.new("RGBA", (folha_w, (y + linha + 3) // 4 * 4))
    for nome, (px, py, _w, _h) in onde.items():
        folha.paste(pecas[nome], (px, py))
    folha.save(OUT / "frente.webp", quality=92, method=5)
    cubo = [round(CANTO[0] + (MOINHO[0] + CUBO[0] / 5) / ESCALA, 1), round(CANTO[1] + (MOINHO[1] + CUBO[1] / 5) / ESCALA, 1)]
    DADOS.write_text(json.dumps({"box": [*CANTO, LARGO, BASE - CANTO[1]], "sun": [round(CANTO[0] + SOL[0] / ESCALA, 1), round(CANTO[1] + SOL[1] / ESCALA, 1)],
                                 "mill": [*cubo, round(120 / ESCALA, 1)], "tiles": pedacos, "high_sky": [[round(float(v), 3) for v in ceu[2:14, max(0, c - 20):c + 20].mean((0, 1))] for c in np.linspace(0, ceu.shape[1] - 1, 13).astype(int)],
                                 "front_size": list(folha.size), "front_parts": onde, "field": campo()}, indent=1))
    print(im.size, folha.size, onde)


if __name__ == "__main__":
    main()
