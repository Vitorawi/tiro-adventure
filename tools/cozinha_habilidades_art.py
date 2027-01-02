"""Recorta a folha das nove habilidades do cozinheiro (Scenario) em desenhos soltos.

Fonte:  tools/art/cozinha_habilidades/fonte/habilidades.png (3 x 3, fundo transparente, na ordem de IDS)
Saída:  game/assets/sprites/ui/kitchen/skill_<id>.png (lado maior = LADO)
Uso:    python3 tools/cozinha_habilidades_art.py   (depois `godot --headless --path game --import`)
"""
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parent.parent
FONTE = RAIZ / "tools/art/cozinha_habilidades/fonte/habilidades.png"
FAREJA = RAIZ / "tools/art/codex/fonte/tiro_leitor.webp"
SAIDA = RAIZ / "game/assets/sprites/ui/kitchen"
IDS = ["together", "sniff", "queue3", "quick_fire", "preview", "light_hand", "thrifty", "big_pot", "chef_hat"]
COLUNAS = [0, 332, 686, 1024]
LINHAS = [0, 316, 638, 1024]
LADO = 224
FOLGA = 4


def main() -> None:
    folha = Image.open(FONTE).convert("RGBA")
    for i, nome in enumerate(IDS):
        c, l = i % 3, i // 3
        parte = folha.crop((COLUNAS[c], LINHAS[l], COLUNAS[c + 1], LINHAS[l + 1]))
        if nome == "sniff":  # o Tiro de hoje: nona pose da folha do leitor
            parte = Image.open(FAREJA).convert("RGBA").crop((1560, 1005, 2304, 1485))
        caixa = parte.getchannel("A").point(lambda a: 255 if a > 10 else 0).getbbox()
        parte = parte.crop(caixa)
        zoom = (LADO - FOLGA * 2) / max(parte.size)
        medida = (round(parte.width * zoom), round(parte.height * zoom))
        # reduz com a cor já multiplicada pela transparência: sem franja clara na borda
        parte = parte.convert("RGBa").resize(medida, Image.LANCZOS).convert("RGBA")
        quadro = Image.new("RGBA", (LADO, LADO))
        quadro.paste(parte, ((LADO - medida[0]) // 2, (LADO - medida[1]) // 2))
        quadro.save(SAIDA / f"skill_{nome}.png")
        print(nome, caixa, medida)


if __name__ == "__main__":
    main()
