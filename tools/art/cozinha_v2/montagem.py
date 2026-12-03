"""Prévia da cozinha nova montada com as peças reais (requer Pillow). Não é o jogo: é uma montagem fiel
em tamanho de celular, com o HUD e as abas de uma captura real, para ver como a tela vai ficar.

Regra da montagem: toda peça é encaixada pela BORDA DESENHADA dela (caixa onde o alfa passa de 200),
não pela caixa da imagem (que tem sombra, brilho e folga diferentes em cada peça). Todas as linhas de
conteúdo usam as mesmas bordas esquerda/direita, centradas no miolo creme MEDIDO da moldura. No fim o
script confere a simetria e falha se algo sair torto.

Uso: py -X utf8 -I tools/art/cozinha_v2/montagem.py 360 780 [pratos|inventar|inventar_vazio|inventar_janela]
"""
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[3]
A = ROOT / 'game/assets'
CV = A / 'sprites/ui/cook_v2'
SHOTS = ROOT / 'build/screenshots'
S = 2  # pixels por unidade lógica

W, H = int(sys.argv[1]), int(sys.argv[2])
MODE = sys.argv[3] if len(sys.argv) > 3 else 'pratos'  # pratos | inventar | inventar_vazio | inventar_janela
INV = MODE.startswith('inventar')
INK = (96, 56, 26)
INK_SOFT = (150, 112, 76)
WHITE = (255, 255, 255)
LINE = (214, 190, 152)

# --- medidas da moldura (pixels da fonte cv_frame.png, conferidas linha a linha) ---
F_WOOD_L, F_WOOD_R = 14, 603      # borda de madeira (sem as folhas); a moldura é espelhada no centro
F_CREAM_L, F_CREAM_R = 36, 581    # miolo creme
F_PLAQUE_BOT = 86                 # fim da placa no centro (o creme começa aqui)
F_CREAM_BOT = 1355
F_WOOD_BOT = 1388
F_TOP_BAND, F_BOT_BAND = 150, 110  # faixas que não esticam
# prateleira: bandeja creme nas linhas 6..87, tábua da frente 88..136
SHELF_TRAY_TOP, SHELF_TRAY_BOT = 6, 87


def font(px, weight='SemiBold'):
    f = ImageFont.truetype(str(A / 'fonts/Fredoka.ttf'), round(px * S))
    f.set_variation_by_name(weight)
    return f


def img(path):
    return Image.open(path).convert('RGBA')


_cache = {}


def piece(name):
    if name not in _cache:
        _cache[name] = img(CV / ('cv_%s.png' % name))
    return _cache[name]


def core(im):
    """Caixa da borda desenhada (alfa > 200)."""
    return im.split()[3].point(lambda v: 255 if v > 200 else 0).getbbox()


def fit(im, w=None, h=None):
    if w and h:
        size = (round(w), round(h))
    elif w:
        size = (round(w), round(im.height * w / im.width))
    else:
        size = (round(im.width * h / im.height), round(h))
    return im.resize(size, Image.LANCZOS)


def nine_px(im, w, h, l, t, r, b, k):
    """Nine-patch em pixels do canvas: margens l,t,r,b da fonte desenhadas na escala k."""
    L, T, R, B = round(l * k), round(t * k), round(r * k), round(b * k)
    w, h = round(w), round(h)
    out = Image.new('RGBA', (w, h))
    xs = [(0, l, 0, L), (l, im.width - r, L, w - R), (im.width - r, im.width, w - R, w)]
    ys = [(0, t, 0, T), (t, im.height - b, T, h - B), (im.height - b, im.height, h - B, h)]
    for sx0, sx1, dx0, dx1 in xs:
        for sy0, sy1, dy0, dy1 in ys:
            if dx1 > dx0 and dy1 > dy0 and sx1 > sx0 and sy1 > sy0:
                part = im.crop((sx0, sy0, sx1, sy1)).resize((dx1 - dx0, dy1 - dy0), Image.LANCZOS)
                out.alpha_composite(part, (dx0, dy0))
    return out


canvas = None
draw = None
CHECKS = []


def put(im, x, y, center=False):
    px, py = round(x * S), round(y * S)
    if center:
        px -= im.width // 2
        py -= im.height // 2
    canvas.alpha_composite(im, (px, py))


