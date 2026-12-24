# Pesca v2: medida do motor

Robôs de `game/tests/helpers/lake_bot.gd` contra o motor real (`game/scripts/state/lake_fishing.gd`), 30 lançamentos por peixe e robô.
Níveis usados: Raso 2, Meio 4, Fundo 6, lendários 5. Vara do fundo, isca certa, sem peça.

- **só segura**: atrai como o médio, na briga nunca solta nem inclina.
- **médio**: reage em 0,28 s, erra o lado em 15% dos avisos.
- **bom**: reage em 0,2 s, erra 5%.

Robô não é pessoa: falta conferir no celular.

## Atração pelo jeito certo (06_AJUSTES_1, seção G)

`--test=lure`, 8 lançamentos por peixe. O tempo é a mediana do lançamento à mordida. "Errado" = o robô faz o gesto de outra espécie do mesmo fundo (média entre os gestos).

| Fundo | Peixe | gesto certo | tempo até morder (s) | gesto errado | faz nada | só reposiciona |
|---|---|---|---|---|---|---|
| Raso | lambari | 100% | 8,4 | 0% | 0% | 0% |
| Raso | barrigudinho | 100% | 6 | 5% | 0% | 0% |
| Raso | cara | 100% | 9,2 | 0% | 0% | 0% |
| Raso | tilapia | 100% | 11,5 | 0% | 0% | 0% |
| Raso | piau | 100% | 9,6 | 0% | 0% | 0% |
| Raso | mandi | 100% | 10,4 | 0% | 0% | 0% |
| Raso | golden | 100% | 14,8 | 0% | 0% | 0% |
| Meio | carp | 100% | 11,6 | 0% | 0% | 0% |
| Meio | pacu | 100% | 8,5 | 0% | 0% | 0% |
| Meio | tambaqui | 100% | 12,4 | 0% | 0% | 0% |
| Meio | curimbata | 100% | 11,7 | 0% | 0% | 0% |
| Meio | matrinxa | 100% | 9,4 | 0% | 0% | 0% |
| Meio | cascudo | 100% | 11,6 | 0% | 0% | 0% |
| Fundo | traira | 100% | 13,4 | 10% (fugir depressa) | 0% | 0% |
| Fundo | tucunare | 100% | 9,9 | 0% | 0% | 0% |
| Fundo | pintado | 100% | 14,2 | 0% | 0% | 0% |
| Fundo | aruana | 100% | 11,3 | 0% | 0% | 0% |
| Fundo | pirarara | 100% | 11 | 5% | 0% | 0% |
| Fundo | poraque | 100% | 11 | 10% (fugir) | 0% | 0% |

Ajustes por espécie em `lake_fishing.json → species.<id>.like` (velocidade do "?"; padrão `attract.like` 0,36): tilápia 0,7, pintado 0,6,
pirarara 0,72, poraquê 0,75, dourado 0,65. A vara de pescador afunda mais rápido antes do primeiro toque (`sink` 3,6).
A coluna "morde" das tabelas por peixe (abaixo) é do robô médio, 30 lançamentos, e varia um pouco da mediana desta seção.

## Resumo contra as metas

| Fundo | só segura (meta / medido) | médio (meta / medido) | bom (meta / medido) | briga do bom (meta / medido, s) | morde, médio (meta até 14 s) |
|---|---|---|---|---|---|
| Raso | ≤60% / 48% | 95% / 100% | ≥98% / 100% | 8–16 (lambari 6–8) / 5,9–10,9 | 6–14,8 |
| Meio | ≤10% / 0% | 75% / 87% | ≥92% / 100% | 16–26 / 16,3–24,2 | 8,2–15,1 |
| Fundo | ≤2% / 0% | 55% / 70% | ≥80% / 97% | 24–42 / 21,2–38,1 | 9,5–14,4 |
| Lendários | 0% / 0% | 30% / 47% | ≥60% / 96% | 55–80 / 60,5–73,6 | 9,8–15,9 |

## Onde a meta não bateu

