"""Os joguinhos não guardam desenho próprio do cachorro: as poses são do conjunto único (`data/dog_scenes.json`, `DogArt`).

Os geradores de arte de cada joguinho chamam `drop_dog` antes de gravar: tira da tabela e da pasta o que já vem do conjunto.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCENES = ROOT / "game/data/dog_scenes.json"


def names(scene: str) -> list[str]:
    out = []
    for name, pose in json.loads(SCENES.read_text())[scene]["poses"].items():
        out += [name % i for i in range(pose[1])] if isinstance(pose, list) else [name]
    return out


def drop_dog(scene: str, images: dict, folder: Path) -> None:
    for name in names(scene):
        images.pop(name, None)
        for path in (folder / f"{name}.png", folder / f"{name}.png.import"):
            path.unlink(missing_ok=True)
