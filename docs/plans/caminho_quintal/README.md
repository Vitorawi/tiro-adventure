# Caminho do quintal

Pedido do Vitor (28/12/2026): jogou meio dia e fez tudo o que o Dentinhos pede; o jogo "só apresenta as mecânicas e acaba".
Quer fases de verdade nas brincadeiras, como um mapinha, somando estrelas. Esta é a primeira parte: só as brincadeiras.

## O que ele decidiu

- Gostou das estrelas: a pessoa pega estrela onde gosta mais.
- O Show de truques fica SEPARADO do caminho.
- Chefes ficam para depois; por enquanto só a porteira.
- Aprovou o protótipo e pediu no jogo "com a barra de ícones embaixo, amadeirado, confy, bem amigável e dinâmico".

## Como é

- 20 fases numa trilha: Bolinha 1, Chuva 1, Bolinha 2, Chuva 2... até o nível 10 de cada uma.
- Cada fase guarda até três estrelas: as patinhas da melhor partida. Uma estrela abre a fase seguinte.
- A cada 5 fases há uma porteira com baú. Ela pede o total de estrelas: 8, 18, 30 e 42 (de 15, 30, 45 e 60 possíveis).
  O baú paga uma vez: 20, 30, 40 e 60 moedas.
- Tocar numa fase aberta mostra o balão com Jogar. Fase fechada só explica. Dá para rejogar qualquer fase aberta.
- Ao sair da partida a tela volta ao caminho, as estrelas novas saltam e o Tirinho anda até a fase da vez.
- A aba Progresso (`YardProgress`) mostra as estrelas de cada canto e as bolinhas, cestinhos e fantasias já ganhos. A Corrida e o Pega no ar, que não têm níveis, saíram do menu (31/12): a história e o Para crescer os abrem direto (`play:run`, `play:air`).
- Caixa em moldura de madeira com flores só nos cantos (`moldura.webp`), fases em tocos (`pecas2.webp`): "padrão comfy e fazenda", sem voltar ao excesso de detalhe no chão.

## Visual do primeiro trecho (31/12/2026)

- Pedido dele: por partes, primeiro só o quintal, até o primeiro portão; bem animado, aconchegante, no estilo do jogo e lembrando o Sítio.
- Ele achou a primeira pintura detalhada demais ("ruim para ver", "cara de jogo antigo") e pediu limpo e moderno. **Vale para os próximos trechos:** gramado liso, trilha clara e larga, no máximo uns seis enfeites no trecho, todos na beirada.
- Uma pintura só (`trecho1.webp`, 700×1400 na medida de `PART`), quase na caixa inteira; o alto é uma pílula creme por cima dela. Fases = botões redondos lisos: caramelo (feita), dourado (a vez), cinza claro (trancada), com o número na lateral.
- Mexe pouco e devagar: copas, laguinho, sombra de nuvem, um coelho, sapo, patinho, duas borboletas, névoa e plaquinha. Com Menos animação fica parado.
- Ao voltar de uma fase: as estrelas saltam, o Tiro anda pela trilha e o cadeado seguinte cai. Porteira: tocar abre as folhas e o baú pula.
- Próximo trecho: pintar a continuação (a trilha entra embaixo onde esta sai em cima) e juntar as posições.
- Arte: `tools/caminho_quintal_art.py`; cena viva: `scripts/ui/yard_path_scene.gd`; shader `path_scene.gdshader`.

## Onde está

| O quê | Onde |
|---|---|
| Regras | `GameState`, bloco "Caminho do quintal": `yard_path`, `yard_stage_stars/open/error/level`, `open_yard_gate` |
| Números | `data/growth.json → week_play.path` (`per_gate`, `gates[{stars, coins, name}]`) |
| Tela | `scripts/ui/yard_path.gd` (`YardPath extends PlayBox`) |
| Volta da partida | `PlayBox.back_to_path`, `YardPlay._close` |
| Save | `week.play.path_stars` ("ball:3" → estrelas) e `path_gates`; sem `SAVE_VERSION` novo |
| Teste | `tests/yard_path_test.gd`; fotos e filme `tests/yard_path_shots.gd -- --movie` |

Quem já jogava: cada nível já passado vale 2 estrelas. Uma fase só abre se a anterior tiver estrela, então quem subiu só
a Bolinha joga a Chuva para destravar o resto.

## Os quatro trechos (31/12/2026)

Quintal (1 a 5), Jardim (6 a 10), Beira do rio com ponte (11 a 15) e Pomar (16 a 20), no estilo que ele aprovou: gramado liso e enfeites só na beirada. A trilha de um trecho continua na do outro sem emenda; o de cima fica atrás do portão. Depois da fase 20, névoa e a placa "Mais fases em breve!".

## Escolhas provisórias, fáceis de mudar

| O quê | Hoje | Onde |
|---|---|---|
| Patinhas do Dentinhos | 3 (eram 6) | `growth.json`, `teething` → `days` |
| Estrelas do Dentinhos | 25 | `growth.json`, `teething` → `stars` |
| Portões | 8, 18, 30, 42 | `growth.json` → `week_play.path.gates` |
| Metas do capítulo 10 | fase 3, fase 5, portão | `quests.json` |

## O que falta decidir

- Os números de verdade, depois que ele jogar.
- Se as estrelas da pesca (`lake_stars`, branch `claude/project-thread-kla6in`) somam no mesmo pedido de estrelas do crescer. Sugestão da conversa da pesca: somar. Ao juntar, manter a linha `lake_stars` em `_sync_path_stats`.
- Chefes na quinta fase de cada trecho.
- Ver no iPhone de verdade.

## Na história e no crescer (31/12/2026)

