#!/usr/bin/env python3
"""Chão do Sítio: a grama, a terra dos caminhos e os tufos de capim que balançam por cima.

Lê `../fonte/relva.webp`, `terra.webp` e `tufos.webp` (Scenario) e grava
`pagina/arte_chao.js`. É separado do `preparar_sitio.py` para mudar a cor do chão
sem refazer o atlas inteiro.

Uso: python3 tools/art/sitio_opus/planta/preparar_chao.py [folha_de_conferencia.jpg]
"""
import json
import pathlib
import sys

import numpy as np
from PIL import Image, ImageFilter

AQUI = pathlib.Path(__file__).resolve().parent
FONTE = AQUI.parent / "fonte"
sys.path.insert(0, str(AQUI.parents[1] / "praca_opus/planta"))
import preparar_ipe as ipe  # noqa: E402
import preparar_jardim as jardim  # noqa: E402

# baixinho forma o gramado, medio e alto fazem as moitas; os quatro últimos são os mimos
TUFOS = ["baixo1", "baixo2", "baixo3", "baixo4", "medio1", "medio2", "medio3", "medio4",
         "alto1", "alto2", "alto3", "alto4", "trevos", "margaridas", "palha", "folhudo"]
LADO_TUFO = {"b": 168, "m": 150, "a": 178, "t": 150, "p": 150, "f": 150}
COR_GRAMA, COR_TERRA = (1.17, 1.08, .92), (1.12, 1.07, .98)


def aplainar(im, raio=170, quanto=.85):
    """Tira as manchas grandes de luz: sem elas a repetição não aparece de longe."""
    pequeno = im.resize((im.width // 4, im.height // 4), Image.BILINEAR)
    # espelha a volta para a beirada não escurecer
    p = np.asarray(pequeno)
    n = p.shape[0]
    grande = Image.fromarray(np.pad(p, ((n // 2,) * 2, (n // 2,) * 2, (0, 0)), mode="reflect"))
    borrado = np.asarray(grande.filter(ImageFilter.GaussianBlur(raio / 4)))[n // 2:n // 2 + n, n // 2:n // 2 + n]
    borrado = np.asarray(Image.fromarray(borrado).resize(im.size, Image.BILINEAR), np.float32)
    media = borrado.mean((0, 1))
    a = np.asarray(im, np.float32) * (1 + quanto * (media / np.maximum(borrado, 8) - 1))
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def main():
    grama = aplainar(Image.open(FONTE / "relva.webp").convert("RGB"))
    grama = ipe.emendar(ipe.tom(grama, COR_GRAMA), 200).resize((1024, 1024), Image.LANCZOS)
    terra = aplainar(Image.open(FONTE / "terra.webp").convert("RGB"), 110)
    terra = ipe.emendar(ipe.tom(terra, COR_TERRA), 130).resize((640, 640), Image.LANCZOS)

    folha = Image.open(FONTE / "tufos.webp").convert("RGBA")
    folha.putalpha(folha.getchannel("A").point(lambda v: 0 if v < 10 else v))  # a folha vem com um véu quase invisível
    lado = folha.width // 4
    tira, lugar, x = Image.new("RGBA", (2944, 196)), {}, 4
    for i, nome in enumerate(TUFOS):
        cima = i // 4 * lado - (60 if nome.startswith("alto") else 0)  # as espigas passam da linha de cima
        im = jardim.so_a_peca(folha.crop((i % 4 * lado, cima, (i % 4 + 1) * lado, (i // 4 + 1) * lado)))
        im = im.crop(im.getbbox())
        k = LADO_TUFO[nome[0]] / max(im.size)
        im = ipe.sangrar(ipe.tom(im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS), COR_GRAMA), 3)
        lugar[nome] = [x, 4, *im.size]
        tira.paste(im, (x, 4))
        x += im.width + 8
    if x > tira.width:
        raise SystemExit(f"os tufos passaram da largura: {x}")
    arte = {"grama": ipe.b64("grama", grama, 80), "terra": ipe.b64("terra", terra, 80), "tufos": ipe.b64("tufos", tira, 88),
            "tam": tira.size, "q": lugar}
    (AQUI / "pagina/arte_chao.js").write_text("const CHAO = " + json.dumps(arte, separators=(",", ":")) + ";\n")
    if len(sys.argv) > 1:
        v = Image.new("RGB", (2048, 1220), (150, 150, 70))
        v.paste(grama, (0, 0))
        v.paste(grama.crop((0, 0, 384, 1024)), (1024, 0))
        v.paste(terra, (1408, 0))
        t = tira.resize((2048, 131))
        v.paste(t, (0, 1050), t)
        v.save(sys.argv[1], quality=85)


if __name__ == "__main__":
    main()
