# Etapa C — fechamento

As etapas A (mapa) e B (caixa) estão prontas e revisadas. Falta tirar o que elas substituíram e deixar os testes contando a história certa.

## Tirar

1. Arquivos (com os `.uid`): `game/scripts/ui/farm_dock.gd`, `game/scripts/ui/plot_indicator.gd`, `game/tests/farm_dock_test.gd`, `game/tests/farm_tray_shots.gd`.
2. `game/scripts/ui/plot_tray.gd`: ficam só `seed_icon` e `lock_caption` (usados por `sheet_builder.gd`, `station_tray.gd` e `seed_box.gd`). Se `PlotTray.last_crop` só for gravado e nunca lido, sai também do `seed_box.gd`.
3. `game/scenes/levels/room/room.gd`: `dock_plot_tap`, `dock_closed`, `_lift_for_dock`, o parâmetro sem uso `_plant_now` de `open_plot_tray` (e quem o passa), o comentário órfão "Onde fica a base da planta" no topo e as linhas em branco repetidas que sobraram.
4. `game/scripts/util/perf_recorder.gd`, `tools/list_texts.ps1`, `tools/test_areas.json`: citações ao que saiu.
5. `game/assets/sprites/ui/home/farm_*.png` e `areas/farm/crop_*.png`, `crops.json → sprite`, `config.json → farm.sprout`, `Database.crop_texture/farm_texture`: **só** o que ficou sem nenhum uso no jogo, nos testes e nas ferramentas.
   Em dúvida, deixe e diga no relatório. `farm_lock.png` e `farm_slot_lock.png` são de outras telas: ficam.

## Acertar

6. `main.gd`, `notice_bottom`: quando o balão "Mais um canteiro" estiver aberto, o aviso fica acima dele, como já é feito com a caixa. Use `FarmHands.screen_top()` da sala à vista (o `%WorldsScreen` sabe qual é a sala atual). Mude só essas linhas.
7. Marcas de desempenho novas com `PerfRecorder.begin()/end()`: `farm.fx_draw`, `farm.fx_step`, `farm.box_open`, `farm.box_rebuild` (molde nos usos existentes).

## Testes que citam o que saiu

`tray_test` (parte da horta), `balloon_test` (trava esperando o balão do canteiro), `silo_test`, `text_budget_test`, `world_life_test` (placa `sign_plot_4`), `ui_tour`, `silo_shots`, `world_pin_test`.
Cada coisa que o teste antigo provava continua provada, do jeito novo (silo cheio na colheita, colheita parcial, "Ir" de uma planta abrindo no lugar certo, toque em canteiro crescendo, orçamento de texto da caixa).
Não afrouxe nem apague uma prova só para passar; se ela não faz mais sentido, diga qual e por quê.

## Provar

Um de cada vez, com `tools/run_godot_test.ps1`: `content_test`, `texts_test`, `farm_view_test`, `seed_box_test`, `tray_test`, `balloon_test`, `silo_test`, `text_budget_test`, `world_life_test`, `world_pin_test`, `station_tray_test`, `ui_style_test`,
`week_tutorial_test`, `praca_ch16_test`, `farm_week_test`, `partial_collect_test`. Falhas que já existiam antes desta mudança: confirme com `git stash`? **Não.** Confira pelo motivo da falha e diga qual é; não conserte coisa de fora da horta.
