"""Arte da primeira fase (plano docs/plans/arte_fase1/README.md).

Etapa 0 (sem gerar nada): retratos recortados da cabeça dos personagens ilustrados das bancas
(game/assets/sprites/ui/stage/char_*.png) -> game/assets/sprites/ui/portraits/<npc>.png (128x128).

Folhas do Scenario (tools/art/fase1/fonte/folha_N.png, grade 4x4 de células de 384 px):
cada célula vira um PNG com o MESMO caminho de hoje; o original pixel vai antes para
tools/art/fase1/pixel_antigo/. Conferência em build/screenshots/arte_fase1/.

Rodar: py -X utf8 -I tools/fase1_art.py [portraits] [folha_1 folha_2 ...]
Depois: godot --headless --path game --import e ligar mipmaps (o script já ajusta os .import que existem).
"""
import shutil
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SPRITES = ROOT / "game/assets/sprites"
SRC = ROOT / "tools/art/fase1/fonte"
OLD = ROOT / "tools/art/fase1/pixel_antigo"
CHECK = ROOT / "build/screenshots/arte_fase1"

# npc: (personagem, caixa quadrada x0, y0, lado) no PNG de 480 px de altura
PORTRAITS = {
    "lais": ("lais", 40, 8, 290),
    "bloblo": ("bloblo", 50, 0, 330),
    "merchant": ("merchant", 40, 0, 300),
    "nina": ("nina", 25, 0, 320),
}
PORTRAIT_PX = 128


def portraits() -> None:
    out = SPRITES / "ui/portraits"
    out.mkdir(parents=True, exist_ok=True)
    for npc, (char, x, y, side) in PORTRAITS.items():
        src = Image.open(SPRITES / f"ui/stage/char_{char}.png").convert("RGBA")
        crop = src.crop((x, y, x + side, y + side)).resize((PORTRAIT_PX, PORTRAIT_PX), Image.LANCZOS)
        crop.save(out / f"{npc}.png")
        print("retrato", npc)


