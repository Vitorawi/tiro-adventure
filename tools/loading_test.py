"""Teste do HTML de abertura em Chrome: fases, progresso, falhas, lugar das peças, saída e partida real.

Requer playwright e um export em build/web. Não altera o build: monta uma cópia temporária com o HTML,
o JS e as artes de game/web por cima, sobe um servidor local e usa perfis descartáveis.
Uso: py -X utf8 tools/loading_test.py [--sem-jogo]   (pula a partida com o motor real)
"""
import functools
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import json
import re
import shutil
import sys
import tempfile
import threading
from web_memory import PACK_READER
from playwright.sync_api import sync_playwright

root = Path(__file__).resolve().parents[1]
shots = root / 'build/screenshots/loading'
shots.mkdir(parents=True, exist_ok=True)
FILES = ['loading/' + p.name for p in sorted((root / 'game/web/loading').glob('*.webp'))]


def stage(target):
    """Cópia do export com o carregamento atual de game/web."""
    built = root / 'build/web'
    shutil.copytree(built, target, dirs_exist_ok=True)
    html = (built / 'index.html').read_text(encoding='utf-8')
    values = {
        '$GODOT_PROJECT_NAME': re.search(r'<title>(.*?)</title>', html).group(1),
        '$GODOT_HEAD_INCLUDE': '',
        '$GODOT_URL': re.search(r'<script src="(index\.js[^"]*)"', html).group(1),
        '$GODOT_CONFIG': re.search(r'const GODOT_CONFIG = (.*?);\n', html).group(1),
        '$GODOT_THREADS_ENABLED': re.search(r'const GODOT_THREADS_ENABLED = (.*?);\n', html).group(1),
    }
    html = (root / 'game/web/shell.html').read_text(encoding='utf-8')
    for name, value in values.items():
        html = html.replace(name, value)
    shutil.copytree(root / 'game/web/loading', target / 'loading', dirs_exist_ok=True, ignore=shutil.ignore_patterns('*.import'))
    for name in ['loading.js', 'packs.js', 'fonte.js']:
        shutil.copy2(root / 'game/web' / name, target / name)
    (target / 'index.html').write_text(html, encoding='utf-8')
    worker = target / 'index.service.worker.js'
    text, count = re.subn(r'// Tiro loading assets\nCACHED_FILES\.push\(\.\.\..*?\);\n',
                          lambda m: '// Tiro loading assets\nCACHED_FILES.push(...%s);\n' % json.dumps(['loading.js', 'packs.js', 'fonte.js'] + FILES),
                          worker.read_text(encoding='utf-8'))
    assert count == 1, 'Service worker sem a lista do carregamento'
    worker.write_text(text, encoding='utf-8')
    (target / 'dev').mkdir(exist_ok=True)
    if not (target / 'dev/index.pck').exists():
        for name in ['index.html', 'loading.js', 'packs.js', 'fonte.js']:
            shutil.copy2(target / name, target / 'dev' / name)
        shutil.copytree(target / 'loading', target / 'dev/loading', dirs_exist_ok=True)


def expected(width, height):
    """As contas do jogo: PetBackdrop.scene_rect, PetScreen.paws_y e a caixa da chegada."""
    u = min(width / 360, height / 780)
    w, h = width / u, height / u
    extra = max(0, int(w * 311 / 1080 + .5) - 104)
    factor = max(w / 900, h / 1613)
    room = ((w - 900 * factor) / 2 * u, (h - 1613 * factor) / 2 * u, 900 * factor * u, 1613 * factor * u)
    paws = h - 182 - extra
    box = ((w / 2 - 161.5) * u, (paws - 10 - 317.4) * u, 323 * u, 328 * u)
    return room, box


def rect(page, selector):
    r = page.locator(selector).bounding_box()
    return r['x'], r['y'], r['width'], r['height']


def close(got, want, what):
    assert all(abs(x - y) <= 2 for x, y in zip(got, want)), '%s: %s, esperado %s' % (what, got, want)


def loaded(page):
    page.wait_for_function('[...document.images].filter(i => i.getAttribute("src")).every(i => i.complete && i.naturalWidth > 0)')


def frames(page, name, times):
    """Chama ready() e fotografa a saída parada em cada instante (ms depois de ready)."""
    page.evaluate("""() => {
        const later = window.setTimeout;
        window.setTimeout = () => 0; // segura a camada: o teste manda no relógio
        TiroLoading.ready();
        window.setTimeout = later;
        const animations = document.getAnimations();
        animations.forEach(a => a.pause());
    }""")
    for ms in times:
        page.evaluate("""(ms) => {
            document.getAnimations().forEach(a => { a.pause(); a.currentTime = ms; });
            const overlay = document.getElementById('loading');
            if (overlay.classList.contains('home')) overlay.classList.toggle('finished', ms >= 520);
        }""", ms)
        page.screenshot(path=str(shots / ('%s_%03d.png' % (name, ms))))


