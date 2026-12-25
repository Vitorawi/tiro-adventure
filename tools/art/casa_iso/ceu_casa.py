# Prepara o retoque do lado de fora da Casa: base sem a maçaneta sobrando e máscara (transparente = refazer).
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
H = Path(__file__).resolve().parent
im = Image.open(H / "fonte/casa_grande_1.png").convert("RGB")
# maçaneta repetida do lado da dobradiça: cobre com a própria tábua, 36 px abaixo
patch = im.crop((254, 1104, 296, 1144))
m = Image.new("L", patch.size, 0)
ImageDraw.Draw(m).ellipse((4, 3, 38, 37), fill=255)
im.paste(patch, (254, 1068), m.filter(ImageFilter.GaussianBlur(2)))
left = [(0, 0), (352, 0), (352, 778), (300, 806), (240, 841), (180, 875), (120, 905), (60, 935), (22, 968), (0, 984)]
right = [(1296, 0), (1648, 0), (1648, 990), (1630, 962), (1570, 926), (1510, 891), (1450, 861), (1390, 826), (1330, 796), (1296, 776)]
mask = Image.new("L", im.size, 255)
px, mp = im.load(), mask.load()


def edge(line, x):
    """Primeira linha avermelhada (telha ou contorno) perto da linha aproximada do beiral."""
    pts = sorted(p for p in line if p[1] > 700)
    y = next((a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]) for a, b in zip(pts, pts[1:]) if a[0] <= x <= b[0]), pts[-1][1])
    # de dentro das telhas para cima, até sair do vermelho por 5 pixels seguidos
    for q in range(int(y) + 24, int(y) - 60, -1):
        if all(px[x, q - k][0] < 1.28 * px[x, q - k][1] for k in range(5)):
            return q + 1
    return int(y)


for line, xs in ((left, range(0, 352)), (right, range(1296, 1648))):
    raw = [edge(line, x) for x in xs]
    ys = []
    for i, y in enumerate(raw):  # tira os picos soltos (galho ou telhado vizinho encostado)
        near = sorted(raw[max(0, i - 24):i + 25])
        mid = near[len(near) // 2]
        slope = (raw[min(len(raw) - 1, i + 24)] - raw[max(0, i - 24)]) / 48.0
        ys.append(y if abs(y - mid) < 10 + 14 * abs(slope) else mid)
    for i, x in enumerate(xs):
        for y in range(0, max(0, min(ys[max(0, i - 2):i + 3]) - 2)):
            mp[x, y] = 0
rgba = im.convert("RGBA")
rgba.putalpha(mask)
rgba.save(H / "refs/ceu_mascara.png")
im.save(H / "refs/ceu_base.png")
print(im.size, (H / "refs/ceu_base.png").stat().st_size, (H / "refs/ceu_mascara.png").stat().st_size)
chk = Image.new("RGB", im.size, (255, 0, 255)); chk.paste(im, (0, 0), mask)
chk.crop((0, 600, 1648, 1200)).resize((1236, 450)).save(r"C:/Users/Vitor/AppData/Local/Temp/claude/s/790545385301/scratchpad/mask_chk.png")
