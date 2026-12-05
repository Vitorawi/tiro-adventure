# Recorta a arte da Bolinha no quintal (Scenario, 05/12/2026).
# Fontes em tools/art/bolinha_v2/fonte/: campo_a.png (quintal vazio), pecas.png (alvos e
# objetos, fundo transparente) e tiro_b.png (seis poses do Tiro filhote, fundo transparente).
# Saida: game/assets/sprites/ui/yard/*.png. Rodar: py -X utf8 -I tools/bolinha_art.py
# Depois: Godot --headless --path game --import e mipmaps/generate=true nos .import.
from pathlib import Path
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "art" / "bolinha_v2" / "fonte"
OUT = ROOT / "game" / "assets" / "sprites" / "ui" / "yard"
STEP = 4  # mascara reduzida para achar as pecas


def components(img: Image.Image, grow: int = 9, min_px: int = 30) -> list:
    """Retangulos (no tamanho original) das manchas opacas, ja juntando pedacos vizinhos."""
    small = img.getchannel("A").resize((img.width // STEP, img.height // STEP))
    mask = small.point(lambda a: 255 if a > 24 else 0).filter(ImageFilter.MaxFilter(grow))
    w, h = mask.size
    px = mask.load()
    seen = bytearray(w * h)
    boxes = []
    for y in range(h):
        for x in range(w):
            if px[x, y] == 0 or seen[y * w + x]:
                continue
            stack = [(x, y)]
            seen[y * w + x] = 1
            x0 = x1 = x
            y0 = y1 = y
            count = 0
            while stack:
                cx, cy = stack.pop()
                count += 1
                x0, x1, y0, y1 = min(x0, cx), max(x1, cx), min(y0, cy), max(y1, cy)
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny] and not seen[ny * w + nx]:
                        seen[ny * w + nx] = 1
                        stack.append((nx, ny))
            if count >= min_px:
                boxes.append((x0 * STEP, y0 * STEP, (x1 + 1) * STEP, (y1 + 1) * STEP))
    return boxes


def tight(img: Image.Image, box: tuple, pad: int = 6) -> Image.Image:
    part = img.crop(box)
    bbox = part.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()
    part = part.crop(bbox)
    canvas = Image.new("RGBA", (part.width + pad * 2, part.height + pad * 2), (0, 0, 0, 0))
    canvas.paste(part, (pad, pad))
    return canvas


def fit(img: Image.Image, longest: int) -> Image.Image:
    scale = longest / max(img.size)
    if scale >= 1:
        return img
    return img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)


def save(img: Image.Image, name: str, longest: int) -> None:
    out = fit(img, longest)
    out.save(OUT / f"{name}.png")
    print(f"{name}.png {out.size}")


def nearest(boxes: list, cx: float, cy: float) -> tuple:
    return min(boxes, key=lambda b: ((b[0] + b[2]) / 2 - cx) ** 2 + ((b[1] + b[3]) / 2 - cy) ** 2)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    # Quintal: corta a faixa de grama acima da cerquinha baixa; o jogo cobre a largura.
    field = Image.open(SRC / "campo_a.png").convert("RGB")
    field.resize((720, 1080), Image.LANCZOS).save(OUT / "yard_field.png")
    print("yard_field.png (720, 1080)")

    props = Image.open(SRC / "pecas.png").convert("RGBA")
    boxes = components(props)
    # Centros aproximados no quadro 1536 (lidos da prancha) -> nome e maior lado no jogo.
    wanted = {
        "arch": (330, 320, 300), "bucket": (870, 360, 220), "pot": (1320, 330, 220),
        "mud": (310, 790, 300), "hen": (880, 760, 200), "hen_flap": (1300, 760, 200),
        "ball_red": (190, 1080, 96), "ball_squeak": (540, 1070, 96), "mat": (960, 1090, 260),
        "tag": (1360, 1080, 120), "pond": (330, 1360, 360), "trophy": (1120, 1360, 96),
        "hand": (1400, 1380, 150),
    }
    # Pecas coladas umas nas outras (o brilho as junta): caixa fixa no quadro 1536.
    fixed = {
        "ball_red": (60, 955, 315, 1195), "ball_squeak": (440, 970, 640, 1170),
        "pond": (45, 1185, 640, 1505), "hen_flap": (1150, 575, 1500, 930),
        "tag": (1260, 950, 1500, 1220),
    }
    for name, (cx, cy, longest) in wanted.items():
        box = fixed.get(name) or nearest(boxes, cx, cy)
        save(tight(props, box), name, longest)

    # Tiro: seis poses em grade 3x2 (512 px cada). Na do pulo, a bolinha solta sai.
    tiro = Image.open(SRC / "tiro_b.png").convert("RGBA")
    poses = ["sit", "run", "jump", "carry", "bark", "mud"]
    for i, name in enumerate(poses):
        cell = tiro.crop(((i % 3) * 512, (i // 3) * 512, (i % 3 + 1) * 512, (i // 3 + 1) * 512))
        parts = components(cell, grow=1 if name == "jump" else 5, min_px=4)
        biggest = max(parts, key=lambda b: (b[2] - b[0]) * (b[3] - b[1]))
        if name == "jump":
            clean = Image.new("RGBA", cell.size, (0, 0, 0, 0))
            clean.paste(cell.crop(biggest), biggest[:2])
            cell = clean
            # A bolinha encosta no focinho: apaga o circulo dela (centro 68,94).
            px = cell.load()
            for y in range(30, 160):
                for x in range(0, 130):
                    if (x - 68) ** 2 + (y - 94) ** 2 <= 51 ** 2:
                        px[x, y] = (0, 0, 0, 0)
        save(tight(cell, (0, 0, 512, 512)), f"tiro_{name}", 300)


if __name__ == "__main__":
    main()
