# Etapa B — a caixa de sementes

**Entregar:** `SeedBox` igual ao protótipo aprovado, ligada à casca e ao guia. O mapa (`PlotView`, `FarmFx`, `FarmHands`, `room.gd`) é da etapa A (outra pessoa, ao mesmo tempo): use pelo contrato e **não edite esses arquivos**.

## Ler antes

1. `docs/plans/horta/JOGO.md` inteiro (contrato) e `docs/plans/horta/README.md` (o que foi aprovado).
2. Protótipo, em `build/horta_prototipo/app.js`, bloco "caixa de sementes": `makeBox/slideTo/turn/camTo/liftFor/aim/openBox/closeBox/soon/nearest/tapCard` e o `view.onpointerdown`. CSS: `#box`, `.pk`, `#aim`, `#tabs.down`, `.dots`.
   Fotos: `C:/Users/Vitor/AppData/Local/Temp/claude/s/938257409408/scratchpad/horta/fotos/caixa2_1_aberta.png`, `caixa3_1_pedido.png`, `caixa3_4_tres.png`.
3. `game/scripts/ui/frame_panel.gd` e `game/scripts/ui/farm_dock.gd` (como um painel vive na casca, esconde a linha 2 e a barra do mundo, e fecha), `game/scripts/ui/plot_tray.gd` (`seed_entries`, `dock_seed_entries`, `lock_caption`), `game/scripts/ui/places.gd` (`goal_target`, `quest_target`).

## Fazer

1. **`SeedBox`**: medidas do protótipo em px lógico (352 de largura, cartões 94×108 com 7 de folga, alturas 162/276/318, página de 303). Tela mais larga: centralizada. Arte em `assets/sprites/ui/horta/` (`box1..3`, `card*` com 8 px de folga em volta, `card_tint` tingida pela cor da cultura,
   `clock`, `lock`); X e setas podem usar `ui/cook_v2/cv_close.png` e `cv_arrow.png` se ficarem iguais ao protótipo. Fonte da madeira (`HomeUi.theme/FONT`). Filtro `LINEAR_WITH_MIPMAPS`.
2. **Gesto no cartão**: parado = planta; de lado = troca de página com encaixe e resistência nas pontas; para cima = carrega a planta e semeia por onde passar (use `room.plot_at`, `GameState.plant_error`). Use o mesmo cuidado com dedo e mouse emulado das outras telas (`_gui_input` com `InputEventMouse*`).
3. **Marca** `SeedAim` no mundo (anel + seta de `areas/farm/horta/`), pulando de canteiro em canteiro. Regras do milho e do "mais perto" no contrato.
4. **Plantar**: `view.hold = true`, `FarmFx.dive` do cartão até o canteiro e, ao chegar, `room.plant_plot`. Toques rápidos seguidos nunca plantam dois no mesmo lugar. Com `Motion.reduced`: planta na hora.
5. **Trocar a semente errada**: com a caixa aberta, tocar num canteiro plantado nesta abertura e escolher outra troca a planta. Crie no `GameState` `replant_error(index, crop)` e `replant(index, crop)`: só para plantio desta abertura, ainda não regado e com menos de 2 minutos; devolve a semente da rotina se tinha sido usada e desfaz o contador `plant:<antiga>`.
6. **Casca**: abrir esconde a linha 2 do HUD, a barra do mundo e a barra de abas (ela desce em 0,3 s; ao fechar, sobe). `main.gd`: acrescente só o necessário (por exemplo, um jeito de deslizar as abas) e troque `FarmDock` por `SeedBox` em `_row2_hidden`. O aviso (`notice_bottom`) fica acima da caixa.
   Fecha com X, toque fora, Esc, folha, viagem, troca de tela e sozinha quando acabam os vazios (0,76 s depois do último toque). Uma caixa por vez.
7. **Guia** (`week_tutorial.gd`, `week_tutorials.json`): só as lições `garden` e `wheat_plant` e as três citações a `FarmDock`. Agora: "Toque num canteiro vazio." → `Tile_<cultura>` "Toque na cenoura." / "Toque no trigo." (sem gesto de arrastar; se a planta estiver em outra página a caixa já abre nela) → `@harvest` "Passe o dedo para colher.". Atualize o `text` dessas lições.
8. `PlotTray.seed_icon` passa a devolver `Database.produce_texture(crop)` (com o ícone do item como reserva): estufa e painéis ganham o desenho novo.

## Provar

- `game/tests/seed_box_test.gd` novo (registre em `tools/test_areas.json`: `suite` e áreas `farm`, `week`): 3, 11 e muitas culturas (dicionário em memória) dão 1, 2 e N páginas; ordem por tempo e uma trancada só; toque real planta no canteiro marcado e a marca anda; arrastar troca a página; puxar semeia vários; milho só no canteiro 8; página do pedido; troca da semente; seis toques rápidos = seis canteiros; fecha sozinha e pelos outros caminhos; `Motion.reduced`. Curto: até 60 s.
- `game/tests/seed_box_shots.gd` (capturas, não é teste): 3, 11 e muitas, pedido com rosto, trancada, plantando, segunda página, puxando. Em 360x780, 390x844 e 412x915. **Abra as imagens e compare com as do protótipo** antes de dizer que está pronto.
