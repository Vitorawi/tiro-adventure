# Recorta a arte do Passear junto (plano "Praça e mata", etapa 09, Scenario em 08-09/12/2026).
# Fontes em tools/art/praca_e_mata/fonte/: P1w_a (andar), P1 (poses), P2 (Laís e peças), P3 (sustos), P4 (amigos),
# P5 (coragem), P7_<rota>_far.jpg e P7_praca_mid.png (cenários).
# Regras: alfa fraco zerado, recorte no conteúdo, MESMA escala em todos os quadros de um personagem (tela única, pés
# embaixo, corpo centrado pelo peso do alfa), Lanczos, emenda de 64 px nos cenários.
# Saída: game/assets/sprites/ui/leash/ e ui/courage/. Rodar: py -X utf8 -I tools/praca_mata_art.py
# Depois: Godot --headless --import (código 0), mipmaps/generate=true nos .import novos, --import de novo.
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "art" / "praca_e_mata" / "fonte"
OUT = ROOT / "game" / "assets" / "sprites" / "ui" / "leash"
COURAGE = ROOT / "game" / "assets" / "sprites" / "ui" / "courage"
SHOTS = ROOT / "build" / "screenshots" / "praca_arte"
TIRO_H = 170  # altura da tela do Tiro (todas as poses)
LAIS_H = 280
FRIEND_H = 130


def load(name: str) -> Image.Image:
    img = Image.open(SRC / name).convert("RGBA")
    a = img.getchannel("A").point(lambda v: 0 if v < 40 else v)
    img.putalpha(a)
    return img


def cells(img: Image.Image, cols: int, rows: int) -> list[Image.Image]:
    """Uma peça por célula da grade, achada pelos blocos de alfa (a arte do Scenario passa da linha da célula)."""
    from PIL import ImageFilter
    w, h = img.size
    step = 8
    alpha = img.getchannel("A")
    low = alpha.point(lambda v: 255 if v > 40 else 0).resize((w // step, h // step), Image.BOX).point(lambda v: 255 if v > 0 else 0)
    low = low.filter(ImageFilter.MaxFilter(5))
    lw, lh = low.size
    px = low.load()
    label = [[0] * lw for _ in range(lh)]
    count = 0
    for y in range(lh):
        for x in range(lw):
            if px[x, y] and not label[y][x]:
                count += 1
                stack = [(x, y)]
                label[y][x] = count
                while stack:
                    cx, cy = stack.pop()
                    for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                        if 0 <= nx < lw and 0 <= ny < lh and px[nx, ny] and not label[ny][nx]:
                            label[ny][nx] = count
                            stack.append((nx, ny))
    sums = {}
    for y in range(lh):
        for x in range(lw):
            n = label[y][x]
            if n:
                sx, sy, c = sums.get(n, (0, 0, 0))
                sums[n] = (sx + x, sy + y, c + 1)
    owner = {}
    for n, (sx, sy, c) in sums.items():
        if c < 3:
            continue  # poeira
        cx, cy = sx / c * step, sy / c * step
        owner[n] = min(rows - 1, int(cy / (h / rows))) * cols + min(cols - 1, int(cx / (w / cols)))
    out = []
    for cell in range(cols * rows):
        mask = Image.new("L", (lw, lh), 0)
        mp = mask.load()
        for y in range(lh):
            for x in range(lw):
                n = label[y][x]
                if n and owner.get(n) == cell:
                    mp[x, y] = 255
        full = mask.resize((w, h), Image.NEAREST)
        part = img.copy()
        part.putalpha(Image.composite(alpha, Image.new("L", (w, h), 0), full))
        box = part.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
        out.append(part.crop(box) if box else Image.new("RGBA", (8, 8)))
    return out


def split_merged(parts: list[Image.Image]) -> list[Image.Image]:
    """Duas poses coladas numa peça só (a seguinte vazia): corta na coluna mais vazia do meio."""
    parts = list(parts)
    for i in range(1, len(parts)):
        if parts[i].getchannel("A").getbbox() is None or parts[i].size == (8, 8):
            merged = parts[i - 1]
            a = merged.getchannel("A")
            w, h = merged.size
            weight = [sum(1 for y in range(0, h, 2) if a.getpixel((x, y)) > 24) for x in range(w)]
            lo, hi = int(w * 0.35), int(w * 0.65)
            cut = min(range(lo, hi), key=lambda x: weight[x])
            parts[i - 1] = trim(merged.crop((0, 0, cut, h)))
            parts[i] = trim(merged.crop((cut, 0, w, h)))
    return parts


def grid_cells(img: Image.Image, cols: int, rows: int) -> list[Image.Image]:
    """Grade simples (a folha da Laís cabe certinho nas células)."""
    w, h = img.size
    cw, ch = w // cols, h // rows
    return [img.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)) for r in range(rows) for c in range(cols)]


