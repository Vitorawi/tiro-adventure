"""Fotos do álbum fora do index.pck: extrai o WebP que o Godot já gerou no import (nível 0 do .ctex, sem recodificar),
grava como art/album/<caminho>.<hash>.webp em cada saída e preenche data/album_files.json.

  py -X utf8 -I tools/build_album_art.py build/web [build/web/dev ...]
  opção --map=<arquivo>: grava o mapa em outro lugar (teste)

Ordem obrigatória: import -> este script -> export do principal (o principal leva o album_files.json). O export local
restaura o arquivo para {} no fim. Só entram fotos do catálogo (data/album.json).
"""
import hashlib
import json
from pathlib import Path
import re
import shutil
import struct
import sys

GAME = Path(__file__).resolve().parents[1] / 'game'
ALBUM = 'assets/sprites/ui/album'
KEYS = ('common', 'shiny', 'rare', 'holographic')


def sources():
    """Imagens (relativas a game/) das fotos do catálogo."""
    found = set()
    for photo in json.loads((GAME / 'data' / 'album.json').read_text(encoding='utf-8'))['photos']:
        paths = ['%s/rarities/%s/%s.png' % (ALBUM, photo['id'], key) for key in KEYS]
        paths.append('%s/illustrated/%s.png' % (ALBUM, photo['id']))
        paths.append(photo.get('photo', {}).get('illustration', '').removeprefix('res://'))
        found.update(p for p in paths if p.startswith((ALBUM + '/rarities/', ALBUM + '/illustrated/')) and (GAME / p).is_file())
    return sorted(found)


def webp(source):
    """Primeiro bloco RIFF/WEBP do .ctex (a imagem inteira; os seguintes são os mipmaps)."""
    remap = (GAME / (source + '.import')).read_text(encoding='utf-8')
    match = re.search(r'^path="res://([^"]+\.ctex)"', remap, re.M)
    if not match:
        raise RuntimeError(source + ': sem .ctex no .import')
    data = (GAME / match.group(1)).read_bytes()
    start = data.find(b'RIFF')
    if start < 0 or data[start + 8:start + 12] != b'WEBP':
        raise RuntimeError(source + ': o .ctex não é WebP (rode tools/web_lossy_imports.py e o --import)')
    size = struct.unpack_from('<I', data, start + 4)[0] + 8
    if start + size > len(data):
        raise RuntimeError(source + ': WebP cortado')
    return data[start:start + size]


def build(outputs, map_file):
    files = {}
    blobs = {}
    for source in sources():
        data = webp(source)
        name = 'art/album/%s.%s.webp' % (source[len(ALBUM) + 1:-4], hashlib.sha256(data).hexdigest()[:8])
        files['res://' + source] = name
        blobs[name] = data
    if not files:
        raise RuntimeError('Nenhuma foto encontrada')
    for output in outputs:
        shutil.rmtree(Path(output) / 'art', ignore_errors=True)
        for name, data in blobs.items():
            target = Path(output) / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
    Path(map_file).write_text(json.dumps(files, indent=1) + '\n', encoding='utf-8', newline='\n')
    print('build_album_art: %d imagens, %d bytes' % (len(blobs), sum(map(len, blobs.values()))))


if __name__ == '__main__':
    args = sys.argv[1:]
    maps = [a[6:] for a in args if a.startswith('--map=')]
    outputs = [a for a in args if not a.startswith('--map=')]
    if not outputs or any(a.startswith('-') for a in outputs):
        sys.exit(__doc__)
    build(outputs, maps[0] if maps else GAME / 'data' / 'album_files.json')
