"""Instala a tela anterior ao motor e inclui suas artes no cache offline do PWA."""
import json
from pathlib import Path
import shutil
import sys
import hashlib
from web_memory import patch_engine

# Arte fora do principal: packs/*.pck (minijogos) e art/** (fotos do álbum e a fonte de perto). Cada uma tem o seu cache, fora do
# prefixo do Godot (a versão nova não o apaga). O nome tem o hash do conteúdo, então o que está no cache vale para
# sempre; na ativação sai só o que este canal não usa mais (prod e /dev/ dividem a origem: cada um mexe apenas no
# próprio caminho).
CACHE_WORKER = '''
// Tiro art __KIND__
{
const PACK_CACHE = 'tiro-__KIND__-v1';
const PACK_BASE = new URL('__DIR__/', self.registration.scope).href;
const PACK_FILES = __FILES__.map((f) => new URL(f, self.registration.scope).href);

self.addEventListener('activate', (event) => {
	event.waitUntil(caches.open(PACK_CACHE).then(async (cache) => {
		const keys = await cache.keys();
		await Promise.all(keys.filter((k) => k.url.startsWith(PACK_BASE) && !PACK_FILES.includes(k.url)).map((k) => cache.delete(k)));
	}));
});

self.addEventListener('fetch', (event) => {
	const request = event.request;
	// O prefetch (packs.js) guarda por conta própria: passa direto para não gravar duas vezes.
	if (request.method !== 'GET' || !request.url.startsWith(PACK_BASE) || request.headers.get('X-Tiro-Prefetch')) return;
	event.respondWith((async () => {
		const cache = await caches.open(PACK_CACHE);
		const cached = await cache.match(request.url, { ignoreVary: true });
		if (cached) return cached;
		const response = await fetch(request);
		if (response.ok) event.waitUntil(cache.put(request.url, response.clone()).catch(() => null));
		return response;
	})());
});
}
'''


def fountain(source, output):
    """A fonte da Praça de perto (game/web/fonte): arquivos com o hash no nome, em art/fonte, e a lista dentro do fonte.js."""
    folder = output / 'art' / 'fonte'
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True)
    names = {}

    def put(path, text=None):
        data = path.read_bytes() if text is None else text.encode('utf-8')
        name = '%s.%s%s' % (path.stem, hashlib.sha256(data).hexdigest()[:8], path.suffix)
        (folder / name).write_bytes(data)
        names[path.name] = 'art/fonte/' + name

    # Primeiro os desenhos, depois quem os cita: o hash de cada um muda junto com o que ele usa.
    for path in sorted((source / 'fonte').glob('*.webp')):
        put(path)
    put(source / 'fonte' / 'cena.js')
    for path in [source / 'fonte' / 'dados.js', source / 'fonte' / 'cena.html']:
        text = path.read_text(encoding='utf-8')
        for name, target in names.items():
            text = text.replace('"%s"' % name, '"%s"' % target)
        put(path, text)
    script = (source / 'fonte.js').read_text(encoding='utf-8')
    if 'const ARQUIVOS = {};' not in script:
        raise RuntimeError('fonte.js mudou; revisar a lista de arquivos da fonte.')
    (output / 'fonte.js').write_text(script.replace('const ARQUIVOS = {};', 'const ARQUIVOS = %s;' % json.dumps(names)), encoding='utf-8')


def package(output):
    source = Path(__file__).resolve().parents[1] / 'game' / 'web'
    output = Path(output)
    patch_engine(output / 'index.js')
    # A recovery link with a fresh HTML query must also bypass an older SW's
    # cached engine. Cache the exact versioned URL for subsequent offline starts.
    engine_url = 'index.js?loader=' + hashlib.sha256((output / 'index.js').read_bytes()).hexdigest()[:12]
    html = output / 'index.html'
    html_text = html.read_text(encoding='utf-8')
    if '<script src="index.js"' in html_text:
        html.write_text(html_text.replace('<script src="index.js"', '<script src="' + engine_url + '"'), encoding='utf-8')
    # O PwaUpdater compara este arquivo com a versão que está rodando (fora do cache do SW).
    shutil.copy2(source.parent / 'data' / 'version.json', output / 'version.json')
    shutil.copytree(source / 'loading', output / 'loading', dirs_exist_ok=True)
    shutil.copy2(source / 'loading.js', output / 'loading.js')
    shutil.copy2(source / 'packs.js', output / 'packs.js')
    fountain(source, output)
    worker = output / 'index.service.worker.js'
    text = worker.read_text(encoding='utf-8')
    text = text.replace('"index.js"', json.dumps(engine_url))
    marker = '// Tiro loading assets\n'
    if marker not in text:
        files = ['loading.js', 'packs.js', 'fonte.js'] + ['loading/' + p.name for p in sorted((source / 'loading').glob('*.webp'))]
        hook = 'const FULL_CACHE = CACHED_FILES.concat(CACHEABLE_FILES);'
        if hook not in text:
            raise RuntimeError('Template de service worker mudou; revisar integração do loading.')
        text = text.replace(hook, marker + 'CACHED_FILES.push(...' + json.dumps(files) + ');\n' + hook)
    for kind, folder, pattern, tool in [('packs', 'packs', '*.pck', 'build_packs.py'),
                                        ('art', 'art', '*.*', 'build_album_art.py')]:
        if '// Tiro art %s\n' % kind in text:
            continue
        found = sorted(p.relative_to(output).as_posix() for p in (output / folder).rglob(pattern))
        if not found:
            raise RuntimeError('Sem arquivos em %s; rode tools/%s antes do export.' % (output / folder, tool))
        text += CACHE_WORKER.replace('__KIND__', kind).replace('__DIR__', folder).replace('__FILES__', json.dumps(found))
    worker.write_text(text, encoding='utf-8')

if __name__ == '__main__':
    package(sys.argv[1])
