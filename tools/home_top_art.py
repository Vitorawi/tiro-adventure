"""Peças do topo novo da home (balão da faixa, disco do retrato, máscara da cor de quem fala).
São as mesmas sombras e degradês do protótipo (CSS), fotografados no Chrome em 3x com fundo transparente.
Uso: py -X utf8 -I tools/home_top_art.py   (precisa de playwright + Chrome); depois `--import` no Godot.
"""
from pathlib import Path
from playwright.sync_api import sync_playwright

OUT = Path(__file__).resolve().parent.parent / "game/assets/sprites/ui/home"
CHROME = "C:/Program Files/Google/Chrome/Application/chrome.exe"
SCALE = 3
items = {}  # nome: (largura, altura, margem, html)


def box(name, width, height, style, pad=0, inner=""):
    items[name] = (width, height, pad,
                   f'<div style="position:absolute;left:{pad}px;top:{pad}px;width:{width}px;height:{height}px;{style}">{inner}</div>')


def panel(border, top, bottom, lip):
    return (f"border:3px solid {border};border-radius:21px;background:linear-gradient({top},{bottom});"
            f"box-shadow:inset 0 2px 0 #fff,inset 0 -5px 0 {lip},0 4px 7px rgba(70,28,4,.34)")


def circle(size, inner_fill, border):
    return (f"border-radius:50%;border:{border}px solid #5a2c12;background:{inner_fill};"
            "box-shadow:0 2px 3px rgba(70,28,4,.35)")


# Balão da faixa (esticado em nove partes): normal, erro (avermelhado) e conquista (dourado).
box("strip", 120, 58, panel("#6a3214", "#fffdf6", "#ffeed2", "#f4dbae"), 12)
box("strip_bad", 120, 58, panel("#a3362a", "#fff1ec", "#ffd6cc", "#f5b9ab"), 12)
box("strip_gold", 120, 58, panel("#8f5608", "#fff7d2", "#ffdc74", "#f2bd43"), 12)
# Retrato: base escura com o miolo creme e o fundo redondo onde fica a cabeça.
box("face", 62, 62, "", 6,
    '<div style="width:62px;height:62px;filter:drop-shadow(0 2px 2px rgba(70,28,4,.35))">'
    '<svg viewBox="0 0 62 62" style="width:62px;height:62px;display:block">'
    '<circle cx="31" cy="31" r="30.4" fill="#5a2c12"/><circle cx="31" cy="31" r="23.6" fill="#fff3dc"/></svg></div>')
box("face_in", 46, 46, "border-radius:50%;background:radial-gradient(circle at 50% 30%,#fff2d6,#f2c48f)")
# Cor atrás de quem fala: só o recorte (a cor vem de `npcs.json`, pintada por `home_tint.gdshader`).
box("tint", 93, 52, "border-radius:17px 46px 46px 17px/17px 26px 26px 17px;background:#fff")
# Quem não tem busto (o Guia) aparece num disco.
box("disc", 68, 68, circle(68, "linear-gradient(#fff2d6,#f2c48f)", 3), 6)

with sync_playwright() as p:
    browser = p.chromium.launch(executable_path=CHROME, headless=True)
    page = browser.new_page(viewport={"width": 420, "height": 200}, device_scale_factor=SCALE)
    for name, (width, height, pad, html) in items.items():
        page.set_content(f"<!doctype html><style>*{{margin:0;padding:0;box-sizing:border-box}}</style><body>{html}</body>")
        page.screenshot(path=str(OUT / f"home_nova_{name}.png"), omit_background=True,
                        clip={"x": 0, "y": 0, "width": width + 2 * pad, "height": height + 2 * pad})
    browser.close()
print(len(items), "peças")