def trim(img: Image.Image) -> Image.Image:
    box = img.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
    return img.crop(box) if box else img


def centroid_x(img: Image.Image) -> float:
    a = img.getchannel("A")
    w, h = a.size
    cols = [sum(a.crop((x, 0, x + 1, h)).getdata()) for x in range(w)]
    total = sum(cols) or 1
    return sum(x * v for x, v in enumerate(cols)) / total


def common_canvas(parts: list[Image.Image], scale: float, height: int | None = None) -> list[Image.Image]:
    """Todas as peças na mesma escala, numa tela só: pés embaixo, centro pelo peso do alfa."""
    scaled = [p.resize((max(1, round(p.width * scale)), max(1, round(p.height * scale))), Image.LANCZOS) for p in parts]
    cxs = [centroid_x(s) for s in scaled]
    left = max(cxs)
    right = max(s.width - cx for s, cx in zip(scaled, cxs))
    w = int(round(left + right)) + 4
    h = height or max(s.height for s in scaled)
    out = []
    for s, cx in zip(scaled, cxs):
        canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        canvas.alpha_composite(s, (int(round(left - cx)) + 2, h - s.height))
        out.append(canvas)
    return out


def save(img: Image.Image, folder: Path, name: str) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    img.save(folder / f"{name}.png")


def fit(img: Image.Image, longest: int) -> Image.Image:
    img = trim(img)
    s = longest / max(img.size)
    return img.resize((max(1, round(img.width * s)), max(1, round(img.height * s))), Image.LANCZOS)


