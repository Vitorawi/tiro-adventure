# Corrida do quintal (três pistas)

Pedido do Vitor (02/01/2027): refazer a corrida no padrão novo dos joguinhos, com três pistas, "referência Subway Surfers", pular, abaixar, um tutorialzinho, desenhos bonitos, casando com o cenário. Só o Tiro bebê por enquanto. Vale sobre a Corrida antiga (obstáculos de lado, `yard_arcade_finish("run")`).

## Como se joga
- O Tiro corre sozinho, de costas, na estradinha do Sítio. Deslizar para o lado troca de pista, para cima pula, para baixo abaixa (no ar, desce na hora). O gesto vale em qualquer lugar da tela, sem soltar o dedo.
- Junta cenouras, morangos e ossos; as letras T-I-R-O completam um bônus; o ímã puxa tudo. Fardos de feno com rampa são um segundo andar.
- Bater tira um coração: ele senta tonto e volta piscando. Sem corações, a partida acaba com o que já juntou.
- Cada nível traz uma novidade (cerca baixa, varal, barril, galinha, fardo rolando...).
- Aula na primeira vez: lado, lado, pular, abaixar. A cena espera o gesto, a mãozinha mostra, nada se perde. Dispensa quando o gesto é feito.
- Estrelas: 1 = chegar; 2 e 3 = pontos (ou petiscos, nas fases com objetivo). No placar, estrela pela metade fica apagada até ser ganha.

## Onde aparece (decisão do Vitor)
Abre depois do primeiro portão do caminho. No segundo trecho aparece um pouco (fases 7 e 10); depois do segundo portão os três jogos ficam misturados (12, 15, 17, 20). Quem já está no passo `farm_run` da história não fica preso (`growth.json → week_play.opens.run.or_stat`).

## Onde está
| O quê | Arquivo |
|---|---|
| Regras (puro, 1/60, `plan/new_run/replay`) | `game/scripts/state/yard_run.gd` |
| Números, níveis e trechos | `game/data/yard_run.json`, GERADO por `tools/corrida_dados.py` |
| Tela, gestos, aula, placar | `game/scripts/ui/yard_run_game.gd` |
| Mundo desenhado | `game/scripts/ui/yard_run_stage.gd`, `yard_run_ground.gdshader` |
| Arte | `tools/corrida_art.py` → `ui/yard/run/`, medidas em `data/yard_run_art.json` |
| Tiro de costas | conjunto `game` (`run_back`, `tools/tiro_jogo_art.py`), cena `run` em `data/dog_scenes.json` |
| Robô | `game/tests/helpers/yard_run_bot.gd` (`perfect/good/medium/careful`) |
| Testes | `yard_run_test`, `yard_run_ui_test` |
| Fotos e filme | `tests/yard_run_shots.gd` (`-- --movie=aula` ou `--movie=jogo --level=N --skill=good`) |

O Tiro só se mexe com quadros desenhados: nunca esticar nem inclinar.

## Medido
Jogador comum chega às 25 estrelas do Dentinhos em 12 partidas (10 min), devagar em 17 (14 min): igual a antes da corrida entrar.

## Falta
iPhone de verdade (fluidez e sensibilidade do gesto) e os outros corpos do Tiro (a branch do Dentinhos traz as poses dele; falta a corrida de costas).
