"""Junta os desenhos que já estão no jogo (Tiro, Laís, amigos, pombas) numa folha só para a planta.

Uso: python3 figuras.py  ->  pagina/figuras.js
"""
import json
from base64 import b64encode
from io import BytesIO
from pathlib import Path
from PIL import Image

AQUI = Path(__file__).parent
LEASH = AQUI.parents[3] / "game/assets/sprites/ui/leash"
ALTURA = {"tiro": 132, "lais": 190, "pigeon": 54}
AMIGOS = ["pipoca", "fred", "mel", "bolota", "pacoca", "nuvem"]

grupos = {
    "tiro_walk": [LEASH / f"tiro_walk_{i}.png" for i in range(6)],
    "tiro_sniff": [LEASH / f"tiro_sniff_{i}.png" for i in range(2)],
    "tiro_proud": [LEASH / "tiro_proud.png"],
    "lais_walk": [LEASH / f"lais_walk_{i}.png" for i in range(6)],
    "pigeon": [LEASH / f"course/pigeon_{i}.png" for i in range(2)],
}
for a in AMIGOS:
    grupos[f"{a}_walk"] = [LEASH / f"course/friend_{a}_run_{i}.png" for i in range(4)]
    grupos[f"{a}_sit"] = [LEASH / f"friend_{a}_sit.png"]

LARG = 2048
x = y = linha = 0
folha = Image.new("RGBA", (LARG, 2048))
mapa = {}
for nome, arquivos in grupos.items():
    alvo = ALTURA.get(nome.split("_")[0], 104)
    imgs = [Image.open(f).convert("RGBA") for f in arquivos]
    k = alvo / max(i.height for i in imgs)
    quadros = []
    for im in imgs:
        im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
        if x + im.width + 4 > LARG:
            x, y, linha = 0, y + linha + 4, 0
        folha.paste(im, (x, y))
        quadros.append([x, y, im.width, im.height])
        x += im.width + 4
        linha = max(linha, im.height)
    mapa[nome] = quadros
folha = folha.crop((0, 0, LARG, y + linha))
dados = BytesIO()
folha.save(dados, "WEBP", quality=84, method=6)
imagem = "data:image/webp;base64," + b64encode(dados.getvalue()).decode()
(AQUI / "pagina/figuras.js").write_text("const FIG = " + json.dumps({"size": folha.size, "q": mapa, "img": imagem}, separators=(",", ":")) + ";\n")
print(folha.size, len(imagem))
