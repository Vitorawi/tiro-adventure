# Horta nova no jogo: contrato entre as peças

O desenho e o comportamento já estão **aprovados** no protótipo. Aqui está como cada parte entra no Godot. Em dúvida de número, curva ou tempo, vale o código do protótipo:
`build/horta_prototipo/app.js` e `build/horta_prototipo/index.html` (CSS). Para ver rodando: `LIMITE=40 py -X utf8 build/horta_prototipo_fontes/ver.py teste cheia:900 plantar:1500`
(fotos em `C:/Users/Vitor/AppData/Local/Temp/claude/s/938257409408/scratchpad/horta/fotos/`).

## Unidades

- O protótipo é uma tela de 360 px com a sala em zoom 0,79, que é o zoom inicial do Sítio (`rooms/farm.json → initial_zoom`).
- Coisa que mora **no mapa** (canteiro, planta, gota, placa): px do protótipo × `PlotView.PX` (= 1 / 0,79) = unidade da sala.
- Coisa que mora **na tela** (caixa, botões, cesto, legumes voando, regador): px do protótipo = px lógico. Se a tela for mais larga que 360, centralizar ou prender no canto certo; nunca esticar arte.

## Já pronto (não refazer)

- Arte: `game/assets/sprites/areas/farm/horta/` (canteiro em camadas, plantas `p_<cultura>_1..4`, montinho, `lip_*`, marcas do chão) e `game/assets/sprites/ui/horta/`
  (legumes `v_<cultura>`, caixa, cartões, cesto, regador, partículas). Geradas por `tools/horta_art.py` e `tools/horta_ui_art.py`. Arte em 3x; `card*`/`balloon` têm folga de 8 px em volta,
  `tool_*` 6 px, `aim_*`/`plus` 4 px, `spot` 3 px (sombra já incluída).
- Medidas: `game/data/farm_art.json`, lido por `Database.farm_art`. Mesmos nomes do protótipo: `stages` = `CUT`, `drop_lift` = `DROP`, `crops.<id>.scale/veg/base/lip/tint/stages` = `s/v/b/lw/k/MED`.
- Mapa: `rooms/farm.json` sem canteiros pintados no fundo e sem as sete placas "$" (gerador `tools/build_farm_figma.py`).
- Regra: `GameState.plot_growth(index)` = quanto a planta já cresceu para o DESENHO (0 a 1). Regar corta 30% do que falta, então ela dá um salto na hora.

## Peças

### `PlotView` (`game/scripts/world/farm/plot_view.gd`, Node2D)

Um canteiro. Filho do `Sprite2D` do canteiro (camada de trás): sombra, canteiro, terra seca, terra molhada e moldura verde do tempo.
Cria também dois nós irmãos no mundo: `plant` (ordena por Y no pé da planta: o Tiro passa na frente ou atrás) com sombra do pé, montinho, planta e terra na frente do caule; e `marks`
(z 2) com gota, "+", placa de preço e "×N".

```
static func of(sprite: Sprite2D) -> PlotView
func setup(plot_index: int, center: Vector2, world: Node2D) -> void
func refresh() -> void            # lê o GameState; anima só o que mudou (nunca na primeira vez, nunca com Motion.reduced)
func status() -> String           # o do GameState, mas "holding" enquanto `hold`
var hold := false                 # semente voando até aqui: não conta como vazio
var fresh := false                # plantado com a caixa aberta: só pede água depois que ela fecha
func set_boxed(on: bool) -> void  # caixa aberta: some gota, "+", placa e contorno
func hit_plant(point: Vector2) -> bool   # corpo da planta acima da terra (fase 3 em diante)
func kick(speed: float) -> void   # balança (mola do protótipo)
func wet_from(point: Vector2) -> void    # de onde a terra começa a escurecer
func pull(done: Callable) -> void # colheita: agacha, estica, some; `done` no instante em que os legumes saltam
func drop_in() -> void            # canteiro recém-comprado cai do alto e levanta poeira
func shake() -> void              # depósito cheio
```

Estados: fechado = nada (só o próximo à venda mostra contorno tracejado + placa com preço, quando `GameState.plot_can_buy(index)` e `index == GameState.unlocked_plots`);
vazio = canteiro + "+"; com sede = terra clara + gota; regado = terra escura; crescendo = fase pela tabela e moldura enchendo; pronto = fase 4 balançando, brilhinhos de vez em quando;
pronto com sobra (`job.partial`) = "×N".

### `FarmFx` (`game/scripts/world/farm/farm_fx.gd`, Control)

Tudo que voa, num desenho só (`_draw`), como o `canvas` do protótipo: torrões, folhas, respingos, anéis, brilhos, legumes, cesto e regador. Tela cheia, ignora toque, `z_as_relative = false`, `z_index = 8`.
Para de processar quando não há nada vivo.

