# Recorta a arte do Pega no ar! e da Aula do Tiro por gestos (Scenario, 05/12/2026).
# Fontes em tools/art/brincadeiras_v2/fonte/: pega_pecas.png (grade 3x2: braco da vovo, frisbee, moita,
# Tiro pronto, Tiro saltando, Tiro com a bolinha) e aula_pecas.png (tabua da trilha; cartao, anel dourado,
# cartao dourado; brilho, certo, errado), plateia.png (vovó e Laís torcendo) e os ícones dos menus
# (menu_quintal.png, menu_truques.png). Fundo transparente.
# Saida: game/assets/sprites/ui/yard/ (pega) e game/assets/sprites/ui/trick/ (aula).
# Rodar: py -X utf8 -I tools/pega_aula_art.py; depois Godot --import e mipmaps/generate=true nos .import novos.
from pathlib import Path
from PIL import Image
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from brincadeiras_art import grid, tight  # noqa: E402
import brincadeiras_art  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "art" / "brincadeiras_v2" / "fonte"
YARD = ROOT / "game" / "assets" / "sprites" / "ui" / "yard"
TRICK = ROOT / "game" / "assets" / "sprites" / "ui" / "trick"


def save_to(folder: Path, img: Image.Image, name: str, longest: int) -> None:
    scale = longest / max(img.size)
    if scale < 1:
        img = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
    img.save(folder / f"{name}.png")
    print(f"{folder.name}/{name}.png {img.size}")


def main() -> None:
    YARD.mkdir(parents=True, exist_ok=True)
    TRICK.mkdir(parents=True, exist_ok=True)
    brincadeiras_art.OUT = YARD
    grid(SRC / "pega_pecas.png", 3, 2, ["grandma_arm", "frisbee", "bush"], 300)   # as poses do Tiro são do conjunto único (tools/tiro_jogo_art.py)
    sheet = Image.open(SRC / "aula_pecas.png").convert("RGBA")
    boxes = {
        "track": ((40, 110, 1500, 420), 900),
        "card": ((20, 570, 500, 1030), 240),
        "ring": ((490, 520, 1050, 1060), 280),
        "card_gold": ((1040, 570, 1520, 1030), 240),
        "sparkle": ((190, 1180, 460, 1470), 128),
        "check": ((620, 1180, 920, 1470), 128),
        "cross": ((1060, 1180, 1360, 1470), 128),
    }
    for name, (box, longest) in boxes.items():
        save_to(TRICK, tight(sheet.crop(box), 4), name, longest)
    # Plateia do show: vovó (olha para a direita) e Laís (olha para a esquerda), em plateia.png 1536x1024.
    crowd = Image.open(SRC / "plateia.png").convert("RGBA")
    save_to(TRICK, tight(crowd.crop((0, 0, 768, 1024)), 4), "audience_bloblo", 360)
    save_to(TRICK, tight(crowd.crop((768, 0, 1536, 1024)), 4), "audience_lais", 360)
    # Ícones dos menus: menu_quintal.png (2x2: bolinha, chuva, corrida, pega no ar) e menu_truques.png (4x2: senta,
    # pata, deita, rola, gira, pula, fala, palco do show).
    grid(SRC / "menu_quintal.png", 2, 2, ["menu_ball", "menu_catch", "menu_run", "menu_air"], 240)
    brincadeiras_art.OUT = TRICK
    grid(SRC / "menu_truques.png", 4, 2, ["menu_sit", "menu_paw", "menu_lie_down", "menu_roll",
                                           "menu_spin", "menu_jump", "menu_talk", "menu_show"], 240)


if __name__ == "__main__":
    main()
