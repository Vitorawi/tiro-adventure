"""Um X e uma seta só no jogo: copia o X creme da caixa de sementes (`ui/horta/close.png`) para os outros nomes que o
jogo usa, e a seta creme da lagoa para `ui/horta/back.png` (fora do pacote baixado da lagoa).

  python3 tools/fechar_voltar_art.py   (depois, `godot --headless --path game --import`)
"""
import shutil
from pathlib import Path

from PIL import Image

UI = Path(__file__).resolve().parents[1] / "game/assets/sprites/ui"
cross = Image.open(UI / "horta/close.png").convert("RGBA")
cross = cross.crop(cross.getbbox())
for name in ["cook_v2/cv_close.png", "home/mission_close.png"]:
    old = Image.open(UI / name).convert("RGBA")
    left, top, right, bottom = old.getbbox()
    new = Image.new("RGBA", old.size)
    new.paste(cross.resize((right - left, bottom - top), Image.LANCZOS), (left, top))
    new.save(UI / name, optimize=True)
shutil.copy(next((UI).rglob("btn_back.png")), UI / "horta/back.png")
