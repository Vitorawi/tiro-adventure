"""Arte da caixa de encomenda do Feirante (ui/market/box).

Peças feitas no Scenario e já separadas por `recortar.py` do protótipo; aqui só vão para o tamanho do jogo.
Uso:  python3 tools/feirante_caixa_art.py <pasta arte do protótipo>
Depois:  godot --headless --path game --import
"""
import re
import shutil
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game/assets/sprites/ui/market/box"
# nome no protótipo -> (nome no jogo, lado máximo)
PIECES = {
    "bandeja": ("tray", 1023), "barra": ("bar", 1161), "cartao": ("card", 373), "cartao_verde": ("card_green", 361),
    "placa": ("plate", 421), "verde": ("green", 491), "laranja": ("orange", 357), "lampada": ("lamp", 196),
    "medalha": ("medal", 280), "presente": ("gift", 360), "presente_aberto": ("gift_open", 360),
    "disco": ("disc", 211), "disco_on": ("disc_on", 237),
    "m_parado": ("idle", 560), "m_pisca": ("blink", 560), "m_aponta": ("point", 560), "m_pensa": ("think", 560),
    "m_festa": ("party", 560), "m_cochicha": ("whisper", 560),
    "caixa0": ("box_0", 1120), "caixa1": ("box_1", 1120), "caixa2": ("box_2", 1120), "caixa3": ("box_3", 1120),
}


def save(image: Image.Image, name: str, side: int) -> None:
    k = min(1.0, side / max(image.size))
    if k < 1.0:
        image = image.resize((round(image.width * k), round(image.height * k)), Image.LANCZOS)
    image.save(OUT / (name + ".png"), optimize=True)


def main() -> None:
    src = Path(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    for old, (name, side) in PIECES.items():
        save(Image.open(src / "nova" / (old + ".png")).convert("RGBA"), name, side)
    closed = Image.open(src / "nova/fechada.png").convert("RGBA")
    save(closed.crop((0, 0, 1120, 302)), "lid", 1120)
    save(closed, "closed", 240)
    Image.open(src / "fonte/fundo.png").convert("RGB").save(OUT / "bg.webp", quality=88, method=6)


main()