```
func clods(at, n, power) / leaves(at, n) / splash(at, n) / ring(at, delay) / spark(at, delay) / seeds(from, to, delay)
func dive(texture, from: Vector2, target: Callable, size: float, done: Callable)   # planta do cartão até o canteiro; `target` devolve o ponto na tela a cada quadro
func burst(items: Dictionary, at: Vector2, star := false) -> void   # salta da terra e vai para o cesto; no máximo 10 desenhos por canteiro, o número conta todos
func can_to(at: Vector2) -> void / can_pour(seconds) -> void / can_away() -> void
var basket_hold: Vector2          # cesto na mão (INF = no canto)
func basket_busy() -> bool
signal basket_done                # chegou na Mochila
```

O cesto cheio vai em arco até a aba Mochila (`main` → `_faces["bag"].icon_center()`), solta `+N` e a aba dá o pulinho (`NavTab.reward_arrived`). Sem aba Mochila liberada, some no canto.

### `FarmHands` (`game/scripts/world/farm/farm_hands.gd`, Control)

As mãos na horta: gestos, os dois botões de canto, o tempo que falta e a compra. Filho da `RoomView` que tem canteiros.

```
func setup(room: RoomView) -> void
func handle(event: InputEvent, blocked: bool) -> bool   # true = o gesto é da horta; a câmera não mexe
func water_all() / reap_all() -> void                   # toque no botão
func look(index) -> void                                # etiqueta com o tempo que falta, 2 s
func open_sale() / close_sale() -> void
```

- O dedo que **começa** em planta pronta ou com sede usa a ferramenta e o primeiro canteiro decide qual das duas; em qualquer outro lugar a câmera anda como hoje. Dois dedos = pinça, sem gesto.
- Botões `CanButton` (canto esquerdo) e `BasketButton` (direito), acima da barra de abas, só aparecem quando há o que fazer. Toque faz em todos, um depois do outro; arrastar leva a ferramenta até o canteiro.
- Se os canteiros estiverem fora da tela, a câmera vai até eles antes.
- Regras só pelo `GameState` (`water`, `harvest`, `harvest_error`...). Um aviso por gesto quando o depósito enche. A rega arrastada mantém `begin_album_water_drag/end_album_water_drag`.

### `SeedBox` (`game/scripts/ui/seed_box.gd`, Control)

```
static func open(room: RoomView, index: int, focus: String = "") -> SeedBox
static func current() -> SeedBox / static func is_open_for(room) -> bool
func close(immediate := false) -> void
func aim_at(index: int) -> void
func pick(crop_id: String) -> void     # o toque no cartão
func turn(page: int, animate := true) -> void
var aim: int / var page: int
```

Nós com nome fixo: `SeedBox`, cartões `Tile_<cultura>` (mesmo nome de antes: o guia usa), `PagePrev`, `PageNext`, `PageDot_<i>`, `CloseBox`, `BoxTitle`, marca `SeedAim` (no mundo).
Filho da casca (`room.main_host()`), `z_index = 7`: por cima da barra de abas, por baixo do HUD.

### Ganchos na `RoomView`

`room.gd` só encaminha. Continuam com a mesma assinatura: `open_plot_tray`, `plot_at`, `plot_center`, `plot_anchor`, `plot_diamond`, `plot_indices`, `ready_plots`, `waterable_plots`, `plant_plot`, `water_plot`, `harvest_plot`.
Novos: `plot_view(index)`, `farm_hands()`, `frame_plots(top_y, bottom_y)` (leva a câmera para os canteiros abertos caberem entre as duas alturas da tela; devolve ao fechar).
Saem: `FarmDock`, `PlotIndicator`, `open_farm_dock`, `dock_plot_tap`, `dock_closed`, `_lift_for_dock` e, no `PlotTray`, tudo menos `seed_icon` e `lock_caption`.

## O que a caixa mostra

- Culturas liberadas em ordem de tempo (rápida → demorada) e **uma** trancada no fim, a próxima do `crops.json`, com silhueta, cadeado e `PlotTray.lock_caption`. Tocar na trancada abre `TaskHelp.open("crop", id)`.
- Só entram culturas que crescem na horta comum (as `greenhouse: "only"` ficam na estufa).
- O canteiro 8 só aceita milho. Um toque em outra planta vai para o vazio mais perto que aceite; se só ele estiver livre, o cartão balança e o motivo aparece no aviso. Ele é o último que a marca procura.
- Cartão dourado com o rosto de quem pediu: a cultura do `focus` ou a que um passo ativo pede (`Places.goal_target` devolvendo `crop:<id>`), a história primeiro. A caixa abre nessa página; sem pedido, na última usada na sessão.
- Tempo no cartão: `GameState.crop_seconds` com `TimeText.short`.

## Não mudar

Save (`SAVE_VERSION` igual), economia, falas da história, estufa, pomar e as outras bandejas. Nada de texto novo além do que está no protótipo.
Outras sessões mexem em `main.gd`, `hud.gd`, `week_tutorial.gd`, `week_tutorials.json` e em poucas linhas da `room.gd`: tocar o mínimo nesses arquivos.
