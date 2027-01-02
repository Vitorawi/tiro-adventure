"""Põe no projeto do Xcode as pastas que vão soltas no app: `fonte` (a página da fonte de perto, de game/web/fonte) e
`loading` (as imagens da tela de carregamento, de game/web/loading).
Uso: python3 tools/ios/fonte.py <pasta com TiroAdventure.xcodeproj>  (chamado por tools/ios/projeto.sh)"""
import json
from pathlib import Path
import shutil
import sys

PAGINA = '''<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover">
<title>A fonte de perto</title>
<style>html, body { margin: 0; height: 100%; overflow: hidden; background: transparent; -webkit-user-select: none; -webkit-touch-callout: none; }</style>
</head>
<body>
<script src="fonte.js"></script>
<script>
const avisa = (como) => webkit.messageHandlers.fonte.postMessage(como);
function abrir(calmo, dica, chegada) { TiroFonte.pode() ? TiroFonte.abre(calmo, dica, chegada, avisa) : avisa('falhou'); }
</script>
</body>
</html>
'''
# pasta: (ficha, cópia). Números próprios, que não existem no modelo do Godot.
PASTAS = {
    'fonte': ('F0A7E0000000000000000001', 'F0A7E0000000000000000002'),
    'loading': ('F0A7E0000000000000000003', 'F0A7E0000000000000000004'),
}


def pagina(web, saida):
    if saida.exists():
        shutil.rmtree(saida)
    saida.mkdir(parents=True)
    nomes = {}
    for arquivo in sorted((web / 'fonte').iterdir()):
        if arquivo.suffix in ('.webp', '.js', '.html'):
            shutil.copyfile(arquivo, saida / arquivo.name)
            nomes[arquivo.name] = arquivo.name
    script = (web / 'fonte.js').read_text(encoding='utf-8')
    assert 'const ARQUIVOS = {};' in script and 'cena.html' in nomes and 'voltar.webp' in nomes
    (saida / 'fonte.js').write_text(script.replace('const ARQUIVOS = {};', 'const ARQUIVOS = %s;' % json.dumps(nomes)), encoding='utf-8')
    (saida / 'app.html').write_text(PAGINA, encoding='utf-8')


def imagens(web, saida):
    if saida.exists():
        shutil.rmtree(saida)
    saida.mkdir(parents=True)
    for nome in ('room', 'box', 'puppy', 'farm', 'logo', 'track', 'fill'):
        shutil.copyfile(web / 'loading' / (nome + '.webp'), saida / (nome + '.webp'))


def projeto(arquivo):
    """As pastas entram nos recursos do app ao lado do pacote do jogo."""
    linhas, trocas = [], [0, 0, 0, 0]
    for linha in arquivo.read_text(encoding='utf-8').split('\n'):
        linhas.append(linha)
        if '.pck' not in linha:
            continue
        recuo = linha[:len(linha) - len(linha.lstrip())]
        if 'isa = PBXBuildFile' in linha:
            tipo, novo = 0, '{copia} /* {pasta} in Resources */ = {{isa = PBXBuildFile; fileRef = {ficha} /* {pasta} */; }};'
        elif 'isa = PBXFileReference' in linha:
            tipo, novo = 1, '{ficha} /* {pasta} */ = {{isa = PBXFileReference; lastKnownFileType = folder; path = {pasta}; sourceTree = "<group>"; }};'
        elif linha.rstrip().endswith('in Resources */,'):
            tipo, novo = 2, '{copia} /* {pasta} in Resources */,'
        elif linha.rstrip().endswith('*/,'):
            tipo, novo = 3, '{ficha} /* {pasta} */,'
        else:
            continue
        trocas[tipo] += 1
        linhas += [recuo + novo.format(pasta=pasta, ficha=ficha, copia=copia) for pasta, (ficha, copia) in PASTAS.items()]
    assert trocas == [1, 1, 1, 1], 'o projeto do Xcode mudou: %s' % trocas
    arquivo.write_text('\n'.join(linhas), encoding='utf-8')


if __name__ == '__main__':
    saida = Path(sys.argv[1])
    web = Path(__file__).resolve().parents[2] / 'game' / 'web'
    pagina(web, saida / 'fonte')
    imagens(web, saida / 'loading')
    projeto(saida / 'TiroAdventure.xcodeproj' / 'project.pbxproj')
