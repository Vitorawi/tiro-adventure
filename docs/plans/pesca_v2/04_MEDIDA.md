# Pesca v2: medida do motor (controle novo, 07_AJUSTES_2 seção E)

Robô "mão real" de `game/tests/helpers/lake_bot.gd`: o dedo treme, anda na velocidade de dedo, faz o gesto torto
(±30% de tamanho e ritmo), às vezes solta e volta, e fisga tocando ou puxando para cima.
**Iniciante**: reage em 0,45 s, erra o lado em 15%. **Médio**: reage em 0,28 s. Robô não é pessoa: falta o celular.

- Atração: `--test=lure`, iniciante, 10 lançamentos por peixe. **Faz nada: 0% em todos. Só reposiciona (arrastar sem parar):
  0% em todos, menos poraquê (subir devagar), medido antes do último ajuste da largura.**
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
| lambari | 100% | 7,5 | 100% | 100% | 6,4 |
| barrigudinho | 100% | 7,6 | 100% | 100% | 6 |
| cara | 100% | 6,8 | 100% | 100% | 10,4 |
| tilapia | 100% | 7,5 | 100% | 100% | 11,2 |
| piau | 100% | 7,5 | 100% | 100% | 10,1 |
| mandi | 100% | 7,5 | 100% | 100% | 9,3 |

### Meio

| Peixe | morde com o jeito certo | lançamento→mordida (s) | na rede, iniciante | na rede, médio | briga, médio (s) |
|---|---|---|---|---|---|
| carp | 100% | 6,7 | 90% | 95% | 18,5 |
| pacu | 100% | 7,3 | 80% | 85% | 23,6 |
| tambaqui | 100% | 10,1 | 95% | 95% | 16,4 |
| curimbata | 100% | 6,8 | 75% | 95% | 28,7 |
| matrinxa | 100% | 7,4 | 65% | 90% | 20,4 |
| cascudo | 100% | 6,9 | 100% | 100% | 23,7 |

### Fundo

| Peixe | morde com o jeito certo | lançamento→mordida (s) | na rede, iniciante | na rede, médio | briga, médio (s) |
|---|---|---|---|---|---|
| traira | 100% | 7,5 | 80% | 95% | 22,6 |
| tucunare | 90% | 7,8 | 50% | 85% | 39 |
| pintado | 100% | 7,6 | 80% | 90% | 31,8 |
| aruana | 100% | 7,7 | 75% | 90% | 37,2 |
| pirarara | 100% | 10 | 90% | 100% | 38,8 |
| poraque | 100% | 8,7 | 75% | 65% | 37,8 |

### Lendários

| Peixe | morde com o jeito certo | lançamento→mordida (s) | na rede, iniciante | na rede, médio | briga, médio (s) |
|---|---|---|---|---|---|
| legend_barriguda | - | 9,9 | 30% | 45% | 59,9 |
| legend_relampago | - | 7,6 | 40% | 85% | 85,7 |
| legend_vovo | - | 7,2 | 55% | 50% | 79,4 |

### Dourado

| Peixe | morde com o jeito certo | lançamento→mordida (s) | na rede, iniciante | na rede, médio | briga, médio (s) |
|---|---|---|---|---|---|
| golden | 100% | 8,1 | 100% | 100% | 16,1 |

## O que mudou de ideia

Com os gestos folgados, "fazer o gesto de outra espécie" volta a morder em muitos casos (ficar parado vale para várias
tocas, ir para cima e para baixo vale para pulinhos e subida). É o preço da facilidade pedida; a dica ao lado do "?"
continua sendo o caminho certo.

## Como repetir

```
godot --headless --path game -s res://tests/lake_measure.gd -- --bot=beginner --zone=meio --rounds=20
godot --headless --path game -s res://tests/lake_measure.gd -- --test=lure --zone=raso --rounds=10
```
