"""Corta um video do Scenario (Tiro sentado sobre fundo cinza liso) e guarda a tira do clipe em `fonte/clipes/`.

Uso: python3 tools/tiro_clipe_cortar.py <pasta dos quadros %03d.png> <clipe> <nome> <k> <x> <y> <quadros separados por virgula> [forca]
`k`, `x`, `y` levam o quadro do video para a tela de 960 px dos clipes (a mesma do `wag`): ponto * k + (x, y).
`forca` = um pouco de nitidez, para video pequeno. Depois rode `tools/tiro_jogo_art.py`.
"""
import json, sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd

FOLDER = Path(__file__).resolve().parent / "art" / "tiro" / "jogo" / "fonte" / "clipes"
SIDE = (-120, 0, 1080, 960)   # folga dos lados: girar e rolar passam da tela


def cut(im: Image.Image) -> Image.Image:
    """Tira o fundo (de fora e os buracos entre as patas), fica so com o cachorro e pinta a borda com a cor de dentro."""
    a = np.asarray(im.convert("RGB")).astype(float)
    h = a.shape[0]
    grey = np.median(a[:h // 20].reshape(-1, 3), 0)
    k = h / 720
    far = np.abs(a - grey).max(2)
    lab, _ = nd.label(far <= 60)
    edge = np.unique(np.r_[lab[0], lab[-1], lab[:, 0], lab[:, -1]])
    outside = np.isin(lab, edge[edge > 0])
    flat, n = nd.label(far <= 26)   # fundo preso entre as patas ou no rabo
    if n:
        big = 1 + np.nonzero(nd.sum(far <= 26, flat, range(1, n + 1)) > 30 * k * k)[0]
        outside |= nd.binary_dilation(np.isin(flat, big), iterations=1)
    body = nd.binary_opening(~outside, iterations=max(1, int(k)))
    lab, n = nd.label(body)
    body = lab == 1 + int(np.argmax(nd.sum(body, lab, range(1, n + 1))))
    alpha = np.clip(nd.gaussian_filter(body.astype(float), 0.7 * k) * 2 - 0.9, 0, 1)
    core = nd.distance_transform_edt(body) > 1.5 * k
    i = nd.distance_transform_edt(~core, return_distances=False, return_indices=True)
    color = np.where(core[..., None], a, a[i[0], i[1]])
    return Image.fromarray(np.dstack([color, alpha * 255]).astype("uint8"), "RGBA")


def main() -> None:
    src, clip, name = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
    k, x, y = (float(v) for v in sys.argv[4:7])
    wanted = [int(v) for v in sys.argv[7].split(",")]
    sharp = int(sys.argv[8]) if len(sys.argv) > 8 else 0
    done = {}
    for n in dict.fromkeys(wanted):
        im = cut(Image.open(src / f"{n:03d}.png"))
        big = im.convert("RGBa").resize((round(im.width * k), round(im.height * k)), Image.LANCZOS).convert("RGBA")
        if sharp:
            alpha = big.getchannel("A")
            big = big.filter(ImageFilter.UnsharpMask(2.2, sharp, 0))
            big.putalpha(alpha)
        page = Image.new("RGBA", (SIDE[2] - SIDE[0], SIDE[3]))
        page.paste(big, (round(x) - SIDE[0], round(y)))
        done[n] = page
    boxes = [p.getbbox() for p in done.values()]
    box = (min(b[0] for b in boxes) - 2, min(b[1] for b in boxes) - 2, max(b[2] for b in boxes) + 2, max(b[3] for b in boxes) + 2)
    w, h = box[2] - box[0], box[3] - box[1]
    frames = list(dict.fromkeys(wanted))
    sheet = Image.new("RGBA", (w * 5, h * -(-len(frames) // 5)))
    for i, n in enumerate(frames):
        sheet.paste(done[n].crop(box), (i % 5 * w, i // 5 * h))
    sheet.save(FOLDER / f"{clip}.webp", quality=92, method=6)
    plan = json.loads((FOLDER / "clipes.json").read_text())
    plan[clip] = {"name": name, "quadros": frames, "caixa": [box[0] + SIDE[0], box[1], box[2] + SIDE[0], box[3]]}
    (FOLDER / "clipes.json").write_text(json.dumps(plan, indent=1) + "\n")
    print(clip, len(frames), plan[clip]["caixa"])


if __name__ == "__main__":
    main()