def contact(images: list[Image.Image], name: str, cols: int = 8) -> None:
    SHOTS.mkdir(parents=True, exist_ok=True)
    tw = max(i.width for i in images) + 10
    th = max(i.height for i in images) + 10
    rows = (len(images) + cols - 1) // cols
    sheet = Image.new("RGBA", (tw * cols, th * rows), (200, 225, 200, 255))
    for i, im in enumerate(images):
        sheet.alpha_composite(im, ((i % cols) * tw + 5, (i // cols) * th + 5))
    sheet.save(SHOTS / name)


def tiro() -> None:
    walk = [trim(c) for c in split_merged(cells(load("P1w_a.png"), 3, 2))]
    poses = [trim(c) for c in split_merged(cells(load("P1_b.png"), 4, 4))]
    names = ["pull_0", "pull_1", "scared_0", "scared_1", "sniff_0", "sniff_1", "greet_0", "greet_1", "proud", "sulk"]
    others = poses[6:]
    # Mesma escala dos dois lados: a mediana da altura do andar da folha P1 (quadros 1-6) vale a do andar corrigido.
    med = lambda xs: sorted(xs)[len(xs) // 2]
    ref = med([p.height for p in walk]) / med([p.height for p in poses[:6]])
    parts = walk + [p.resize((round(p.width * ref), round(p.height * ref)), Image.LANCZOS) for p in others]
    top = max(p.height for p in parts)
    scale = TIRO_H / top
    frames = common_canvas(parts, scale, TIRO_H)
    for i, f in enumerate(frames[:6]):
        save(f, OUT, f"tiro_walk_{i}")
    for n, f in zip(names, frames[6:]):
        save(f, OUT, f"tiro_{n}")
    contact(frames, "leash_tiro.png", 8)


def lais() -> None:
    cs = [trim(c) for c in grid_cells(load("P2.png"), 4, 4)]
    chars = cs[:10]
    top = max(p.height for p in chars[:6] + chars[9:10])
    frames = common_canvas(chars, LAIS_H / top, LAIS_H)
    names = [f"lais_walk_{i}" for i in range(6)] + ["lais_kneel_0", "lais_kneel_1", "lais_trip", "lais_point"]
    for n, f in zip(names, frames):
        save(f, OUT, n)
    props = {"leash_handle": 10, "scent_glow": 11, "calm_heart": 12, "paw_gold": 13, "paw_empty": 14, "flag_end": 15}
    done = list(frames)
    for n, idx in props.items():
        im = fit(cs[idx], 128 if n != "flag_end" else 192)
        save(im, OUT, n)
        done.append(im)
    contact(done, "leash_lais.png", 8)


def scares() -> None:
    cs = [trim(c) for c in cells(load("P3.png"), 4, 4)]
    done = []
    for name, i in [("pigeons", 0), ("sprinkler", 2), ("branch", 4), ("bike", 6), ("cat", 8)]:
        pair = cs[i:i + 2]
        top = max(p.height for p in pair)
        frames = common_canvas(pair, min(1.0, 190 / top, 230 / max(p.width for p in pair)), None)
        # os dois quadros do susto na mesma tela
        for k, f in enumerate(frames):
            save(f, OUT, f"scare_{name}_{k}")
            done.append(f)
    for name, i, longest in [("warn_bubble", 10, 128), ("dust_puff", 11, 110), ("deco_wall", 12, 256), ("deco_flowers", 13, 160),
                             ("deco_bush", 14, 160), ("deco_fence", 15, 200)]:
        im = fit(cs[i], longest)
        save(im, OUT, name)
        done.append(im)
    contact(done, "leash_scares.png", 8)


def friends() -> None:
    cs = [trim(c) for c in cells(load("P4.png"), 4, 4)]
    done = []
    for row, fid in enumerate(["pipoca", "fred", "mel", "bolota"]):
        parts = cs[row * 4: row * 4 + 4]
        top = max(p.height for p in parts)
        frames = common_canvas(parts, FRIEND_H / top, FRIEND_H)
        for n, f in zip(["walk_0", "walk_1", "sniff", "sit"], frames):
            save(f, OUT, f"friend_{fid}_{n}")
            done.append(f)
    contact(done, "leash_friends.png", 8)


def courage() -> None:
    cs = [trim(c) for c in cells(load("P5.png"), 4, 4)]
    done = []
    medals = [fit(c, 160) for c in cs[:6]]
    # mesma tela para os seis (o 5 tem folhas e estrela, é o maior)
    w = max(m.width for m in medals)
    h = max(m.height for m in medals)
    for i, m in enumerate(medals):
        canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        canvas.alpha_composite(m, ((w - m.width) // 2, (h - m.height) // 2))
        save(canvas, COURAGE, f"courage_medal_{i}")
        done.append(canvas)
    for n, idx, longest, folder in [("rhythm_bar", 6, 640, OUT), ("rhythm_marker", 7, 96, OUT), ("progress_path", 8, 200, OUT),
                                    ("progress_flag", 9, 96, OUT), ("courage_ready", 10, 160, COURAGE), ("buddy_ring", 11, 160, OUT),
                                    ("sign_trail", 12, 200, OUT), ("route_ticket", 13, 200, OUT), ("treat_bowl", 14, 128, OUT),
                                    ("leaf_sprig", 15, 96, OUT)]:
        im = fit(cs[idx], longest)
        save(im, folder, n)
        done.append(im)
    contact(done, "leash_courage.png", 8)


def seamless(img: Image.Image, blend: int = 64) -> Image.Image:
    """Emenda horizontal: a borda esquerda vira mistura com a ponta direita; a imagem encolhe `blend` px."""
    w, h = img.size
    out = img.crop((0, 0, w - blend, h))
    left = img.crop((0, 0, blend, h))
    tail = img.crop((w - blend, 0, w, h))
    strip = Image.new(img.mode, (blend, h))
    for x in range(blend):
        a = x / blend
        col = Image.blend(tail.crop((x, 0, x + 1, h)), left.crop((x, 0, x + 1, h)), a)
        strip.paste(col, (x, 0))
    out.paste(strip, (0, 0))
    return out


ROUTES = {"praca": "park_loop", "flores": "flower_street", "bosque": "forest_trail", "porsol": "sunset_walk", "mirante": "park_lookout"}


def backgrounds() -> None:
    done = []
    for key, route in ROUTES.items():
        far = Image.open(SRC / f"P7_{key}_far.jpg").convert("RGB")
        far = seamless(far)
        far.save(OUT / f"bg_{route}_far.webp", quality=88, method=6)
        ground = far.crop((0, far.height - 256, far.width, far.height))
        ground.save(OUT / f"bg_{route}_ground.webp", quality=88, method=6)
        done.append(far.resize((far.width // 3, far.height // 3)).convert("RGBA"))
    mid = load("P7_praca_mid.png")
    box = mid.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
    # recorta a faixa dos objetos (mantém a largura toda para a emenda; só tira o vazio de cima e de baixo)
    mid = mid.crop((0, box[1] - 4, mid.width, box[3] + 4))
    save(mid, OUT, "bg_park_loop_mid")
    done.append(mid.resize((mid.width // 3, mid.height // 3)))
    contact(done, "leash_bg.png", 3)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    tiro()
    lais()
    scares()
    friends()
    courage()
    backgrounds()
    print("ok")


if __name__ == "__main__":
    main()
