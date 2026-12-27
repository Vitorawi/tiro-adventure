"""Arte da Praça nova: transforma a prévia aprovada (tools/art/praca_opus/) nos arquivos leves do jogo.

Antes, com a prévia pronta em tools/art/praca_opus/planta/pagina:
  node tools/art/praca_opus/planta/extrair.js   (rodar dentro de pagina/; peças soltas em <pecas>)
  node tools/art/praca_opus/planta/assar.js <assado>
Depois:
  python3 -I tools/praca_art.py --pecas <pecas> --assado <assado>
  python3 -I tools/build_park.py                 (posições: rooms/park.json e park_life.json)
  godot --headless --path game --import

Medida: tudo sai a 1,4 pixel por unidade da prévia (2,8 por unidade da sala), que é a nitidez de um celular na
abertura da Praça. Nada sai maior do que isso, para não pesar.
"""
from __future__ import annotations

import argparse
import json
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "tools/art/praca_opus/fonte"
OUT = ROOT / "game/assets/sprites/areas/park/praca"
MASKS = ROOT / "game/assets/sprites/areas/park/praca_dados"  # máscaras: nunca com perda
DATA = ROOT / "tools/art/praca_opus/planta/praca_pecas.json"  # medidas para o build_park.py

PX = 1.4  # pixels por unidade da prévia
PAD = 4  # sobra transparente em volta de cada peça (o vento desloca até 3 px)
ATLAS_W = 1536
TILE = 700  # maior lado de um pedaço do chão, em pixels
CLOUD_RANGE = 0.37  # quanto a nuvem clareia ou escurece o céu, no máximo (a mesma conta de park_valley.gdshader)
LAP = 4  # pixels que um ladrilho repete do vizinho
WALL_STEP = 74.0  # fatias do muro: cada uma tem o próprio lugar na ordem de desenho
SIZES = {  # largura em unidades da prévia das peças que não estão no assado
    "cacho1": 58, "cacho2": 70, "cacho3": 46, "cacho4": 46, "folha": 82,
    "petala1": 12, "petala2": 12, "petala3": 12, "petala4": 12, "petala5": 12, "petala6": 12,
    "flor1": 18, "flor2": 18, "flor4": 18, "folha1": 12, "folha2": 12, "folha3": 12,
    "asa1": 34, "asa2": 44, "asa3": 34, "salta": 36, "olha": 30, "passo1": 35, "passo2": 32, "parada": 35, "dorme": 30, "bica": 33, "plana": 36,
}
PLACES = {  # folha lugares.webp: recorte e largura em unidades da prévia
    "petshop": ((40, 10, 560, 530), 300), "costura": ((605, 140, 1015, 525), 118),
    "piquenique_pano": ((1045, 205, 1510, 485), 190), "piquenique_cesta": ((40, 630, 510, 958), 192),
    "piquenique_festa": ((535, 535, 1040, 980), 206), "banco_enfeitado": ((1050, 565, 1490, 985), 152),
}


def resized(image: Image.Image, width: float, height: float) -> Image.Image:
    """Reduz sem franja: a cor é multiplicada pela transparência antes e dividida depois."""
    size = (max(1, round(width)), max(1, round(height)))
    if image.mode != "RGBA":
        return image.resize(size, Image.LANCZOS)
    return image.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


def tiles(image: Image.Image, name: str, left: float, right: float, bottom: float, top: float, most: int) -> list[dict]:
    """Parte um fundo grande em ladrilhos: abrir uma imagem enorme de uma vez trava o celular por um instante. Os
    vizinhos repetem LAP pixels, então a emenda não aparece."""
    for old in OUT.glob(f"fundo_{name}*.webp"):
        old.unlink()
    columns, rows = math.ceil(image.width / most), math.ceil(image.height / most)
    made = []
    for row in range(rows):
        for column in range(columns):
            x0, x1 = round(image.width * column / columns), round(image.width * (column + 1) / columns)
            y0, y1 = round(image.height * row / rows), round(image.height * (row + 1) / rows)
            x1, y1 = min(image.width, x1 + LAP), min(image.height, y1 + LAP)
            tile = name if columns * rows == 1 else f"{name}_{row}{column}"
            image.crop((x0, y0, x1, y1)).save(OUT / f"fundo_{tile}.webp", quality=93, method=5)
            wide, high = (right - left) / image.width, (top - bottom) / image.height
            made.append({"name": tile, "left": left + x0 * wide, "right": left + x1 * wide,
                         "top": top - y0 * high, "bottom": top - y1 * high})
    return made


def matted(folder: Path, name: str) -> Image.Image:
    """Transparência exata a partir da mesma foto no preto e no branco."""
    black = Image.open(folder / f"{name}_p.png").convert("RGB")
    white = Image.open(folder / f"{name}_b.png").convert("RGB")
    diff = ImageChops.subtract(white, black).split()
    alpha = ImageChops.invert(ImageChops.lighter(ImageChops.lighter(diff[0], diff[1]), diff[2]))
    out = Image.merge("RGBa", (*black.split(), alpha))
    return out.convert("RGBA")