def box(name, x, y, w, h, margin, k):
    """Desenha a peça com a BORDA DESENHADA exatamente no retângulo lógico (x, y, w, h).
    margin: margem do nine-patch na fonte (contada a partir da borda da imagem); k: escala das bordas
    em pixels lógicos por pixel da fonte."""
    im = piece(name)
    cx0, cy0, cx1, cy1 = core(im)
    kk = k * S
    # a imagem inteira passa da borda desenhada pelo que sobra fora dela (sombra/brilho)
    fx = x * S - cx0 * kk
    fy = y * S - cy0 * kk
    fw = w * S + (cx0 + im.width - cx1) * kk
    fh = h * S + (cy0 + im.height - cy1) * kk
    if isinstance(margin, int):
        margin = (margin,) * 4
    canvas.alpha_composite(nine_px(im, fw, fh, *margin, kk), (round(fx), round(fy)))


def contained(name, cx, cy, size):
    """Peça quadrada (bolinha, selo) com a borda desenhada de lado 'size' centrada em (cx, cy)."""
    im = piece(name)
    c = core(im)
    k = size / (c[2] - c[0])
    box(name, cx - size / 2, cy - (c[3] - c[1]) * k / 2, size, (c[3] - c[1]) * k, 0, k)


def text(s, x, y, size, color=INK, anchor='mm', weight='SemiBold', outline=None):
    f = font(size, weight)
    kw = {}
    if outline:
        kw = {'stroke_width': max(2, round(size * S / 9)), 'stroke_fill': outline}
    draw.text((x * S, y * S), s, font=f, fill=color, anchor=anchor, **kw)


def text_w(s, size):
    return font(size).getlength(s) / S


def food(name, size):
    im = img(A / ('sprites/ui/home/food_%s.png' % name))
    b = im.split()[3].getbbox()
    im = im.crop(b)
    k = size * S / max(im.width, im.height)
    return im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)


def icon(name, px):
    im = img(A / ('sprites/ui/icons/item_%s.png' % name))
    k = max(1, round(px * S / im.width))
    return im.resize((im.width * k, im.height * k), Image.NEAREST if im.width <= 32 else Image.LANCZOS)


def heart(size):
    im = img(A / 'sprites/ui/home/home_care_heart.png')
    px = im.load()
    for yy in range(176, im.height):  # tira o risco do canto de baixo da arte
        for xx in range(150, im.width):
            px[xx, yy] = (0, 0, 0, 0)
    return fit(im.crop(im.split()[3].getbbox()), w=size * S)


def ring(size, frac, width):
    big = 4
    r = Image.new('RGBA', (size * S * big, size * S * big))
    d = ImageDraw.Draw(r)
    pad = width * S * big / 2
    rect = (pad, pad, r.width - pad, r.height - pad)
    d.ellipse(rect, outline=(238, 220, 188), width=round(width * S * big))
    d.arc(rect, -90, -90 + 360 * frac, fill=(236, 134, 36), width=round(width * S * big))
    return r.resize((size * S, size * S), Image.LANCZOS)


def tab_bar_layer(ref):
    """Abas sem o mundo atrás: pixels iguais em capturas de mundos diferentes."""
    others = [SHOTS / ('buy_area/buy_%dx%d_pilula_%s.png' % (W, H, w)) for w in ('nature', 'park', 'village')]
    top = H - 120
    band = (0, top, W, H)
    base = ref.convert('RGB').crop(band)
    mask = Image.new('L', base.size, 255)
    for o in others:
        diff = ImageChops.difference(base, Image.open(o).convert('RGB').crop(band)).convert('L')
        mask = ImageChops.darker(mask, diff.point(lambda v: 255 if v < 14 else 0))
    mask = mask.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))
    mask = mask.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(7))  # fecha furinhos (selo "1")
    layer = base.convert('RGBA')
    layer.putalpha(mask)
    return layer.resize((W * S, (H - top) * S), Image.LANCZOS), top


# --- fundo: captura real; miolo desfocado; HUD e abas por cima ---
ref = Image.open(SHOTS / ('cook_panel/cook_%dx%d_a_sem_prato.png' % (W, H)))
base = ref.convert('RGBA').resize((W * S, H * S), Image.LANCZOS)
canvas = base.filter(ImageFilter.GaussianBlur(14 * S))
HUD_H = 100
hud = base.crop((0, 0, W * S, HUD_H * S))
fade = Image.linear_gradient('L').rotate(180).resize((W * S, 14 * S))
mask = Image.new('L', hud.size, 255)
mask.paste(fade, (0, (HUD_H - 14) * S))
hud.putalpha(mask)
canvas.alpha_composite(hud, (0, 0))
tabs_layer, TABS_TOP = tab_bar_layer(ref)
TAB_CIRCLE_TOP = H - 112  # topo das bolinhas das abas
draw = ImageDraw.Draw(canvas)

