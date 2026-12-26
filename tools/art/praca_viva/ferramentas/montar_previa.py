"""Prepara a previa tocavel: pecas em WebP ja na luz de fim de tarde, paisagem de fundo,
dados do Tiro bebe e index.html com os dados embutidos.
Uso: python3 -I montar_previa.py <repo do jogo> <pasta praca>
Le <praca>/arte/pecas (recortar.py), <praca>/arte/texturas (texturas.py) e, de <praca>/arte/fonte,
f_paisagem.png (ceu, morros e campo) e g_praca.png (a praca inteira pintada, com fundo transparente)."""
import sys, json, os
import numpy as np
from PIL import Image

# ancora (fracao da imagem) das pecas grandes; as demais sao medidas pela base do desenho
ANCORAS = {
    'fonte': (0.5, 0.66), 'petshop': (0.5, 0.80), 'portao_passeio': (0.48, 0.86), 'portao_trilha': (0.51, 0.885),
    'banco': (0.5, 0.74), 'piquenique': (0.5, 0.55), 'costura': (0.5, 0.85), 'bebedouro': (0.5, 0.72),
    'barreira': (0.5, 0.82), 'arco': (0.5, 0.84), 'catavento': (0.5, 0.5),
    'pedrinhas': (0.5, 0.5), 'vitoria': (0.5, 0.5), 'gato': (0.5, 0.84), 'pato_agua': (0.5, 0.97),
}

# luz de fim de tarde: as pecas nascem em luz neutra e ganham o dourado aqui (no jogo, um CanvasModulate faz o mesmo)
TARDE = (1.06, 0.95, 0.79)
TARDE_BICHO = (1.04, 0.97, 0.87)

def tarde(im, f=TARDE):
    a = np.asarray(im.convert('RGBA'), dtype=np.float32).copy()
    for c in range(3):
        a[:, :, c] *= f[c]
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')

def troca_matiz(im, escolhe, novo, sat=1.0, val=1.0):
    """Recolore so os pixels escolhidos (por matiz): arvore verde vira de outono, ipe rosa vira roxo."""
    rgba = np.asarray(im.convert('RGBA'))
    hsv = np.asarray(im.convert('RGB').convert('HSV'), dtype=np.float32).copy()
    h, s = hsv[:, :, 0] / 255.0, hsv[:, :, 1] / 255.0
    m = escolhe(h, s)
    hsv[:, :, 0] = np.where(m, (novo(h) % 1.0) * 255.0, hsv[:, :, 0])
    hsv[:, :, 1] = np.where(m, np.clip(hsv[:, :, 1] * sat, 0, 255), hsv[:, :, 1])
    hsv[:, :, 2] = np.where(m, np.clip(hsv[:, :, 2] * val, 0, 255), hsv[:, :, 2])
    rgb = np.asarray(Image.fromarray(hsv.astype(np.uint8), 'HSV').convert('RGB'))
    return Image.fromarray(np.dstack([rgb, rgba[:, :, 3]]), 'RGBA')

VARIANTES = {
    'arvore_outono': ('arvore_verde', lambda h, s: (h > 0.15) & (h < 0.48) & (s > 0.2), lambda h: 0.055 + (h - 0.15) * 0.22, 1.05, 1.5),
    'ipe_roxo': ('ipe_rosa', lambda h, s: ((h > 0.84) | (h < 0.03)) & (s > 0.12), lambda h: h - 0.15, 1.1, 0.98),
}

def ancora_auto(im):
    a = np.asarray(im.split()[3])
    h, w = a.shape
    base = a[int(h * 0.93):, :]
    cols = (base > 60).sum(axis=0).astype(np.float64)
    if cols.sum() < 1:
        return (0.5, 0.97)
    x = float((cols * np.arange(w)).sum() / cols.sum()) / w
    return (round(x, 3), 0.965)

# na terceira versao a praca e uma pintura so; das folhas soltas ficam apenas os bichos que se mexem
PECAS_USADAS = ('passaro_pe', 'passaro_bica', 'passaro_voa_cima', 'passaro_voa_baixo', 'pato_agua')

