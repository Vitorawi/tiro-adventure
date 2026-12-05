# Recorta os ciclos de animação do Tiro nos minigames (Scenario, 05/12/2026).
# Fontes em tools/art/tiro_anim/fonte/: uma fileira de 6 quadros por arquivo, fundo transparente.
#   run_side.png   corrida de lado (olha para a esquerda)      -> run_0..5
#   carry_side.png trote com a bolinha (olha para a direita)    -> carry_0..5
#   run_back.png   corrida de costas (Corrida no quintal)       -> back_0..5
#   catch_front.png pulinhos de frente olhando para cima (Chuva) -> catch_0..5
#   jump_front.png  pronto, agacha, sobe, alto, cai, pousa (Pega no ar!) -> jump_0..5
#   trick_<id>.png  cada truque da Aula do Tiro (sit, paw, lie_down, roll, spin, talk) -> ui/trick/anim/<id>_0..5
# Cada quadro vai para uma tela do mesmo tamanho em todo o ciclo, com os pés na mesma linha e o corpo centrado; a escala é
# a mesma em todos os quadros (sem "pulsar" de tamanho).
# Saida: game/assets/sprites/ui/yard/anim/<nome>_<i>.png. Rodar: py -X utf8 -I tools/tiro_anim_art.py; depois Godot --import
# e mipmaps/generate=true nos .import novos.
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "art" / "tiro_anim" / "fonte"
OUT = ROOT / "game" / "assets" / "sprites" / "ui" / "yard" / "anim"
TRICK_OUT = ROOT / "game" / "assets" / "sprites" / "ui" / "trick" / "anim"
SHEETS = {"run_side": "run", "carry_side": "carry", "run_back": "back", "catch_front": "catch", "jump_front": "jump"}
TRICKS = ["sit", "paw", "lie_down", "roll", "spin", "talk"]
HEIGHT = 300  # altura da tela de cada quadro, como as poses antigas


def frames(img: Image.Image, count: int = 6) -> list[Image.Image]:
    """Separa os bonecos pelas colunas vazias; se não achar `count`, corta em `count` faixas iguais."""
    alpha = img.getchannel("A")
    w, h = img.size
    px = alpha.load()
    filled = [any(px[x, y] > 24 for y in range(0, h, 2)) for x in range(w)]
    runs, start = [], None
    for x, f in enumerate(filled + [False]):
        if f and start is None:
            start = x
        elif not f and start is not None:
            if x - start > 8:
                if runs and start - runs[-1][1] < 70:  # tracinhos de movimento perto do boneco: mesmo quadro
                    runs[-1] = (runs[-1][0], x)
                else:
                    runs.append((start, x))
            start = None
    if len(runs) != count:
        # Bonecos encostando: corta na coluna mais vazia perto de cada divisa das faixas iguais.
        weight = [sum(1 for y in range(0, h, 2) if px[x, y] > 24) for x in range(w)]
        cell = w // count
        cuts = [0]
        for i in range(1, count):
            around = range(max(0, i * cell - 160), min(w, i * cell + 160))
            cuts.append(min(around, key=lambda x: (weight[x], abs(x - i * cell))))
        cuts.append(w)
        runs = [(cuts[i], cuts[i + 1]) for i in range(count)]
    out = []
    for x0, x1 in runs:
        part = img.crop((x0, 0, x1, h))
        box = part.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
        out.append(part.crop(box) if box else part)
    return out


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    TRICK_OUT.mkdir(parents=True, exist_ok=True)
    jobs = [(src, name, OUT) for src, name in SHEETS.items()] + [(f"trick_{t}", t, TRICK_OUT) for t in TRICKS]
    for src, name, out in jobs:
        path = SRC / f"{src}.png"
        if not path.exists():
            print("falta", path.name)
            continue
        parts = frames(Image.open(path).convert("RGBA"))
        cw = max(p.width for p in parts) + 8
        ch = max(p.height for p in parts) + 8
        scale = HEIGHT / ch
        for i, p in enumerate(parts):
            canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
            canvas.alpha_composite(p, ((cw - p.width) // 2, ch - 4 - p.height))
            canvas = canvas.resize((round(cw * scale), HEIGHT), Image.LANCZOS)
            canvas.save(out / f"{name}_{i}.png")
        fill = []
        for i in range(len(parts)):
            img = Image.open(out / f"{name}_{i}.png")
            box = img.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
            fill.append(round((box[3] - box[1]) / img.height, 3))
        print(f"{name}: {len(parts)} quadros {round(cw * scale)}x{HEIGHT} altura ocupada {fill}")


if __name__ == "__main__":
    main()