- **O robô médio pega mais que a meta no Meio e no Fundo** (e um pouco nos lendários e no Raso). Esquentar mais a linha
  (`zone_heat` 3,9 e 6,0 em vez de 3,15 e 4,5) mudou só 2 pontos, então os números ficaram os moderados. Para endurecer de
  verdade as opções são: aviso mais curto no fundo (hoje 0,45 a 0,37 s), menos nós nas varas 2 e 3, ou mais erro por golpe.
  Vale decidir depois de jogar no celular.
- **Raso um pouco mais rápido que a meta** nos peixes pequenos.
- **A mordida de tilápia (14,8 s), tambaqui (15,1 s), legend_barriguda (15,9 s) e traíra (14,4 s) passa um pouco dos 14 s** com o robô médio.

## Por peixe

### Raso

| Peixe | só segura | médio | bom | briga do bom (s, p10–p90) | morde, médio (s) |
|---|---|---|---|---|---|
| lambari | 90% | 100% | 100% | 5,9 (5,1 a 7,6) | 8,3 |
| barrigudinho | 100% | 100% | 100% | 5,9 (5,1 a 7,6) | 6 |
| cara | 0% | 100% | 100% | 9,4 (8,5 a 10,6) | 9,3 |
| tilapia | 0% | 100% | 100% | 10,9 (8,4 a 12,9) | 14,8 |
| piau | 0% | 100% | 100% | 8,6 (7,6 a 10,9) | 9,2 |
| mandi | 100% | 100% | 100% | 9,4 (8,8 a 10,2) | 10,4 |

### Meio

| Peixe | só segura | médio | bom | briga do bom (s, p10–p90) | morde, médio (s) |
|---|---|---|---|---|---|
| carp | 0% | 97% | 100% | 18,5 (17,1 a 23,9) | 12 |
| pacu | 0% | 87% | 100% | 18,1 (15,3 a 21,8) | 8,2 |
| tambaqui | 0% | 93% | 100% | 16,6 (13,9 a 19,0) | 15,1 |
| curimbata | 0% | 80% | 97% | 24,2 (23,1 a 30,0) | 11,2 |
| matrinxa | 0% | 80% | 100% | 16,3 (14,6 a 18,3) | 9,5 |
| cascudo | 0% | 87% | 100% | 23 (18,2 a 31,5) | 11,7 |

### Fundo

| Peixe | só segura | médio | bom | briga do bom (s, p10–p90) | morde, médio (s) |
|---|---|---|---|---|---|
| traira | 0% | 83% | 97% | 21,2 (19,2 a 25,2) | 14,4 |
| tucunare | 0% | 60% | 100% | 28,8 (25,9 a 34,2) | 9,5 |
| pintado | 0% | 87% | 100% | 28,4 (24,4 a 36,4) | 10,1 |
| aruana | 0% | 67% | 97% | 29,9 (26,7 a 34,0) | 10,7 |
| pirarara | 0% | 77% | 100% | 38,1 (33,4 a 56,5) | 11 |
| poraque | 0% | 47% | 90% | 35,7 (28,9 a 44,8) | 9,9 |

### Lendários

| Peixe | só segura | médio | bom | briga do bom (s, p10–p90) | morde, médio (s) |
|---|---|---|---|---|---|
| legend_barriguda | 0% | 47% | 90% | 60,5 (51,6 a 67,3) | 15,9 |
| legend_relampago | 0% | 47% | 97% | 66,3 (57,2 a 81,5) | 9,8 |
| legend_vovo | 0% | 47% | 100% | 73,6 (66,9 a 91,6) | 10,2 |

### Dourado

| Peixe | só segura | médio | bom | briga do bom (s, p10–p90) | morde, médio (s) |
|---|---|---|---|---|---|
| golden | 0% | 100% | 100% | 16,1 (15,2 a 22,2) | 11,9 |

## Como repetir

```
godot --headless --path game -s res://tests/lake_measure.gd -- --bot=medium --zone=meio --rounds=30
godot --headless --path game -s res://tests/lake_measure.gd -- --bot=good --fish=fish_pacu --zone=meio --rounds=30
godot --headless --path game -s res://tests/lake_measure.gd -- --test=lure --zone=raso --rounds=8
```

Cada execução para em 55 s; com um peixe por execução as 30 rodadas cabem. A coluna "outro" da saída conta lançamentos em
que outro peixe fisgou primeiro (ficam fora da taxa).
