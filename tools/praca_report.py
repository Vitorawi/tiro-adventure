r"""Relatório do ritmo da Praça e mata (etapa 11): uma linha por execução de `economy_simulate.ps1 -Until praca`.
   py -X utf8 -I tools\praca_report.py build\economy\praca_depois"""
import json, sys, glob, os

root = sys.argv[1] if len(sys.argv) > 1 else "build/economy/praca_depois"
print("| perfil | semente | Dentinhos (dia) | degrau 2 (dia) | degrau 4 | curral comprado | espera moedas curral (dias) | Aventureiro (dia, depois do Dentinhos) | passeios | erros |")
print("|---|---|---|---|---|---|---|---|---|---|")
rows = []
for path in sorted(glob.glob(os.path.join(root, "*", "week.json"))):
    name = os.path.basename(os.path.dirname(path))
    d = json.load(open(path, encoding="utf-8"))
    p = d.get("praca", {})
    lv = p.get("courage_level_day", {})
    ms = p.get("milestones", {})
    coin = p.get("coin_need", {}).get("obra:cow_barn", {})
    wait = (coin.get("ok", coin.get("first", 0)) - coin.get("first", 0)) if coin else 0
    cal0 = ms.get("dentinhos", {}).get("cal", 0)
    adv = ms.get("aventureiro", {}).get("day", "-")
    claim = p.get("claim_day", {}).get("farm_cow_barn", "-")
    rows.append((name, d["errors"], adv))
    print("| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |" % (name.split("_s")[0], name.split("_s")[1][:1], cal0, lv.get("2", "-"), lv.get("4", "-"), claim, wait, adv, p.get("walks", "-"), len(d["errors"])))