# --- moldura: borda de madeira a 4 px das laterais, simétrica ---
frame = piece('frame')
KF = (W - 8) / (F_WOOD_R - F_WOOD_L + 1)          # px lógico por px da fonte
FX = 4 - F_WOOD_L * KF                             # x lógico do canto da imagem
PLAQUE_TOP = 97
FY = PLAQUE_TOP - 4 * KF
CREAM_BOT = TAB_CIRCLE_TOP - 3                     # creme termina logo acima das bolinhas das abas
F_BOTTOM = CREAM_BOT + (frame.height - F_CREAM_BOT) * KF
# escala única da moldura inteira; depois só o miolo (linhas iguais) é repetido na vertical: sem emenda
scaled = frame.resize((round(frame.width * KF * S), round(frame.height * KF * S)), Image.LANCZOS)
top_h = round(F_TOP_BAND * KF * S)
bot_h = round(F_BOT_BAND * KF * S)
total_h = round((F_BOTTOM - FY) * S)
full = Image.new('RGBA', (scaled.width, total_h))
full.alpha_composite(scaled.crop((0, 0, scaled.width, top_h)), (0, 0))
row = scaled.crop((0, scaled.height // 2, scaled.width, scaled.height // 2 + 1))
full.alpha_composite(row.resize((scaled.width, total_h - top_h - bot_h), Image.NEAREST), (0, top_h))
full.alpha_composite(scaled.crop((0, scaled.height - bot_h, scaled.width, scaled.height)), (0, total_h - bot_h))
canvas.alpha_composite(full, (round(FX * S), round(FY * S)))
CREAM_L = FX + F_CREAM_L * KF
CREAM_R = FX + (F_CREAM_R + 1) * KF
CREAM_TOP = FY + F_PLAQUE_BOT * KF
MID = (CREAM_L + CREAM_R) / 2
plaque_mid = FX + frame.width / 2 * KF
text('Fogão', plaque_mid, FY + 45 * KF, 21, (255, 246, 228), outline=(92, 48, 18))
# X: no canto de cima à direita, inteiro dentro da tela
CLOSE = 36
contained('close', W - 6 - CLOSE / 2, FY + 64 * KF, CLOSE)

PAD = 7
IX0, IX1 = CREAM_L + PAD, CREAM_R - PAD
IW = IX1 - IX0
CHECKS.append(('miolo centrado', abs((IX0 + IX1) / 2 - W / 2)))
y = CREAM_TOP + 6

# --- Pratos | Inventar (centrado) ---
TG_W, TG_H = 224, 32
tx = MID - TG_W / 2
box('filter', tx, y, TG_W, TG_H, 50, TG_H / 96)
box('filter_on', tx + (TG_W / 2 if INV else 0), y, TG_W / 2, TG_H, 50, TG_H / 96)
text('Pratos', tx + TG_W / 4, y + TG_H / 2, 15, INK_SOFT if INV else INK)
text('Inventar', tx + TG_W * 3 / 4, y + TG_H / 2, 15, INK if INV else INK_SOFT)
y += TG_H + 7

# --- fila: rótulo + prateleira com 4 espaços DENTRO da bandeja (igual nas duas abas) ---
text('Fila de cozimento', IX0 + 2, y + 6, 12, INK, anchor='lm')
y += 15
KS = 0.42
shelf_x, shelf_w = IX0 - 3, IW + 6
SLOT = round(max(56, min(64, (shelf_w - 2 * (26 * KS + 6) - 3 * 12) / 4)))  # cresce um pouco em tela larga
tray_top = SHELF_TRAY_TOP * KS
lip = (136 - SHELF_TRAY_BOT) * KS                 # tábua da frente
shelf_h = round(tray_top + 4 + SLOT - 3 + lip)    # espaço apoia 3 px na tábua
box('shelf', shelf_x, y, shelf_w, shelf_h, (44, 24, 44, 60), KS)
inner_l, inner_r = shelf_x + 26 * KS + 6, shelf_x + shelf_w - 26 * KS - 6
gap = (inner_r - inner_l - 4 * SLOT) / 3
sy = y + tray_top + 4
slots_x = []


def slot_box(name, sx, sy, size):
    c = core(piece(name))
    box(name, sx, sy, size, size, 0, size / (c[2] - c[0]))


for i in range(4):
    sx = inner_l + i * (SLOT + gap)
    slots_x.append(sx)
    slot_box(['slot', 'slot', 'slot_free', 'slot_locked'][i], sx, sy, SLOT)
    cxs = sx + SLOT / 2
    LABEL_Y = sy + SLOT - 12      # mesma linha para os quatro textos, dentro da borda do espaço
    if i == 0:
        put(food('carrot_snack', 30), cxs, sy + 21, center=True)
        box('ready_pill', cxs - 23, LABEL_Y - 7.5, 46, 15, 30, 15 / 66)
        text('Pronto!', cxs, LABEL_Y, 10, WHITE)
    elif i == 1:
        put(ring(32, 0.62, 4), cxs, sy + 21, center=True)
        put(food('pumpkin_mash', 22), cxs, sy + 21, center=True)
        text('1 min', cxs, LABEL_Y, 10, INK)
    elif i == 2:
        text('Livre', cxs, LABEL_Y, 10, INK_SOFT)
    else:
        text('Ampliar', cxs, LABEL_Y, 10, INK_SOFT)
CHECKS.append(('espaços da fila simétricos', abs((slots_x[0] - shelf_x) - (shelf_x + shelf_w - slots_x[3] - SLOT))))
y += shelf_h + 8

# --- tipos de prato: só bolinhas inteiras + seta na ponta (igual nas duas abas) ---
DISC = 48
ARROW = 30
if INV:
    names = [('Papinha', 'papinha', False), ('Sopinha', 'sopinha', False), ('Petisco', 'petisco', False),
             ('Biscoito', 'biscoito', True), ('Mingau', 'mingau', True)]
else:
    names = [('Todos', 'papinha', False), ('Papinha', 'papinha', False), ('Sopinha', 'sopinha', False),
             ('Petisco', 'petisco', False), ('Biscoito', 'biscoito', False), ('Mingau', 'mingau', False)]
lock_im = img(A / 'sprites/ui/home/farm_lock.png')
avail = IW - ARROW - 6
count = min(len(names), int((avail - DISC) // (DISC + 8)) + 1)
step = (avail - DISC) / (count - 1)
for i in range(count):
    name, bowl, locked = names[i]
    cx = IX0 + DISC / 2 + i * step
    contained('tab_on' if i == 0 else 'tab', cx, y + DISC / 2, DISC)
    bowl_im = fit(img(A / ('sprites/ui/recipe_book/rb_bowl_%s.png' % bowl)), w=34 * S)
    if locked:
        bowl_im.putalpha(bowl_im.split()[3].point(lambda v: v * 0.4))
    put(bowl_im, cx, y + DISC / 2 + 1, center=True)
    if locked:
        put(fit(lock_im, w=20 * S), cx, y + DISC / 2 + 2, center=True)
    text(name, cx, y + DISC + 9, 11, INK_SOFT if locked else INK)
contained('arrow', IX1 - ARROW / 2, y + DISC / 2, ARROW)
CHECKS.append(('tipos encostam nas bordas', abs(IX0 + DISC / 2 + (count - 1) * step + DISC / 2 - (IX1 - ARROW - 6))))
y += DISC + 20
TYPES_BOT = y - 4

# --- tábua de baixo: mesma posição e tamanho nas duas abas ---
PLANK_H = 122
KP = 0.40
plank_x, plank_w = IX0 - 3, IW + 6
plank_y = CREAM_BOT - 5 - PLANK_H
P_IN = 13                                           # da borda desenhada da tábua até o conteúdo
px0, px1 = plank_x + P_IN, plank_x + plank_w - P_IN
py = plank_y + P_IN
BTN_H = 42
stars = [img(A / ('sprites/ui/cook_ui/ck_stars_%d.png' % n)) for n in range(4)]
clock = img(A / 'sprites/ui/cook_ui/ck_clock.png')
hat = img(A / 'sprites/ui/recipe_book/rb_chef_hat.png')


def faded(im, a=0.45):
    im = im.copy()
    im.putalpha(im.split()[3].point(lambda v: v * a))
    return im


def two_buttons(x0, x1, by, left='Colocar na fila', right='Cozinhar junto', locked=False):
    """Os dois botões grandes, sempre do mesmo tamanho, lado a lado, 8 px entre eles."""
    bw = (x1 - x0 - 8) / 2
    if locked:
        box('button_locked', x0, by, bw, BTN_H, 70, BTN_H / 141)
        box('button_locked', x0 + bw + 8, by, bw, BTN_H, 70, BTN_H / 141)
    else:
        box('button_green', x0, by, bw, BTN_H, 57, BTN_H / 111)
        box('button_yellow', x0 + bw + 8, by, bw, BTN_H, 57, BTN_H / 111)
    hat_im = fit(hat, w=24 * S)
    heart_im = heart(20)
    if left:
        put(faded(hat_im) if locked else hat_im, x0 + 22, by + BTN_H / 2, center=True)
        text(left, x0 + 34 + (bw - 34) / 2, by + BTN_H / 2, 13,
             INK_SOFT if locked else WHITE, outline=None if locked else (30, 100, 40))
    put(faded(heart_im) if locked else heart_im, x0 + bw + 8 + 20, by + BTN_H / 2, center=True)
    text(right, x0 + bw + 8 + 32 + (bw - 32) / 2, by + BTN_H / 2, 13, INK_SOFT if locked else INK)
    CHECKS.append(('botões simétricos', abs((x0 - plank_x) - (plank_x + plank_w - (x0 + 2 * bw + 8)))))


def chip(x, y, w, label, icon_im=None, kind='pill_neutral', color=INK, size=11):
    """Pílula pequena com ícone opcional à esquerda e texto centrado no resto."""
    h = 20
    box(kind, x, y, w, h, 38, h / 78)
    if icon_im is not None:
        put(fit(icon_im, w=16 * S), x + 13, y + h / 2, center=True)
        text(label, x + 22 + (w - 26) / 2, y + h / 2, size, color)
    else:
        text(label, x + w / 2, y + h / 2, size, color)


def pillar(name):
    return img(A / ('sprites/ui/icons/pillar_%s.png' % name))


if not INV:
    # --- filtro: 3 partes iguais; escolhida ocupa a parte inteira ---
    FH = 30
    box('filter', IX0, y, IW, FH, 50, FH / 96)
    seg = IW / 3
    box('filter_on', IX0, y, seg, FH, 50, FH / 96)
    for j, label in enumerate(['Todos', 'Dá pra fazer', 'Do Tiro']):
        text(label, IX0 + seg / 2 + j * seg, y + FH / 2, 13, INK if j == 0 else INK_SOFT)
    lx = IX0 + 2 * seg
    draw.line((round(lx * S), round((y + 8) * S), round(lx * S), round((y + FH - 8) * S)), fill=LINE, width=S)
    y += FH + 8
    grid_top, grid_bot = y, plank_y - 6

    # --- grade que rola + faixa da barra ---
    LANE = 14
    GAP = 6
    gw = IW - LANE - 5
    cw = (gw - GAP) / 2
    CH = 88
    dishes = [('Petisco de cenoura', 'carrot_snack', '1 min', 3, True), ('Papinha de abóbora', 'pumpkin_mash', '5 min', 2, True),
              ('Ensopado', 'vegetable_soup', '3 min', 2, True), ('Purê de batata', 'mashed_potato', '2 min', 1, False),
              ('Biscoito de maçã', 'apple_biscuit', '10 min', 0, False), ('Papinha da vovó', 'puppy_mash', '2 min', 2, True)]
    saved = canvas, draw
    grid = Image.new('RGBA', (round((IW + 8) * S), round((grid_bot - grid_top + 8) * S)))
    canvas, draw = grid, ImageDraw.Draw(grid)
    OX, OY = 4, 4  # folga para o brilho do cartão escolhido não ser cortado
    for i, (name, pic, t, st, ok) in enumerate(dishes):
        cx = OX + (i % 2) * (cw + GAP)
        cy = OY + (i // 2) * (CH + GAP)
        box('card_on' if i == 1 else 'card', cx, cy, cw, CH, 40, 0.30)
        put(food(pic, 40), cx + cw / 2, cy + 26, center=True)
        text(name, cx + cw / 2, cy + 57, 12, INK)
        put(fit(stars[st], h=12 * S), cx + 9, cy + CH - 20)
        tw = text_w(t, 11)
        put(fit(clock, h=12 * S), cx + cw - 9 - tw - 15, cy + CH - 20)
        text(t, cx + cw - 9, cy + CH - 14, 11, INK, anchor='rm')
        contained('check' if ok else 'alert', cx + cw - 15, cy + 15, 20)
    canvas, draw = saved
    # recorta a área que rola e esfuma a beirada de baixo
    clip = Image.new('L', grid.size, 0)
    cd = ImageDraw.Draw(clip)
    cd.rectangle((0, 0, grid.width, (grid_bot - grid_top + OY) * S), fill=255)
    fade_h = 12 * S
    for k in range(fade_h):
        yy = round((grid_bot - grid_top + OY) * S) - fade_h + k
        cd.line((0, yy, grid.width, yy), fill=round(255 * (1 - k / fade_h)))
    grid.putalpha(ImageChops.multiply(grid.split()[3], clip))
    canvas.alpha_composite(grid, (round((IX0 - OX) * S), round((grid_top - OY) * S)))
    lane_x = IX1 - LANE / 2
    contained('scroll_up', lane_x, grid_top + 5, 12)
    contained('scroll_down', lane_x, grid_bot - 5, 12)
    track_t, track_b = grid_top + 13, grid_bot - 13
    box('scroll_track', lane_x - 5, track_t, 10, track_b - track_t, 30, 10 / 59)
    box('scroll_thumb', lane_x - 3.5, track_t + 2, 7, 30, 26, 7 / 51)
    CHECKS.append(('grade + faixa no miolo', abs(OX + gw + 5 + LANE - OX - IW)))
    MID_SPACE = grid_bot - grid_top

    # --- tábua: prato escolhido ---
    box('plank', plank_x, plank_y, plank_w, PLANK_H, 48, KP)
    ING = 50
    ING_GAP = 5
    ix0 = px1 - 3 * ING - 2 * ING_GAP
    box('ingredient', px0, py, 48, 48, 30, 0.2)
    put(food('pumpkin_mash', 38), px0 + 24, py + 24, center=True)
    tx0 = px0 + 48 + 7
    text('Papinha de', tx0, py + 11, 13, INK, anchor='lm')
    text('abóbora', tx0, py + 26, 13, INK, anchor='lm')
    put(fit(clock, h=12 * S), tx0, py + 35)
    text('5 min', tx0 + 16, py + 41, 11, INK, anchor='lm')
    ings = [('pumpkin', '3/1', True), ('carrot', '2/1', True), ('milk', '0/1', False)]
    for j, (ic, n, ok) in enumerate(ings):
        ix = ix0 + j * (ING + ING_GAP)
        box('ingredient', ix, py, ING, ING, 30, 0.2)
        put(icon(ic, 28), ix + ING / 2, py + 19, center=True)
        box('pill_ok' if ok else 'pill_missing', ix + 6, py + ING - 17, ING - 12, 14, 34, 14 / 75)
        text(n, ix + ING / 2, py + ING - 10, 11, WHITE)
    CHECKS.append(('ingredientes na borda', abs(ix0 + 3 * ING + 2 * ING_GAP - px1)))
    two_buttons(px0, px1, plank_y + PLANK_H - P_IN - BTN_H)
else:
    # --- Inventar: "Sua Papinha" + regra + panela com os espaços do tipo ---
    TAG = {'legume': ('tag_legume', 'Legume', WHITE), 'grain': ('tag_grain', 'Grão', INK),
           'fruit': ('tag_fruit', 'Fruta', WHITE), 'protein': ('tag_protein', 'Proteína', WHITE),
           'dairy': ('tag_dairy', 'Lácteo', WHITE), 'free': ('tag_free', 'Livre', INK)}
    empty = MODE == 'inventar_vazio'
    slots = [('legume', '' if empty else 'carrot', 'Cenoura'), ('free', '' if empty else 'potato', 'Batata'),
             ('free', '', '')]
    mid_top, mid_bot = y, plank_y - 6
    MID_SPACE = mid_bot - mid_top
    TRAY_PAD_T, TRAY_PAD_B = 16, 9                 # topo: metade da etiqueta fica dentro da bandeja
    ISLOT = SLOT + 4                                # espaço de ingrediente: um pouco maior que o da fila
    block_h = 34 + TRAY_PAD_T + ISLOT + TRAY_PAD_B
    KNOWN_DISC = 36
    known_h = 14 + 18 + KNOWN_DISC                  # espaço + título + fileira de bolinhas
    show_known = MID_SPACE - block_h >= known_h + 16
    total_h = block_h + (known_h if show_known else 0)
    by0 = mid_top + max(0, (MID_SPACE - total_h) / 2)
    text('Sua Papinha', IX0 + 2, by0 + 8, 15, INK, anchor='lm')
    text('Um legume e mais um ou dois, sem fruta.', IX0 + 2, by0 + 25, 11, INK_SOFT, anchor='lm')
    ty = by0 + 34
    tray_h = TRAY_PAD_T + ISLOT + TRAY_PAD_B
    box('tray', IX0 - 3, ty, IW + 6, tray_h, 40, 0.30)
    n = len(slots)
    t_in_l, t_in_r = IX0 + 6, IX1 - 6
    sgap = (t_in_r - t_in_l - n * ISLOT) / (n - 1)
    sxs = []
    for i, (kind, item, label) in enumerate(slots):
        sx = t_in_l + i * (ISLOT + sgap)
        sxs.append(sx)
        sy2 = ty + TRAY_PAD_T
        slot_box('slot' if item else 'slot_free', sx, sy2, ISLOT)
        cxs = sx + ISLOT / 2
        if item:
            put(icon(item, 32), cxs, sy2 + ISLOT / 2 - 5, center=True)
            text(label, cxs, sy2 + ISLOT - 12, 10, INK)
        tag, tname, tcol = TAG[kind]
        tw = max(46, text_w(tname, 10) + 18)
        box(tag, cxs - tw / 2, sy2 - 8, tw, 16, 38, 16 / 78)
        text(tname, cxs, sy2, 10, tcol)
        if i < n - 1:
            text('+', sx + ISLOT + sgap / 2, sy2 + ISLOT / 2, 22, INK_SOFT)
    if show_known:
        # papinhas que já inventou (só quando sobra espaço): conhecidas coloridas, o resto com "?"
        ky = ty + tray_h + 14
        text('Papinhas que você já inventou', IX0 + 2, ky + 7, 12, INK, anchor='lm')
        text('3 de 23', IX1 - 2, ky + 7, 12, INK_SOFT, anchor='rm')
        ky += 18
        kn = int((IW + 8) // (KNOWN_DISC + 8))
        kstep = (IW - KNOWN_DISC) / (kn - 1)
        known = ['puppy_mash', 'pumpkin_mash', 'mashed_potato']
        for k in range(kn):
            kx = IX0 + KNOWN_DISC / 2 + k * kstep
            contained('tab', kx, ky + KNOWN_DISC / 2, KNOWN_DISC)
            if k < len(known):
                put(food(known[k], 24), kx, ky + KNOWN_DISC / 2, center=True)
            else:
                put(faded(fit(piece('mystery_bowl'), w=22 * S), 0.35), kx, ky + KNOWN_DISC / 2, center=True)
    CHECKS.append(('espaços da panela simétricos', abs((sxs[0] - (IX0 - 3)) - ((IX1 + 3) - (sxs[-1] + ISLOT)))))

    # --- tábua: o que sai da panela ---
    box('plank', plank_x, plank_y, plank_w, PLANK_H, 48, KP)
    box('ingredient', px0, py, 48, 48, 30, 0.2)
    tx0 = px0 + 48 + 7
    RIGHT_W = 3 * 50 + 2 * 5                     # mesma coluna da direita da aba Pratos
    rx0 = px1 - RIGHT_W
    if empty:
        put(fit(piece('mystery_bowl'), w=38 * S), px0 + 24, py + 24, center=True)
        text('Escolha os ingredientes', tx0, py + 12, 13, INK, anchor='lm')
        text('Toque num espaço vazio da panela.', tx0, py + 30, 11, INK_SOFT, anchor='lm')
        two_buttons(px0, px1, plank_y + PLANK_H - P_IN - BTN_H, locked=True)
    else:
        put(food('puppy_mash', 38), px0 + 24, py + 24, center=True)
        text('Papinha de', tx0, py + 11, 13, INK, anchor='lm')
        text('batata', tx0, py + 26, 13, INK, anchor='lm')
        put(fit(clock, h=12 * S), tx0, py + 35)
        text('5 min', tx0 + 16, py + 41, 11, INK, anchor='lm')
        # coluna da direita: fita "Prato novo!" e o que ele dá
        rib_w = RIGHT_W
        box('ribbon_new', rx0, py - 2, rib_w, 22, 0, 22 / 127)
        text('Prato novo!', rx0 + rib_w / 2, py + 7, 12, WHITE, outline=(170, 60, 30))
        cwid = (RIGHT_W - 6) / 2
        chip(rx0, py + 26, cwid, 'Força 2', pillar('body'))
        chip(rx0 + cwid + 6, py + 26, cwid, 'Foco 2', pillar('smart'))
        CHECKS.append(('chips na borda', abs(rx0 + 2 * cwid + 6 - px1)))
        two_buttons(px0, px1, plank_y + PLANK_H - P_IN - BTN_H)

    if MODE == 'inventar_janela':
        # --- janelinha de ingredientes: por cima de tudo abaixo dos tipos ---
        dim = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
        dd = ImageDraw.Draw(dim)
        dd.rectangle((0, round(FY * S), canvas.width, round(TABS_TOP * S)), fill=(60, 30, 10, 90))
        canvas.alpha_composite(dim)
        jx, jw = IX0 - 3, IW + 6
        jy, jb = TYPES_BOT, CREAM_BOT - 4
        box('plank', jx, jy, jw, jb - jy, 48, KP)
        j0, j1 = jx + P_IN, jx + jw - P_IN
        yy = jy + P_IN
        tw = 62
        box('tag_free', j0, yy + 3, tw, 18, 38, 18 / 78)
        text('Livre', j0 + tw / 2, yy + 12, 11, INK)
        text('Escolha o ingrediente', j0 + tw + 8, yy + 12, 14, INK, anchor='lm')
        contained('close', j1 - 14, yy + 12, 28)
        yy += 30
        COLS = 4
        CG = 6
        cell_w = (j1 - j0 - (COLS - 1) * CG) / COLS
        cell_h = 66

        def cell(i, row_y, item, name, qty, state=''):
            cx = j0 + i * (cell_w + CG)
            kind = {'on': 'card_on', 'out': 'card_out'}.get(state, 'card')
            box(kind, cx, row_y, cell_w, cell_h, 40, 0.25)
            ic = icon(item, 30)
            put(faded(ic, 0.5) if state == 'out' else ic, cx + cell_w / 2, row_y + 20, center=True)
            fs = 10
            while fs > 8 and text_w(name, fs) > cell_w - 10:  # nome encolhe para caber com folga
                fs -= 0.5
            text(name, cx + cell_w / 2, row_y + 40, fs, INK_SOFT if state == 'out' else INK)
            pw = cell_w - 16
            if state == 'out':
                box('pill_missing', cx + 8, row_y + cell_h - 18, pw, 13, 34, 13 / 75)
                text('Acabou', cx + cell_w / 2, row_y + cell_h - 11.5, 9, WHITE)
            else:
                box('pill_neutral', cx + 8, row_y + cell_h - 18, pw, 13, 38, 13 / 78)
                text('×%d' % qty, cx + cell_w / 2, row_y + cell_h - 11.5, 10, INK)
            if state == 'on':
                box('pill_gold', cx - 2, row_y - 7, 52, 14, 38, 14 / 78)
                text('Na panela', cx + 24, row_y, 9, INK)
            return cx

        def heading(label, hy):
            text(label, j0 + 2, hy + 7, 12, INK, anchor='lm')
            lx0 = j0 + 8 + text_w(label, 12)
            draw.line((round(lx0 * S), round((hy + 8) * S), round(j1 * S), round((hy + 8) * S)), fill=LINE, width=S)

        heading('Combina com o espaço', yy)
        yy += 22
        cell(0, yy, 'potato', 'Batata', 2, 'on')
        cell(1, yy, 'pumpkin', 'Abóbora', 1)
        cell(2, yy, 'sweet_potato', 'Batata-doce', 3)
        last = cell(3, yy, 'zucchini', 'Abobrinha', 0, 'out')
        CHECKS.append(('células na borda', abs(last + cell_w - j1)))
        yy += cell_h + 8
        heading('Outros ingredientes', yy)
        yy += 22
        cell(0, yy, 'oat', 'Aveia', 4)
        cell(1, yy, 'egg', 'Ovo', 2)
        two_buttons(j0, j1, jb - P_IN - BTN_H, left='Selecionar', right='Remover')
        CHECKS.append(('janelinha cabe', max(0, yy + cell_h + 8 - (jb - P_IN - BTN_H))))

# abas por cima de tudo
canvas.alpha_composite(tabs_layer, (0, TABS_TOP * S))

out = ROOT / ('tools/art/cozinha_v2/montagem_%s%dx%d.png' % ('' if MODE == 'pratos' else MODE + '_', W, H))
canvas.convert('RGB').save(out)
print(out.name, 'miolo', round(CREAM_L, 1), round(CREAM_R, 1), 'meio', round(MID_SPACE), 'px')
bad = [(n, round(v, 2)) for n, v in CHECKS if v > 0.6]
for n, v in CHECKS:
    print('  %-28s %.2f' % (n, v))
if bad:
    sys.exit('TORTO: %s' % bad)
