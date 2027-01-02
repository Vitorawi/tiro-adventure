#!/usr/bin/env python3
"""Almanaque do Tiro: todo lugar do jogo em que ele aparece, no bebê e no Dentinhos.

1. Fotos: dentro de game/, para cada fase (puppy e teething):
   xvfb-run -a godot --path . --resolution 360x780 --fixed-fps 60 -s res://tests/dog_almanac_shots.gd -- --fase=puppy
2. python3 tools/tiro_almanaque.py <pasta de saída>
   Grava a página (index.html e img/) e refaz docs/plans/sprites_tiro/ALMANAQUE.md.

Lugar novo no jogo: um caso em game/tests/dog_almanac_shots.gd e uma linha em LUGARES.
"""
import base64
import html
import io
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
FOTOS = ROOT / 'build/screenshots/almanaque'
DOGS = ROOT / 'game/assets/sprites/dogs/tiro'
ALBUM = ROOT / 'game/assets/sprites/ui/album/illustrated'
FASES = {'puppy': 'Bebê', 'teething': 'Dentinhos'}

ESTILOS = {
    'home': ('Estilo da home', 'O mais detalhado: a tela do Tiro, o rostinho e tudo que mostra ele de perto.'),
    'jogo': ('Estilo de jogo', 'Mais simples, com a mesma cara da home: cozinha, pesca, quintal, truques e passeios.'),
    'mapa': ('Estilo de mapa', 'O pequeno que anda na Casa, no Sítio e na Praça. É um só nas duas fases.'),
}
# caso da foto, nome, estilo, o que foi feito ou o que a pessoa precisa saber (vazio = já estava certo)
LUGARES = [
    ('aba_tiro', 'Tela do Tiro', 'home', ''),
    ('comer', 'Comendo', 'home', 'Dentinhos: animação nova.'),
    ('banho', 'Tomando banho', 'home', 'Dentinhos: animação nova.'),
    ('brincar_home', 'Brincando com a bolinha', 'home', 'Animação nova nas duas fases.'),
    ('dormindo', 'Dormindo', 'home', 'Dentinhos: animação nova.'),
    ('carinho', 'Ganhando carinho', 'home', ''),
    ('roda_comida', 'Escolher a comida', 'home', ''),
    ('roda_banho', 'Escolher o xampu', 'home', ''),
    ('passeando_home', 'Tela dele quando está passeando', 'home', ''),
    ('copinhos', 'Copinhos', 'home', ''),
    ('loja_roupas', 'Provador de roupas', 'home', 'Ícones das 22 roupas refeitos.'),
    ('treino_nina', 'Treino da Nina', 'home', 'Só abre no Dentinhos.'),
    ('crescimento', 'Crescimento', 'home', 'No Dentinhos, o próximo a lápis (Aventureiro) ainda é o antigo.'),
    ('cerimonia', 'Cerimônia de crescer', 'home', ''),
    ('caderneta', 'Caderneta', 'home', ''),
    ('dia_e_noite', 'Dia e noite', 'home', ''),
    ('aba_missoes', 'Missões', 'home', ''),
    ('caderninho', 'Caderno', 'home', ''),
    ('caderno_tiro', 'Caderno, parte do Tiro', 'home', ''),
    ('caderno_passeios', 'Caderno, passeios', 'home', ''),
    ('cartao_capitulo', 'Cartão de capítulo', 'home', ''),
    ('almoco', 'Almoço da turma', 'home', ''),
    ('album', 'Álbum', 'home', 'A tela está certa; as fotos estão nas pendências.'),
    ('fogao', 'Cozinha', 'jogo', ''),
    ('fogao_inventar', 'Cozinha, Inventar', 'jogo', ''),
    ('fogao_habilidades', 'Cozinha, habilidades', 'jogo', 'Figura do faro refeita.'),
    ('cozinhar_junto_jogo', 'Cozinhar junto', 'jogo', ''),
    ('lagoa_mapa', 'Lagoa', 'jogo', ''),
    ('lagoa_pesca', 'Pescando', 'jogo', ''),
    ('bolinha_jogo', 'Bolinha', 'jogo', ''),
    ('chuva_jogo', 'Chuva de petiscos', 'jogo', ''),
    ('corrida_jogo', 'Corrida', 'jogo', ''),
    ('pega_no_ar', 'Pega no ar', 'jogo', ''),
    ('palco_truques', 'Menu de truques', 'jogo', ''),
    ('aula_truque', 'Aula de truque', 'jogo', ''),
    ('show_truques', 'Show de truques', 'jogo', ''),
    ('menu_nina', 'Menu da Nina', 'jogo', 'No bebê tudo está trancado.'),
    ('passeios_menu', 'Menu de passeios', 'jogo', 'O passeio só abre no Dentinhos; o bebê ainda tem o desenho antigo aqui, que o jogador não vê.'),
    ('passeio_plataforma', 'Passeio na coleira', 'jogo', 'Só abre no Dentinhos. O desenho do bebê ainda é o antigo.'),
    ('passeio_antigo', 'Passeio do mirante e do pôr do sol', 'jogo', 'Só abre no Dentinhos. O desenho do bebê ainda é o antigo.'),
    ('aba_mapa_casa', 'Casa', 'mapa', 'Dentinhos mostrava outro cachorro; agora é o mesmo do bebê, um pouco maior.'),
    ('aba_mapa_sitio', 'Sítio', 'mapa', 'Mesmo conserto da Casa.'),
    ('praca', 'Praça', 'mapa', 'Mesmo conserto da Casa.'),
    ('aba_mapa_vale', 'Mapa do vale', 'mapa', ''),
    ('caminho_quintal', 'Caminho do quintal', 'mapa', ''),
]
REFEITAS = [
    ('game/assets/sprites/ui/missions/open_rola.png', 'Aviso de truque novo'),
    ('game/assets/sprites/ui/kitchen/skill_sniff.png', 'Faro de cozinha'),
    ('game/web/loading/farm.webp', 'Abertura do jogo'),
]
ORELHA = ('h_growth_teething h_first_trick h_first_walk f_tooth f_friend f_rare s_carrot_thief s_hero_shadow s_sock_hunter '
          's_soap_explorer s_sprinkler s_photobomb s_begging s_muddy p_ball_hug p_pipoca p_sweater d_first_cold a_pipoca '
          'a_four_friends a_nina_class a_whole_turma').split()
