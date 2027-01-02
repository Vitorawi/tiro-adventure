"""Corta um vídeo do Scenario com o Tiro sobre fundo VERDE liso e guarda a tira do clipe em `fonte/clipes/`.

Uso: python3 tools/tiro_clipe_verde.py <video.mp4> <clipe> <primeiro quadro> <quantos> <u> <x> <chao>
Os quadros contam do zero. `u` = tamanho do cachorro no vídeo (o da folha de onde ele saiu x quanto foi ampliado);
`x` e `chao` = onde ficam o meio do corpo e o chão, em px do vídeo. Depois rode `tools/tiro_jogo_art.py`.
O verde sai pela cor (sem recortar a mão), então o pelo fica inteiro. Receita em docs/plans/sprites_tiro/README.md.
"""
import json
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd

FOLDER = Path(__file__).resolve().parent / "art" / "tiro" / "jogo" / "fonte" / "clipes"


def cut(im: Image.Image) -> Image.Image:
    a = np.asarray(im.convert("RGB")).astype(float)
    top = np.maximum(a[..., 0], a[..., 2])
    full = np.median((a[..., 1] - top)[:20])                 # quanto o fundo é verde
    alpha = np.clip(1.08 - 1.16 * (a[..., 1] - top) / full, 0, 1)
    lab, n = nd.label(alpha > 0.3)                            # só o cachorro: borrão solto sai
    keep = nd.binary_dilation(lab == 1 + int(np.argmax(nd.sum(alpha > 0.3, lab, range(1, n + 1)))), iterations=3)
    # a cor do vídeo vem em quadradinhos de 2 px: amacia o contorno para não serrilhar
    alpha = np.clip(nd.gaussian_filter(alpha * keep, 1.25) * 2.1 - 0.85, 0, 1)
    solid = nd.binary_erosion(alpha > 0.97, iterations=2)                                 # a borda leva a cor de dentro: nada de contorno verde
    i = nd.distance_transform_edt(~solid, return_distances=False, return_indices=True)
    color = np.where(solid[..., None], a, a[i[0], i[1]])
    color[..., 1] = np.minimum(color[..., 1], np.maximum(color[..., 0], color[..., 2]))
    line = np.clip(1.5 - nd.distance_transform_edt(alpha > 0.5) / 2.6, 0, 1)[..., None] * 0.8   # o contorno escuro dele, que o verde comeu
    color = color * (1 - line) + np.array([44, 24, 18]) * line
    return Image.fromarray(np.dstack([color, alpha * 255]).round().astype("uint8"), "RGBA")


def main() -> None:
    video, clip, first, count = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
    u, x, floor = (float(v) for v in sys.argv[5:8])
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["ffmpeg", "-v", "error", "-i", video, "-vf", "format=rgb24", "-sws_flags", "lanczos+accurate_rnd+full_chroma_int", "-fps_mode", "passthrough", f"{tmp}/%03d.png"], check=True)
        frames = [cut(Image.open(f"{tmp}/{first + i + 1:03d}.png")) for i in range(count)]
    boxes = [f.getbbox() for f in frames]
    box = (min(b[0] for b in boxes) - 2, min(b[1] for b in boxes) - 2, max(b[2] for b in boxes) + 2, max(b[3] for b in boxes) + 2)
    w, h = box[2] - box[0], box[3] - box[1]
    sheet = Image.new("RGBA", (w * 5, h * -(-count // 5)))
    for i, frame in enumerate(frames):
        sheet.paste(frame.crop(box), (i % 5 * w, i // 5 * h))
    sheet.save(FOLDER / f"{clip}.webp", quality=94, method=6)
    plan = json.loads((FOLDER / "clipes.json").read_text())
    plan[clip] = {"name": clip, "quadros": list(range(first, first + count)), "caixa": list(box),
                  "k": 1.0, "u": u, "x": x, "chao": floor}
    (FOLDER / "clipes.json").write_text(json.dumps(plan, indent=1) + "\n")
    print(clip, count, box)


main()
