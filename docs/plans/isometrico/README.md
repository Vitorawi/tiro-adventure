# Mundos isométricos: revisão (Casa primeiro)

Pedido do Vitor (24/12/2026): um agente especializado na parte isométrica do jogo (as salas da aba Mapa). A Casa
"ainda tá apertada", o andar "está travado", as animações de andar devem "deixar de ser pixel" e o Tiro "fica
sempre na frente do fogão". Casa primeiro; os outros mundos vêm depois.

## O que foi medido na Casa de hoje (`tests/house_iso_probe.gd`)

| Medida | Hoje |
|---|---|
| Tela ocupada por telhado, céu, fachada e rua | cerca de metade |
| Trocas de direção numa volta de 18,7 s | 54 |
| Quadros andando virado para o lado errado (> 30°) | 37% |
| Aceleração ao sair e parar | nenhuma (liga e desliga) |
| Quadros das patas | 8 por segundo, sem ligação com a velocidade |

Depois (mesmas medidas, `walk_engine_test` e `iso_world_test`):

| Medida | Antes | Agora |
|---|---|---|
| Trocas de lado do desenho por volta | 39 | 11 |
| Quadros andando virado para o lado errado | 36,5% | 7,2% (0,9% nas diagonais) |
| Maior salto de velocidade entre dois quadros | de 0 a 100% | 6,7% da velocidade de passeio |
| Pata escorregando no chão | sempre | 0,001 unidade |
| Chão da Casa | 509 × 314 | 892 × 515 unidades |
| Custo do Tiro + Laís andando (PC) | | 0,14 ms por quadro |

Causas: a grade de 8 direções vira zigue-zague; cada trecho é um tween de velocidade constante; só há 4 lados
(frente, costas, esquerda, direita) para um piso em diagonal; depois de pegar a comida o Tiro cochila no ponto de
aproximação do fogão, e o passeio "social" escolhe estações ocupadas; o retângulo de toque do Tiro ganha do fogão.

Também sumiram da Casa a porta para o Sítio e 13 enfeites que o jogador ganha ou compra (commit e4d18ad3).

## Partes

| Parte | O que é | Arquivo | Estado |
|---|---|---|---|
| 1 | Andar liso, lugares de parar, toque no fogão | `01_ANDAR.md` | feita (vale para todos os mundos) |
| 2 | Tiro e Laís ilustrados, montados por peças que se mexem | `02_BONECOS.md` | feita (só a Casa usa) |
| 3 | Casa maior, com a porta e os enfeites de volta | `03_CASA.md` | feita; publicada em 24/12/2026 |
| 5 | Laís desenhada quadro a quadro (andar e virar) | `04_LAIS.md` | feita em 25/12/2026 (só a Casa usa); falta o OK do Vitor para publicar |
| 6 | Tiro bebê desenhado quadro a quadro (andar, virar e gestos), na Casa e no Sítio | `05_TIRO_BEBE.md` | feita em 25/12/2026 na branch `claude/project-thread-i71mtq`; falta o OK do Vitor para publicar |
| 4 | Outros mundos | a escrever | espera o OK do Vitor na Casa |

Regras: implementação em subagentes Sonnet, revisão de quem planejou; testes no nível `etapa`; nada publicado sem o
Vitor pedir; créditos do Scenario anotados aqui.

## Créditos do Scenario

| O quê | CU |
|---|---|
| Folha do Tiro filhote (16 desenhos, 2048²) | 5 |
| Tiro jovem (9 poses) e adulto (9 poses) | 10 |
| Laís (14 desenhos) | 5 |
| Casa grande: pintura e retoque do céu | 10 |
| Enfeites (16 desenhos) | 5 |
| Móveis em alta (12 desenhos) | 5 |
| **Total** | **40** |

Fora desta tabela: Laís quadro a quadro (ver `04_LAIS.md`) e Tiro bebê quadro a quadro, **444 CU** (guia 10, doze
clipes de 31 e três testes jogados fora; detalhe em `05_TIRO_BEBE.md`).

## Como refazer o vídeo

`game/tests/house_video.gd` (roteiro, não é teste) filma a sala de verdade: `--cena=comeco` (filhote, carinho da Laís,
fogão), `--cena=completa` (adulto, parede de lembranças, porta, Casa de longe) e `--cena=lais` (ela anda para todos os
lados, a câmera chega perto, aceno e carinho no Tiro). Com `--fixed-fps 60` e
`--quadros=<pasta>` grava um JPG por quadro, em 720×1560, para juntar depois num MP4.