## Seis trechos e 30 fases (02/01/2027, branch `claude/project-thread-71pvwn`)
Vale sobre "20 fases" e "quatro trechos" acima. Entraram **Outono** (21 a 25) e **Noite** (26 a 30), com folhas caindo (`leaves`) e vaga-lumes (`glow`) desenhados no `YardPathScene`; a névoa do alto usa a cor do último trecho (`sky`). Portões: 8, 18, 30, 42, 54 e 64 (baús 20, 30, 40, 60, 80 e 100). As fases 1 a 13 não mudaram. Pinturas no Scenario: outono `asset_A6LMn6xUSAJaXDST1EECewzW`, noite `asset_jzBVKgEVNRsoX4b2dWkujNxB` (espelhada), com o trecho 1 de referência. A aba Progresso mostra os seis cantos (`PAINTED` 6).

**Quintal na história e no crescer (31/12/2026, só na branch, esperando o Vitor ver).** Pedido do Vitor: missões do tipo "chegar até a fase 3" e "abrir o portão", e estrelas no lugar do "brincar" para crescer; os números são provisórios ("depois a gente faz a conta"). Capítulo 10: `week_fetch` = chegar à fase 3, `week_rope` = fase 5, e a missão nova `week_gate` (ordem 50, antes do show) = juntar 8 estrelas e abrir o portão. Dentinhos: o pedido `stars` (10, `total: true`) entrou no lugar de `play` (8) e `catch`; o Filhotinho e as fases de Aventureiro em diante não mudaram. **Contadores calculados** `path_stage`, `path_stars` e `path_gate` (`GameState._sync_path_stats`, antes de conferir as missões): nunca some neles à mão; em teste e DEV use `_dev_path(contador, alvo)`. Para trocar um número, mude só o `target` em `quests.json` ou o `qty` em `growth.json`. Nenhum pedido pode passar do trecho já pintado (fase 5, 15 estrelas, 1 portão): o `yard_path_test` cobra, suba o limite lá ao pintar outro. Quem já fez o show recebe `week_gate` sem prêmio (`_migrate_yard_objects`); `SAVE_VERSION` 47. No jogo a palavra é "portão". Fotos `tests/yard_story_shots.gd`.

## Objetivo de cada fase e medidas (31/12/2026)

| Fase | Conta | 1, 2 e 3 estrelas |
|---|---|---|
| 1 | balões (pontos) | 7, 19, 31 |
| 2 | petiscos no pote | 26, 49, 55 |
| 3 | patinhos (pontos) | 8, 16, 27 |
| 4 | torres altas | 1, 3, 5 |
| 5 | quiques no trampolim | 1, 3, 8 |
| 6 | morangos no pote | 5, 9, 15 |
| 7 | ursinhos no bosque (pontos) | 4, 12, 21 |
| 8 | petiscos dourados (noite) | 2, 5, 10 |
| 9 | vagões do trenzinho na estação (pontos) | 7, 12, 24 |
| 10 | pedidos do Tiro (arco-íris) | 1, 2, 4 |

**Longe vale mais (pedido do Vitor, 31/12/2026).** Nas fases da Bolinha que contam pontos, acertar na fileira da frente vale 1, no meio 2 e no fundo 3 (`yard_ball.json → goal_worth`, conta em `YardBall.worth`). O anel da mira mostra quanto vale. No trampolim cada quique conta 1; na Chuva nada mudou.

**Aviso no começo.** Toda fase com objetivo abre com um aviso que explica o desafio (`YardGoal.Intro`, frase em `goal.how`, nós `PhaseIntro`, `IntroWorth`, `IntroTap`). O relógio só anda depois. Fase ainda sem estrela espera até 9 s, já jogada 3,5 s, e um toque começa na hora.

**Toda fase dura 35 segundos** (pedido do Vitor, 31/12/2026; antes 50 na Bolinha e 45 na Chuva). As metas, os pontos das fases 11 a 20 e os desafios do dia foram refeitos para esse tempo.

Robôs, 24 partidas por fase:

| Quem joga | Portão (8) | 15 | Dentinhos (25) |
|---|---|---|---|
| Bem | 3 partidas, 3 min | 6 | 9 partidas, 8 min |
| Mais ou menos | 4 partidas, 3 min | 7 | 12 partidas, 10 min |
| Devagar | 7 partidas, 6 min | 11 | 25 partidas, 21 min |

A conta inclui as fases 11 a 13, que o segundo portão (18) abre e que ainda contam pontos. Quem joga devagar depende de voltar a fases antigas.

## Tutorial (01/01/2027)

**Tutorial do caminho do quintal e de pular dias (01/01/2027, só na branch `claude/project-thread-f2m6em`, esperando o Vitor ver).** Pedido dele: um tutorial caprichado de tudo que é novo. A Laís explica o caminho uma coisa por visita, um toque por fala (até 44 letras), e quem age é a pessoa: a fase e as estrelas, tentar de novo, o total de estrelas, abrir o portão, o canto novo, como as estrelas ajudam a crescer (Tiro de hoje + próximo a lápis + barra), pular um dia e a aba Progresso. Quem conduz é o `PathGuide` (`scripts/ui/path_guide.gd`, filho da `YardPath`), falas em `week_story.json → path_lesson`, marcas `path:<lição>` em `progress.seen`; quem já jogava não ouve o começo. O aviso do desafio de cada fase continua no `YardGoal.Intro`. Pular dias também é lição da página do crescer (`growth_lesson.skip`, marca `ui:star_skip`, `LessonGuide`). Nada escurece. Em teste ou captura que abre o caminho, desligue com `load("res://scripts/ui/path_guide.gd").set("enabled", false)`. Teste `path_guide_test` (`-- --shots`, `-- --movie`). `SAVE_VERSION` 47.
