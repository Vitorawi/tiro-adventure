"""Fotografa as peças de tools/art/horta/pecas_ui.html em 3x, com fundo transparente, para game/assets/sprites/ui/horta/.
As marcas do chão (aim_ring, aim_arrow, spot, plus) vão para areas/farm/horta/.
  py -X utf8 tools/horta_ui_art.py      (precisa do Google Chrome e do playwright; ~5 s)"""
import os
from pathlib import Path
from playwright.sync_api import sync_playwright
RAIZ = Path(__file__).resolve().parent.parent
AREA, UI = RAIZ / "game/assets/sprites/areas/farm/horta", RAIZ / "game/assets/sprites/ui/horta"
CHAO = {"aim_ring", "aim_arrow", "spot", "plus"}
with sync_playwright() as p:
    b = p.chromium.launch(executable_path="C:/Program Files/Google/Chrome/Application/chrome.exe", headless=True)
    pg = b.new_context(viewport={"width": 460, "height": 1340}, device_scale_factor=3).new_page()
    pg.goto((RAIZ / "tools/art/horta/pecas_ui.html").as_uri())
    pg.wait_for_load_state("networkidle")
    for e in pg.evaluate("[...document.querySelectorAll('.p')].map(e=>{const r=e.getBoundingClientRect();return [e.id,+e.dataset.m,r.x,r.y,r.width,r.height]})"):
        nome, m, x, y, w, h = e
        pg.screenshot(path=str((AREA if nome in CHAO else UI) / f"{nome}.png"), omit_background=True, clip={"x": x - m, "y": y - m, "width": w + 2 * m, "height": h + 2 * m})
        print(nome, int(w + 2 * m), "x", int(h + 2 * m), "folga", m)
    b.close()
