"""Prepara a arte da trilha do crescer (tela de crescimento) a partir das fontes do Scenario.

    py -X utf8 tools/trilha_art.py

Fontes em tools/art/trilha/fonte/; saída em game/assets/sprites/ui/growth/. Depois rode o `--import`.
As medidas do caminho pintado ficam em GrowthTrail.ROAD (coordenadas do desenho de 864 x 1536).
"""
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
FONTE = RAIZ / "tools/art/trilha/fonte"
SAIDA = RAIZ / "game/assets/sprites/ui/growth"
PEDRAS = ["stone", "stone_gold", "stone_now", "stone_moss"]


def main() -> None:
    SAIDA.mkdir(parents=True, exist_ok=True)
    Image.open(FONTE / "trilha_2.png").convert("RGB").save(SAIDA / "trail.webp", quality=92, method=6)
    pedras = Image.open(FONTE / "pedras.png").convert("RGBA")
    for i, nome in enumerate(PEDRAS):  # quatro células de 384; o recorte de 250 de altura é igual nas quatro
        pedras.crop((i * 384, 110, (i + 1) * 384, 360)).resize((264, 172), Image.LANCZOS).save(SAIDA / f"{nome}.png")
    nuvem = Image.open(FONTE / "nuvem.png").convert("RGBA").crop((10, 40, 1014, 708))
    nuvem.resize((756, 503), Image.LANCZOS).save(SAIDA / "cloud.png")


if __name__ == "__main__":
    main()
