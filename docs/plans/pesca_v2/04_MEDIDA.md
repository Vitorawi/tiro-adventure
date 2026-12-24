# Pesca v2: medida do motor

Robôs de `game/tests/helpers/lake_bot.gd` contra o motor real (`game/scripts/state/lake_fishing.gd`), 30 lançamentos por peixe e robô.
Níveis usados: Raso 2, Meio 4, Fundo 6, lendários 5. Vara do fundo, isca certa, sem peça.

- **só segura**: atrai como o médio, na briga nunca solta nem inclina.
- **médio**: reage em 0,28 s, erra o lado em 15% dos avisos.
- **bom**: reage em 0,2 s, erra 5%.

Robô não é pessoa: falta conferir no celular.

## Atração pelo jeito certo (06_AJUSTES_1, seção G)

`--test=lure`, 8 lançamentos por peixe. "Errado" = o robô faz o gesto de outra espécie; a coluna traz o pior caso.

| Fundo | Peixe | gesto certo | tempo até morder (s) | gesto errado (pior) | faz nada | só reposiciona |
|---|---|---|---|---|---|---|
| Raso | lambari | 100% | 8,4 | 0% | 0% | 0% |
| Raso | barrigudinho | 100% | 6,0 | 5% | 0% | 0% |
| Raso | cara | 100% | 8,8 | 25% (pulinhos, subir devagar) | 0% | 0% |
| Raso | tilapia | 100% | 14,3 | 0% | 0% | 0% |
| Raso | piau | 100% | 9,5 | 5% | 0% | 0% |
| Raso | mandi | 100% | 10,3 | 5% | 0% | 0% |
| Raso | golden | 100% | 16,6 | 25% (especial) | 0% | 0% |
| Meio | carp | 100% | 11,4 | 0% | 0% | 0% |
| Meio | pacu | 100% | 8,5 | 0% | 0% | 0% |
| Meio | tambaqui | 100% | 12,4 | 0% | 0% | 0% |
| Meio | curimbata | 100% | 11,7 | 0% | 0% | 0% |
| Meio | matrinxa | 100% | 9,4 | 0% | 0% | 0% |
| Meio | cascudo | 100% | 11,4 | 25% (arrastar no fundo) | 0% | 0% |
| Fundo | traira | 100% | 11,2 | 10% | 0% | 0% |
| Fundo | tucunare | 100% | 10,0 | 0% | 0% | 0% |
| Fundo | pintado | 100% | 15,2 | 5% | 0% | 0% |
| Fundo | aruana | 100% | 11,3 | 0% | 0% | 0% |
| Fundo | pirarara | 63% | 15,4 | 0% | 0% | 0% |
| Fundo | poraque | 100% | 25,9 | 25% (fugir sem correr) | 0% | 0% |

Fora da meta (5 a 10 s no Raso, 7 a 12 s no Meio e Fundo; gesto errado até 5%): poraquê ~26 s; dourado, tilápia,
pintado e pirarara ~14 a 17 s; gesto errado acima de 5% em cará, cascudo, traíra e poraquê (gestos parecidos);
o robô só consegue a pirarara em 63% das vezes.

A tabela de briga abaixo foi medida antes da atração nova: a briga não mudou, mas a coluna "morde" é antiga
(vale a desta seção). Conferência com o médio, 10 lançamentos: tilápia 100%, cascudo 80%, poraquê 60%, pirarara 80%.

## Resumo contra as metas

| Fundo | só segura (meta / medido) | médio (meta / medido) | bom (meta / medido) | briga do bom (meta / medido, s) | morde, médio (meta 5–9 s) |
|---|---|---|---|---|---|
| Raso | ≤60% / 50% | 95% / 100% | ≥98% / 100% | 8–16 (lambari 6–8) / 5,7–11 | 3,7–8,1 |
| Meio | ≤10% / 0% | 75% / 87% | ≥92% / 99% | 16–26 / 16,4–26,8 | 7,6–10,1 |
| Fundo | ≤2% / 0% | 55% / 75% | ≥80% / 98% | 24–42 / 21,6–38,9 | 9,1–13,3 |
| Lendários | 0% / 0% | 30% / 50% | ≥60% / 97% | 55–80 / 62,3–71,1 | 8,3–10,8 |

## Onde a meta não bateu

