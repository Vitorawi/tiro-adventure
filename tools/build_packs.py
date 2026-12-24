"""Pacotes de arte sob demanda (data/packs.json): grava os .pck, põe o hash no nome e preenche data/pack_files.json.

  py -X utf8 -I tools/build_packs.py build/web [build/web/dev ...]   # uma construção, copiada para cada saída
  py -X utf8 -I tools/build_packs.py --sync-filter                   # só acerta o exclude_filter do export

Ordem obrigatória: import -> este script -> export do principal (o principal leva o pack_files.json dentro dele,
então principal e pacotes nunca se desencontram). O export local restaura o pack_files.json para {} no fim; o
Godot vem de GODOT_BIN (ou do caminho padrão no Windows).
"""
from fnmatch import fnmatchcase
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / 'game'
DEFS = GAME / 'data' / 'packs.json'
FILES = GAME / 'data' / 'pack_files.json'
PRESETS = GAME / 'export_presets.cfg'
IMAGES = ('.png', '.webp')


def load_defs():
    return json.loads(DEFS.read_text(encoding='utf-8'))['packs']


def relative(path):
    return path.removeprefix('res://')


def excludes(folder, keep):
    """Globs que tiram `folder` do principal sem tirar os arquivos de `keep` (o filtro do Godot não tem exceção)."""
    folder = relative(folder)
    names = sorted(p.relative_to(GAME / folder).as_posix() for p in (GAME / folder).rglob('*') if p.suffix in IMAGES)
    kept = [n for n in names if any(fnmatchcase(folder + '/' + n, relative(k)) for k in keep)]
    result = []

    def walk(prefix):
        under = [n for n in names if n.startswith(prefix)]
        if not any(n.startswith(prefix) for n in kept):
            result.append(folder + '/' + prefix + '*')
            return
        if prefix in under and prefix not in kept:
            result.append(folder + '/' + prefix)
        for char in sorted({n[len(prefix)] for n in under if len(n) > len(prefix)}):
            if any(not n.startswith(prefix + char) or n not in kept for n in under if n.startswith(prefix + char)):
                walk(prefix + char)

    walk('')
    return result


def sync_filter():
    """Reescreve a parte dos pacotes no exclude_filter; as outras exclusões ficam como estão."""
    text = PRESETS.read_text(encoding='utf-8')
    match = re.search(r'^exclude_filter="([^"]*)"', text, re.M)
    if not match:
        raise RuntimeError('exclude_filter não encontrado em ' + str(PRESETS))
    defs = load_defs()
    folders = [relative(f) + '/' for d in defs.values() for f in d['folders']]
    entries = [e.strip() for e in match.group(1).split(',') if e.strip()]
    entries = [e for e in entries if not any(e.startswith(f) for f in folders)]
    for definition in defs.values():
        for folder in definition['folders']:
            entries += excludes(folder, definition.get('keep', []))
    line = 'exclude_filter="' + ', '.join(entries) + '"'
    if line != match.group(0):
        PRESETS.write_text(text[:match.start()] + line + text[match.end():], encoding='utf-8', newline='\n')
        print('build_packs: exclude_filter atualizado')


def godot():
    found = os.environ.get('GODOT_BIN') or os.path.join(
        os.environ.get('USERPROFILE', ''), 'Downloads', 'Godot_v4.7.2-stable_win64.exe', 'Godot_v4.7.2-stable_win64_console.exe')
    if not Path(found).is_file():
        raise RuntimeError('Godot não encontrado; defina GODOT_BIN')
    return found


def build(outputs):
    sync_filter()
    FILES.write_text('{}\n', encoding='utf-8', newline='\n')
    with tempfile.TemporaryDirectory(prefix='tiro-packs-') as temp:
        subprocess.run([godot(), '--headless', '--path', str(GAME), '-s', '../tools/make_packs.gd', '--', '--out=' + temp], check=True)
        built = {}
        for name in load_defs():
            data = (Path(temp) / (name + '.pck')).read_bytes()
            built[name] = ('%s.%s.pck' % (name, hashlib.sha256(data).hexdigest()[:8]), data)
    for output in outputs:
        folder = Path(output) / 'packs'
        shutil.rmtree(folder, ignore_errors=True)
        folder.mkdir(parents=True)
        for file, data in built.values():
            (folder / file).write_bytes(data)
    manifest = {name: {'file': 'packs/' + file, 'bytes': len(data)} for name, (file, data) in built.items()}
    FILES.write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8', newline='\n')
    for name, (file, data) in built.items():
        print('build_packs: %s = %s (%d bytes)' % (name, file, len(data)))


if __name__ == '__main__':
    args = sys.argv[1:]
    if args == ['--sync-filter']:
        sync_filter()
    elif args and not any(a.startswith('-') for a in args):
        build(args)
    else:
        sys.exit(__doc__)
