# Recorta a arte da Chuva de petiscos e da Corrida no quintal (Scenario, 05/12/2026).
# Fontes em tools/art/brincadeiras_v2/fonte/: pecas.png (grade 4x4, fundo transparente), tiro.png (grade 3x2,
# fundo transparente), chuva_fundo.png (quintal com a macieira) e corrida_fundo.png (tres faixas vistas de cima).
# Saida: game/assets/sprites/ui/yard/*.png. Rodar: py -X utf8 -I tools/brincadeiras_art.py
# Depois: Godot --headless --path game --import e mipmaps/generate=true nos .import novos.
from pathlib import Path
from PIL import Image
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bolinha_art import components  # mesma busca de manchas pelo alfa

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "art" / "brincadeiras_v2" / "fonte"
OUT = ROOT / "game" / "assets" / "sprites" / "ui" / "yard"


def tight(part: Image.Image, pad: int = 6) -> Image.Image:
    bbox = part.getchannel("A").point(lambda a: 255 if a > 10 else 0).getbbox()
    part = part.crop(bbox)
    canvas = Image.new("RGBA", (part.width + pad * 2, part.height + pad * 2), (0, 0, 0, 0))
    canvas.paste(part, (pad, pad))
    return canvas


def save(img: Image.Image, name: str, longest: int) -> None:
    scale = longest / max(img.size)
    if scale < 1:
        img = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
    img.save(OUT / f"{name}.png")
    print(f"{name}.png {img.size}")


def grid(path: Path, cols: int, rows: int, names: list, longest: int) -> None:
    sheet = Image.open(path).convert("RGBA")
    cw, ch = sheet.width // cols, sheet.height // rows
    m = 80  # a peca pode passar um pouco da celula; pedacos dos vizinhos ficam de fora pelo centro
    for i, name in enumerate(names):
        if not name:
            continue
        x0, y0 = (i % cols) * cw, (i // cols) * ch
        box = (max(0, x0 - m), max(0, y0 - m), min(sheet.width, x0 + cw + m), min(sheet.height, y0 + ch + m))
        area = sheet.crop(box)
        cell_rect = (x0 - box[0], y0 - box[1], x0 - box[0] + cw, y0 - box[1] + ch)
        parts = [b for b in components(area, grow=3, min_px=2)
                 if cell_rect[0] <= (b[0] + b[2]) / 2 < cell_rect[2] and cell_rect[1] <= (b[1] + b[3]) / 2 < cell_rect[3]]
        clean = Image.new("RGBA", area.size, (0, 0, 0, 0))
        for b in parts:
            clean.paste(area.crop(b), b[:2], area.crop(b))
        save(tight(clean), name, longest)


def seamless(img: Image.Image, band: int) -> Image.Image:
    """Funde o fim da imagem com o comeco para ela repetir na vertical sem emenda."""
    w, h = img.size
    body = img.crop((0, 0, w, h - band))
    tail = img.crop((0, h - band, w, h))
    head = body.crop((0, 0, w, band))
    mask = Image.linear_gradient("L").resize((w, band))  # 0 em cima -> 255 embaixo
    blended = Image.composite(head, tail, mask)
    body.paste(blended, (0, 0))
    return body


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    grid(SRC / "pecas.png", 4, 4, [
        "treat_bone", "treat_apple", "treat_carrot", "treat_gold",
        "bad_pinecone", "bad_shoe", "bad_bee", "heart",
        "letter_t", "letter_i", "letter_r", "letter_o",
        "heart_empty", "run_mud", "dust", "star",
    ], 128)
    grid(SRC / "tiro.png", 3, 2, ["tiro_catch", "tiro_chomp", "tiro_dizzy", "tiro_back_a", "tiro_back_b", "tiro_back_jump"], 300)
    banner = SRC / "banner.png"
    if banner.exists():
        sheet = Image.open(banner).convert("RGBA")
        half = int(sheet.height * 0.43)  # a coroa do relógio começa logo abaixo
        save(tight(sheet.crop((0, 0, sheet.width, half)), 2), "banner", 900)
        save(tight(sheet.crop((0, half, sheet.width, sheet.height))), "clock", 96)
    rain = SRC / "chuva_fundo.png"
    if rain.exists():
        Image.open(rain).convert("RGB").resize((720, 1080), Image.LANCZOS).save(OUT / "catch_field.png")
        print("catch_field.png (720, 1080)")
    lanes = SRC / "corrida_fundo.png"
    if lanes.exists():
        tile = seamless(Image.open(lanes).convert("RGB"), 200)
        tile.resize((720, round(720 * tile.height / tile.width)), Image.LANCZOS).save(OUT / "run_lanes.png")
        print("run_lanes.png")


if __name__ == "__main__":
    main()