- **O robô médio pega mais que a meta no Meio e no Fundo** (e um pouco nos lendários e no Raso). Esquentar mais a linha
  (`zone_heat` 3,9 e 6,0 em vez de 3,15 e 4,5) mudou só 2 pontos, então os números ficaram os moderados. Para endurecer de
  verdade as opções são: aviso mais curto no fundo (hoje 0,45 a 0,37 s), menos nós nas varas 2 e 3, ou mais erro por golpe.
  Vale decidir depois de jogar no celular.
- **Raso um pouco mais rápido que a meta** nos peixes pequenos.
- **A mordida no Meio e no Fundo passa um pouco de 9 s em alguns peixes** (a isca tem de descer; `rods.<vara>.sink` já acelera).

## Por peixe

### Raso

| Peixe | só segura | médio | bom | briga do bom (s, p10–p90) | morde, médio (s) |
|---|---|---|---|---|---|
| lambari | 100% | 100% | 100% | 6,1 (5,3 a 7,7) | 8,1 |
| barrigudinho | 100% | 100% | 100% | 5,7 (5,1 a 7,5) | 3,7 |
| cara | 0% | 100% | 100% | 9,2 (8,7 a 10,7) | 6,8 |
| tilapia | 0% | 100% | 100% | 11 (8,2 a 13,0) | 8 |
| piau | 0% | 100% | 100% | 9,4 (7,6 a 11,0) | 6,6 |
| mandi | 100% | 100% | 100% | 9,2 (8,8 a 10,3) | 7,2 |

### Meio

| Peixe | só segura | médio | bom | briga do bom (s, p10–p90) | morde, médio (s) |
|---|---|---|---|---|---|
| carp | 0% | 93% | 100% | 18,3 (17,5 a 23,4) | 10,1 |
| pacu | 0% | 87% | 100% | 18,3 (15,8 a 20,6) | 7,9 |
| tambaqui | 0% | 97% | 100% | 16,4 (13,5 a 18,6) | 8,4 |
| curimbata | 0% | 73% | 93% | 26,8 (23,0 a 28,9) | 9,2 |
| matrinxa | 0% | 83% | 100% | 16,7 (14,4 a 18,0) | 7,6 |
| cascudo | 0% | 87% | 100% | 23,7 (18,7 a 30,9) | 9,3 |

### Fundo

| Peixe | só segura | médio | bom | briga do bom (s, p10–p90) | morde, médio (s) |
|---|---|---|---|---|---|
| traira | 0% | 87% | 100% | 21,6 (19,6 a 25,0) | 9,4 |
| tucunare | 0% | 73% | 100% | 28,2 (25,7 a 33,5) | 9,6 |
| pintado | 0% | 87% | 97% | 28,1 (24,0 a 32,7) | 10,7 |
| aruana | 0% | 73% | 100% | 30,2 (27,4 a 34,1) | 13,3 |
| pirarara | 0% | 80% | 97% | 38,9 (32,0 a 47,6) | 9,1 |
| poraque | 0% | 47% | 93% | 33,9 (27,9 a 43,2) | 10,6 |

### Lendários

| Peixe | só segura | médio | bom | briga do bom (s, p10–p90) | morde, médio (s) |
|---|---|---|---|---|---|
| legend_barriguda | 0% | 53% | 97% | 62,3 (51,9 a 71,9) | 8,3 |
| legend_relampago | 0% | 37% | 93% | 63,3 (58,3 a 81,8) | 9,8 |
| legend_vovo | 0% | 60% | 100% | 71,1 (67,3 a 89,6) | 10,8 |

### Dourado

| Peixe | só segura | médio | bom | briga do bom (s, p10–p90) | morde, médio (s) |
|---|---|---|---|---|---|
| golden | 0% | 100% | 100% | 16,1 (15,2 a 17,1) | 10,1 |

## Como repetir

```
godot --headless --path game -s res://tests/lake_measure.gd -- --bot=medium --zone=meio --rounds=30
godot --headless --path game -s res://tests/lake_measure.gd -- --bot=good --fish=fish_pacu --zone=meio --rounds=30
godot --headless --path game -s res://tests/lake_measure.gd -- --test=lure --zone=raso --rounds=8
```

Cada execução para em 55 s; com um peixe por execução as 30 rodadas cabem. A coluna "outro" da saída conta lançamentos em
que outro peixe fisgou primeiro (ficam fora da taxa).
