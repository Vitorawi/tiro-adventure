# Etapa A — a horta no mapa

**Entregar:** `PlotView`, `FarmFx`, `FarmHands` e os ganchos na `RoomView`, iguais ao protótipo aprovado. A caixa de sementes é da etapa B (outra pessoa, ao mesmo tempo): só chame `SeedBox.open/current/is_open_for/close`.

## Ler antes

1. `docs/plans/horta/JOGO.md` inteiro (contrato) e `docs/plans/horta/README.md` (o que foi aprovado).
2. Protótipo, em `build/horta_prototipo/app.js`: `mk/open1/seat/dress/size/rail/thirst/ripe` (canteiro), `sow/water/reap` (ações), `spark/leaves/clods/splash/draw/drawBasket/stepVeg/land/stepBasket/leave/hopTo` (o que voa),
   `holdCan/dropCan/stepTool` (regador), `tick`, `look/drawTag` (tempo), `shelf` (botões), `drag`, `waterAll/reapAll`, `hit/brush/touch/lift/tap` (gestos), `sale/askBuy/closeBuy` e o `onclick` da compra. CSS: `.plot`, `.pl`, `.drop`, `.sign`, `#tag`, `.care`, `#buy`, `#cnt`.
3. `game/scenes/levels/room/room.gd`: `_spawn_objects` (parte `plot`), `_refresh_object`, `_update_plot`, `_target_at`, `_use_hit`, `_gui_input`, `_handle_tap`, `_tap_balloon`, `_on_plot_tapped` até `plot_diamond`, `plot_indices` até `_water_fx`, `_build_recenter_button`, `week_tutorial_rect`.

## Fazer

1. **`PlotView`**: camadas e estados do contrato. Vento, molas e pulinhos só com a sala à vista e sem `Motion.reduced`. `refresh()` é chamado 8 vezes por segundo e a cada `state_changed`: compare com o que já está desenhado e não recrie nada.
   O progresso desenhado persegue `GameState.plot_growth` (regar anima o salto em 0,7 s; crescer sozinho é contínuo). Troca de fase com o pulinho e duas folhas. Água abrindo em círculo: shader pequeno em `assets/shaders/`.
   Primeira vez que a sala aparece: estado final direto, sem animação.
2. **`FarmFx`**: porte do desenho único. Dois passes do cesto (fundo, legumes, frente). Números iguais aos do protótipo.
3. **`FarmHands`**: gestos, `CanButton`, `BasketButton`, etiqueta do tempo, compra do próximo canteiro.
   - Compra: até `Database.farm.week_extra_until` usa `GameState.buy_shop_item("week_plot")`; depois `GameState.buy_plot(index)`. Sem moedas: balança e avisa "Faltam N moedas". Comprou: a placa sai voando e o canteiro cai (`drop_in`).
   - `Events.items_gained` da colheita: hoje o `CollectFx` mostra "+2" voando. Com o cesto isso não aparece mais; emita só as moedas (se houver). Com `Motion.reduced`, volte a emitir como hoje e sem cesto.
   - A estrela do protótipo sai quando o Tiro ajudou (recebeu mais do que `plot_job.yield`).
   - O `RecenterButton` da sala hoje fica atrás da barra de abas: suba para ficar acima do lugar do cesto.
4. **Ganchos na `room.gd`** (o mínimo): os canteiros passam a usar `PlotView`; `_gui_input` pergunta primeiro ao `FarmHands.handle`; `open_plot_tray` abre a `SeedBox` (vazio), a etiqueta (crescendo) ou só leva a câmera (pronto, sem colher sozinho quando `harvest_on_open` é falso);
   tocar em canteiro fechado que não está à venda não faz nada. Tire o uso de `Crop`, `Indicator`, `FarmDock` e `PlotTray.care` da sala. **Não apague** `farm_dock.gd`, `plot_indicator.gd` nem funções do `PlotTray`: isso fica para o fechamento.
5. **`frame_plots(top_y, bottom_y)` / `unframe_plots()`**: move só o necessário (e afasta o zoom só se não couber) para todos os canteiros abertos, com 60 px de planta acima, ficarem entre as duas alturas; `unframe_plots` volta para onde estava, se a pessoa não mexeu na câmera no meio.

## Provar

- `game/tests/farm_view_test.gd` novo (registre em `tools/test_areas.json`: `suite` e áreas `farm` e `world`): cada estado mostra as camadas certas; regar muda a terra e o salto; regar e colher passando o dedo por três canteiros com toque real (`root.push_input`); começar fora de planta move a câmera; pinça não colhe; colheita parcial mostra "×N" e nada se perde; compra do próximo canteiro; `Motion.reduced`.
  Curto: até 60 s.
- `game/tests/farm_view_shots.gd` (capturas, não é teste): começo com dois canteiros, cinco com sede, tudo pronto, nove misturados, regando, colhendo (3 momentos), cesto cheio, compra. Em 360x780, 390x844 e 412x915. **Abra as imagens e compare com as do protótipo** antes de dizer que está pronto.
