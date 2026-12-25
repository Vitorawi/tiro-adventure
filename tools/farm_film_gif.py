"""Monta os GIFs (30 quadros por segundo) do filme da horta (game/tests/farm_film.gd).
Uso: py -X utf8 -I tools/farm_film_gif.py [largura]    saída: build/screenshots/horta_filme/horta_<cena>.gif"""
import sys
from pathlib import Path
from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent / "build" / "screenshots" / "horta_filme"
LARGURA = int(sys.argv[1]) if len(sys.argv) > 1 else 280
for pasta in sorted(p for p in RAIZ.iterdir() if p.is_dir()):
    quadros = sorted(pasta.glob("q*.jpg"))
    if not quadros:
        continue
    ims = []
    for q in quadros:
        im = Image.open(q).convert("RGB")
        im = im.crop((0, int(im.height * .18), im.width, im.height))  # o alto da tela não muda
        ims.append(im.resize((LARGURA, round(im.height * LARGURA / im.width)), Image.LANCZOS))
    # Uma paleta só para o filme inteiro (sem piscar): tirada de quadros espalhados.
    amostra = ims[:: max(1, len(ims) // 12)]
    tira = Image.new("RGB", (LARGURA, sum(i.height for i in amostra)))
    y = 0
    for i in amostra:
        tira.paste(i, (0, y))
        y += i.height
    paleta = tira.quantize(colors=200, method=Image.MEDIANCUT)
    ps = [i.quantize(palette=paleta, dither=Image.Dither.NONE) for i in ims]
    saida = RAIZ / f"horta_{pasta.name}.gif"
    ps[0].save(saida, save_all=True, append_images=ps[1:], duration=[30, 30, 40] * (len(ps) // 3) + [30] * (len(ps) % 3), loop=0, optimize=False)
    print(saida, len(ps), ps[0].size, round(saida.stat().st_size / 1e6, 1), "MB")