def tight(image: Image.Image) -> Image.Image:
    return image.crop(image.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox())


def pack(pieces: dict[str, Image.Image]) -> tuple[Image.Image, dict[str, list[int]]]:
    """Prateleiras por altura, da mais alta para a mais baixa."""
    x = y = row = 0
    where = {}
    for name in sorted(pieces, key=lambda n: (-pieces[n].height, n)):
        w, h = pieces[name].size
        if x + w + 2 * PAD > ATLAS_W:
            x, y, row = 0, y + row, 0
        where[name] = [x + PAD, y + PAD, w, h]
        x += w + 2 * PAD
        row = max(row, h + 2 * PAD)
    atlas = Image.new("RGBA", (ATLAS_W, (y + row + 3) // 4 * 4))
    for name, (px, py, _w, _h) in where.items():
        atlas.paste(pieces[name], (px, py))
    return atlas, where


def soften_strip(image: Image.Image) -> Image.Image:
    """A paisagem da esquerda termina numa linha reta ao lado do gramado; a grama entra por cima dela em manchas."""
    top, bottom, edge, shift = 400, 1245, 240, 125
    band = image.crop((edge - 80, top, edge + 130, bottom))
    grass = image.crop((edge - 80 + shift, top, edge + 130 + shift, bottom))
    noise = random.Random(7)
    spots = Image.new("L", band.size, 0)
    draw = ImageDraw.Draw(spots)
    for y in range(0, band.height + 24, 7):
        away = 10 + 9 * math.sin(y * 0.021) + 7 * math.sin(y * 0.063 + 1.0)
        for x in (82 - away, 90, 118 + away):
            r = noise.uniform(16, 30)
            draw.ellipse((x - r, y - r * 0.7, x + r, y + r * 0.7), fill=255)
    fade = Image.new("L", (1, band.height))
    fade.putdata([round(255 * min(1.0, y / 25, (band.height - y) / 40)) for y in range(band.height)])
    mask = ImageChops.multiply(spots.filter(ImageFilter.GaussianBlur(7)), fade.resize(band.size))
    image.paste(grass, (edge - 80, top), mask)
    return image


def clouds(valley: Path) -> Image.Image:
    """Só as nuvens do desenho (desenho menos céu limpo), já com a borda macia e sem o sol: o efeito lê uma imagem em vez
    de três. 128 = nada; cada cor vai de -0,37 a +0,37."""
    paint = Image.open(valley).convert("RGB")
    full = (paint.width, round(paint.width * 339 / 1200))
    paint = np.asarray(paint.crop((0, 0, *full)), np.float32) / 255
    clear = np.asarray(Image.open(MASKS / "ceu.png").resize(full, Image.BICUBIC), np.float32) / 255
    chart = Image.open(MASKS / "vale_mapa.png").getchannel("B")
    chart = chart.resize(full, Image.BICUBIC, (0, 0, chart.width, chart.height * 339 / 2504.5))
    soft = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
    y, x = np.mgrid[0:full[1], 0:full[0]].astype(np.float32) + 0.5
    x, y = x / full[0] * 2400 - 1200, 2950 - y / full[1] * 678
    k = soft(0.06, 0.3, np.asarray(chart, np.float32) / 255) * soft(105, 150, np.hypot(x + 665, y - 2381)) * soft(2940, 2925, y)
    return Image.fromarray(np.uint8(np.clip((paint - clear) * k[..., None] / CLOUD_RANGE * 127 + 128.5, 0, 255)))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--pecas", type=Path, required=True)
    parser.add_argument("--assado", type=Path, required=True)
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    MASKS.mkdir(parents=True, exist_ok=True)
    baked = json.loads((args.assado / "assado.json").read_text())

    # 1. Chão e vale, em pedaços
    backs = []
    for name, spec in baked["pedacos"].items() if isinstance(baked["pedacos"], dict) else [(p[0], p[1:]) for p in baked["pedacos"]]:
        x0, x1, y0, y1, px = spec
        left, right = (x0 if x0 <= -1196 else x0 - 4), (x1 if x1 >= 1196 else x1 + 4)
        image = Image.open(args.assado / f"fundo_{name}.png").convert("RGB")
        image = image.resize((round((right - left) * px), round((y1 - y0 + 8) * px)), Image.LANCZOS)
        if name == "esquerda":
            image = soften_strip(image)
        # Nuvens e rio se mexem lendo o desenho em volta: esses pedaços ficam inteiros, senão a emenda apareceria.
        backs += tiles(image, name, left, right, y0 - 4, y1 + 4, 9999 if name in ("vale", "direita", "beira") else TILE)

    # 2. Peças em pé num atlas só
    widths = dict(SIZES)
    for piece in baked["pecas"]:
        widths[piece["nome"]] = max(widths.get(piece["nome"], 0), piece["w"])
    for tuft in baked["matos"]:
        widths[tuft["n"]] = max(widths.get(tuft["n"], 0), tuft["w"])
    pieces = {}
    for sheet in ("JARDIM", "IPE", "FONTE_ARTE"):
        source = Image.open(args.pecas / f"src_{sheet}_atlas.webp").convert("RGBA")
        for name, (x, y, w, h) in json.loads((args.pecas / f"src_{sheet}_q.json").read_text()).items():
            if name in widths and name not in pieces:
                scale = min(1.0, widths[name] * PX / w)
                pieces[name] = resized(source.crop((x, y, x + w, y + h)), w * scale, h * scale)
    missing = sorted(set(widths) - set(pieces))
    if missing:
        raise SystemExit(f"peças sem desenho: {missing}")
    walls = []
    for name in ("muro_e", "muro_d"):
        x0, x1, y0, y1 = baked["cortes"][name]
        cut = matted(args.assado, name)
        k = cut.width / (x1 - x0)
        box = cut.getchannel("A").getbbox()
        left, right = x0 + box[0] / k, x0 + box[2] / k
        count = max(1, round((right - left) / WALL_STEP))
        for i in range(count):
            a, b = left + (right - left) * i / count, left + (right - left) * (i + 1) / count
            part = cut.crop((round((a - x0) * k), 0, round((b - x0) * k), cut.height))
            inner = part.getchannel("A").getbbox()
            part = part.crop((0, inner[1], part.width, inner[3]))
            key = f"{name}_{i}"
            pieces[key] = resized(part, part.width / k * PX, part.height / k * PX)
            walls.append({"name": key, "left": a, "right": b, "top": y1 - inner[1] / k, "bottom": y1 - inner[3] / k})
    x0, x1, y0, y1 = baked["cortes"]["arco"]
    cut = matted(args.assado, "arco")
    k = cut.width / (x1 - x0)
    box = cut.getchannel("A").getbbox()
    pieces["arco_portao"] = resized(cut.crop(box), (box[2] - box[0]) / k * PX, (box[3] - box[1]) / k * PX)
    arch = {"name": "arco_portao", "left": x0 + box[0] / k, "right": x0 + box[2] / k, "top": y1 - box[1] / k, "bottom": y1 - box[3] / k}
    atlas, where = pack(pieces)
    atlas.save(OUT / "vivo.png")

    # 3. Ipê, fonte, lugares e máscaras
    tree = Image.open(args.pecas / "src_IPE_ipe.webp").convert("RGBA")
    side = round(baked["copa"]["LADO_IPE"] * PX)
    resized(tree, side, side).save(OUT / "ipe.png")
    resized(Image.open(args.pecas / "src_FONTE_ARTE_pedra.webp").convert("RGBA"), 512, 512).save(OUT / "fonte.png")
    Image.open(args.pecas / "src_FONTE_ARTE_mascaras.webp").convert("RGB").resize((512, 512), Image.LANCZOS).save(MASKS / "fonte_mascara.png")
    Image.open(args.pecas / "src_PAISAGEM_mapa.webp").convert("RGB").resize((460, 960)).save(MASKS / "vale_mapa.png")
    Image.open(args.pecas / "src_PAISAGEM_ceu.webp").convert("RGB").save(MASKS / "ceu.png")
    Image.open(args.assado / "sombra_copa.png").convert("L").resize((500, 360), Image.LANCZOS).save(MASKS / "sombra_copa.png")
    clouds(OUT / "fundo_vale.webp").save(OUT / "nuvens.webp", quality=92, method=6)
    places = {}
    sheet = Image.open(SOURCE / "lugares.webp").convert("RGBA")
    for name, (cell, width) in PLACES.items():
        piece = tight(sheet.crop(cell))
        places[name] = resized(piece, width * PX, width * PX * piece.height / piece.width)
    bench = pieces["banco"]
    dressed = places.pop("banco_enfeitado")
    extra_w = round(46 * PX)
    pot = pieces["vaso"].copy()
    pot = resized(pot, extra_w, extra_w * pot.height / pot.width)
    canvas = (dressed.width + extra_w + 6, max(dressed.height, bench.height) + 10)
    for name, piece, plant in (("banco_base", bench, False), ("banco_almofada", dressed, False), ("banco_florido", dressed, True)):
        out = Image.new("RGBA", canvas)
        out.alpha_composite(piece, ((dressed.width - piece.width) // 2, canvas[1] - 10 - piece.height))
        if plant:
            out.alpha_composite(pot, (dressed.width - 2, canvas[1] - pot.height))
        places[name] = out
    for name, piece in places.items():
        piece.save(OUT / f"{name}.png")

    DATA.write_text(json.dumps({"atlas": where, "atlas_size": list(atlas.size), "backs": backs, "walls": walls, "arch": arch,
        "places": {n: [round(i.width / PX, 1), round(i.height / PX, 1)] for n, i in places.items()},
        "pieces": baked["pecas"], "tufts": baked["matos"]}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print("atlas", atlas.size, "peças", len(where), "muro", len(walls), "lugares", {n: i.size for n, i in places.items()})


if __name__ == "__main__":
    main()
