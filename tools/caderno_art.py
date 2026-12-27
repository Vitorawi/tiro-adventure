"""Recorta a arte do caderno do Tiro (docs/plans/codex) para game/assets/sprites/ui/notebook/.

Fontes: tools/art/codex/fonte/ (Scenario) e, para os truques e os peixes grandes, a arte que o jogo já tem mas que mora
em pacotes baixados sob demanda (data/packs.json): o caderno abre sem esperar por eles.

Uso: python3 tools/caderno_art.py   (depois: godot --headless --path game --import e tools/web_lossy_imports.py)
"""
import functools
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw
from scipy import ndimage

from fase1_art import PORTRAITS

RAIZ = Path(__file__).resolve().parents[1]
UI = RAIZ / "game/assets/sprites/ui"
FONTE = RAIZ / "tools/art/codex/fonte"
SAIDA = UI / "notebook"
FIGURA = 240

CENAS = {"cenas_a.webp": ["horta", "cozinha", "criacoes", "lagoa", "bancada", "natureza"],
         "cenas_b.webp": ["passeios", "vila", "feira", "tesouros", "presentes", "amigos"]}
# folha: (colunas, linhas, prefixo, nomes na ordem da folha)
FOLHAS = {
    # As sete primeiras casas são da Mochila, que o Caderno reaproveita (tools/mochila_art.py, NOTEBOOK).
    "faltavam.webp": (4, 4, "item", [""] * 11 + ["greenhouse", "bosque", "caverna", "prado", "sewing"]),
    "roupas.webp": (4, 4, "wear", ["plaid_bow", "flower_clip", "bow_tie", "sailor_scarf", "explorer_backpack", "star_glasses", "glow_collar",
                                   "red_scarf", "blue_collar", "yellow_bow", "rain_coat", "topknot_bow", "flower_crown", "shell_collar",
                                   "knit_sweater", "feather_hat"]),
    "roupas_2.webp": (4, 5, "wear", ["farm_ribbon", "trail_bandana", "cook_apron", "explorer_charm", "garden_hat", "artisan_outfit",
                                     "merchant_apron", "miner_helmet", "clean_bow", "heart_collar", "digger_bandana", "park_bow",
                                     "explorer_hat", "walker_bandana", "golden_cape", "caramel_bandana", "community_ribbon", "friends_scarf",
                                     "week_chef_hat"]),
    "pecas.webp": (4, 3, "part", ["book", "tiro", "help", "", "", "", "brush", "", "", "", "", ""]),
}
# Bichos do sítio e amigos: no mapa e no passeio são miúdos; aqui saem da folha original, no tamanho da página.
ARTE = RAIZ / "tools/art"
BICHOS = [(ARTE / "fase1/fonte/folha_5.png", 4, 4, {"animal_chicken_white": (1, 2), "animal_chicken_brown": (2, 2), "animal_chicken_black": (3, 2),
                                                    "animal_cow_white": (0, 3), "animal_cow_brown": (1, 3), "animal_cow_spotted": (2, 3)}),
          (ARTE / "praca_e_mata/fonte/P4.png", 4, 4, {"friend_pipoca": (3, 0), "friend_fred": (3, 1), "friend_mel": (3, 2), "friend_bolota": (3, 3)}),
          (ARTE / "amigos_novos/fonte/A1.png", 4, 4, {"friend_pacoca": (3, 0), "friend_nuvem": (3, 2)})]
TRUQUES = ("sit", "paw", "lie_down", "roll", "spin", "talk", "jump")
# As patas de cada uma das oito poses do leitor na folha: é por elas que as poses se alinham.
PATAS = [(81, 556), (592, 556), (1103, 556), (1614, 556), (81, 1068), (591, 1068), (1104, 1068), (1618, 1068)]


def cabe(im: Image.Image, lado: int) -> Image.Image:
    caixa = im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    im = im.crop(caixa) if caixa else im
    k = min(1.0, lado / im.width, lado / im.height)
    return im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)


@functools.lru_cache(maxsize=None)
def pedacos(arquivo: str, colunas: int, linhas: int) -> dict:
    """Cada mancha solta da folha vai para a casa onde está o centro dela: nada do vizinho entra no recorte."""
    im = Image.open(FONTE / arquivo).convert("RGBA")
    px = np.array(im)
    rotulos, _total = ndimage.label(ndimage.binary_dilation(px[:, :, 3] > 24, iterations=3))
    casas: dict = {}
    for n, (y, x) in enumerate(ndimage.find_objects(rotulos), 1):
        casa = (int((x.start + x.stop) / 2 / im.width * colunas), int((y.start + y.stop) / 2 / im.height * linhas))
        casas.setdefault(casa, []).append((n, y, x))
    prontos = {}
    for casa, partes in casas.items():
        y0, y1 = min(p[1].start for p in partes), max(p[1].stop for p in partes)
        x0, x1 = min(p[2].start for p in partes), max(p[2].stop for p in partes)
        corte = px[y0:y1, x0:x1].copy()
        corte[~np.isin(rotulos[y0:y1, x0:x1], [p[0] for p in partes])] = 0
        prontos[casa] = Image.fromarray(corte)
    return prontos


