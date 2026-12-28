#!/usr/bin/env python3
"""Arte do menu de brincar (`PlayBox`): recorta as poses e os fundos do Scenario e grava em `ui/play/`.

    python3 tools/menu_brincar_art.py        # depois: godot --headless --path game --import

Fontes em `tools/art/menu_brincar/fonte/`. As poses saem todas na MESMA escala (o Tiro não muda de tamanho entre uma e
outra), cortadas no desenho e com o pé embaixo no meio. Barreira, disco e sombra são desenhados aqui, em 4x.
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "tools/art/menu_brincar/fonte"
UI = ROOT / "game/assets/sprites/ui"
OUT = UI / "play"
POSE = 0.75        # da célula de 512 px para o jogo
TRICK = 0.72       # dos quadros dos truques para as folhas do menu
TRICKS = {"sit": "sit", "paw": "paw", "lie_down": "down", "talk": "talk", "roll": "roll", "jump": "jump", "spin": "spin"}
PX = 3             # pixels por ponto da tela nas peças desenhadas aqui
SMOOTH = 4


def poses() -> None:
    """b = Bolinha, c = Chuva, r = Corrida, p = Pega no ar!"""
    for sheet, rows in (("tiro_bola_chuva", "bc"), ("tiro_corrida_pega", "rp")):
        image = Image.open(SOURCE / f"{sheet}.png").convert("RGBA")
        for y, row in enumerate(rows):
            for x in range(3):
                cell = image.crop((x * 512, y * 512, x * 512 + 512, y * 512 + 512))
                cell = cell.crop(cell.getchannel("A").point(lambda a: 255 if a > 24 else 0).getbbox())
                size = (round(cell.width * POSE), round(cell.height * POSE))
                cell.resize(size, Image.LANCZOS).save(OUT / f"{row}{x}.png")


def backgrounds() -> None:
    image = Image.open(SOURCE / "fundos.png").convert("RGB")
    for i, name in enumerate(("ball", "catch", "run", "air")):
        x, y = (i % 2) * 768, (i // 2) * 512
        image.crop((x + 3, y + 3, x + 765, y + 509)).resize((560, 372), Image.LANCZOS).save(OUT / f"bg_{name}.webp", quality=92)


def tricks() -> None:
    """Uma folha por truque, 4 x 2 quadros com o pé no mesmo ponto (`PlayActs.CELL`). Os quadros soltos moram no pacote baixado."""
    data = json.loads((ROOT / "game/data/trick_play_art.json").read_text())["images"]
    cell, foot = (512, 472), (256, 464)
    size = (round(cell[0] * TRICK), round(cell[1] * TRICK))
    for name, clip in TRICKS.items():
        sheet = Image.new("RGBA", (size[0] * 4, size[1] * 2))
        for i in range(8):
            frame = Image.new("RGBA", cell)
            info = data[f"{clip}_{i}"]
            pivot, file = info["foot"], info.get("file", f"{clip}_{i}")
            frame.paste(Image.open(UI / f"trick/play/{file}.png").convert("RGBA"), (foot[0] - pivot[0], foot[1] - pivot[1]))
            sheet.paste(frame.resize(size, Image.LANCZOS), (i % 4 * size[0], i // 4 * size[1]))
        sheet.save(OUT / f"trick_{name}.png")
    image = Image.open(SOURCE / "fundos_truques.png").convert("RGB")
    for i, name in enumerate(("sit", "paw", "lie_down", "show")):
        x, y = (i % 2) * 768, (i // 2) * 512
        image.crop((x + 3, y + 3, x + 765, y + 509)).resize((560, 372), Image.LANCZOS).save(OUT / f"bg_{name}.webp", quality=92)
    for i in range(4):
        Image.open(SOURCE / f"nina_{i}.png").convert("RGBA").save(OUT / f"nina_{i}.png")


def canvas(w: float, h: float) -> tuple[Image.Image, ImageDraw.ImageDraw, float]:
    k = PX * SMOOTH
    image = Image.new("RGBA", (round(w * k), round(h * k)), (255, 255, 255, 0))
    return image, ImageDraw.Draw(image), k


def save(image: Image.Image, name: str) -> None:
    image.resize((image.width // SMOOTH, image.height // SMOOTH), Image.LANCZOS).save(OUT / f"{name}.png")


def hurdle() -> None:
    """Duas metades de 40 x 48 pontos, pé em (20, 44): o Tiro passa no meio."""
    for name, post in (("hurdle_back", 29), ("hurdle_front", 11)):
        image, draw, k = canvas(40, 48)

        def line(w: float, color: str) -> None:
            draw.line([(post * k, 12 * k), (post * k, 44 * k)], fill=color, width=round(w * k))
            for y in (12, 44):
                draw.ellipse([(post - w / 2) * k, (y - w / 2) * k, (post + w / 2) * k, (y + w / 2) * k], fill=color)

        line(7, "#8a3a1d")
        line(3.6, "#ffffff")
        if name == "hurdle_front":
            def slope(x: float, y: float) -> tuple[float, float]:
                return (20 + x) * k, (17 + y - 0.32 * x) * k

            def bar(x0: float, y0: float, x1: float, y1: float, color: str) -> None:
                draw.polygon([slope(x0, y0), slope(x1, y0), slope(x1, y1), slope(x0, y1)], fill=color)

            bar(-13, -7, 13, 6, "#8a3a1d")
            bar(-11.5, -5.5, 11.5, 4.5, "#ffffff")
            for i in range(3):
                bar(max(-11.5, -13 + i * 10), -5.5, min(11.5, -8 + i * 10), 4.5, "#ee4b43")
        save(image, name)


def disk() -> None:
    """O mesmo disco que ele segura na boca, 42 x 26 pontos."""
    image, draw, k = canvas(42, 26)
    for dy, rx, ry, color in ((1.5, 19.6, 10.6, "#5e160e"), (3, 18, 8, "#a51f16"), (0, 18, 8, "#ea3a25"), (0, 13, 5.4, "#ffc83a"), (0, 8.5, 3.4, "#ea3a25")):
        draw.ellipse([(21 - rx) * k, (12 + dy - ry) * k, (21 + rx) * k, (12 + dy + ry) * k], fill=color)
    save(image, "disk")


def small() -> None:
    shadow = Image.new("RGBA", (192, 48), (30, 50, 10, 0))
    ImageDraw.Draw(shadow).ellipse([6, 4, 186, 44], fill=(30, 50, 10, 255))
    shadow.filter(ImageFilter.GaussianBlur(2)).save(OUT / "shadow.png")
    dust = Image.new("RGBA", (64, 64), (255, 244, 224, 0))
    ImageDraw.Draw(dust).ellipse([6, 6, 58, 58], fill=(255, 244, 224, 255))
    dust.filter(ImageFilter.GaussianBlur(4)).save(OUT / "dust.png")
    spark = Image.open(UI / "trick/play/spark.png").convert("RGBA")  # o original mora no pacote baixado
    spark.resize((64, round(64 * spark.height / spark.width)), Image.LANCZOS).save(OUT / "spark.png")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    poses()
    backgrounds()
    tricks()
    hurdle()
    disk()
    small()
