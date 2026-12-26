#!/usr/bin/env python3
"""Arte da oficina (bancada e as outras estações de fazer coisas): cenas em pé, ferramentas e discos da régua.

    python3 tools/oficina_art.py

As cenas saem de tools/art/estacoes_v3/fonte (a beirada da mesa fica em 668 de 1024 em todas; a janela, à esquerda).
Ferramentas e discos já recortados vêm do protótipo (docs/plans/oficina_natureza/prototipo/arte.py, das folhas em
tools/art/oficina_natureza/fonte). Depois: godot --headless --path game --import e conferir mipmaps nos .import.
"""
from pathlib import Path
from PIL import Image

RAIZ = Path(__file__).resolve().parents[1]
CENAS = {"workbench": "oficina", "atelier": "atelie", "sewing": "costura", "mill": "moinho", "dairy": "queijaria", "blender": "cozinha"}
PECAS = {"tool_hammer": "martelo", "tool_saw": "serrote", "tool_needle": "agulha", "tool_shuttle": "naveta", "tool_spoon": "colher",
         "disc_workbench": "d_bancada", "disc_atelier": "d_atelie", "disc_sewing": "d_costura", "disc_mill": "d_moinho",
         "disc_dairy": "d_queijaria", "disc_blender": "d_liquidificador"}

destino = RAIZ / "game/assets/sprites/ui/workshop"
destino.mkdir(exist_ok=True)
for estacao, cena in CENAS.items():
    im = Image.open(RAIZ / f"tools/art/estacoes_v3/fonte/cena_{cena}.png").convert("RGB").crop((300, 0, 1536, 1024))
    im.save(destino / f"scene_{estacao}.webp", quality=88, method=5)
for nome, fonte in PECAS.items():
    im = Image.open(RAIZ / f"docs/plans/oficina_natureza/prototipo/img/{fonte}.webp").convert("RGBA")
    im.thumbnail((220, 220))
    im.save(destino / f"{nome}.png")
print(len(CENAS) + len(PECAS), "arquivos em", destino.relative_to(RAIZ))
