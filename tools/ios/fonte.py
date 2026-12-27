"""Põe a página da fonte de perto (game/web/fonte) dentro do projeto do Xcode, numa pasta `fonte` do app.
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
FICHA = 'F0A7E0000000000000000001'  # números próprios, que não existem no modelo do Godot
COPIA = 'F0A7E0000000000000000002'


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


def projeto(arquivo):
    """A pasta entra nos recursos do app ao lado do pacote do jogo."""
    linhas, trocas = [], [0, 0, 0, 0]
    for linha in arquivo.read_text(encoding='utf-8').split('\n'):
        linhas.append(linha)
        if '.pck' not in linha:
            continue
        recuo = linha[:len(linha) - len(linha.lstrip())]
        if 'isa = PBXBuildFile' in linha:
            linhas.append(recuo + COPIA + ' /* fonte in Resources */ = {isa = PBXBuildFile; fileRef = ' + FICHA + ' /* fonte */; };')
            trocas[0] += 1
        elif 'isa = PBXFileReference' in linha:
            linhas.append(recuo + FICHA + ' /* fonte */ = {isa = PBXFileReference; lastKnownFileType = folder; path = fonte; sourceTree = "<group>"; };')
            trocas[1] += 1
        elif linha.rstrip().endswith('in Resources */,'):
            linhas.append(recuo + COPIA + ' /* fonte in Resources */,')
            trocas[2] += 1
        elif linha.rstrip().endswith('*/,'):
            linhas.append(recuo + FICHA + ' /* fonte */,')
            trocas[3] += 1
    assert trocas == [1, 1, 1, 1], 'o projeto do Xcode mudou: %s' % trocas
    arquivo.write_text('\n'.join(linhas), encoding='utf-8')


if __name__ == '__main__':
    saida = Path(sys.argv[1])
    pagina(Path(__file__).resolve().parents[2] / 'game' / 'web', saida / 'fonte')
    projeto(saida / 'TiroAdventure.xcodeproj' / 'project.pbxproj')