temporary = tempfile.TemporaryDirectory()
site = Path(temporary.name)
stage(site)


class QuietHandler(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

server = ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(QuietHandler, directory=str(site)))
threading.Thread(target=server.serve_forever, daemon=True).start()
url = 'http://127.0.0.1:%d/' % server.server_port
stub = '''window.Engine = class {
 static getMissingFeatures() {return []}
 startGame(options) {window.testProgress = options.onProgress; return new Promise(()=>{});}
};'''
try:
    with sync_playwright() as p:
        browser = p.chromium.launch(executable_path='C:/Program Files/Google/Chrome/Application/chrome.exe', headless=True)
        unit = browser.new_page()
        unit.add_script_tag(content=PACK_READER)
        result = unit.evaluate('''async () => {
            async function read(chunks, size) {
                const status = {loaded: 0, done: false};
                const response = new Response(new ReadableStream({start(c) {
                    for (const chunk of chunks) c.enqueue(new Uint8Array(chunk));
                    c.close();
                }}));
                const buffer = await tiroReadPack(response, status, size);
                return {bytes: [...new Uint8Array(buffer)], ...status};
            }
            const valid = await read([[1,2], [3], [4,5]], 5);
            let short = false, long = false;
            try {await read([[1]], 2);} catch(e) {short = /Incomplete/.test(e.message);}
            try {await read([[1,2]], 1);} catch(e) {long = /size mismatch/.test(e.message);}
            return {valid, short, long};
        }''')
        assert result == {'valid': {'bytes': [1,2,3,4,5], 'loaded': 5, 'done': True}, 'short': True, 'long': True}, result
        unit.close()
        print('PACK STREAM: chunks, progresso e tamanhos inválidos PASS', flush=True)
        context = browser.new_context(viewport={'width': 360, 'height': 780}, service_workers='block')
        context.route('**/index.js*', lambda route: route.fulfill(body=stub, content_type='application/javascript'))
        page = context.new_page()
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))
        page.goto(url)
        for phase, art in [('newborn', 'room'), ('arrived', 'puppy'), ('puppy', 'puppy'), ('teething', 'farm'), ('explorer', 'farm'), ('young', 'farm'), ('adult', 'farm'), ('invalid', 'room')]:
            page.evaluate('(phase) => TiroLoading.remember(phase)', phase)
            page.reload()
            loaded(page)
            assert page.locator('#loading-scene').get_attribute('src') == 'loading/' + art + '.webp', phase
            assert page.locator('#loading-box').is_visible() == (art == 'room'), phase
        for width, height in [(360, 780), (390, 844), (412, 915), (768, 1024)]:
            page.set_viewport_size({'width': width, 'height': height})
            for phase in ['newborn', 'puppy', 'teething']:
                page.evaluate('(phase) => TiroLoading.remember(phase)', phase)
                page.emulate_media(reduced_motion='reduce')  # caixa parada para medir
                page.reload()
                loaded(page)
                page.evaluate('testProgress(50, 100)')
                assert page.locator('#loading-meter').get_attribute('aria-valuenow') == '50'
                assert page.locator('#loading-fill').evaluate('(e) => e.style.clipPath') == 'inset(0px 50% 0px 0px)'
                logo = rect(page, '#loading-logo')
                bar = rect(page, '#loading-meter')
                assert logo[1] + logo[3] < height * .25, logo
                assert bar[1] > height * .85, bar
                if phase == 'newborn':
                    room, box = expected(width, height)
                    close(rect(page, '#loading-scene'), room, 'quarto %dx%d' % (width, height))
                    close(rect(page, '#loading-box'), box, 'caixa %dx%d' % (width, height))
                    assert logo[1] + logo[3] < box[1], 'logo em cima da caixa'
                    assert bar[1] > box[1] + box[3], 'barra em cima da caixa'
                page.screenshot(path=str(shots / ('%s_%d.png' % (phase, width))))
        page.set_viewport_size({'width': 390, 'height': 844})
        assert page.locator('#loading-box').evaluate('(e) => getComputedStyle(e).animationName') == 'none'
        # reduced motion: a camada sai na hora
        page.evaluate('TiroLoading.ready()')
        page.wait_for_selector('#loading', state='detached', timeout=150)
        page.emulate_media(reduced_motion='no-preference')
        page.evaluate('TiroLoading.remember("newborn")')
        page.reload()
        loaded(page)
        assert page.locator('#loading-box').evaluate('(e) => getComputedStyle(e).animationName') == 'tiro-box'
        # tempo da saída: o toque passa na hora e a camada some
        for phase, total in [('newborn', 740), ('puppy', 1180), ('adult', 1180)]:
            page.evaluate('(phase) => TiroLoading.remember(phase)', phase)
            page.reload()
            loaded(page)
            # Tudo num script só: o relógio não conta o vai e vem entre o teste e o navegador.
            touch, took = page.evaluate("""() => new Promise(done => { const t = performance.now(); let touch;
                new MutationObserver((_, o) => { if (!document.getElementById('loading')) { o.disconnect(); done([touch, performance.now() - t]); } })
                    .observe(document.body, {childList: true});
                TiroLoading.ready();
                touch = getComputedStyle(document.getElementById('loading')).pointerEvents; })""")
            assert touch == 'none', phase
            assert total - 250 < took < total + 250, (phase, took)
        for phase, name, times in [('newborn', 'saida', [0, 150, 300, 600]), ('puppy', 'volta', [0, 300, 600, 850, 1000]), ('teething', 'volta_farm', [600, 910])]:
            page.evaluate('(phase) => TiroLoading.remember(phase)', phase)
            page.reload()
            loaded(page)
            page.evaluate('testProgress(100, 100)')
            frames(page, name, times)
        page.evaluate('TiroLoading.remember("newborn")')
        page.reload()
        loaded(page)
        page.evaluate('testProgress(100, 100)')
        assert page.locator('#loading').is_visible(), 'Download completo espera primeiro frame'
        assert 'Preparando' in page.locator('#loading-label').inner_text()
        page.screenshot(path=str(shots / 'preparando.png'))
        page.evaluate('TiroLoading.ready()')
        page.wait_for_selector('#loading', state='detached')
        page.goto(url + 'dev/')
        assert page.locator('#loading').get_attribute('data-phase') == 'newborn', 'Dev isolada da publicada'
        page.evaluate('TiroLoading.fail("falha simulada")')
        assert page.locator('#loading-retry').is_visible()
        assert not page.locator('#loading-meter').is_visible()
        page.screenshot(path=str(shots / 'erro.png'))
        page.reload()
        page.evaluate('Object.defineProperty(window, "localStorage", {get() {throw new Error("bloqueado")}})')
        page.add_script_tag(url=url + 'loading.js')
        assert page.locator('#loading').get_attribute('data-phase') == 'newborn'
        page.evaluate('TiroLoading.remember("adult")')
        assert not errors, errors
        context.close()
        print('LOADING HTML: fases, canais, lugares, saída, progresso, falhas e capturas PASS', flush=True)
        if '--sem-jogo' in sys.argv:
            browser.close()
            sys.exit(0)
        real = browser.new_context(viewport={'width': 390, 'height': 844})
        game = real.new_page()
        real_errors = []
        game.on('pageerror', lambda e: real_errors.append(str(e)))
        channel = 'dev/' if (root / 'build/web/dev/index.pck').exists() else ''
        game.goto(url + channel, wait_until='domcontentloaded')
        game.wait_for_selector('#loading', state='detached', timeout=120000)
        assert game.locator('canvas').is_visible()
        assert game.evaluate('k => localStorage.getItem(k)', 'tiro:loading:v1:/' + channel) == 'newborn'
        game.screenshot(path=str(shots / 'game_ready.png'))
        memory = game.evaluate('performance.memory.usedJSHeapSize')
        print('LOADING MEMORY: %.1f MB JS heap at first frame' % (memory / 1_000_000), flush=True)
        assert memory < 600_000_000, 'Pack duplicado na memória: %d bytes' % memory
        assert not real_errors, real_errors
        print('LOADING WEB: motor real, primeiro frame e dica de fase PASS', flush=True)
        game.evaluate('navigator.serviceWorker.ready')
        # O SW padrão do Godot só controla a próxima navegação (não usa clients.claim).
        game.reload(wait_until='domcontentloaded')
        game.wait_for_selector('#loading', state='detached', timeout=120000)
        game.wait_for_function('navigator.serviceWorker.controller !== null', timeout=60000)
        assert game.evaluate('''async () => {
            const src = document.querySelector('script[src*="index.js"]').src;
            return src.includes('?loader=') && !!(await caches.match(src));
        }'''), 'Motor com hash ausente do cache offline'
        # O motor e o pacote entram no cache depois de baixados (são grandes): espera gravar antes de cortar a rede.
        for name in ['index.wasm', 'index.pck'] + FILES:
            game.wait_for_function('async (f) => !!(await caches.match(new URL(f, location.href)))', arg=name, timeout=60000)
        real.new_cdp_session(game).send('Network.setCacheDisabled', {'cacheDisabled': True})
        real.set_offline(True)
        # Sem rede abre como o app instalado (start_url do manifesto): o SW do Godot não guarda a pasta "/".
        game.goto(url + channel + 'index.html', wait_until='domcontentloaded')
        game.wait_for_selector('#loading', state='detached', timeout=120000)
        assert not real_errors, real_errors
        print('LOADING OFFLINE: reload completo com artes e motor em cache PASS', flush=True)
        browser.close()
finally:
    server.shutdown()
    temporary.cleanup()
