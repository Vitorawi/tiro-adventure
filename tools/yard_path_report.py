"""Quantas partidas e quanto tempo levam as metas do caminho do quintal (todas as fases).

Lê os pontos medidos por game/tests/yard_path_measure.gd (um f<fase>.json por fase) e refaz as
estrelas com os cortes atuais dos JSON. Cada portão abre com as estrelas de growth.json. Uso:
  py -X utf8 -I tools/yard_path_report.py <pasta com f1.json...f30.json> [segundos de menu por partida]
"""
import json
import random
import statistics
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parent.parent / "game" / "data"
CUTS = {}
LEVELS = {kind: json.loads((GAME / f"{name}.json").read_text(encoding="utf-8"))["levels"]
          for kind, name in (("ball", "yard_ball"), ("catch", "yard_rain"), ("run", "yard_run"))}
PATH = json.loads((GAME / "growth.json").read_text(encoding="utf-8"))["week_play"]["path"]
WAY, GATES = PATH["stages"], [int(gate["stars"]) for gate in PATH["gates"]]
for phase, (kind, at) in enumerate(WAY, 1):
    level = LEVELS[kind][int(at) - 1]
    # Fase sem objetivo próprio conta pontos: 1 estrela por terminar.
    CUTS[phase] = level["goal"]["need"] if "goal" in level else [1, *level["paws"]]
folder = Path(sys.argv[1])
menu = float(sys.argv[2]) if len(sys.argv) > 2 else 15.0
people = {}
for phase in range(1, len(WAY) + 1):
    for who, got in json.loads((folder / f"f{phase}.json").read_text())["people"].items():
        stars = [sum(score >= cut for cut in CUTS[phase]) for score in got["scores"]]
        people.setdefault(who, {})[phase] = (stars, got["seconds"])

for who, phases in people.items():
    print(f"\n{who}")
    for phase, (stars, seconds) in phases.items():
        share = [round(100 * stars.count(n) / len(stars)) for n in range(4)]
        print(f"  fase {phase} {CUTS[phase]}: 0/1/2/3 estrelas = {'/'.join(map(str, share))}%  ({seconds:.0f} s)")
    # Joga em ordem; com tudo aberto, volta à fase com menos estrelas.
    marks = {"fase 3 aberta": [], "fase 5 aberta": [], "8 estrelas": [], "15 estrelas": [], "20 estrelas": [], "25 estrelas": [],
             **{f"portão {n} ({need} estrelas)": [] for n, need in enumerate(GATES, 1)}}
    rng = random.Random(7)
    for _ in range(2000):
        best, games, clock, reached = {}, 0, 0.0, {}
        while games < 300 and len(reached) < len(marks):
            have = sum(best.values())
            gate = next((n for n, need in enumerate(GATES) if have < need), len(GATES))
            last = min(len(WAY), (gate + 1) * 5)
            open_to = next((p for p in range(1, last + 1) if not best.get(p)), None)
            phase = open_to or min(best, key=lambda p: (best[p], rng.random()))
            stars, seconds = phases[phase]
            best[phase] = max(best.get(phase, 0), rng.choice(stars))
            games += 1
            clock += seconds + menu
            total = sum(best.values())
            for mark, ok in (("fase 3 aberta", best.get(2)), ("fase 5 aberta", best.get(4)), ("8 estrelas", total >= 8),
                             ("15 estrelas", total >= 15), ("20 estrelas", total >= 20), ("25 estrelas", total >= 25),
                             *((f"portão {n} ({need} estrelas)", total >= need) for n, need in enumerate(GATES, 1))):
                if ok and mark not in reached:
                    reached[mark] = (games, clock / 60)
        for mark, value in reached.items():
            marks[mark].append(value)
    for mark, values in marks.items():
        if len(values) < 1000:
            print(f"  {mark}: a maioria não chega em 300 partidas")
            continue
        games = sorted(v[0] for v in values)
        print(f"  {mark}: {statistics.median(games):.0f} partidas (9 em 10 até {games[int(len(games) * .9)]}), "
              f"{statistics.median(v[1] for v in values):.0f} min")
