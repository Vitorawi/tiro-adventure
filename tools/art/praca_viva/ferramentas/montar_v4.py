"""Monta a previa da praca "por partes" (quarta versao).

Uso: cd /tmp && python3 -I /mnt/project-files/praca/ferramentas/montar_v4.py /mnt/project-files/praca

Le arte/fonte/h_chao.png (o chao, pintado sozinho), arte/fonte/i_pecas.png (as pecas em pe),
a paisagem e os bichos da previa anterior, e escreve previa4/arte/*.webp + previa4/index.html.
Tudo o que fica em pe e uma peca separada, com sombra propria; nada vivo esta pintado.
"""
import json, os, re, sys
import numpy as np
from PIL import Image, ImageFilter

# nome: (caixa na folha, largura no mundo, largura salva em px, ancora (x, y) como fracao da caixa ou None = automatica)
PECAS = {
    'ipe':       ((816, 100, 1852, 1160), 150, 1036, None),
    'verde':     ((1856, 100, 2848, 1152), 146, 992, None),
    'rosa':      ((2852, 252, 3620, 1140), 112, 768, None),
    'fonte':     ((64, 280, 828, 1096), 92, 764, (381 / 764, 616 / 816)),
    'poste':     ((188, 1148, 696, 2192), 44, 330, (247 / 508, 992 / 1044)),
    'bebedouro': ((2036, 1392, 2580, 2144), 30, 220, (0.5, 0.94)),
    'hortensia': ((2788, 1396, 3596, 2160), 48, 340, (0.5, 0.86)),
    'banco':     ((928, 1416, 1844, 2160), 58, 410, (0.5, 0.86)),
}
SOMBRA = (58, 38, 74)


def abre(base):
    """A fonte pode estar em PNG (como veio do Scenario) ou em WebP sem perda (como fica no repositorio)."""
    for ext in ('.png', '.webp'):
        if os.path.exists(base + ext):
            return Image.open(base + ext)
    raise FileNotFoundError(base)


