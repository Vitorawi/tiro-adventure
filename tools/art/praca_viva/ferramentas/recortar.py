"""Recorta as folhas do Scenario em pecas soltas (uma por celula da grade).
Uso: python3 -I recortar.py <pasta fonte> <pasta pecas>"""
import sys, json
import numpy as np
from PIL import Image

FOLHAS = {
    'a_construcoes': (3, 2, ['fonte', 'petshop', 'portao_passeio', 'portao_trilha', 'banco', 'piquenique']),
    'b_arvores': (3, 2, ['ipe_grande', 'ipe_fino', 'arvore_verde', 'ipe_rosa', 'buxos', 'hibisco']),
    'c_miudezas': (4, 4, ['poste', 'tulipas', 'cosmos', 'margaridas', 'capim', 'cone', 'barreira', 'arco',
                          'costura', 'placa', 'catavento', 'bebedouro', 'passaro_pe', 'passaro_bica',
                          'passaro_voa_cima', 'passaro_voa_baixo']),
    'd_detalhes': (4, 4, ['sorvete', 'banca_flores', 'baloes', 'bicicleta', 'correio', 'pedras', 'tronco', 'floreira',
                          'pato_pe', 'pato_agua', 'gato', 'esquilo', 'vitoria', 'taboa', 'pedrinhas', 'carrinho_mao']),
}

def componentes(mask):
    """Rotula a mascara pequena (bool) por inundacao; devolve lista de (ymin, ymax, xmin, xmax, area, cy, cx)."""
    h, w = mask.shape
    visto = np.zeros_like(mask)
    saida = []
    ys, xs = np.nonzero(mask)
    for y0, x0 in zip(ys.tolist(), xs.tolist()):
        if visto[y0, x0]:
            continue
        pilha = [(y0, x0)]
        visto[y0, x0] = True
        ymin = ymax = y0; xmin = xmax = x0; area = 0; sy = sx = 0
        while pilha:
            y, x = pilha.pop()
            area += 1; sy += y; sx += x
            if y < ymin: ymin = y
            if y > ymax: ymax = y
            if x < xmin: xmin = x
            if x > xmax: xmax = x
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if 0 <= yy < h and 0 <= xx < w and mask[yy, xx] and not visto[yy, xx]:
                        visto[yy, xx] = True
                        pilha.append((yy, xx))
        saida.append((ymin, ymax, xmin, xmax, area, sy / area, sx / area))
    return saida

def main(fonte, destino):
    medidas = {}
    for folha, (cols, rows, nomes) in FOLHAS.items():
        im = Image.open(f'{fonte}/{folha}.png').convert('RGBA')
        a = np.asarray(im)[:, :, 3]
        f = 4
        pequeno = a.reshape(a.shape[0] // f, f, a.shape[1] // f, f).max(axis=(1, 3)) > 24
        comps = [c for c in componentes(pequeno) if c[4] >= 6]
        cw, ch = pequeno.shape[1] / cols, pequeno.shape[0] / rows
        caixas = {}
        for (ymin, ymax, xmin, xmax, area, cy, cx) in comps:
            cel = (min(int(cy // ch), rows - 1), min(int(cx // cw), cols - 1))
            chave = cel
            if nomes[cel[0] * cols + cel[1]] == 'buxos':
                chave = (cel[0], cel[1], 0 if cx < (cel[1] + 0.5) * cw else 1)
            b = caixas.get(chave)
            caixas[chave] = (ymin, ymax, xmin, xmax) if b is None else (min(b[0], ymin), max(b[1], ymax), min(b[2], xmin), max(b[3], xmax))
        for chave, (ymin, ymax, xmin, xmax) in sorted(caixas.items()):
            nome = nomes[chave[0] * cols + chave[1]]
            if nome == 'buxos':
                nome = 'buxo_grande' if chave[2] == 0 else 'buxo_pequeno'
            x0, y0 = max(0, xmin * f - 3), max(0, ymin * f - 3)
            x1, y1 = min(im.width, (xmax + 1) * f + 3), min(im.height, (ymax + 1) * f + 3)
            peca = im.crop((x0, y0, x1, y1))
            caixa = peca.getbbox()
            peca = peca.crop(caixa)
            peca.save(f'{destino}/{nome}.png')
            medidas[nome] = [peca.width, peca.height]
            print(f'{nome:20s} {peca.width:4d} x {peca.height:4d}')
    json.dump(medidas, open(f'{destino}/medidas.json', 'w'), indent=1)

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
