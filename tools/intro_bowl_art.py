# Recorta a arte nova da chegada (caixinha) e do pratinho do Tiro (Scenario, 05/12/2026).
# Fontes (fundo transparente):
#   tools/art/entrada/fonte/caixa.png   6 quadros: fechada, balança, orelhinhas, cabeça e patas, pulo, sentado ao lado
#   tools/art/pratinho/fonte/pratos.png 3 tigelas: vazia, com ração, guardada (pano xadrez = reserva)
# Saída:
#   game/assets/sprites/ui/intro/box_0..5.png  mesmo tamanho, caixa no mesmo lugar em todos (centrada pela caixa)
#   game/assets/sprites/ui/home/bowl_empty|full|stored.png
# Rodar: py -X utf8 -I tools/intro_bowl_art.py; depois Godot --import e mipmaps/generate=true nos .import novos.
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
BOX_SRC = ROOT / "tools" / "art" / "entrada" / "fonte" / "caixa.png"
BOWL_SRC = ROOT / "tools" / "art" / "pratinho" / "fonte" / "pratos.png"
BOX_OUT = ROOT / "game" / "assets" / "sprites" / "ui" / "intro"
BOWL_OUT = ROOT / "game" / "assets" / "sprites" / "ui" / "home"
FRAME_W = 560  # largura da janela (na fonte) em volta do centro da caixa
TOP = 80  # topo do recorte (o pulo é o quadro mais alto)
SCALE = 0.8  # 2x do tamanho na tela (a tela usa metade)
MARGIN = [20, 60, 20, 20, 50, 20]  # folga além da caixa (tracinhos do balanço no 1, orelha do pulo no 4)


def solid(px, x: int, y: int) -> bool:
    return px[x, y][3] > 40


def boxes() -> None:
    img = Image.open(BOX_SRC).convert("RGBA")
    w, h = img.size
    px = img.load()
    cell = w // 6
    BOX_OUT.mkdir(parents=True, exist_ok=True)
    row = 880  # corta a caixa (abaixo da tampa e acima do Tiro sentado na frente só no último)
    for i in range(6):
        xs = [x for x in range(i * cell, (i + 1) * cell) if solid(px, x, row)]
        left, right = min(xs), max(xs)
        center = (left + right) // 2
        x0 = center - FRAME_W // 2
        part = Image.new("RGBA", (FRAME_W, h - TOP), (0, 0, 0, 0))
        pad = MARGIN[i]  # só a própria célula e perto da caixa: nada do quadro vizinho
        a, b = max(x0, i * cell, left - pad), min(x0 + FRAME_W, (i + 1) * cell, right + pad)
        part.alpha_composite(img.crop((a, TOP, b, h)), (a - x0, 0))
        part = part.resize((round(FRAME_W * SCALE), round((h - TOP) * SCALE)), Image.LANCZOS)
        part.save(BOX_OUT / f"box_{i}.png")
        print(f"box_{i}: caixa x {left}-{right} centro {center} -> {part.size}")


def bowls() -> None:
    img = Image.open(BOWL_SRC).convert("RGBA")
    w, h = img.size
    cell = w // 3
    BOWL_OUT.mkdir(parents=True, exist_ok=True)
    for i, name in enumerate(["empty", "full", "stored"]):
        part = img.crop((i * cell, 0, (i + 1) * cell, h))
        box = part.getchannel("A").point(lambda v: 255 if v > 30 else 0).getbbox()
        part = part.crop(box)
        side = max(part.size) + 8
        canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        canvas.alpha_composite(part, ((side - part.width) // 2, side - 4 - part.height))
        canvas = canvas.resize((192, 192), Image.LANCZOS)
        canvas.save(BOWL_OUT / f"bowl_{name}.png")
        print(f"bowl_{name}: {box} -> 192x192")


if __name__ == "__main__":
    boxes()
    bowls()