def main(praca):
    out = f'{praca}/previa4'
    os.makedirs(f'{out}/arte', exist_ok=True)
    dados = {'pecas': {}}

    # ---- chao ----
    chao = abre(f'{praca}/arte/fonte/h_chao').convert('RGBA')
    chao.save(f'{out}/arte/chao.webp', quality=90, method=5)
    dados['chao'] = [chao.width, chao.height]
    a = chao.getchannel('A').resize((chao.width // 16, chao.height // 16), Image.BILINEAR).filter(ImageFilter.GaussianBlur(2.2))
    s = Image.new('RGBA', a.size, SOMBRA + (0,)); s.putalpha(a.point(lambda v: v * 150 // 255))
    s.save(f'{out}/arte/chao_s.png')

    # ---- agua do laguinho: mascara pela cor ----
    lx0, ly0, lx1, ly1 = 150, 2230, 1080, 3090
    rec = chao.convert('RGB').crop((lx0, ly0, lx1, ly1))
    hsv = np.asarray(rec.convert('HSV')).astype(np.int16)
    m = (hsv[..., 0] > 115) & (hsv[..., 0] < 150) & (hsv[..., 1] > 110) & (hsv[..., 2] > 90)
    mi = Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))
    mi = mi.resize(((lx1 - lx0) // 2, (ly1 - ly0) // 2), Image.BILINEAR).filter(ImageFilter.GaussianBlur(1.2))
    lm = Image.new('RGBA', mi.size, (255, 255, 255, 0)); lm.putalpha(mi); lm.save(f'{out}/arte/lago_m.png')
    dados['lago'] = [lx0, ly0, lx1, ly1]

    # ---- pecas em pe, cada uma com a sua sombra ----
    folha = abre(f'{praca}/arte/fonte/i_pecas').convert('RGBA')
    for n, (cx, larg, px, anc) in PECAS.items():
        p = folha.crop(cx)
        al = np.asarray(p.getchannel('A'))
        ys, xs = np.where(al > 20)
        x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        if anc is None:  # arvore: meio do pe do tronco
            base = al[y1 - int((y1 - y0) * 0.05):y1]
            bx = np.where(base > 60)[1]
            ax, ay = float(bx.mean()), y1 - (y1 - y0) * 0.035
        else:
            ax, ay = anc[0] * p.width, anc[1] * p.height
        p = p.crop((x0, y0, x1, y1)); ax -= x0; ay -= y0
        k = px / (cx[2] - cx[0])
        q = p.resize((max(1, round(p.width * k)), max(1, round(p.height * k))), Image.LANCZOS)
        q.save(f'{out}/arte/{n}.webp', quality=92, method=5)
        esc = larg / (cx[2] - cx[0])            # mundo por pixel da folha
        dados['pecas'][n] = {'w': round(p.width * esc, 2), 'h': round(p.height * esc, 2), 'ax': round(ax * esc, 2), 'ay': round(ay * esc, 2)}
        # sombra: silhueta pequena e borrada (o jogo deita e inclina)
        sw = max(8, round(p.width * esc * 1.2))
        sa = p.getchannel('A').resize((sw, max(8, round(sw * p.height / p.width))), Image.BILINEAR).filter(ImageFilter.GaussianBlur(1.6))
        si = Image.new('RGBA', sa.size, SOMBRA + (0,)); si.putalpha(sa)
        si.save(f'{out}/arte/{n}_s.png')
        # agua da fonte e do bebedouro: mascara pela cor
        if n in ('fonte', 'bebedouro'):
            hsv = np.asarray(q.convert('RGB').convert('HSV')).astype(np.int16)
            m = (hsv[..., 0] > 108) & (hsv[..., 0] < 150) & (hsv[..., 1] > 70) & (np.asarray(q.getchannel('A')) > 200)
            mi = Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
            mi = mi.resize((q.width // 2, q.height // 2), Image.BILINEAR).filter(ImageFilter.GaussianBlur(0.8))
            mm = Image.new('RGBA', mi.size, (255, 255, 255, 0)); mm.putalpha(mi); mm.save(f'{out}/arte/{n}_m.png')

    # ---- paisagem, cachorrinho e bichos: os mesmos da previa anterior ----
    # (sem a previa anterior por perto, vale o que ja esta em previa4)
    ant = f'{praca}/previa'
    if not os.path.exists(f'{ant}/index.html'):
        ant = out
    velho = open(f'{ant}/index.html', encoding='utf-8').read()
    D0 = json.loads(re.search(r'const D=(\{.*?\});\n', velho, re.S).group(1))
    dados['tiro'] = D0['tiro']
    for n in ('fundo', 'tiro', 'passaro_pe', 'passaro_bica', 'passaro_voa_cima', 'passaro_voa_baixo'):
        im = Image.open(f'{ant}/arte/{n}.webp')
        if ant != out:
            im.save(f'{out}/arte/{n}.webp', quality=90, method=5)
        if n.startswith('passaro'):
            dados['pecas'][n] = {'w': im.width, 'h': im.height}
    f = np.asarray(Image.open(f'{ant}/arte/fundo.webp').convert('RGB'))
    H, W = f.shape[:2]
    campo = f[int(H * 0.58):int(H * 0.64), int(W * 0.3):int(W * 0.7)].reshape(-1, 3).mean(axis=0)
    dados['campo'] = [int(v) for v in campo]

    src = open(f'{out}/src.html', encoding='utf-8').read()
    html = src.replace('/*DADOS*/null', json.dumps(dados, separators=(',', ':')))
    open(f'{out}/index.html', 'w', encoding='utf-8').write(html)
    tot = 0
    for fn in sorted(os.listdir(f'{out}/arte')):
        t = os.path.getsize(f'{out}/arte/{fn}'); tot += t; print(f'{fn:24s} {t // 1024:5d} KB')
    print('arte KB', tot // 1024, 'html KB', len(html) // 1024)
    print(json.dumps(dados['pecas']))


if __name__ == '__main__':
    main(sys.argv[1])