def main(repo, praca):
    pecas_dir = f'{praca}/arte/pecas'
    out = f'{praca}/previa'
    os.makedirs(f'{out}/arte', exist_ok=True)
    for velho in os.listdir(f'{out}/arte'):
        os.remove(f'{out}/arte/{velho}')
    dados = {'pecas': {}}
    ilha = Image.open(f'{praca}/arte/fonte/g_praca.png').convert('RGBA')
    ilha.save(f'{out}/arte/praca.webp', quality=88, method=5)
    dados['praca'] = [ilha.width, ilha.height]
    for arq in sorted(os.listdir(pecas_dir)):
        if not arq.endswith('.png') or arq[:-4] not in PECAS_USADAS:
            continue
        n = arq[:-4]
        im = Image.open(f'{pecas_dir}/{arq}').convert('RGBA')
        if n == 'pato_agua':  # a folha traz a agua pintada embaixo do pato: fica so o pato
            im = im.crop((0, 0, im.width, int(im.height * 0.74)))
            im = im.crop(im.getbbox())
        ax, ay = ANCORAS.get(n) or ancora_auto(im)
        tarde(im).save(f'{out}/arte/{n}.webp', quality=90, method=5)
        dados['pecas'][n] = {'w': im.width, 'h': im.height, 'ax': ax, 'ay': ay}
    # paisagem pintada (ceu, morros, cidadezinha e campo) e a cor do campo, para o gramado da praca casar com ela
    fundo = Image.open(f'{praca}/arte/fonte/f_paisagem.png').convert('RGB')
    fundo.save(f'{out}/arte/fundo.webp', quality=86, method=5)
    meio = np.asarray(fundo.crop((fundo.width * 3 // 8, fundo.height * 3 // 8, fundo.width * 5 // 8, fundo.height * 5 // 8)), dtype=np.float32)
    campo = meio.reshape(-1, 3).mean(axis=0)
    print('cor do campo', campo.round())
    # texturas na luz da tarde, e em meia resolucao para quando a camera esta longe
    for n in ('areia',):
        a = np.asarray(Image.open(f'{praca}/arte/texturas/{n}.webp').convert('RGB'), dtype=np.float32)
        if n == 'grama':
            media = a.reshape(-1, 3).mean(axis=0)
            a = ((a - media) * 0.8 + media) * (campo / media)
        else:
            a = a * np.array(TARDE if n == 'areia' else (1.04, 0.96, 0.86), dtype=np.float32)
        t = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
        t.save(f'{out}/arte/{n}.webp', quality=90, method=5)
        t.resize((t.width // 2, t.height // 2), Image.LANCZOS).save(f'{out}/arte/{n}_2.webp', quality=88, method=5)
    # Tiro bebe: atlas e so os quadros usados
    tarde(Image.open(f'{repo}/game/assets/sprites/characters/iso/tiro_bebe_quadros.png'), TARDE_BICHO).save(f'{out}/arte/tiro.webp', quality=92, method=5)
    pet = json.load(open(f'{repo}/game/data/iso_pet.json'))['bodies']['puppy']
    q = lambda c: [c['rect'], [round(c['at'][0], 1), round(c['at'][1], 1)]]
    tiro = {'hp': pet['height_px'], 'stride': pet['stride'], 'views': {}, 'clips': {}}
    for v, d in pet['views'].items():
        tiro['views'][v] = {'o': d['offset'], 's': q(d['stand']), 'w': [q(c) for c in d['walk']]}
    for c in ('wag', 'bark', 'sit', 'sniff'):
        d = pet['clips'][c]
        tiro['clips'][c] = {'fps': d['fps'], 'loop': d['loop'], 'f': [q(x) for x in d['frames']],
                            'e': [q(x) for x in d.get('enter', [])], 'efps': d.get('enter_fps', 12)}
    dados['tiro'] = tiro
    src = open(f'{out}/src.html', encoding='utf-8').read()
    html = src.replace('/*DADOS*/null', json.dumps(dados, separators=(',', ':')))
    open(f'{out}/index.html', 'w', encoding='utf-8').write(html)
    total = sum(os.path.getsize(f'{out}/arte/{f}') for f in os.listdir(f'{out}/arte'))
    print('pecas', len(dados['pecas']), 'arte KB', total // 1024, 'html KB', len(html) // 1024)

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