TRACO = 'p_ball_king s_golden_fish a_legend_barriguda a_legend_relampago a_legend_vovo'.split()
CERTAS = 'h_arrival h_growth_puppy h_kitchen h_week_group h_first_night f_bath f_taste s_foam_ghost p_curled'.split()
RETRATO = 'game/assets/sprites/areas/house/casa/big_portrait.png'


def nomes_das_fotos():
    import json
    fotos = json.loads((ROOT / 'game/data/album.json').read_text())['photos']
    itens = fotos.items() if isinstance(fotos, dict) else ((f['id'], f) for f in fotos)
    return {k: v.get('title') or v.get('name') or k for k, v in itens}


def embutida(origem, lado, recorta=False):
    """Figura pequena dentro da própria página."""
    im = Image.open(origem).convert('RGBA')
    if recorta:
        im = im.crop(im.getbbox())
    im.thumbnail((lado, lado), Image.LANCZOS)
    b = io.BytesIO()
    im.save(b, 'WEBP', quality=82)
    return 'data:image/webp;base64,' + base64.b64encode(b.getvalue()).decode(), im.size


CSS = '''
:root{--fundo:#fbf5e8;--papel:#fffdf7;--tinta:#3b2a1d;--suave:#7a6350;--linha:#e6d8bf;--ok:#3d6b2f;--falta:#9a4a1c}
@media(prefers-color-scheme:dark){:root:not([data-theme=light]){--fundo:#211913;--papel:#2d231b;--tinta:#f5e9d6;--suave:#c2ac92;--linha:#493a2c;--ok:#a5cf8d;--falta:#f0a878}}
:root[data-theme=dark]{--fundo:#211913;--papel:#2d231b;--tinta:#f5e9d6;--suave:#c2ac92;--linha:#493a2c;--ok:#a5cf8d;--falta:#f0a878}
*{box-sizing:border-box}body{margin:0;background:var(--fundo);color:var(--tinta);font:17px/1.5 ui-rounded,"SF Pro Rounded","Nunito",system-ui,sans-serif}
main{max-width:1100px;margin:auto;padding:28px 16px 64px}h1{font-size:30px;line-height:1.15;margin:0 0 10px;text-wrap:balance}
h2{font-size:23px;margin:48px 0 4px}h3{font-size:17px;margin:0;line-height:1.3}p{margin:0 0 12px;max-width:65ch}.s{color:var(--suave)}
nav{display:flex;flex-wrap:wrap;gap:6px 18px;margin:16px 0 0}a{color:inherit;text-underline-offset:4px;padding:8px 0}
.tres{width:100%;border-collapse:collapse;margin-top:20px;table-layout:fixed}.tres th{font-weight:600;padding:8px 4px;font-size:15px}
.tres td{text-align:center;vertical-align:bottom;padding:8px 4px;border-top:1px solid var(--linha)}.tres img{max-width:100%;height:110px;object-fit:contain}
.g{display:grid;grid-template-columns:repeat(auto-fill,minmax(300px,1fr));gap:26px 22px;margin-top:18px}
.par{display:grid;grid-template-columns:1fr 1fr;gap:8px;font-size:14px;color:var(--suave);margin-top:3px}article button{margin-top:8px}article button img{border:0;border-radius:6px}figure{margin:0}figcaption{font-size:14px;color:var(--suave);margin-top:3px}
button{all:unset;cursor:zoom-in;display:block;width:100%}button:focus-visible{outline:3px solid var(--ok);outline-offset:2px;border-radius:10px}
button img{width:100%;height:auto;display:block;border-radius:10px;border:1px solid var(--linha)}
.n{font-size:15px;color:var(--suave);margin:4px 0 0}.m{display:grid;grid-template-columns:repeat(auto-fill,minmax(100px,1fr));gap:14px 10px;margin:14px 0 24px}
.m figcaption{line-height:1.25}.m button img{background:var(--papel);aspect-ratio:1;object-fit:contain}
dialog{border:0;padding:0;background:transparent;max-width:96vw;max-height:96dvh;cursor:zoom-out}dialog::backdrop{background:#140d08d9}
dialog img{display:block;max-width:96vw;max-height:90dvh;width:auto;height:auto;border-radius:12px;margin:auto}dialog p{color:#fff;text-align:center;margin:8px auto}
'''
JS = '''const d=document.querySelector('dialog'),i=d.querySelector('img'),t=d.querySelector('p');
document.querySelectorAll('button').forEach(b=>b.onclick=()=>{const g=b.querySelector('img');i.src=g.src;i.alt=g.alt;t.textContent=g.alt;d.showModal()});d.onclick=()=>d.close();'''


