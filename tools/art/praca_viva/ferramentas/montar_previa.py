"""Prepara a previa tocavel: pecas em WebP, dados do Tiro bebe e index.html com os dados embutidos.
Uso: python3 -I montar_previa.py <repo do jogo> <pasta praca>"""
import sys, json, os
import numpy as np
from PIL import Image

# ancora (fracao da imagem) das pecas grandes; as demais sao medidas pela base do desenho
ANCORAS = {
    'fonte': (0.5, 0.66), 'petshop': (0.5, 0.80), 'portao_passeio': (0.48, 0.86), 'portao_trilha': (0.51, 0.885),
    'banco': (0.5, 0.74), 'piquenique': (0.5, 0.55), 'costura': (0.5, 0.85), 'bebedouro': (0.5, 0.72),
    'barreira': (0.5, 0.82), 'arco': (0.5, 0.84), 'catavento': (0.5, 0.5),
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

def main(repo, praca):
    pecas_dir = f'{praca}/arte/pecas'
    out = f'{praca}/previa'
    dados = {'pecas': {}}
    for arq in sorted(os.listdir(pecas_dir)):
        if not arq.endswith('.png'):
            continue
        n = arq[:-4]
        im = Image.open(f'{pecas_dir}/{arq}').convert('RGBA')
        im.save(f'{out}/arte/{n}.webp', quality=90, method=5)
        ax, ay = ANCORAS.get(n) or ancora_auto(im)
        dados['pecas'][n] = {'w': im.width, 'h': im.height, 'ax': ax, 'ay': ay}
    # texturas em meia resolucao, para quando a camera esta longe
    for n in ('grama', 'areia', 'calcada'):
        t = Image.open(f'{out}/arte/{n}.webp')
        t.resize((t.width // 2, t.height // 2), Image.LANCZOS).save(f'{out}/arte/{n}_2.webp', quality=88, method=5)
    # Tiro bebe: atlas e so os quadros usados
    Image.open(f'{repo}/game/assets/sprites/characters/iso/tiro_bebe_quadros.png').save(f'{out}/arte/tiro.webp', quality=92, method=5)
    pip = Image.open(f'{repo}/game/assets/sprites/ui/leash/friend_pipoca_sit.png').convert('RGBA')
    pip.save(f'{out}/arte/pipoca.webp', quality=92, method=5)
    dados['pecas']['pipoca'] = {'w': pip.width, 'h': pip.height, 'ax': 0.5, 'ay': 0.96}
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
