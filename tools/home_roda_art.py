"""Peças da roda de comidas que no protótipo são CSS (sombras, brilho, pino, placas).
Cada uma é fotografada do próprio CSS no Chrome, a 3x e com fundo transparente.
Uso:  py -X utf8 -I tools/home_roda_art.py   (depois: tools/web_lossy_imports.py e Godot --import)
Precisa de `playwright` e do Chrome instalado."""
from pathlib import Path
from playwright.sync_api import sync_playwright

OUT = Path(__file__).resolve().parent.parent / "game/assets/sprites/ui/home"
PANEL = ("border:3px solid #6a3214;background:linear-gradient(#fffdf6,#ffeed2);"
         "box-shadow:inset 0 2px 0 #fff,inset 0 -5px 0 #f4dbae,0 4px 7px rgba(70,28,4,.34);border-radius:19px")


def radial(c0, c1):
    return f"border-radius:50%;background:radial-gradient(closest-side,{c0} 0%,{c1})"


ITEMS = {  # nome: (largura, altura, margem, estilo)
    "roda_placa": (316, 50, 12, PANEL),
    "roda_placa_um": (220, 50, 12, PANEL),
    "roda_hoje": (58, 40, 6, PANEL.replace("19px", "20px")),
    "roda_sombra_prato": (96, 27, 0, radial("rgba(50,18,2,.55)", "rgba(50,18,2,0)")),
    "roda_sombra_bandeja": (360, 70, 0, radial("rgba(60,24,4,.5)", "rgba(60,24,4,0)")),
    "roda_brilho": (136, 56, 0, radial("rgba(255,226,120,.85)", "rgba(255,206,80,0)")),
    "roda_pino": (7, 7, 3, "border-radius:50%;background:radial-gradient(circle at 35% 30%,#fff2c0,#c07a1c 70%);"
                           "box-shadow:0 1px 1px rgba(60,24,4,.6)"),
}

with sync_playwright() as p:
    browser = p.chromium.launch(channel="chrome", headless=True)
    page = browser.new_page(viewport={"width": 420, "height": 120}, device_scale_factor=3)
    for name, (w, h, pad, style) in ITEMS.items():
        page.set_content(f'<!doctype html><style>*{{margin:0;padding:0;box-sizing:border-box}}</style><body>'
                         f'<div style="position:absolute;left:{pad}px;top:{pad}px;width:{w}px;height:{h}px;{style}"></div>')
        page.screenshot(path=str(OUT / f"home_nova_{name}.png"), omit_background=True,
                        clip={"x": 0, "y": 0, "width": w + 2 * pad, "height": h + 2 * pad})
    browser.close()
print(len(ITEMS), "peças em", OUT)
