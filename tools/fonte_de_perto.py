"""Leva a cena aprovada da fonte (tools/art/praca_opus/previa) para dentro do jogo: grava game/web/fonte/.

A cena é a mesma, sem refazer nada. Muda só a embalagem: cada desenho vira um arquivo (em vez de texto dentro da página),
no tamanho em que o celular o mostra (NITIDEZ_MAX em cena.js), e a folha do Tiro leva apenas os quadros que a cena usa.
Maior que isso a tela não mostra, e a memória do iPhone, que já tem o jogo dentro, não aguenta.
Uso: python3 tools/fonte_de_perto.py   (depois tools/package_web_loading.py põe tudo no export, com cache)
"""
import base64
import io
import json
from pathlib import Path
import re
import shutil

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
PREVIA = ROOT / 'tools/art/praca_opus/previa'
SAIDA = ROOT / 'game/web/fonte'
SPRITES = ROOT / 'game/assets/sprites/ui'
ESCALAS = {'fundo': 0.75, 'chao': 0.75, 'arvore': 0.75, 'atlas': 0.72}  # as contas da cena seguem no tamanho original
TIRO_ESCALA = 0.66
CLIPES = ['wag', 'bark', 'sit', 'sit_in', 'lie', 'lie_in', 'sniff', 'sniff_in']  # os que cena.js toca
LARGURA = 2048
FOLGA = 4
TINTA = '#5a3418'  # Palette.WOOD_INK


def ler_arte():
    texto = (PREVIA / 'arte.js').read_text(encoding='utf-8')
    imagens = {nome: base64.b64decode(dado) for nome, dado in re.findall(r'(\w+): "data:image/webp;base64,([^"]+)"', texto)}
    dados = {}
    for nome in ('mapa', 'quadros'):
        inicio = texto.index('\n  ' + nome + ':') + len(nome) + 4
        dados[nome] = json.JSONDecoder().raw_decode(texto[inicio:].lstrip())[0]
    return imagens, dados


def menor(desenho, escala):
    # A conta usa a cor já multiplicada pela transparência: a borda não ganha halo.
    tamanho = (round(desenho.width * escala), round(desenho.height * escala))
    return desenho.convert('RGBa').resize(tamanho, Image.LANCZOS).convert('RGBA')


def folha_do_tiro(folha, quadros):
    usados = {v['stand'] for v in quadros['views'].values()} | {q for v in quadros['views'].values() for q in v['walk']}
    for clipe in CLIPES:
        usados.update(quadros['clips'][clipe])
    pecas = []
    for nome in usados:
        x, y, w, h = quadros['frames'][nome]['rect']
        peca = folha.crop((x, y, x + w, y + h))
        peca = menor(peca, TIRO_ESCALA)
        pecas.append((nome, peca))
    pecas.sort(key=lambda p: (-p[1].height, p[0]))
    x = y = linha = 0
    lugares = {}
    for nome, peca in pecas:
        if x + peca.width > LARGURA:
            x, y, linha = 0, y + linha + FOLGA, 0
        lugares[nome] = (x, y)
        x += peca.width + FOLGA
        linha = max(linha, peca.height)
    nova = Image.new('RGBA', (LARGURA, y + linha), (0, 0, 0, 0))
    frames = {}
    for nome, peca in pecas:
        nova.paste(peca, lugares[nome])
        frames[nome] = {'rect': [*lugares[nome], peca.width, peca.height], 'at': quadros['frames'][nome]['at']}
    clips = {c: quadros['clips'][c] for c in CLIPES}
    return nova, {'esc': TIRO_ESCALA, 'views': quadros['views'], 'clips': clips, 'frames': frames}


def placa_voltar():
    """A plaquinha de seta do jogo, com o adesivo da Praça no lugar da casinha."""
    placa = Image.open(SPRITES / 'pen/sign_back.png').convert('RGBA')
    limpo = placa.crop((180, 20, 235, 150))
    placa.paste(limpo, (122, 20))  # colunas limpas: madeira em cima e embaixo, papel no meio
    papel = placa.crop((180, 56, 236, 130))
    for y in range(51, 134):  # a ponta da seta estreita para a esquerda
        x0 = 94 if y < 58 else 78 if y < 112 else 78 + (y - 112)
        for x in range(x0, 124):
            placa.putpixel((x, y), papel.getpixel(((x * 3) % papel.width, (y - 56) % papel.height)))
    adesivo = Image.open(SPRITES / 'map/adesivo_park.png').convert('RGBA')
    adesivo.thumbnail((104, 92), Image.LANCZOS)
    placa.alpha_composite(adesivo, (62, 47))
    letra = ImageFont.truetype(str(ROOT / 'game/assets/fonts/Fredoka.ttf'), 54)
    letra.set_variation_by_axes([650, 100])
    ImageDraw.Draw(placa).text((256, 91), 'Voltar', font=letra, fill=TINTA, anchor='mm')
    return placa


def main():
    SAIDA.mkdir(parents=True, exist_ok=True)
    imagens, dados = ler_arte()
    tamanhos = {}
    for nome, escala in ESCALAS.items():
        desenho = Image.open(io.BytesIO(imagens[nome])).convert('RGBA')
        tamanhos[nome] = desenho.size
        menor(desenho, escala).save(SAIDA / (nome + '.webp'), quality=90, alpha_quality=95, method=6)
    tiro, quadros = folha_do_tiro(Image.open(io.BytesIO(imagens['tiro'])).convert('RGBA'), dados['quadros'])
    tiro.save(SAIDA / 'tiro.webp', quality=88, alpha_quality=95, method=6)
    placa_voltar().save(SAIDA / 'voltar.webp', quality=92, method=6)
    linhas = ['// Gerado por tools/fonte_de_perto.py. Não edite.', 'window.ARTE = {']
    linhas += ['  %s: "%s.webp",' % (n, n) for n in ('fundo', 'chao', 'arvore', 'atlas', 'tiro')]
    linhas += ['  tamanho: %s,' % json.dumps(tamanhos, separators=(',', ':'))]
    linhas += ['  mapa: %s,' % json.dumps(dados['mapa'], separators=(',', ':')), '  quadros: %s,' % json.dumps(quadros, separators=(',', ':')), '};', '']
    (SAIDA / 'dados.js').write_text('\n'.join(linhas), encoding='utf-8')
    shutil.copyfile(PREVIA / 'cena.js', SAIDA / 'cena.js')
    for arquivo in sorted(SAIDA.iterdir()):
        print('%-12s %5d KB' % (arquivo.name, arquivo.stat().st_size // 1024))
    print('tiro', tiro.size)


if __name__ == '__main__':
    main()
