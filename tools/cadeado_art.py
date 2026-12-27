"""O cadeado do jogo, desenhado em vetor: corpo dourado, argola de aço claro e a fechadura em forma de patinha.
Grava em game/assets/sprites/ui/home:
  farm_lock.png  o cadeado inteiro (é o que toda tela usa parado; mesma proporção do antigo)
  lock_body.png  só o corpo   \\  mesma folha dos dois, para a argola subir e girar em `Padlock`
  lock_bow.png   só a argola  /
  lock_glint.png a estrelinha do brilho
  buy_pin.png / buy_pin_go.png  o balãozinho de compra do mapa: papel (com o cadeado por cima) e verde com o +
e copia o inteiro para a caixa de sementes (ui/horta/lock.png). Também limpa o cadeado pintado do espaço trancado da
fila (ui/cook_v2/cv_slot_locked.png): lá ele agora é o `Padlock` por cima.
uso: py -X utf8 tools/cadeado_art.py   (depois: godot --headless --path game --import)"""
import io
import os

from PIL import Image
from playwright.sync_api import sync_playwright

UI = os.path.join(os.path.dirname(__file__), "..", "game", "assets", "sprites", "ui")
VIEW = (72, 6, 368, 473)   # folga justa em volta do desenho
SIZE = (168, 216)          # 6x os 28 px de costume
INK = "#4a1c07"
BODY = ("M96 236 C96 204 116 190 146 188 C210 183 302 183 366 188 C396 190 416 204 416 236 C424 292 424 352 414 404 "
        "C409 432 392 446 364 449 C296 456 216 456 148 449 C120 446 103 432 98 404 C88 352 88 292 96 236 Z")
# A perna direita entra fundo no corpo: é nela que a argola gira quando abre.
BOW = "M164 216 L164 150 C164 88 204 54 256 54 C308 54 348 88 348 150 L348 300"
PAW = ('<ellipse cx="184" cy="314" rx="23" ry="29" transform="rotate(-22 184 314)"/>'
       '<ellipse cx="230" cy="279" rx="24" ry="31" transform="rotate(-7 230 279)"/>'
       '<ellipse cx="282" cy="279" rx="24" ry="31" transform="rotate(7 282 279)"/>'
       '<ellipse cx="328" cy="314" rx="23" ry="29" transform="rotate(22 328 314)"/>'
       '<path d="M256 324 C290 324 322 360 322 390 C322 415 298 421 279 414 C265 410 247 410 233 414 '
       'C214 421 190 415 190 390 C190 360 222 324 256 324Z"/>')
DEFS = f"""<defs>
<linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffec7d"/><stop offset=".45" stop-color="#ffc628"/><stop offset="1" stop-color="#f58f0c"/></linearGradient>
<linearGradient id="steel" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#8fb0c9"/><stop offset=".22" stop-color="#ffffff"/><stop offset=".6" stop-color="#cfe3f2"/><stop offset="1" stop-color="#7f9fb8"/></linearGradient>
<radialGradient id="deep" cx=".5" cy=".3" r=".8"><stop offset="0" stop-color="#7a3410"/><stop offset="1" stop-color="#3a1404"/></radialGradient>
<clipPath id="in"><path d="{BODY}"/></clipPath></defs>"""
BOW_ART = f"""<g fill="none" stroke-linecap="round"><path d="{BOW}" stroke="{INK}" stroke-width="84"/>
<path d="{BOW}" stroke="url(#steel)" stroke-width="50"/>
<path d="M152 200 L152 150 C152 92 188 58 232 48" stroke="#fff" stroke-opacity=".8" stroke-width="11"/></g>"""
BODY_ART = f"""<path d="{BODY}" fill="{INK}" stroke="{INK}" stroke-width="34" stroke-linejoin="round"/>
<path d="{BODY}" fill="url(#gold)"/><g clip-path="url(#in)">
<path d="M80 400 C180 440 330 440 432 396 L432 470 L80 470Z" fill="#b4540a" fill-opacity=".38"/>
<path d="{BODY}" fill="none" stroke="#fff6c4" stroke-opacity=".75" stroke-width="15" transform="translate(0,3)"/>
<path d="M112 262 C112 224 126 210 162 208 L214 206 C176 214 146 232 138 278 C134 300 112 296 112 262Z" fill="#fff" fill-opacity=".85"/>
<ellipse cx="126" cy="320" rx="9" ry="14" fill="#fff" fill-opacity=".8"/></g>
<g fill="#fff3b0" fill-opacity=".9" transform="translate(0,7)">{PAW}</g><g fill="url(#deep)">{PAW}</g>"""


GLINT = """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96" width="288" height="288" style="display:block"><defs>
<radialGradient id="halo"><stop offset="0" stop-color="#fff" stop-opacity=".75"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs>
<circle cx="48" cy="48" r="30" fill="url(#halo)"/>
<path d="M48 2 C50 36 60 46 94 48 C60 50 50 60 48 94 C46 60 36 50 2 48 C36 46 46 36 48 2Z" fill="#fff"/></svg>"""


