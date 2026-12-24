# Lagoa viva e briga nova no jogo (em andamento, 24/12/2026)

O Vitor aprovou no laboratório (`tools/lab_briga/`): briga de três cores, lagoa viva, joystick e seis ajudas. Menus de isca/ajuda e
Tiro com a vara foram refeitos na página depois disso e esperam a opinião dele. **Publicar no jogo ainda pede um OK dele.**

## Pronto
- `tools/lab_briga/motor.js`: brigas dos 22 peixes (13 novas), `diffOf` (0 calmo a 2 bravo), jeito por rodada, `safe` (aula).
- `tools/lab_briga/exportar.js`: leva os números para `game/data/lake_fishing.json` (seções `call`, `duel`, `helps`);
  `--tracos` grava as partidas de conferência em `game/tests/data/lake_traces.json`.
- `game/scripts/state/`: `lake_rng.gd`, `lake_call.gd` (lagoa), `lake_duel.gd` (briga), `lake_fishing.gd` (plano + `Run`:
  lake → fight → caught/escaped, `result`, `replay`, `settle`). `lake_port_test`: PASS (44 partidas iguais às do laboratório).
- `lake_fishing.json` schema 2: `levels[].diff` 0,3 a 1,75, três peixes por fundo + fila de 5, bolhas menores, raridade 66/26/6/2.

## ATENÇÃO: o jogo NÃO compila neste ponto
As telas e o `GameState` ainda usam a API antiga (`Run.misses`, `Swimmer`, `plan.fish[i].ok`, `bands`, `rods.depth`, `LakeDuel.used_for`).

## Falta, nesta ordem
1. `GameState` (seção Pesca v2): `_lake_legend` e `_add_animated_bubble` com o plano novo; `lake_hook(i)` pela isca do fundo do peixe
   (`bait_of`); `lake_finish` sem `misses`; motivos de fuga novos (off, edge, idle, red, free, far, time) com "Tente com: ...";
   `perfect_xp_mult` 2,4 → ~1,6 (3 patinhas = nenhum nó perdido). `Database._lake_problems` sem golpes antigos.
2. Tela, cópia de `lagoa.js`, `tela.js`, `tiro.js`, `banca.js` e `demos.js` comparada foto a foto; a arte vem de
   `preparar.py` e mora no pacote `lagoa`. Trocar a isca usa `Run.set_bait` (a mesma lagoa); a minhoca gorda pede plano novo.
   A boia escolhida aparece onde a linha entra na água.
3. Almanaque ("Para chamar" = desenho da dança, "Para vencer" = mini-demonstração), aula da vovó (`tutorial`: lambaris, sem perder),
   DEV de escolher peixe (`Run.start_fight`).
4. Robôs (`lake_bot.gd`, `lake_play.gd`), testes da lagoa, capturas, CLAUDE.md = AGENTS.md, ROADMAP; apagar o que sobrar da v2 antiga.

Arte: o Scenario bateu no limite do plano (1500 CU). Faltam só as caras de frente dos 13 peixes novos.