def grava(im: Image.Image, nome: str) -> None:
    im.save(SAIDA / nome, **({"quality": 90, "method": 4} if nome.endswith(".webp") else {}))


def cenas() -> None:
    for arquivo, nomes in CENAS.items():
        folha = Image.open(FONTE / arquivo).convert("RGB")
        w, h = folha.width / 2, folha.height / 3
        for i, nome in enumerate(nomes):
            c, l = i % 2, i // 2
            # 14 px de folga: a linha branca entre as cenas fica de fora.
            corte = folha.crop((round(c * w) + 14, round(l * h) + 14, round((c + 1) * w) - 14, round((l + 1) * h) - 14))
            grava(corte.resize((720, 468), Image.LANCZOS), f"scene_{nome}.webp")


def figuras() -> None:
    for arquivo, (colunas, linhas, prefixo, nomes) in FOLHAS.items():
        casas = pedacos(arquivo, colunas, linhas)
        for i, nome in enumerate(nomes):
            if nome:
                grava(cabe(casas[(i % colunas, i // colunas)], 180 if prefixo == "part" else FIGURA), f"{prefixo}_{nome}.png")


def bichos() -> None:
    for folha, colunas, linhas, casas in BICHOS:
        recortes = pedacos(folha, colunas, linhas)
        for nome, casa in casas.items():
            grava(cabe(recortes[casa], FIGURA), f"{nome}.png")


def rostos() -> None:
    """Gente em medalhão redondo: o retrato é um recorte quadrado e, solto no papel, aparecia cortado dos lados."""
    n = FIGURA * 4
    retratos = {**PORTRAITS, "artisan": ("artisan", 45, 0, 290)}
    for npc in [*retratos, "guide"]:
        if npc == "guide":  # ainda não tem desenho: o retrato em pixel, ampliado certinho
            rosto = Image.open(UI.parent / "characters/npc_guide/portrait.png").convert("RGBA").resize((960, 960), Image.NEAREST)
        else:
            quem, x, y, lado = retratos[npc]
            rosto = Image.open(UI / f"stage/char_{quem}.png").convert("RGBA").crop((x, y, x + lado, y + lado)).resize((n, n), Image.LANCZOS)
        medalha = Image.new("RGBA", (n, n))
        traco = ImageDraw.Draw(medalha)
        traco.ellipse((8, 8, n - 8, n - 8), fill=(150, 92, 48, 255))
        traco.ellipse((34, 34, n - 34, n - 34), fill=(255, 240, 208, 255))
        fundo = Image.new("RGBA", (n, n), (246, 214, 160, 255))
        fundo.alpha_composite(rosto)
        furo = Image.new("L", (n, n))
        ImageDraw.Draw(furo).ellipse((62, 62, n - 62, n - 62), fill=255)
        medalha.paste(fundo, (0, 0), furo)
        grava(medalha.resize((FIGURA, FIGURA), Image.LANCZOS), f"face_{npc}.png")


def cantinho() -> None:
    """A sala fica presa em cima; a mesa sobe ou desce com a altura do celular."""
    quarto = Image.open(FONTE / "cantinho.webp").convert("RGB")
    grava(quarto.crop((0, 0, 1024, 944)).resize((800, 738), Image.LANCZOS), "room.webp")
    # A mesa nasceu laranja demais: um pouco do marrom da caixa de sementes por cima, e menos vermelho.
    mesa = quarto.crop((0, 948, 1024, 2180)).resize((800, 963), Image.LANCZOS)
    mesa = Image.blend(mesa, ImageChops.multiply(mesa, Image.new("RGB", mesa.size, (214, 176, 168))), 0.75)
    h, s, v = mesa.convert("HSV").split()
    mesa = Image.merge("HSV", (h.point(lambda p: (p + 4) % 256), s.point(lambda p: int(p * 0.8)), v.point(lambda p: min(255, int(p * 1.04)))))
    grava(mesa.convert("RGB"), "table.webp")


def livro() -> None:
    aberto = Image.open(FONTE / "livro_redondo.webp").convert("RGBA")
    grava(aberto.crop((13, 100, 1525, 920)).resize((1080, 586), Image.LANCZOS), "book.png")
    # A folha que vira é a própria página, recortada sem a capa.
    for lado, x0, x1 in (("left", 128, 768), ("right", 768, 1412)):
        folha = aberto.convert("RGB").crop((x0, 133, x1, 747)).resize((460, 440), Image.LANCZOS)
        # Cantos de fora redondos, como o papel do livro: sem isto a folha virando mostra quinas.
        mascara = Image.new("L", (460 * 4, 440 * 4), 255)
        fora = Image.new("L", mascara.size, 0)
        ImageDraw.Draw(fora).rounded_rectangle((0, 0, 460 * 4 - 1, 440 * 4 - 1), 27 * 4, fill=255)
        metade = (0, 0, 920, 1760) if lado == "left" else (920, 0, 1840, 1760)
        mascara.paste(fora.crop(metade), metade)
        folha.putalpha(mascara.resize((460, 440), Image.LANCZOS))
        grava(folha, f"page_{lado}.webp")


def leitor() -> None:
    """O Tiro que lê: oito poses alinhadas pelas patas, para trocar sem pular."""
    folha = np.array(Image.open(FONTE / "tiro_leitor.webp").convert("RGBA"))
    rotulos, _n = ndimage.label(folha[:, :, 3] > 24)
    fita = Image.new("RGBA", (580 * 8, 480))
    for k, (x, y) in enumerate(PATAS):
        partes = np.unique(rotulos[y - 60:y - 6, x + 20:x + 350])
        limpo = folha.copy()
        limpo[~np.isin(rotulos, partes[partes > 0])] = 0
        x0, y0 = max(0, x - 102), max(0, y - 472)
        pose = Image.fromarray(limpo).crop((x0, y0, min(folha.shape[1], x + 478), y))
        fita.paste(pose, (k * 580 + x0 - (x - 102), 480 - pose.height))
    grava(fita.resize((330 * 8, 273), Image.LANCZOS), "reader.png")


def truques() -> None:
    """Uma fita de seis quadros por truque, todos com as patas na mesma linha."""
    for truque in TRUQUES:
        pasta = "yard" if truque == "jump" else "trick"
        quadros = [Image.open(UI / f"{pasta}/anim/{truque}_{q}.png").convert("RGBA") for q in range(6)]
        largura = max(q.width for q in quadros)
        fita = Image.new("RGBA", (largura * 6, 300))
        for q, im in enumerate(quadros):
            fita.alpha_composite(im, (q * largura + (largura - im.width) // 2, 300 - im.height))
        k = 240 / 300
        grava(fita.resize((round(largura * k) * 6, 240), Image.LANCZOS), f"trick_{truque}.png")


def tinta() -> None:
    """Ordem em que o pincel cobre o papel: vai e volta em quatro faixas, com a beirada torta da aquarela."""
    w, h, faixas = 96, 62, 4
    sorte = np.random.default_rng(7)
    x, y = np.meshgrid(np.arange(w) / w, np.arange(h) / h)
    ruido = np.zeros((h, w))
    for k, n in enumerate((5, 11, 22)):
        grade = sorte.random((n + 2, n + 2))
        gx, gy = x * n, y * n
        i, j = gx.astype(int), gy.astype(int)
        fx, fy = gx - i, gy - j
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        cima = grade[j, i] * (1 - fx) + grade[j, i + 1] * fx
        baixo = grade[j + 1, i] * (1 - fx) + grade[j + 1, i + 1] * fx
        ruido += (cima * (1 - fy) + baixo * fy) / (1 << k)
    ruido = ruido / 1.75 - 0.5
    f = np.clip((y + ruido * 0.34 + x * 0.1) * faixas, 0, faixas - 0.001)
    n = f.astype(int)
    valor = (n + np.where(n % 2, 1 - x, x)) / faixas + ruido * 0.3
    ordem = valor.ravel().argsort().argsort().reshape(h, w) / (w * h)
    Image.fromarray((ordem * 255).astype(np.uint8)).save(SAIDA / "ink.png")


if __name__ == "__main__":
    SAIDA.mkdir(parents=True, exist_ok=True)
    for parte in (cenas, figuras, bichos, rostos, cantinho, livro, leitor, truques, tinta):
        parte()
    arquivos = [f for f in SAIDA.iterdir() if f.suffix in (".png", ".webp")]
    print(len(arquivos), "arquivos,", sum(f.stat().st_size for f in arquivos) // 1024, "KB em", SAIDA.relative_to(RAIZ))
