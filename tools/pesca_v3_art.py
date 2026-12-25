"""Leva para o jogo as peças da lagoa viva e da briga nova que nasceram no laboratório (tools/lab_briga/preparar.py):
grava os PNG em game/assets/sprites/ui/lake/ e as medidas (px) em game/data/lake_art.json. 3 px = 1 u.
Rodar: py -X utf8 tools/pesca_v3_art.py   (depois `godot --headless --path game --import`)
As caras de frente que faltam (13 peixes) saem de tools/pesca_frentes.py."""
import json
import re
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools" / "lab_briga"))
import preparar as lab  # noqa: E402

DEST = ROOT / "game" / "assets" / "sprites" / "ui" / "lake"
META = ROOT / "game" / "data" / "lake_art.json"
FISH = {"lambari": "fish_lambari", "tilapia": "fish_tilapia", "carpa": "fish_carp", "pacu": "fish_pacu", "tambaqui": "fish_tambaqui",
        "cascudo": "fish_cascudo", "traira": "fish_traira", "pintado": "fish_pintado", "poraque": "fish_poraque"}
NAMES = {"caixa": "wood_box", "cartao": "wood_card", "cartao_on": "wood_card_on", "pilula": "wood_pill", "certo": "wood_ok", "disco": "wood_disc",
         "disco_on": "wood_disc_on", "fechar": "wood_close", "janela_raso": "window_raso", "janela_meio": "window_meio", "janela_fundo": "window_fundo",
         "olhos_abertos": "eyes_dark", "duel_ring_gold": "duel_ring_gold", "raiva": "anger", "vapor": "steam", "fake": "fake", "orbe": "orb_on",
         "orbe_off": "orb_off", "pedra": "boulder", "regiao": "arena", "moeda": "coin",
         "vara_worm": "rod_flat_bamboo_rod", "vara_dough": "rod_flat_reel_rod", "vara_lure": "rod_flat_angler_rod"}
SKIP = {"seta", "seta_off", "olhos_fechados", "migalha"}
done: dict = {}


def game_name(name: str) -> str:
    if name in NAMES:
        return NAMES[name]
    if name.startswith("tiro_"):
        return "pup_" + name[5:]
    if name.startswith("rabo_"):
        return "pup_" + name[5:] + "_tail"
    if name.startswith("frente_"):
        return "face_" + FISH[name[7:]].removeprefix("fish_")
    raise KeyError(name)


def save(name: str, img: Image.Image, quality: int = 0, **anchors) -> None:
    if name in SKIP:
        return
    new = game_name(name)
    img = img.convert("RGBa").convert("RGBA") if img.mode == "RGBA" else img
    file = DEST / f"{new}.png"
    if not file.exists() or Image.open(file).convert(img.mode).tobytes() != img.tobytes():
        img.save(file, optimize=True)
    entry = {"size": [img.width, img.height]}
    entry.update({k: [round(v[0], 1), round(v[1], 1)] for k, v in anchors.items()})
    done[new] = entry


def write_meta() -> None:
    text = META.read_text(encoding="utf-8")
    for name, entry in done.items():
        line = json.dumps(entry, ensure_ascii=False)
        text, n = re.subn(r'(?m)^  "%s": \{.*\}(,?)$' % re.escape(name), lambda m: f'  "{name}": {line}{m.group(1)}', text)
        if n == 0:
            text = re.sub(r'\}\s*\n\}\s*$', '},\n  "%s": %s\n}\n' % (name, line), text)
    json.loads(text)
    META.write_text(text, encoding="utf-8")


def main() -> None:
    lab.save = save
    for step in (lab.puppy, lab.rods, lab.wood, lab.windows, lab.gold_ring, lab.sheet_pieces, lab.region, lab.faces):
        step()
    save("moeda", Image.open(lab.SRC / "icons" / "coin.png").convert("RGBA"))
    write_meta()
    size = sum((DEST / f"{n}.png").stat().st_size for n in done)
    print(f"{len(done)} peças, {size / 1024:.0f} KB")


if __name__ == "__main__":
    main()