def main():
    saida = Path(sys.argv[1])
    img = saida / 'img'
    img.mkdir(parents=True, exist_ok=True)
    e = html.escape
    titulos = nomes_das_fotos()

    def botao(arq, alt, tam):
        return f'<button><img src="{arq}" alt="{e(alt)}" width="{tam[0]}" height="{tam[1]}" loading="lazy"></button>'

    corpo, md = [], []
    corpo.append('<h1>Almanaque do Tiro</h1><p>Todo lugar do jogo em que ele aparece, com o bebê e o Dentinhos lado a lado. '
                 'São três estilos de desenho, e a cara é sempre a mesma dentro da fase. Toque numa imagem para ampliar.</p>'
                 '<nav>' + ''.join(f'<a href="#{k}">{v[0]}</a>' for k, v in ESTILOS.items()) + '<a href="#soltas">Figuras e ícones</a><a href="#faltam">O que falta</a></nav>')
    modelos = {
        'puppy': [DOGS / 'puppy/home/reference_front.png', DOGS / 'puppy/game/sit_0.png', DOGS / 'puppy/map/tirinho_0.png'],
        'teething': [DOGS / 'dentinhos/ui/growth.png', DOGS / 'dentinhos/game/sit_0.png', DOGS / 'puppy/map/tirinho_0.png'],
    }
    corpo.append('<table class="tres"><tr><th></th><th>Home</th><th>Jogo</th><th>Mapa</th></tr>')
    for fase, arquivos in modelos.items():
        celas = ''
        for estilo, arq in zip(ESTILOS, arquivos):
            celas += f'<td><img src="{embutida(arq, 240, True)[0]}" alt="{FASES[fase]}, {ESTILOS[estilo][0].lower()}"></td>'
        corpo.append(f'<tr><th>{FASES[fase]}</th>{celas}</tr>')
    corpo.append('</table>')

    for estilo, (nome, texto) in ESTILOS.items():
        corpo.append(f'<h2 id="{estilo}">{nome}</h2><p class="s">{texto}</p><div class="g">')
        md.append(f'\n## {nome}\n\n{texto}\n\n| Lugar | Foto (caso) | Situação |\n|---|---|---|')
        for caso, lugar, qual, nota in LUGARES:
            if qual != estilo:
                continue
            # as duas fases numa imagem só: menos arquivos na página e a comparação continua ao ampliar
            fotos = [Image.open(FOTOS / f / f'{caso}.png').convert('RGB') for f in FASES]
            junto = Image.new('RGBA', (736, 780), (0, 0, 0, 0))
            for i, foto in enumerate(fotos):
                junto.paste(foto.resize((360, 780)), (i * 376, 0))
            junto.save(img / f'{caso}.webp', 'WEBP', quality=82)
            par = botao(f'img/{caso}.webp', f'{lugar}: bebê e Dentinhos', junto.size) + '<div class="par"><span>Bebê</span><span>Dentinhos</span></div>'
            corpo.append(f'<article><h3>{e(lugar)}</h3>' + (f'<p class="n">{e(nota)}</p>' if nota else '') + f'{par}</article>')
            md.append(f'| {lugar} | `{caso}` | {nota or "Certo."} |')
        corpo.append('</div>')

    def mosaico(itens):
        r = '<div class="m">'
        for arq, legenda in itens:
            dado, tam = embutida(arq, 260)
            r += f'<figure>{botao(dado, legenda, tam)}<figcaption>{e(legenda)}</figcaption></figure>'
        return r + '</div>'

    roupas = {k: v.get('name', k) for k, v in colecoes().items()}
    icones = sorted((ROOT / 'game/assets/sprites/ui/icons').glob('outfit_*.png'))
    corpo.append('<h2 id="soltas">Figuras e ícones refeitos</h2><p class="s">Desenhos únicos, iguais nas duas fases. Ainda mostravam o cachorro antigo ou eram em pixel.</p>')
    corpo.append(mosaico([(ROOT / a, n) for a, n in REFEITAS] + [(p, roupas.get(p.stem[7:], p.stem[7:])) for p in icones]))
    corpo.append('<h2 id="faltam">O que falta</h2><p class="s">As fotos do Álbum não foram mexidas, como combinado. Ficam anotadas aqui para quando for a hora.</p>')
    for titulo, lista in ((f'{len(ORELHA)} fotos com a orelha em pé', ORELHA), (f'{len(TRACO)} fotos com o traço antigo', TRACO)):
        corpo.append(f'<h3>{titulo}</h3>' + mosaico([(ALBUM / f'{i}.png', titulos.get(i, i)) for i in lista]))
    corpo.append('<h3>Quadro na parede da Casa, também de orelha em pé</h3>' + mosaico([(ROOT / RETRATO, 'Quadro da Casa')]))
    corpo.append('<h3>De Aventureiro em diante</h3><p>As fases seguintes ainda têm o desenho antigo na home e no mapa, e o bebê nos joguinhos. Cada uma será feita pela mesma receita do Dentinhos.</p>')

    md.append('\n## Figuras e ícones refeitos\n\n' + '\n'.join(f'- `{a}`: {n}' for a, n in REFEITAS) + f'\n- `game/assets/sprites/ui/icons/outfit_*.png`: {len(icones)} roupas')
    md.append('\n## O que falta\n\n**Fotos do Álbum: não mexer até o Vitor pedir (02/01/2027: "Não quero mexer nas fotos ainda").**\n')
    md.append('- Orelha em pé: ' + ', '.join(f'`{i}`' for i in ORELHA) + '.\n- Traço antigo: ' + ', '.join(f'`{i}`' for i in TRACO) + '.\n- Certas: ' + ', '.join(f'`{i}`' for i in CERTAS) + '.')
    md.append(f'- Quadro na parede da Casa (`{RETRATO}`): orelha em pé.\n- Aventureiro a lápis na tela de Crescimento (`ui/growth/dog_young*`) e tudo de Aventureiro em diante.\n- Passeio na coleira do bebê: desenho antigo, mas o passeio só abre no Dentinhos.')

    pagina = ('<!DOCTYPE html><html lang="pt-BR"><head><meta charset="utf-8"><title>Almanaque do Tiro</title>'
              '<meta name="claude:search" content="Almanaque visual do cachorro Tiro: cada tela do jogo no bebê e no Dentinhos, por estilo home, jogo e mapa">'
              '<meta name="viewport" content="width=device-width,initial-scale=1"><style>' + CSS + '</style></head><body><main>' + '\n'.join(corpo) +
              '</main><dialog aria-label="Imagem ampliada"><img alt=""><p></p></dialog><script>' + JS + '</script></body></html>')
    (saida / 'index.html').write_text(pagina)
    (ROOT / 'docs/plans/sprites_tiro/ALMANAQUE.md').write_text(
        '# Almanaque do Tiro\n\nTodo lugar do jogo em que ele aparece, conferido foto por foto no bebê e no Dentinhos em 02/01/2027.\n'
        'GERADO por `tools/tiro_almanaque.py` (não edite à mão): lugar novo entra em `LUGARES` e em `game/tests/dog_almanac_shots.gd`.\n' + '\n'.join(md) + '\n')
    print(len(LUGARES), 'lugares,', len(list(img.iterdir())), 'imagens,', sum(p.stat().st_size for p in img.iterdir()) // 1024, 'KB')


def colecoes():
    import json
    d = json.loads((ROOT / 'game/data/collections.json').read_text())
    return d.get('items', d) if isinstance(d, dict) else {i['id']: i for i in d}


if __name__ == '__main__':
    main()
