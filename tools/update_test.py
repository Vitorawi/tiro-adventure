"""Aviso "Nova versão!" de ponta a ponta no Chrome, com a build de build/web.

Finge publicações trocando só a resposta do version.json. Confere: sem versão nova não há botão;
voltar para o app acha a nova na hora (mesmo com a rede falhando na primeira tentativa); tocar
recarrega; e uma SEGUNDA versão, sem fechar o app, também avisa. Requer playwright e Pillow.
"""
import functools
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import io
import json
from pathlib import Path
import threading
import time
from PIL import Image
from playwright.sync_api import sync_playwright

root = Path(__file__).resolve().parents[1]
shots = root / 'build/screenshots/update'
shots.mkdir(parents=True, exist_ok=True)
real = (root / 'build/web/version.json').read_text(encoding='utf-8')
state = {'text': real, 'fail': 0, 'asked': 0}


class Handler(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        if self.path.split('?')[0] != '/version.json':
            return super().do_GET()
        state['asked'] += 1
        ok = state['fail'] <= 0
        state['fail'] -= 1
        body = state['text'].encode() if ok else b''
        self.send_response(200 if ok else 503)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)


def publish(version, fail=0):
    state.update(text=json.dumps({'version': version, 'date': '01/01 00:00'}), fail=fail)


def banner(page, name=None):
    """O botão amarelo está à vista? (cor do StyleBoxFlat_update na borda esquerda, sem texto)"""
    data = page.screenshot(path=str(shots / (name + '.png')) if name else None)
    pixel = Image.open(io.BytesIO(data)).convert('RGB').getpixel((40, 198))
    return all(abs(a - b) < 12 for a, b in zip(pixel, (246, 184, 94)))


def wait(page, test, seconds, message):
    end = time.time() + seconds
    while time.time() < end:
        if test():
            return
        page.wait_for_timeout(300)
    page.screenshot(path=str(shots / 'falha.png'))
    raise AssertionError(message)


def loaded(page):
    page.wait_for_function('!document.getElementById("loading") || document.getElementById("loading").classList.contains("finished")', timeout=90000)
    page.wait_for_timeout(6000)


def arrive(page):
    """Passa da chegada do Tiro, que cobre o botão num save novo: caixinha, carinho e Tiro."""
    page.mouse.click(180, 520)
    page.wait_for_timeout(2500)
    page.mouse.move(120, 440)
    page.mouse.down()
    for turn in range(12):
        page.mouse.move(240 if turn % 2 == 0 else 120, 440 + turn % 3 * 8, steps=8)
    page.mouse.up()
    page.wait_for_timeout(2500)
    page.mouse.click(180, 520)
    page.wait_for_timeout(4000)
    skip_lesson(page)


def skip_lesson(page):
    """"Pular" das duas lições do começo: o véu delas escurece o botão."""
    for y in (370, 293):
        page.mouse.click(308, y)
        page.wait_for_timeout(1500)


def come_back(page):
    page.evaluate("document.dispatchEvent(new Event('visibilitychange'))")


class Server(ThreadingHTTPServer):
    def handle_error(self, request, client_address):
        pass  # recarregar a página corta downloads no meio: esperado


server = Server(('127.0.0.1', 0), functools.partial(Handler, directory=str(root / 'build/web')))
threading.Thread(target=server.serve_forever, daemon=True).start()
try:
    with sync_playwright() as p:
        browser = p.chromium.launch(executable_path='C:/Program Files/Google/Chrome/Application/chrome.exe', headless=True)
        page = browser.new_context(viewport={'width': 360, 'height': 780}).new_page()
        page.goto('http://127.0.0.1:%d/' % server.server_port)
        loaded(page)
        arrive(page)
        assert state['asked'] >= 1, 'não perguntou ao abrir'
        assert not banner(page, '1_sem_novidade'), 'botão sem versão nova'
        asked = state['asked']
        come_back(page)
        wait(page, lambda: state['asked'] > asked, 5, 'voltar para o app não perguntou')
        page.wait_for_timeout(1500)
        assert not banner(page), 'avisou sem versão nova'
        for turn in (1, 2):
            publish('nova%d' % turn, fail=1)
            page.wait_for_timeout(5500)
            come_back(page)
            wait(page, lambda: banner(page), 12, 'versão nova %d não avisou' % turn)
            banner(page, '2_aviso_%d' % turn)
            print('AVISO %d: apareceu ao voltar, depois de uma falha de rede' % turn, flush=True)
            state['text'] = real  # o site passa a ter a mesma versão que a página recarregada
            with page.expect_navigation(timeout=90000):
                page.mouse.click(180, 198)
                page.wait_for_timeout(600)
                banner(page, '3_baixando_%d' % turn)
            loaded(page)
            skip_lesson(page)
            assert not banner(page, '4_atualizado_%d' % turn), 'aviso continuou depois de atualizar'
            print('TOQUE %d: recarregou e o aviso sumiu' % turn, flush=True)
        browser.close()
    print('UPDATE_TEST: PASS')
finally:
    server.shutdown()
