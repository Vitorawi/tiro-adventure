"""Monta a pasta que vai para a página publicada: imagens pequenas juntas em poucas folhas.

    python3 pacote.py <pasta de saída> <nomes.json>

nomes.json é a lista do que a página carrega (a própria página diz, por __proto.nomes()).
"""
import json, os, shutil, sys
from PIL import Image

AQUI = os.path.dirname(os.path.abspath(__file__))
SAIDA, NOMES = sys.argv[1], json.load(open(sys.argv[2]))
LADO, VAO = 2000, 4
os.makedirs(os.path.join(SAIDA, "img"), exist_ok=True)
os.makedirs(os.path.join(SAIDA, "fontes"), exist_ok=True)

pequenas = []
for n in NOMES:
    i = Image.open(f"{AQUI}/img/{n}.webp").convert("RGBA")
    if i.width * i.height > 420 * 640:
        shutil.copy(f"{AQUI}/img/{n}.webp", f"{SAIDA}/img/{n}.webp")
    else:
        pequenas.append((n, i))
pequenas.sort(key=lambda p: -p[1].height)

folhas, folha, itens, x, y, alto = {}, None, {}, 0, 0, 0
def fecha():
    if folha is not None:
        nome = f"img/folha_{len(folhas) + 1}.webp"
        folha.crop((0, 0, LADO, y + alto)).save(f"{SAIDA}/{nome}", quality=90, method=4)
        folhas[nome] = dict(itens)
for n, i in pequenas:
    if folha is not None and x + i.width > LADO:
        x, y, alto = 0, y + alto + VAO, 0
    if folha is None or y + i.height > LADO:
        fecha()
        folha, itens, x, y, alto = Image.new("RGBA", (LADO, LADO)), {}, 0, 0, 0
    folha.paste(i, (x, y))
    itens[n] = [x, y, i.width, i.height]
    x, alto = x + i.width + VAO, max(alto, i.height)
fecha()

with open(f"{SAIDA}/folhas.js", "w") as f:
    f.write("// onde cada desenho está nas folhas: [x, y, largura, altura]\nwindow.FOLHAS = {\n")
    for nome, it in folhas.items():
        f.write(f'  "{nome}": {{\n' + "".join(f'    "{n}": {json.dumps(r)},\n' for n, r in it.items()) + "  },\n")
    f.write("};\n")
for n in ("base.js", "dados.js", "oficina.js", "natureza.js", "sitio.js", "app.js"):
    shutil.copy(f"{AQUI}/{n}", SAIDA)
for n in ("Fredoka.woff2", "Nunito.woff2"):
    shutil.copy(f"{AQUI}/fontes/{n}", f"{SAIDA}/fontes/{n}")
html = open(f"{AQUI}/index.html").read().replace('<script src="base.js">', '<script src="folhas.js"></script>\n<script src="base.js">')
open(f"{SAIDA}/index.html", "w").write(html)
print(len(pequenas), "desenhos em", len(folhas), "folhas")
