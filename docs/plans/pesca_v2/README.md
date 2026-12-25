# Pesca da lagoa: a lagoa viva e a briga de três cores

Aprovada pelo Vitor no laboratório (`tools/lab_briga/`, página em canvas) e levada para o jogo em 24/12/2026. Vale sobre tudo que veio antes
(`docs/plans/pesca/` e os documentos 01 a 09 desta pasta, que ficam só como história).

**Dourada = siga · Azul = toque rápido · Vermelha = tire o dedo.** Toda palavra na tela é um verbo do dedo, uma por vez; quem anda no caminho é a
isca, nunca o dedo; o dedo não tampa o que importa.

## Uma pescaria
1. **Lagoa.** A isca pende da vara. Encostar faz nascer um joystick embaixo do dedo e a isca desce macia. Perto de um peixe que gosta dela, ele
   dança: um caminho de bolinhas douradas com a patinha na frente. Leve a isca atrás da patinha até o fim (se ele encarar, solte).
2. **Mordida.** A patinha azul vira um botão: toque para fisgar.
3. **Briga.** Argola na patinha enche o anel azul; cheio, cada toque puxa a linha até o tempo acabar; vermelha, dedo fora. Cada peixe tem um jeito
   (pula, vai e vem, some no lodo, salta, cabo de guerra, gruda, engana, roda, choque) e alguns trocam de jeito a cada rodada.
4. **Cartão.** Pegou: tamanho, patinhas, prêmios. Escapou: o motivo numa linha e a ajuda que resolve.

**Isca = fundo:** minhoca no Raso, massa no Meio (molinete), isca artificial no Fundo (vara do pescador); trocar é tocar no cartão, na hora. A vara é
sempre a melhor que a pessoa tem. **Ajudas** (uma por vez, cada uma facilita uma parte): Boinha, Chumbada, Anzol, Vaga-lume, Girador, Linha de aço.

## Onde está cada coisa
| O quê | Onde |
|---|---|
| Plano da pescaria, `Run`, replay, resultado | `scripts/state/lake_fishing.gd` |
| Lagoa (isca, peixes, dança, mordida) | `scripts/state/lake_call.gd` |
| Briga | `scripts/state/lake_duel.gd` |
| Números (dança, briga, ajudas, níveis, raridade) | `data/lake_fishing.json` (gerado de `tools/lab_briga` por `exportar.js`) |
| Catálogo (peixes, varas, iscas, ajudas, lendas, textos) | `data/fishing.json` |
| Regras, entrega e save | `game_state.gd`, seção Pesca v2 (`start_lake_cast` → `lake_hook` → `lake_finish`) |
| Tela | `scripts/ui/lake_game.gd` (casca), `lake_scene.gd` (nó que desenha), `lake_lagoon.gd`, `lake_bench.gd`, `lake_fight.gd` |
| Peças da tela | `lake_pen.gd` (pincel), `lake_pup.gd` (Tiro com a vara), `lake_fx.gd`, `lake_art.gd` + `data/lake_art.json` |
| Painéis | `lake_hud.gd`, `lake_helps.gd` + `lake_demos.gd`, `lake_result.gd`, `lake_tutorial.gd` (balão da vovó) |
| Almanaque | `fish_almanac.gd`, `fish_almanac_trick.gd` (o caminho e a briga de verdade em miniatura) |
| Arte | `assets/sprites/ui/lake/` (pacote `lagoa`), feita por `tools/pesca_v3_art.py` e `tools/pesca_frentes.py` |

## Mexer na dificuldade ou num jeito de peixe
Mude no laboratório (`tools/lab_briga/motor.js` ou `lago.js`), meça com `robo.js`/`robo_lago.js`, rode `node tools/lab_briga/exportar.js --tracos` e o
`lake_port_test`, que refaz no jogo as 44 partidas gravadas. Medida no jogo: `tests/lake_measure.gd -- --bot=vitor --zona=raso`.

## Conferir
- Testes: `lake_port_test` (motor igual ao laboratório), `lake_fishing_test`, `lake_duel_test`, `lake_state_test`, `lake_game_test` (tela com toque de
  verdade), `fish_almanac_test`, `fishing_*_test`, `legend_rewards_test`, `secret_stew_test`. Pescar em teste ou robô: `tests/helpers/lake_play.gd`.
- Folhas de quadros: `tests/lake_film.gd` (a cena), `tests/lake_cards_film.gd` (painéis), `tests/almanac_film.gd`.
- DEV → Pesca → "Testar um peixe" abre qualquer um, calmo, normal ou bravo, sem gastar nada.
