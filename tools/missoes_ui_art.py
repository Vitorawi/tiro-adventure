"""Peças de interface da tela de Missões (balão grande, plaquinha do prêmio, selos dos passos, raios).
São os mesmos degradês e sombras do protótipo aprovado (CSS), fotografados no Chrome em 3x com fundo transparente:
o mesmo método de tools/home_top_art.py. Uso: py -X utf8 -I tools/missoes_ui_art.py (playwright + Chrome); depois importar.
"""
from pathlib import Path

from playwright.sync_api import sync_playwright

OUT = Path(__file__).resolve().parent.parent / "game/assets/sprites/ui/missions"
CHROME = "C:/Program Files/Google/Chrome/Application/chrome.exe"
SCALE = 3
items = {}  # nome: (largura, altura, margem, html)


def box(name, width, height, style, pad=0, inner=""):
    items[name] = (width, height, pad,
                   f'<div style="position:absolute;left:{pad}px;top:{pad}px;width:{width}px;height:{height}px;{style}">{inner}</div>')


# O balão sai inteiro (340x182, sempre desse tamanho): nada estica.
box("ui_balloon", 340, 182, "border:3px solid #6a3214;border-radius:30px;background:linear-gradient(#fffdf6,#ffeed2);"
    "box-shadow:inset 0 2px 0 #fff,inset 0 -5px 0 #f4dbae,0 4px 7px rgba(70,28,4,.34)", 12)
box("ui_balloon_gold", 340, 182, "border:3px solid #6a3214;border-radius:30px;background:linear-gradient(#fffdf0,#ffe28c);"
    "box-shadow:inset 0 2px 0 #fff,inset 0 -5px 0 #f2c050,0 0 0 4px rgba(255,216,92,.6),0 5px 10px rgba(70,28,4,.36)", 14)
for name, fill in (("ui_tail", "#fffdf6"), ("ui_tail_gold", "#fffdf0")):
    box(name, 32, 18, "", 0, f'<svg viewBox="0 0 32 18" style="width:32px;height:18px;display:block"><path d="M2 18 16 2 30 18" fill="{fill}" '
        f'stroke="#6a3214" stroke-width="3" stroke-linejoin="round"/><path d="M5 18h22" stroke="{fill}" stroke-width="5"/></svg>')
# Plaquinha dourada do prêmio (cresce só para os lados, em nove partes): grande no balão, pequena na faixa. Nascem
# estreitas: o miolo só pode esticar (encolhido, o mipmap borra a borda e sobra uma tira em cima e embaixo).
box("ui_plate", 42, 38, "border-radius:19px;border:3px solid #6a3214;background:linear-gradient(#ffe98f,#ffbe35);"
    "box-shadow:inset 0 2px 0 rgba(255,255,255,.65),0 3px 5px rgba(70,28,4,.35)", 8)
box("ui_plate_small", 26, 22, "border-radius:11px;border:2px solid #6a3214;background:linear-gradient(#ffe98f,#ffbe35)", 2)
# Selo de cada passo: apagado e o da vez (anel dourado).
box("ui_slot", 52, 52, "border-radius:50%;background:#f3e0bb;box-shadow:inset 0 2px 4px rgba(90,40,10,.35)", 2)
box("ui_slot_now", 52, 52, "border-radius:50%;background:#fff6da;box-shadow:0 0 0 3.5px #ffb92e,0 3px 6px rgba(120,60,10,.35)", 10)
# Onda do carimbo.
box("ui_wave", 64, 64, "border-radius:50%;border:4px solid #fff1b8", 1)

with sync_playwright() as p:
    browser = p.chromium.launch(executable_path=CHROME, headless=True)
    page = browser.new_page(viewport={"width": 420, "height": 260}, device_scale_factor=SCALE)
    for name, (width, height, pad, html) in items.items():
        page.set_content(f"<!doctype html><style>*{{margin:0;padding:0;box-sizing:border-box}}</style><body>{html}</body>")
        page.screenshot(path=str(OUT / f"{name}.png"), omit_background=True,
                        clip={"x": 0, "y": 0, "width": width + 2 * pad, "height": height + 2 * pad})
    try:
        browser.close()
    except Exception:  # o Chrome às vezes fecha antes de responder; as imagens já foram gravadas
        pass
print(len(items), "peças")
