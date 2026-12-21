# Recorta a Paçoca (salsichinha) e o Nuvem (samoieda) da folha A1 do Scenario (18/12/2026).
# Fonte: tools/art/amigos_novos/fonte/A1.png (prompts.md ao lado). Linhas 1-2 = Paçoca, 3-4 = Nuvem; por cão: andar A, andar B,
# cheirando, sentado, frente A, frente B, costas A, costas B.
# Saídas: ui/leash/friend_<id>_{walk_0,walk_1,sniff,sit}.png (ilustração) e characters/dog_<id>/ + ui/icons/friend_<id>.png
# (pixel de 64 px derivado da mesma folha, para andar no mapa como os outros amigos).
# Rodar: py -X utf8 tools/amigos_novos_art.py  |  depois: Godot --headless --import e mipmaps/generate=true nos de ui/leash.
from pathlib import Path
from PIL import Image
import praca_mata_art as base

ROOT = Path(__file__).resolve().parent.parent
SHEET = ROOT / "tools" / "art" / "amigos_novos" / "fonte" / "A1.png"
CHARS = ROOT / "game" / "assets" / "sprites" / "characters"
ICONS = ROOT / "game" / "assets" / "sprites" / "ui" / "icons"
OUTLINE = (30, 20, 18, 255)
COLORS = 22
# id: altura na ilustração (px), altura em pixels no mapa, linha dos pés
DOGS = {"pacoca": (112, 42, 57), "nuvem": (142, 54, 58)}


def pixelate(img: Image.Image, scale: float, colors: int = COLORS) -> Image.Image:
    """Reduz por área, poucas cores, alfa duro e contorno escuro de 1 px."""
    size = (max(1, round(img.width * scale)), max(1, round(img.height * scale)))
    pre = img.convert("RGBa").resize(size, Image.BOX).convert("RGBA")
    alpha = pre.getchannel("A").point(lambda v: 255 if v >= 120 else 0)
    flat = pre.convert("RGB").quantize(colors, method=Image.MEDIANCUT, dither=Image.NONE).convert("RGB")
    flat.putalpha(alpha)
    out = Image.new("RGBA", (size[0] + 2, size[1] + 2), (0, 0, 0, 0))
    solid = Image.new("RGBA", size, OUTLINE)
    solid.putalpha(alpha)
    for dx, dy in ((0, 1), (2, 1), (1, 0), (1, 2)):
        out.alpha_composite(solid, (dx, dy))
    out.alpha_composite(flat, (1, 1))
    return out


def place(img: Image.Image, foot: int) -> Image.Image:
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    canvas.alpha_composite(img, (max(0, (64 - img.width) // 2), max(0, foot - img.height)))
    return canvas


def save(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True)


def main() -> None:
    sheet = Image.open(SHEET).convert("RGBA")
    sheet.putalpha(sheet.getchannel("A").point(lambda v: 0 if v < 40 else v))
    parts = [base.trim(c) for c in base.cells(sheet, 4, 4)]
    for row, (dog, (tall, px, foot)) in enumerate(DOGS.items()):
        p = parts[row * 8: row * 8 + 8]
        top = max(x.height for x in p[:4])
        for name, frame in zip(["walk_0", "walk_1", "sniff", "sit"], base.common_canvas(p[:4], tall / top, tall)):
            save(frame, base.OUT / f"friend_{dog}_{name}.png")
        folder = CHARS / f"dog_{dog}"
        side = px / p[0].height
        front = px / p[4].height
        if p[0].width * side > 60:
            side = 60 / p[0].width
        east = [place(pixelate(x, side), foot) for x in p[:2]]
        south = [place(pixelate(x, front), foot) for x in p[4:6]]
        north = [place(pixelate(x, front), foot) for x in p[6:8]]
        for way, frames in {"east": east, "south": south, "north": north}.items():
            for i in range(8):  # 2 poses, 2 quadros cada, com um pulinho de 1 px na troca
                frame = frames[(i // 2) % 2]
                if i % 2:
                    up = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
                    up.alpha_composite(frame.crop((0, 1, 64, 64)), (0, 0))
                    frame = up
                save(frame, folder / "walk" / way / f"frame_{i:02d}.png")
        west = east[0].transpose(Image.FLIP_LEFT_RIGHT)
        for way, img in {"east": east[0], "south-east": east[0], "north-east": east[0], "west": west, "south-west": west, "north-west": west,
                         "south": south[0], "north": north[0]}.items():
            save(img, folder / "rotations" / f"{way}.png")
        head = p[4].crop((0, 0, p[4].width, round(p[4].height * (0.56 if dog == "pacoca" else 0.62))))
        head = base.trim(head)
        save(place(pixelate(head, min(58 / head.width, 58 / head.height), 28), 62), folder / "portrait.png")
        small = pixelate(head, min(29 / head.width, 29 / head.height), 16)
        icon = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        icon.alpha_composite(small, ((32 - small.width) // 2, (32 - small.height) // 2))
        save(icon, ICONS / f"friend_{dog}.png")


if __name__ == "__main__":
    main()
