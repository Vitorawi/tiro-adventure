# Arte da interface do passeio de plataforma (docs/plans/passeio_plataforma/05_INTERFACE.md). Só Pillow.
# Fonte: tools/art/passeio_plataforma/fonte/ui_pecas.png -> game/assets/sprites/ui/leash/hud/ (3x a medida de tela).
# Rodar: py -X utf8 tools/passeio_ui_art.py
# Depois: Godot --headless --path game --import, mipmaps/generate=true nos .import novos, --import de novo.
from PIL import Image, ImageChops, ImageDraw, ImageFilter

from passeio_art import ROOT, bbox, components, load, paint, resize

OUT = ROOT / "game" / "assets" / "sprites" / "ui" / "leash" / "hud"
SOLID = 190   # acima disto é a peça; abaixo, o brilho em volta (sairia como halo)


def pieces():
    img = load("ui_pecas.png")
    alpha = img.getchannel("A")
    core = alpha.point(lambda v: 255 if v > SOLID else 0)
    comps = [c for c in components(core) if c["area"] > 150]
    return img, alpha, comps


def cut(img, alpha, comps, box, keep_alpha_min: int = 60) -> Image.Image:
    """Junta os componentes com centro em `box` e recorta com 2 px de borda suave (o brilho fraco sai)."""
    x0, y0, x1, y1 = box
    own = [c for c in comps if x0 <= c["cx"] < x1 and y0 <= c["cy"] < y1]
    if not own:
        raise SystemExit(f"celula vazia {box}")
    mask = paint(img.size, own).filter(ImageFilter.MaxFilter(5))
    soft = alpha.point(lambda v: 0 if v < keep_alpha_min else v)
    part = img.copy()
    part.putalpha(ImageChops.multiply(soft, mask))
    return part.crop(part.getchannel("A").getbbox())


def save(name: str, img: Image.Image) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    img.convert("RGBa").convert("RGBA").save(OUT / f"{name}.png", optimize=True)
    print(name, img.size)


def to_h(img: Image.Image, h: int) -> Image.Image:
    return resize(img, h / img.height)


def to_w(img: Image.Image, w: int) -> Image.Image:
    return resize(img, w / img.width)


def main() -> None:
    img, alpha, comps = pieces()

    def grab(box, **kw):
        return cut(img, alpha, comps, box, **kw)

    # Botões: os dois estados na MESMA tela de 336x336 (112 de tela), base alinhada.
    for i, color in enumerate(["orange", "green", "red"]):
        x0 = [40, 530, 1020][i]
        up = grab((x0, 60, x0 + 480, 560))
        down = grab((x0, 570, x0 + 480, 1050))
        scale = 336 / up.width
        for name, part in [(f"btn_{color}", up), (f"btn_{color}_down", down)]:
            part = resize(part, scale)
            canvas = Image.new("RGBA", (336, 336), (0, 0, 0, 0))
            canvas.alpha_composite(part, ((336 - part.width) // 2, 336 - part.height))
            save(name, canvas)

    # Ícones.
    save("ico_down", to_w(grab((30, 1140, 275, 1360)), 138))
    double = grab((280, 1140, 475, 1370))
    # As duas setas separadas: corta pelo vale entre elas, na mesma tela (desenham uma sobre a outra).
    a = double.getchannel("A")
    rows = [sum(1 for x in range(double.width) if a.getpixel((x, y)) > 40) for y in range(double.height)]
    lo, hi = double.height * 2 // 5, double.height * 3 // 5
    cut_y = min(range(lo, hi), key=lambda y: rows[y])
    parts = [c for c in components(a.point(lambda v: 255 if v > 200 else 0)) if c["area"] > 500]
    parts.sort(key=lambda c: c["cy"])
    if len(parts) >= 2:
        first = paint(double.size, parts[:1]).filter(ImageFilter.MaxFilter(5))
        second = paint(double.size, parts[1:]).filter(ImageFilter.MaxFilter(5))
    else:
        first = Image.new("L", double.size, 0)
        ImageDraw.Draw(first).rectangle((0, 0, double.width, cut_y), fill=255)
        second = ImageChops.invert(first)
    for name, mask in [("ico_up_1", first), ("ico_up_2", second)]:
        part = double.copy()
        part.putalpha(ImageChops.multiply(a, mask))
        save(name, to_w(part, 126))
    save("ico_leash", to_w(grab((480, 1150, 800, 1390)), 144))
    save("close", to_w(grab((810, 1160, 1030, 1380)), 120))
    save("ring", to_w(grab((1050, 1160, 1265, 1380)), 108))
    save("flag", to_h(grab((1275, 1150, 1500, 1380)), 96))

    # Plaquinha, trilho e o mel (só o miolo dourado da 3ª peça), para montar em 3 partes.
    save("pill", to_h(grab((30, 1490, 420, 1660)), 108))
    save("track", to_h(grab((440, 1490, 1100, 1660)), 72))
    full = grab((1110, 1490, 1510, 1660))
    r, g, b = [full.convert("RGB").getchannel(i) for i in range(3)]
    gold = ImageChops.multiply(r.point(lambda v: 255 if v > 200 else 0), b.point(lambda v: 255 if v < 110 else 0))
    gold = ImageChops.multiply(gold, full.getchannel("A").point(lambda v: 255 if v > 200 else 0))
    big = max(components(gold), key=lambda c: c["area"])
    gx0, gy0, gx1, gy1 = big["box"]
    inner = full.crop((gx0, gy0, gx1, gy1))
    mask = Image.new("L", (inner.width * 4, inner.height * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1), radius=mask.height // 2, fill=255)
    inner.putalpha(mask.resize(inner.size, Image.LANCZOS))
    save("fill", to_h(inner, 42))

    # Medalhas, ossos e patinhas.
    for name, box, width in [("medal", (40, 1720, 280, 1950), 96), ("medal_off", (290, 1720, 510, 1950), 96),
            ("bone", (540, 1740, 775, 1940), 102), ("bone_off", (776, 1745, 1000, 1940), 102),
            ("paw", (1030, 1740, 1250, 1940), 78), ("paw_off", (1275, 1740, 1490, 1940), 78)]:
        save(name, to_w(grab(box), width))


if __name__ == "__main__":
    main()
