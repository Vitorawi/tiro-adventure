"""Gera o atlas e os dados da Laís desenhada quadro a quadro (andar em cinco vistas, giro, parada, piscada e gestos).

Uso: py -X utf8 tools/iso_pessoa_art.py [--debug]
  --debug grava build/iso_pessoa/passos.png (cada vista com a linha do chão e a marca de cada pé).
Entrada: tools/art/casa_iso/lais/quadros.webp + quadros.json (recortes com contorno, origem no chão embaixo do corpo).
Saída:   game/assets/sprites/characters/iso/lais_quadros.png + game/data/iso_person.json (não editar à mão).
Depois: `--import` do Godot. Regras em docs/plans/isometrico/04_LAIS.md. Só PIL e biblioteca padrão.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageMath

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "art" / "casa_iso" / "lais"
OUT_PNG = ROOT / "game" / "assets" / "sprites" / "characters" / "iso" / "lais_quadros.png"
OUT_JSON = ROOT / "game" / "data" / "iso_person.json"

HEIGHT_PX = 288        # altura em pé no atlas
ATLAS_W = 2048
PAD = 4                # folga entre desenhos (mipmaps)

# Números do andar, em frações da altura em pé. O giro ("yaw") é 0 de frente, 90 de lado e 180 de costas.
GAIT = {
    "height": 122,                 # unidades de sala
    "stance": 0.60,                # parte do ciclo com o pé no chão
    "mid": 0.30,                   # momento do apoio em que o pé está embaixo do corpo
    "stride": [[0, 0.66], [45, 0.80], [90, 0.82], [135, 0.72], [180, 0.62]],
    "bend": [-0.42, -0.075],       # a perna dobra entre a coxa e o tornozelo (y; negativo = acima do chão)
    "grip": [1.0, 0.7],            # quanto o pé segue o chão de verdade (x, y)
    "reach": 0.075,                # maior puxão da perna
}
YAW = {"s": 0, "se": 45, "e": 90, "ne": 135, "n": 180}
POSES = {"acena": "wave", "agacha": "crouch", "senta": "sit"}


def _divide(env):
    value = env["float"](env["c"]) * 255.0 / env["max"](env["float"](env["a"]), 1.0)
    return env["convert"](env["min"](value, 255.0), "L")


def shrink(image, factor):
    """Reduz com alfa pré-multiplicado (sem franja no contorno)."""
    r, g, b, a = image.split()
    size = (max(1, round(image.width * factor)), max(1, round(image.height * factor)))
    r, g, b, a = (c.resize(size, Image.LANCZOS) for c in [ImageChops.multiply(c, a) for c in (r, g, b)] + [a])
    return Image.merge("RGBA", [ImageMath.lambda_eval(_divide, c=c, a=a) for c in (r, g, b)] + [a])


def head_of(image, at):
    """Meio e topo da cabeça (px do atlas, a partir dos pés)."""
    alpha = image.getchannel("A").point(lambda v: 255 if v > 128 else 0)
    top = alpha.getbbox()[1]
    band = alpha.crop((0, top, image.width, top + max(2, round(HEIGHT_PX * 0.10)))).resize((image.width, 1), Image.BOX)
    row = [band.getpixel((x, 0)) for x in range(image.width)]
    return [round(at[0] + sum(x * v for x, v in enumerate(row)) / max(1, sum(row)), 1), round(at[1] + top, 1)]


def mid_stance(frames, side, start, mid):
    """Posição do pé no meio do apoio, entre os dois quadros vizinhos."""
    want = (start + mid) % 1.0
    ordered = sorted(((f["phase"] - want + 0.5) % 1.0 - 0.5, f[side]) for f in frames)
    before = [o for o in ordered if o[0] <= 0][-1]
    after = [o for o in ordered if o[0] > 0][0]
    t = -before[0] / (after[0] - before[0])
    return [round(before[1][i] + (after[1][i] - before[1][i]) * t, 2) for i in (0, 1)]


def main():
    source = json.loads((SRC / "quadros.json").read_text(encoding="utf-8"))
    sheet = Image.open(SRC / "quadros.webp").convert("RGBA")
    factor = HEIGHT_PX / source["altura"]
    images = {}
    for name, item in source["frames"].items():
        x, y, w, h = item["rect"]
        images[name] = shrink(sheet.crop((x, y, x + w, y + h)), factor)
    # Prateleiras: as mais altas primeiro.
    places, x, y, shelf = {}, 0, 0, 0
    for name in sorted(images, key=lambda n: (-(images[n].height // 6), n)):
        image = images[name]
        if x + image.width > ATLAS_W:
            x, y, shelf = 0, y + shelf + PAD, 0
        places[name] = (x, y)
        x += image.width + PAD
        shelf = max(shelf, image.height)
    atlas = Image.new("RGBA", (ATLAS_W, (y + shelf + 3) // 4 * 4), (0, 0, 0, 0))
    for name, place in places.items():
        atlas.paste(images[name], place)
    OUT_PNG.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(OUT_PNG)

    def entry(name):
        at = [round(v * factor, 2) for v in source["frames"][name]["at"]]
        return {"rect": [*places[name], images[name].width, images[name].height], "at": at}

    views = {}
    for view, frames in source["views"].items():
        rows = []
        for frame in frames:
            row = entry(frame["f"])
            if frame["flip"]:
                row["at"][0] = round(-row["at"][0] - row["rect"][2], 2)
                row["flip"] = True
            row["phase"] = round(frame["phase"] % 1.0, 4)
            for side in ("l", "r"):
                row[side] = [round(v * factor, 2) for v in frame[side]]
            rows.append(row)
        heads = [head_of(images[f["f"]], entry(f["f"])["at"]) for f in frames]
        sign = [-1 if f["flip"] else 1 for f in frames]
        views[view] = {
            "yaw": YAW[view],
            "head": [round(sum(h[0] * s for h, s in zip(heads, sign)) / len(heads), 1), round(sum(h[1] for h in heads) / len(heads), 1)],
            "l": mid_stance(rows, "l", 0.5, GAIT["mid"]),
            "r": mid_stance(rows, "r", 0.0, GAIT["mid"]),
            "frames": rows,
        }
    turn = [(YAW[n.split("/")[1]], n) for n in source["frames"] if n.startswith("parada/")]
    turn += [(int(n.split("/")[1]), n) for n in source["frames"] if n.startswith("giro/")]
    body = {"atlas": "res://assets/sprites/characters/iso/lais_quadros.png", "height_px": HEIGHT_PX, **GAIT,
            "bob": [round(v, 4) for v in source["balanco"]], "views": views,
            "turn": [{"yaw": yaw, **entry(name), "head": head_of(images[name], entry(name)["at"])} for yaw, name in sorted(turn)],
            "blink": {str(YAW[n.split("/")[1]]): entry(n) for n in source["frames"] if n.startswith("pisca/")},
            "poses": {POSES[n.split("/")[1]]: {**entry(n), "head": head_of(images[n], entry(n)["at"])}
                      for n in source["frames"] if n.startswith("pose/")}}
    OUT_JSON.write_text(render(body), encoding="utf-8", newline="\n")
    print(f"{OUT_PNG.name}: {atlas.size[0]}x{atlas.size[1]}, {len(images)} desenhos; {OUT_JSON.name} gravado")
    if "--debug" in sys.argv:
        debug(atlas, body)


def render(body):
    """JSON legível: um desenho por linha."""
    dump = lambda value: json.dumps(value, ensure_ascii=False)
    out = ['{', '\t"_leia": "Gerado por tools/iso_pessoa_art.py; não editar à mão. Coordenadas em px do atlas, contadas a partir do chão embaixo do corpo.",',
           '\t"bodies": {', '\t\t"lais": {']
    fields = []
    for key, value in body.items():
        if key == "views":
            views = []
            for name, view in value.items():
                head = ", ".join(f'"{k}": {dump(v)}' for k, v in view.items() if k != "frames")
                rows = ",\n".join("\t\t\t\t\t" + dump(f) for f in view["frames"])
                views.append(f'\t\t\t\t"{name}": {{{head}, "frames": [\n{rows}\n\t\t\t\t]}}')
            fields.append('\t\t\t"views": {\n' + ",\n".join(views) + "\n\t\t\t}")
        elif key == "turn":
            fields.append('\t\t\t"turn": [\n' + ",\n".join("\t\t\t\t" + dump(f) for f in value) + "\n\t\t\t]")
        else:
            fields.append(f'\t\t\t"{key}": {dump(value)}')
    return "\n".join(out) + "\n" + ",\n".join(fields) + "\n\t\t}\n\t}\n}\n"


def debug(atlas, body):
    folder = ROOT / "build" / "iso_pessoa"
    folder.mkdir(parents=True, exist_ok=True)
    cell_w, cell_h = 170, 330
    out = Image.new("RGB", (cell_w * 14, cell_h * 10), (214, 170, 120))
    draw = ImageDraw.Draw(out)
    for r, (name, view) in enumerate(body["views"].items()):
        for k, frame in enumerate(view["frames"]):
            ox, oy = (k % 14) * cell_w + cell_w // 2, (r * 2 + k // 14) * cell_h + cell_h - 28
            draw.line((ox - 80, oy, ox + 80, oy), fill=(150, 105, 65))
            x, y, w, h = frame["rect"]
            piece = atlas.crop((x, y, x + w, y + h))
            if frame.get("flip"):
                piece = piece.transpose(Image.FLIP_LEFT_RIGHT)
            out.paste(piece, (round(ox + frame["at"][0]), round(oy + frame["at"][1])), piece)
            for side, color in (("l", (210, 30, 30)), ("r", (20, 60, 220))):
                fx, fy = ox + frame[side][0], oy + frame[side][1]
                draw.line((fx - 8, fy, fx + 8, fy), fill=color, width=2)
            draw.text((ox - 80, oy - 296), f"{name}{k}", fill=(60, 20, 0))
    out.save(folder / "passos.png")


if __name__ == "__main__":
    main()