def pieces_by_cell(sheet: Image.Image, cut: int = 8) -> list[Image.Image]:
    """Separa os desenhos da folha inteira (manchas ligadas) e entrega cada um à célula onde fica o centro dele.

    Assim uma peça que passa um pouco da borda da célula continua inteira, e o pedaço de uma
    vizinha que vazou para dentro não entra.
    """
    from PIL import ImageFilter

    size = sheet.width // 4
    half = (sheet.width // 2, sheet.height // 2)
    alpha = sheet.getchannel("A")
    small = alpha.filter(ImageFilter.MaxFilter(3)).resize(half, Image.NEAREST)
    w, h = half
    px = small.load()
    label = [0] * (w * h)
    sums: dict[int, list[float]] = {}
    current = 0
    for y0 in range(h):
        for x0 in range(w):
            if label[y0 * w + x0] or px[x0, y0] < cut:
                continue
            current += 1
            stack = [(x0, y0)]
            label[y0 * w + x0] = current
            sx = sy = n = 0
            while stack:
                x, y = stack.pop()
                sx += x
                sy += y
                n += 1
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= nx < w and 0 <= ny < h and not label[ny * w + nx] and px[nx, ny] >= cut:
                        label[ny * w + nx] = current
                        stack.append((nx, ny))
            sums[current] = [sx / n, sy / n, n, x0, y0, x0, y0]
    # caixa de cada mancha (para achar o desenho grande mais perto de um brilho ou gota)
    for i, lab in enumerate(label):
        if lab:
            box = sums[lab]
            x, y = i % w, i // w
            box[3], box[4], box[5], box[6] = min(box[3], x), min(box[4], y), max(box[5], x), max(box[6], y)
    biggest = max((v[2] for v in sums.values()), default=1)
    big = {lab for lab, v in sums.items() if v[2] >= biggest * 0.04}
    owner = {}
    for lab in big:
        cx, cy = sums[lab][0], sums[lab][1]
        owner[lab] = min(3, int(cy * 2 // size)) * 4 + min(3, int(cx * 2 // size))
    for lab, (cx, cy, n, *_) in sums.items():
        if lab in big or n < 6:  # n < 6 = poeira
            continue
        def gap(other: int) -> float:
            _, _, _, x1, y1, x2, y2 = sums[other]
            dx = max(x1 - cx, 0, cx - x2)
            dy = max(y1 - cy, 0, cy - y2)
            return dx * dx + dy * dy
        near = min(big, key=gap)
        owner[lab] = owner[near]
    result = []
    for index in range(16):
        mask = Image.new("L", half, 0)
        mp = mask.load()
        for i, lab in enumerate(label):
            if lab and owner.get(lab) == index:
                mp[i % w, i // w] = 255
        mask = mask.resize(sheet.size, Image.NEAREST).filter(ImageFilter.MaxFilter(3))
        piece = sheet.copy()
        piece.putalpha(Image.composite(alpha, Image.new("L", sheet.size, 0), mask))
        box = piece.getchannel("A").point(lambda v: 255 if v >= 40 else 0).getbbox()
        result.append(piece.crop(box) if box else Image.new("RGBA", (1, 1), (0, 0, 0, 0)))
    return result


def fit(im: Image.Image, w: int, h: int, margin: float) -> Image.Image:
    """Encaixa sem distorcer, centrado; a base encosta embaixo quando `margin` < 0 (objetos do mapa)."""
    if margin is None:  # justo: sai no tamanho da peça encaixada na caixa w x h (objetos do mapa)
        scale = min(w / im.width, h / im.height)
        return im.resize((max(1, round(im.width * scale)), max(1, round(im.height * scale))), Image.LANCZOS)
    bottom = margin < 0
    margin = abs(margin)
    room_w, room_h = w * (1 - 2 * margin), h * (1 - 2 * margin)
    scale = min(room_w / im.width, room_h / im.height)
    piece = im.resize((max(1, round(im.width * scale)), max(1, round(im.height * scale))), Image.LANCZOS)
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    x = (w - piece.width) // 2
    y = h - piece.height - round(h * margin) if bottom else (h - piece.height) // 2
    canvas.paste(piece, (x, y), piece)
    return canvas


# folha: lista de (célula, destino relativo a game/assets/sprites, largura, altura, margem)
# margem negativa = encosta na base (plantas/bichos do mapa).
def icons(names: list[str], folder: str = "ui/icons", px: int = 64) -> list:
    return [(i, f"{folder}/{n}.png", px, px, 0.04) for i, n in enumerate(names) if n]


SHEETS: dict[str, list] = {
    "folha_1": icons([
        "coin", "heart", "xp", "find_paw", "wish_bubble", "need_hunger", "need_energy", "need_happiness",
        "need_hygiene", "pillar_body", "pillar_brave", "pillar_coat", "pillar_smart", "rare_star", "", "album_story",
    ]),
    "folha_2": icons([
        "action_bathe", "action_sponge", "action_brush", "action_play", "action_sleep", "action_wake", "action_pet", "action_walk",
        "action_water", "tool_sickle", "rod_bamboo", "trick_paw", "trick_jump", "trick_roll", "trick_spin", "hide_cup",
    ]) + [(10, "ui/fishing/rod_bamboo_rod.png", 96, 96, 0.04)],
    "folha_3": icons([
        "item_egg", "item_milk", "item_fish_tilapia", "item_fish_lambari", "item_fish_golden", "item_bait_worm", "item_golden_worm", "item_fish_mash",
        "item_fish_stew", "item_golden_stew", "item_chew_ring", "item_herb_shampoo", "item_wood", "item_stone", "item_fiber", "item_plank",
    ]) + [
        (2, "ui/fishing/fish_tilapia.png", 96, 96, 0.04),
        (3, "ui/fishing/fish_lambari.png", 96, 96, 0.04),
        (4, "ui/fishing/fish_golden.png", 96, 96, 0.04),
    ],
    "folha_4": icons([
        "station_stove", "station_fridge", "station_blender", "station_coop", "station_barn", "station_stall", "station_silo", "station_chest",
        "station_warehouse", "station_workbench", "station_fishing", "item_bolt", "tab_house", "tab_farm", "tab_bag", "tab_tasks",
    ]),
    # Mapa do Sítio: tamanho justo. A planta cabe no losango de terra do canteiro (133x74) com a base presa
    # no meio da terra (RoomView.CROP_BASE) e cresce para cima; bicho usa map_scale do config.json.
    "folha_5": [
        (0, "areas/farm/crop_sprout.png", 56, 36, None),
        (1, "areas/farm/crop_carrot.png", 80, 54, None),
        (2, "areas/farm/crop_potato.png", 80, 54, None),
        (3, "areas/farm/crop_pumpkin.png", 72, 54, None),
        (4, "areas/farm/crop_corn.png", 60, 76, None),
        (5, "areas/farm/crop_strawberry.png", 80, 54, None),
        (6, "areas/farm/crop_sweet_potato.png", 80, 54, None),
        (7, "areas/farm/crop_zucchini.png", 80, 54, None),
        (8, "areas/farm/crop_watermelon.png", 72, 54, None),
        (9, "areas/farm/chicken.png", 96, 72, None),
        (10, "areas/farm/chicken_brown.png", 96, 72, None),
        (11, "areas/farm/chicken_black.png", 96, 72, None),
        (12, "areas/farm/cow.png", 128, 96, None),
        (13, "areas/farm/cow_brown.png", 128, 96, None),
        (14, "areas/farm/cow_spotted.png", 128, 96, None),
    ],
    # Ingredientes que estavam provisórios (com rostinho, recolorados ou pixel) + peixes do fim da lagoa.
    "folha_6": icons([
        "item_pumpkin", "item_potato", "item_apple", "item_zucchini", "item_oat", "item_rice", "item_banana", "item_watermelon",
        "item_flour", "item_fish_cara", "item_fish_carp", "item_fish_pacu", "item_fish_tambaqui", "item_fish_traira", "item_fish_tucunare", "item_fish_pintado",
    ]) + [(9 + i, f"ui/fishing/fish_{n}.png", 96, 96, 0.04)
          for i, n in enumerate(["cara", "carp", "pacu", "tambaqui", "traira", "tucunare", "pintado"])],
}


def bed() -> None:
    """Ícone da caminha (item_bed_gift) = a caminha ilustrada da Casa reduzida, sem gerar nada."""
    src = Image.open(SPRITES / "areas/house/apartment/dog_bed.png").convert("RGBA")
    dest = SPRITES / "ui/icons/item_bed_gift.png"
    backup(dest)
    fit(src.crop(src.getbbox()), 64, 64, 0.04).save(dest)
    mipmaps(dest)
    print("caminha", dest.name)


def backup(dest: Path) -> None:
    rel = dest.relative_to(SPRITES)
    keep = OLD / rel
    if dest.exists() and not keep.exists():
        keep.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(dest, keep)


def mipmaps(dest: Path) -> None:
    imp = dest.with_name(dest.name + ".import")
    if imp.exists():
        text = imp.read_text(encoding="utf8")
        if "mipmaps/generate=false" in text:
            imp.write_text(text.replace("mipmaps/generate=false", "mipmaps/generate=true"), encoding="utf8", newline="")


def cut_sheet(name: str) -> list[tuple[Path, Path]]:
    sheet = Image.open(SRC / f"{name}.png").convert("RGBA")
    sheet.putalpha(sheet.getchannel("A").point(lambda v: v if v >= 40 else 0))  # tira o brilho fraco em volta
    pieces = pieces_by_cell(sheet)
    done = []
    for index, rel, w, h, margin in SHEETS[name]:
        dest = SPRITES / rel
        backup(dest)
        piece = fit(pieces[index], w, h, margin)
        dest.parent.mkdir(parents=True, exist_ok=True)
        piece.save(dest)
        mipmaps(dest)
        done.append((OLD / rel, dest))
        print(name, index + 1, rel, f"{w}x{h}")
    return done


def board(pairs: list[tuple[Path, Path]], name: str) -> None:
    """Antes (pixel, ampliado sem suavizar) x depois, 4 pares por linha."""
    cellw, cellh = 260, 150
    cols = 4
    rows = (len(pairs) + cols - 1) // cols
    img = Image.new("RGB", (cols * cellw, rows * cellh), (236, 228, 210))
    draw = ImageDraw.Draw(img)
    for i, (old, new) in enumerate(pairs):
        x, y = (i % cols) * cellw, (i // cols) * cellh
        for j, path in enumerate((old, new)):
            if not path.exists():
                continue
            im = Image.open(path).convert("RGBA")
            scale = 110 / max(im.size)
            im = im.resize((max(1, round(im.width * scale)), max(1, round(im.height * scale))), Image.NEAREST if j == 0 else Image.LANCZOS)
            img.paste(im, (x + 8 + j * 125 + (110 - im.width) // 2, y + 6 + (110 - im.height) // 2), im)
        draw.text((x + 6, y + cellh - 22), new.stem[:34], fill=(0, 0, 0))
    CHECK.mkdir(parents=True, exist_ok=True)
    img.save(CHECK / f"{name}.png")


if __name__ == "__main__":
    args = sys.argv[1:] or ["portraits"]
    for arg in args:
        if arg == "portraits":
            portraits()
        elif arg == "bed":
            bed()
        else:
            board(cut_sheet(arg), arg)