PIN_PATH = "M84 6 A78 78 0 0 1 116 155 C106 160 98 170 90 184 Q84 193 78 184 C70 170 62 160 52 155 A78 78 0 0 1 84 6Z"


def pin(top: str, low: str, rim: str, shine: float, plus: str = "") -> str:
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 168 198" width="672" height="792" style="display:block"><defs>
<linearGradient id="p" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{low}"/></linearGradient>
<clipPath id="q"><path d="{PIN_PATH}"/></clipPath></defs>
<path d="{PIN_PATH}" fill="{INK}" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/><path d="{PIN_PATH}" fill="url(#p)"/>
<g clip-path="url(#q)"><path d="{PIN_PATH}" fill="none" stroke="{rim}" stroke-width="12"/>
<path d="M30 62 C38 36 62 24 88 25 C64 31 48 44 42 66 C39 76 27 74 30 62Z" fill="#fff" fill-opacity="{shine}"/></g>{plus}</svg>"""


PLUS = """<g stroke-linecap="round" fill="none"><path d="M84 52 V118 M51 85 H117" stroke="#1f5a14" stroke-width="30"/>
<path d="M84 52 V118 M51 85 H117" stroke="#fffbe9" stroke-width="19"/></g>"""
ARROW = PLUS.replace("M84 52 V118 M51 85 H117", "M84 120 V54 M54 82 L84 52 L114 82").replace('<g ', '<g stroke-linejoin="round" ')  # ampliar


def draw(page, art: str) -> Image.Image:
    w, h = SIZE[0] * 4, SIZE[1] * 4
    page.set_content(f'<body style="margin:0;background:transparent"><svg xmlns="http://www.w3.org/2000/svg" viewBox="{" ".join(map(str, VIEW))}" '
                     f'preserveAspectRatio="none" width="{w}" height="{h}" style="display:block">{DEFS}{art}</svg></body>')
    big = Image.open(io.BytesIO(page.locator("svg").screenshot(omit_background=True))).convert("RGBA")
    # Reduz com a cor pesada pela transparência, para a beirada não clarear nem escurecer.
    return big.convert("RGBa").resize(SIZE, Image.LANCZOS).convert("RGBA")


def clean_slot(path: str) -> None:
    """Apaga o cadeado pintado: cada linha do miolo vai da cor de um lado à do outro (o fundo é um degradê liso)."""
    slot = Image.open(path).convert("RGBA")
    left, top, right, bottom = 54, 38, 148, 148
    pixels = slot.load()
    for y in range(top, bottom):
        a = [sum(pixels[left - k, y][c] for k in range(1, 7)) / 6 for c in range(4)]
        b = [sum(pixels[right + k, y][c] for k in range(1, 7)) / 6 for c in range(4)]
        for x in range(left, right):
            t = (x - left) / (right - left)
            pixels[x, y] = tuple(round(a[c] + (b[c] - a[c]) * t) for c in range(4))
    slot.save(path, optimize=True)


if __name__ == "__main__":
    with sync_playwright() as play:
        chrome = play.chromium.launch(channel="chrome", headless=True)
        page = chrome.new_page(viewport={"width": SIZE[0] * 4, "height": SIZE[1] * 4})
        for name, art in (("farm_lock", BOW_ART + BODY_ART), ("lock_bow", BOW_ART), ("lock_body", BODY_ART)):
            image = draw(page, art)
            image.save(os.path.join(UI, "home", name + ".png"), optimize=True)
            if name == "farm_lock":
                image.save(os.path.join(UI, "horta", "lock.png"), optimize=True)
        page.set_content(f'<body style="margin:0;background:transparent">{GLINT}</body>')
        star = Image.open(io.BytesIO(page.locator("svg").screenshot(omit_background=True))).convert("RGBa")
        star.resize((96, 96), Image.LANCZOS).convert("RGBA").save(os.path.join(UI, "home", "lock_glint.png"), optimize=True)
        for name, art in (("buy_pin", pin("#fffdf3", "#ffe9bd", "#ffffff", 0.0)), ("buy_pin_go", pin("#a5e34a", "#3f9f22", "#c9f27c", 0.55, PLUS)),
                          ("buy_pin_up", pin("#a5e34a", "#3f9f22", "#c9f27c", 0.55, ARROW))):
            page.set_content(f'<body style="margin:0;background:transparent">{art}</body>')
            big = Image.open(io.BytesIO(page.locator("svg").screenshot(omit_background=True))).convert("RGBa")
            big.resize((168, 198), Image.LANCZOS).convert("RGBA").save(os.path.join(UI, "home", name + ".png"), optimize=True)
        chrome.close()
    clean_slot(os.path.join(UI, "cook_v2", "cv_slot_locked.png"))  # pode repetir: sem cadeado não muda nada à vista
