# Pesca v2: medida do motor (controle novo, 07_AJUSTES_2 seção E)

Robô "mão real" de `game/tests/helpers/lake_bot.gd`: o dedo treme, anda na velocidade de dedo, faz o gesto torto
(±30% de tamanho e ritmo), às vezes solta e volta, e fisga tocando ou puxando para cima.
**Iniciante**: reage em 0,45 s, erra o lado em 15%. **Médio**: reage em 0,28 s. Robô não é pessoa: falta o celular.

- Atração: `--test=lure`, iniciante, 10 lançamentos por peixe. **Faz nada: 0% em todos. Só reposiciona (arrastar sem parar):
  0% em todos.**
- Briga: 20 lançamentos por peixe e robô.

## Resumo

| Fundo | iniciante (meta / medido) | médio (meta / medido) |
|---|---|---|
| Raso | ≥92% / 100% | ≥99% / 100% |
| Meio | ≥78% / 84% | ≥93% / 93% |
| Fundo | ≥60% / 75% | ≥82% / 88% |
| Lendários | ≥25% / 42% | ≥60% / 60% |

## Por peixe

### Raso

| Peixe | morde com o jeito certo | lançamento→mordida (s) | na rede, iniciante | na rede, médio | briga, médio (s) |
|---|---|---|---|---|---|
| lambari | 100% | 7,6 | 100% | 100% | 6,4 |
| barrigudinho | 100% | 7,9 | 100% | 100% | 6 |
| cara | 100% | 7,1 | 100% | 100% | 10,4 |
| tilapia | 100% | 8 | 100% | 100% | 11,2 |
| piau | 100% | 8,3 | 100% | 100% | 10,1 |
| mandi | 100% | 8,6 | 100% | 100% | 9,3 |

### Meio

| Peixe | morde com o jeito certo | lançamento→mordida (s) | na rede, iniciante | na rede, médio | briga, médio (s) |
|---|---|---|---|---|---|
| carp | 100% | 8,8 | 90% | 95% | 18,5 |
| pacu | 100% | 7,5 | 80% | 85% | 23,6 |
| tambaqui | 100% | 10,1 | 95% | 95% | 16,4 |
| curimbata | 100% | 9,4 | 75% | 95% | 28,7 |
| matrinxa | 100% | 7,6 | 65% | 90% | 20,4 |
| cascudo | 100% | 7,3 | 100% | 100% | 23,7 |

### Fundo

| Peixe | morde com o jeito certo | lançamento→mordida (s) | na rede, iniciante | na rede, médio | briga, médio (s) |
|---|---|---|---|---|---|
| traira | 95% | 7,5 | 80% | 95% | 22,6 |
| tucunare | 100% | 7,8 | 50% | 85% | 39 |
| pintado | 100% | 8,9 | 80% | 90% | 31,8 |
| aruana | 100% | 8 | 75% | 90% | 37,2 |
| pirarara | 100% | 10 | 90% | 100% | 38,8 |
| poraque | 100% | 10,3 | 75% | 65% | 37,8 |

### Lendários

| Peixe | morde com o jeito certo | lançamento→mordida (s) | na rede, iniciante | na rede, médio | briga, médio (s) |
|---|---|---|---|---|---|
| legend_barriguda | - | 9,9 | 30% | 45% | 59,9 |
| legend_relampago | - | 7,6 | 40% | 85% | 85,7 |
| legend_vovo | - | 7,2 | 55% | 50% | 79,4 |

### Dourado

| Peixe | morde com o jeito certo | lançamento→mordida (s) | na rede, iniciante | na rede, médio | briga, médio (s) |
|---|---|---|---|---|---|
| golden | 100% | 10,7 | 100% | 100% | 16,1 |

## Gesto de outra espécie

Cada gesto é separado pela intenção: parado x em movimento (parar exige calma de 0,8 s), o lugar marcado certo x outro
lugar ("no chão" é o fundo mesmo, longe de pedra e tronco; a planta fica acima do chão), pulinho (trechos curtos) x subida
devagar (um trecho longo), vai e vem rápido x arrasto lento, fuga lenta x fuga rápida. Com um gesto parecido o "?" para na
metade; só completa quem insiste 0,7 s no jeito certo.

Robô iniciante fazendo o gesto de cada outra espécie do mesmo fundo (10 lançamentos): média por peixe de 0 a 6%.
Pares que ainda mordem: lambari com "suba devagar" 30%, tucunaré com "fuja dele" 20%, cascudo com "pare e puxe" 20% e
"pare no chão" 10%, curimbatá com "pare no chão" ou "na pedra" 10%, traíra com "pare no chão" 10%. Nenhum outro par.

## Raridade e hora

Fora da hora o Raro e o Muito raro entram com 1/3 do peso (à tarde no Raso e no Meio: 3% e 1% em vez de 9% e 3%),
e a garantia dos 20 lançamentos vale a qualquer hora. Comum e Incomum com hora marcada (aruanã, de manhã) seguem a hora.

## Como repetir

```
godot --headless --path game -s res://tests/lake_measure.gd -- --bot=beginner --zone=meio --rounds=20
godot --headless --path game -s res://tests/lake_measure.gd -- --test=lure --zone=raso --rounds=10
```
