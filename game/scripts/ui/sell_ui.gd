class_name SellUi
extends RefCounted
## Tela de venda (Sítio e Vila) no visual "madeira ilustrada": moldura entalhada com a placa do lugar no topo, grade de
## cartões creme (2 colunas, só ela rola, barra fina à direita) e, separada embaixo, a tábua do vendedor com retrato,
## seletor de quantidade, total e o botão verde. As imagens `sell_*.png` vêm de `tools/sell_art.gd` (~3x o tamanho
## final: os NinePatch usam escala 1/3, então moram sempre num Control comum). Só monta; as regras ficam no `GameState`.
## Nós preservados: `SellBoard`, `SellGrid`, `Sell_<id>` (meta `selected`), `SellSelected`, `QuantityMax`.

const FRAME_MARGINS := Vector4i(340, 353, 329, 198)  # esq, topo, dir, base do NinePatch da moldura (px guardados, 3x)
const FRAME_NATURAL := 304.0   # largura da moldura sem esticar (913 / 3)
const MAX_WIDTH := 372.0       # em telas largas a moldura fica centrada neste tamanho
const SIDE := 2.0              # folga da moldura até a borda da tela
const IN_L := 28.0             # madeira da esquerda até o creme (px exibidos)
const IN_R := 26.0
const IN_T := 50.0             # topo da moldura até o creme (abaixo da placa)
const IN_B := 18.0
const PAD := 6.0               # folga entre o creme e os cartões
const GUTTER := 12.0           # coluna da barra de rolagem
const GAP := 8.0
const CARD_H := 96.0
const COLS := 3
const SLOT_PX := 42.0          # espaço do ícone no cartão
const BOARD_INSET := 16.0      # a tábua alinha com a madeira visível da moldura
const BOARD_PAD := Vector2(18.0, 8.0)
const GOLD := Color("e8a33a")
const MAX_ROWS := 5
const MIN_ROWS := 3          # a moldura nunca fica mais baixa que isso (o miolo do NinePatch só encolhe um pouco)
const MIN_SCROLL := 110.0


static func tex(file: String) -> Texture2D:
	return load(HomeUi.DIR + "sell_" + file + ".png") as Texture2D


static func panel_width() -> float:
	var screen := (Engine.get_main_loop() as SceneTree).root.get_visible_rect().size
	return minf(screen.x - SIDE * 2.0, MAX_WIDTH)


## Quem compra: o personagem cujo `services` tem o lugar de venda do mundo (Sítio: vovó Bloblo; Vila: Feirante).
static func seller(world_id: String) -> Dictionary:
	var place_id := ""
	var title := "Vender"
	var places: Dictionary = Database.worlds.get(world_id, {}).get("places", {})
	for id: String in places:
		if str(places[id].get("panel", "")) == "sell":
			place_id = id
			title = str(places[id].get("name", title))
			break
	var npc_id := ""
	for id: String in Database.npcs:
		if place_id != "" and place_id in Database.npcs[id].get("services", []):
			npc_id = id
			break
	var portrait := str(Database.npcs.get(npc_id, {}).get("portrait", ""))
	return {"place": place_id, "title": title, "npc": npc_id, "portrait": portrait}


## NinePatch (escala 1/3) que acompanha o tamanho do host; mora num Control comum.
static func nine(file: String, margins: Vector4i, node_name: String = "Art", host: Control = null, prefix: String = "sell_") -> Control:
	var art := host if host != null else Control.new()
	art.name = node_name
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var patch := NinePatchRect.new()
	patch.name = "Frame"
	patch.texture = load(HomeUi.DIR + prefix + file + ".png") as Texture2D
	patch.patch_margin_left = margins.x
	patch.patch_margin_top = margins.y
	patch.patch_margin_right = margins.z
	patch.patch_margin_bottom = margins.w
	patch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	patch.scale = Vector2.ONE / 3.0
	art.add_child(patch)
	art.resized.connect(func() -> void: patch.size = art.size * 3.0)
	return art


static func soft(rect: TextureRect) -> TextureRect:
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


# --- Tela ----------------------------------------------------------------------------------

## Aba e pacote para a próxima abertura (o "Ir" de `Places.run("shop:<id>")`); `last_tab` guarda a última só na sessão.
static var open_tab := ""
static var open_pack := ""
static var last_tab := "sell"


## Rolagem com a barra fina da madeira numa coluna fixa à direita (`GUTTER`): a largura não muda com o conteúdo. `model.scroll`
## guarda a posição entre as reconstruções. Compartilhada pela venda e pelas encomendas.
static func scrolled(holder: Control, inner_w: float, height: float, needs_bar: bool, model: Dictionary, scroll_name: String, bar_name: String, gutter_w: float = GUTTER, dynamic_gutter: bool = false) -> Control:
	var row := UiKit.hbox(0)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var scroll := ScrollContainer.new()
	scroll.name = scroll_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bar_w := gutter_w if needs_bar else 0.0
	scroll.custom_minimum_size = Vector2(inner_w - bar_w, height)
	row.add_child(scroll)
	scroll.add_child(holder)
	# Barra: trilho creme fino e pegador cor de mel, numa coluna fixa.
	var gutter := Control.new()
	gutter.name = "ScrollGutter"
	gutter.custom_minimum_size.x = bar_w
	gutter.visible = needs_bar
	gutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gutter)
	var bar := VScrollBar.new()
	bar.name = bar_name
	style_bar(bar)
	gutter.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.offset_left = maxf(0.0, gutter_w - 8.0)
	bar.offset_right = -2.0
	bar.offset_top = 6.0
	bar.offset_bottom = -6.0
	var inner := scroll.get_v_scroll_bar()
	var sync := func() -> void:
		bar.min_value = inner.min_value
		bar.max_value = inner.max_value
		bar.page = inner.page
		bar.set_value_no_signal(inner.value)
		var rolls := inner.max_value - inner.page > 1.0
		bar.modulate.a = 1.0 if rolls else 0.0
		if dynamic_gutter:  # sem rolagem, a coluna da barra some e o conteúdo fica centrado
			gutter.custom_minimum_size.x = bar_w if rolls else 0.0
			gutter.visible = rolls
	inner.changed.connect(sync)
	inner.value_changed.connect(func(value: float) -> void:
		bar.set_value_no_signal(value)
		model.scroll = int(value))
	bar.value_changed.connect(func(value: float) -> void: scroll.scroll_vertical = int(value))
	var restore := func() -> void:
		var tree := Engine.get_main_loop() as SceneTree
		await tree.process_frame
		await tree.process_frame
		if is_instance_valid(scroll):
			scroll.scroll_vertical = int(model.scroll)
			sync.call()
	restore.call()
	return row


static func style_bar(bar: VScrollBar) -> void:
	# Trilho: linha clarinha de 2 px no meio; pegador: pílula cor de mel com contorno, como na referência.
	var track := StyleBoxLine.new()
	track.vertical = true
	track.color = Color("ecd3ab")
	track.thickness = 2
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	for key: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grabber := StyleBoxFlat.new()
		grabber.bg_color = Color("f3cf98") if key == "grabber" else Color("eabd78")
		grabber.border_color = Color("d9a467")
		grabber.set_border_width_all(1)
		grabber.set_corner_radius_all(4)
		bar.add_theme_stylebox_override(key, grabber)
	bar.custom_minimum_size.x = 6.0


# --- Cartão --------------------------------------------------------------------------------

static func coin(px: float) -> TextureRect:
	var coin := TextureRect.new()
	coin.name = "Coin"
	coin.texture = StepCardUi.tex("coin")
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.custom_minimum_size = Vector2(px, px)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return coin


## Ícone do produto: pixel de 32 px no tamanho original (nítido); ilustração maior (comida, colheita) reduzida e suave.
static func item_icon(id: String) -> TextureRect:
	var food := StationWood.food_texture(id)
	return _icon_from(food if food != null else Database.item_icon(id))


## Ícone do pacote: do primeiro item ou, sem itens, da primeira vara.
static func pack_icon(data: Dictionary) -> TextureRect:
	var items: Dictionary = data.get("items", {})
	if not items.is_empty():
		return item_icon(str(items.keys()[0]))
	if data.has("icon"):
		return _icon_from(UiKit.ui_icon(str(data.icon)))
	var rods: Array = data.get("rods", [])
	var path := str(Database.fishing.get("rods", {}).get(str(rods[0]) if not rods.is_empty() else "", {}).get("icon", ""))
	return _icon_from(load(path) as Texture2D if path != "" else null)


static func _icon_from(source: Texture2D) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = source
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if source != null and source.get_width() <= 32:
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.texture_filter = UiKit.filter_for(icon.texture)
		icon.size = Vector2(32, 32)
	else:
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.size = Vector2(SLOT_PX - 4.0, SLOT_PX - 4.0)
	icon.custom_minimum_size = icon.size
	return icon


# --- Tábua ---------------------------------------------------------------------------------

## Escolhe o pacote da tábua: o pedido pelo "Ir", o já escolhido, ou o primeiro liberado.
static func _pick_buy(model: Dictionary, buy_ids: Array[String]) -> void:
	var current := str(model.buy_selected)
	if current in buy_ids and GameState.shop_item_locked(current) == "":
		return
	model.buy_selected = ""
	model.buy_qty = 1
	for id in buy_ids:
		if GameState.shop_item_locked(id) == "":
			model.buy_selected = id
			return


## Pacotes liberados ficam "vistos" ao abrir a aba (o "!" some na próxima reconstrução).
static func _mark_packs_seen(buy_ids: Array[String]) -> void:
	var keys: Array[String] = []
	for id in buy_ids:
		if GameState.shop_item_locked(id) == "" and not GameState.progress.seen.has("shop_item:" + id):
			keys.append("shop_item:" + id)
	if not keys.is_empty():
		GameState.mark_seen.call_deferred(keys)


static func cart_buy_row(id: String, day: int) -> Control:
	var data := GameState.shop_pack(id)
	var error := GameState.buy_shop_item_error(id)
	var label := "Oferta do dia · " + str(data.name) if id == "cart_offer" else str(data.name)
	var chips: Array[Control] = []
	if data.has("description"):
		var description := StepCardUi.wood(str(data.description), 13)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.custom_minimum_size.x = 108
		chips.append(description)
	var buy := StepCardUi.go_button("%d" % int(data.price), func() -> void:
		var failure := GameState.buy_shop_item(id, 1, day)
		if failure != "":
			Events.toast_requested.emit(failure)
		else:
			Haptics.success()
			Events.toast_requested.emit("Comprou " + str(data.name)), UiKit.ui_icon("coin"))
	if error != "":
		buy.free()
		buy = StepCardUi.locked_button(error)
		if buy is LockedButton:
			(buy as LockedButton).compact()
		var shortage := GameState.storage_shortage(data.get("items", {}))
		if not shortage.is_empty() and error == GameState.storage_error(data.get("items", {})):
			buy.free()
			var depot := str(shortage.depot)
			chips.append(StepCardUi.wood("%s · libere %d" % [GameState.storage_name(depot), int(shortage.missing)], 13))
			buy = StepCardUi.go_button("Ver itens", Places.go.bind({"storage": depot}))
	buy.name = "Buy_" + id
	buy.tooltip_text = error if error != "" else "%d moedas" % int(data.price)
	buy.custom_minimum_size.x = 112.0 if error != "" else 90.0
	buy.size_flags_horizontal = Control.SIZE_SHRINK_END
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var icon := pack_icon(data)
	var texture := icon.texture
	icon.free()
	return ProjectUi.row("Pack_" + id, texture, label, chips, buy, Callable())


static func _show_kit(data: Dictionary) -> void:
	var panel := UiKit.vbox(12)
	panel.name = "KitAssembly"
	var icon := pack_icon(data)
	var picture := CenterContainer.new()
	picture.add_child(icon)
	panel.add_child(picture)
	var note := StationWood.text(str(data.description), 17)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(note)
	var action := StepCardUi.go_button("Ir", Places.go.bind(data.destination))
	action.name = "KitAssemblyGo"
	panel.add_child(action)
	Events.sheet_requested.emit(str(data.ready), SheetBuilder._wood_sheet(panel))


## Empurra o último controle da linha para a borda direita: as linhas da tábua alinham nas duas pontas.
static func spacer() -> Control:
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


## Âncoras e margens de uma vez (esquerda, direita, topo, base): evita o empurrão entre lados do `set_anchor_and_offset`.
static func place(node: Control, left_anchor: float, left: float, right_anchor: float, right: float, top_anchor: float, top: float, bottom_anchor: float, bottom: float) -> void:
	node.anchor_left = left_anchor
	node.anchor_right = right_anchor
	node.anchor_top = top_anchor
	node.anchor_bottom = bottom_anchor
	node.offset_left = left
	node.offset_right = right
	node.offset_top = top
	node.offset_bottom = bottom


# --- Tela v2 (casca `FramePanel`) --------------------------------------------------------------

## Banca do Sítio ou do Feirante: filtro Vender · Comprar, cartões `cv_card` (2 colunas, rolagem `CookLane`) e a tábua fixa embaixo
## (retrato do vendedor, quantidade, total e o único botão verde). Só monta; as regras ficam no `GameState`.
static func build(world_id: String) -> Control:
	var model := {"selected": "", "quantity": 1, "scroll": 0, "tab": last_tab, "buy_selected": "", "buy_qty": 1, "world": world_id}
	if open_tab != "":
		model.tab = open_tab
		model.buy_selected = open_pack
		open_tab = ""
		open_pack = ""
	var who := seller(world_id)
	var shop_id := Database.shop_of_place(world_id, str(who.place))
	var live := SheetBuilder.LiveBox.new(func(box: VBoxContainer) -> void:
		var body := ShopV2.body(box, "SellBoard")
		var ids: Array[String] = []
		for id: String in Database.items:
			if GameState.sale_price(id, world_id) > 0 and GameState.inventory.count(id) > 0:
				ids.append(id)
		if not str(model.selected) in ids:
			model.selected = ids[0] if not ids.is_empty() else ""
			model.quantity = 1
		var buy_ids: Array[String] = []
		if shop_id != "":
			buy_ids = GameState.shop_items(shop_id)
			# Só a dica bloqueada não abre a aba: precisa haver pelo menos um pacote à venda.
			if buy_ids.all(func(pack: String) -> bool: return GameState.shop_item_locked(pack) != ""):
				buy_ids = []
		if buy_ids.is_empty():
			model.tab = "sell"
		last_tab = str(model.tab)
		var refresh := func() -> void: (box as SheetBuilder.LiveBox).refresh()
		var buying: bool = str(model.tab) == "buy"
		if buying:
			_pick_buy(model, buy_ids)
		var cw := body.size.x - ShopV2.SIDE
		var scene_id := StageScene.scene_for_screen("sell_" + world_id)
		if scene_id == "":
			scene_id = StageScene.scene_for_screen("sell_village")
		var stage := ShopV2.banner_scene(box, scene_id, body)
		var y := 2.0
		if not buy_ids.is_empty():
			ShopV2.segmented(body, Rect2(ShopV2.SIDE, y, cw, ShopV2.FILTER_H), _tab_entries(model, buy_ids), str(model.tab), func(id: String) -> void:
				model.tab = id
				model.scroll = 0
				refresh.call())
			y += ShopV2.FILTER_H + 4.0
		# A tábua tem altura própria (a do pacote pode ter descrição); a lista usa o que sobra.
		var plank_h := 0.0
		if buying and str(model.buy_selected) != "":
			plank_h = _buy_plank_height(str(model.buy_selected), cw)
		elif not buying and str(model.selected) != "":
			plank_h = SELL_PLANK_H
		var rect := Rect2(ShopV2.SIDE, y, cw, ShopV2.list_bottom(body, plank_h) - y)
		if buying:
			stage_buy(stage, scene_id, str(model.buy_selected), model)
			_buy_list(body, buy_ids, model, refresh, rect)
			if plank_h > 0.0:
				_buy_plank(body, who, model, refresh, ShopV2.plank_rect(body, cw, plank_h), -1, scene_id)
			_mark_packs_seen(buy_ids)
		else:
			stage_sell(stage, str(model.selected), model, world_id)
			_sell_list(body, ids, model, refresh, rect, world_id)
			if plank_h > 0.0:
				_sell_plank(body, who, model, refresh, ShopV2.plank_rect(body, cw, plank_h), world_id))
	ShopV2.mount(live, "ShopScreen", str(who.title), true)
	return live


## Abas Vender · Comprar; "!" na Comprar enquanto há pacote liberado ainda não visto.
static func _tab_entries(model: Dictionary, buy_ids: Array[String]) -> Array:
	var fresh := false
	for id in buy_ids:
		if GameState.shop_item_locked(id) == "" and not GameState.progress.seen.has("shop_item:" + id):
			fresh = true
	return [
		{"id": "sell", "text": "Vender", "alert": false},
		{"id": "buy", "text": "Comprar", "alert": fresh and str(model.tab) != "buy"},
	]


# --- Lista de venda ----------------------------------------------------------------------------

static func _sell_list(body: Control, ids: Array[String], model: Dictionary, refresh: Callable, rect: Rect2, world_id: String) -> void:
	if ids.is_empty():
		var empty := ShopV2.label(body, "Colha para ter produtos para vender.", Rect2(rect.position + Vector2(10, 20), Vector2(rect.size.x - 20.0, 60)), 16, "SellEmpty", CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 3, 14)
		empty.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		return
	var list := ShopV2.lane(body, rect, CARD_H + GAP, "Sell", model)
	var grid_w := ShopV2.lane_width(rect.size.x)
	var card_w := floorf((grid_w - GAP * (COLS - 1)) / COLS)
	var rows := ceili(ids.size() / float(COLS))
	var height := rows * CARD_H + (rows - 1) * GAP
	var note_rows: Array = []
	for note_id in ids:
		note_rows.append([str(GameState.sale_price(note_id, str(model.world))), "Tem %d" % GameState.inventory.count(note_id)])
	var long_notes := _long_notes_fit(note_rows, card_w)
	var grid := ShopV2.plain(list.content, "SellGrid", Rect2(4, 4, grid_w, height))
	for index in ids.size():
		var id := ids[index]
		var pos := Vector2((index % COLS) * (card_w + GAP), (index / COLS) * (CARD_H + GAP))
		var card := _sell_card(grid, id, id == str(model.selected), Rect2(pos, Vector2(card_w, CARD_H)), GameState.sale_price(id, str(model.world)), long_notes, func() -> void:
			model.selected = id
			model.quantity = 1
			refresh.call())
		card.name = "Sell_" + id
	ShopV2.finish_lane(list, height + 8.0, model)


## Cartão do produto: ícone em cima, nome (até 2 linhas), o preço com a moeda e "Tem N". Escolhido = contorno dourado.
static func _sell_card(parent: Control, id: String, selected: bool, rect: Rect2, unit: int, long_notes: bool, choose: Callable) -> Button:
	var button := ShopV2.tap(parent, "Sell", rect, choose, true)
	var face := button.get_node("Face") as Control
	button.set_meta("selected", selected)
	ShopV2.card_art(face, Rect2(Vector2.ZERO, rect.size), selected)
	if selected:
		ShopV2.plain(face, "Selected", Rect2(Vector2.ZERO, rect.size))
	var w := rect.size.x
	ShopV2.item_icon(face, id, Vector2(w / 2.0, 26.0), 32.0)
	ShopV2.label(face, Database.item_name(id), Rect2(ShopV2.CARD_IN - 2.0, 44, w - (ShopV2.CARD_IN - 2.0) * 2.0, 28), 13, "Caption", CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 2, 12)
	_price_row(face, str(unit), "Tem %d" % GameState.inventory.count(id), w, 74.0, "Price", "Have", "×%d" % GameState.inventory.count(id), long_notes)
	return button


## A nota comprida ("Tem 12", "2 hoje") só vale se couber em TODOS os cartões da tela; senão todos usam a curta ("×12", "2/dia").
static func _long_notes_fit(rows: Array, width: float) -> bool:
	for row: Array in rows:
		var tw := CookPanel.text_width(str(row[0]), 13) + 2.0
		var free := width - ShopV2.CARD_IN - (ShopV2.CARD_IN + 14.0 + tw + 4.0)
		if str(row[1]) != "" and CookPanel.text_width(str(row[1]), 12) + 2.0 > free:
			return false
	return true


## Linha do rodapé do cartão: moeda + valor à esquerda e, à direita, uma nota curta ("Tem 4", "3 hoje"). Tudo a `CARD_IN` das bordas;
## a nota usa a forma curta (`short`) se a comprida não couber e some se nem essa couber.
static func _price_row(face: Control, value: String, note: String, width: float, y: float, price_name: String, note_name: String, short: String = "", long_notes: bool = false) -> void:
	var text := value
	var tw := CookPanel.text_width(text, 13) + 2.0
	var left := ShopV2.CARD_IN
	ShopV2.coin(face, Vector2(left + 6.0, y + 8.0), 13.0)
	ShopV2.label(face, text, Rect2(left + 14.0, y, tw + 2.0, 16.0), 13, price_name, CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)
	var free := width - ShopV2.CARD_IN - (left + 14.0 + tw + 4.0)
	for candidate: String in ([note] if long_notes else [short]):
		if candidate == "":
			continue
		var nw := CookPanel.text_width(candidate, 12) + 2.0
		if nw <= free:
			ShopV2.label(face, candidate, Rect2(width - ShopV2.CARD_IN - nw, y, nw, 16.0), 12, note_name, CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_RIGHT, 1, 12)
			return


## Moeda + valor centrados na linha `y` (altura 16): o rótulo se chama `node_name`.
static func _price_line(face: Control, value: String, width: float, y: float, node_name: String, prefix: String = "") -> void:
	var text := prefix + value
	var tw := CookPanel.text_width(text, 14) + 4.0
	var total := 18.0 + 3.0 + tw
	var left := (width - total) / 2.0
	ShopV2.coin(face, Vector2(left + 9.0, y + 8.0), 18.0)
	ShopV2.label(face, text, Rect2(left + 21.0, y - 1.0, tw + 2.0, 18.0), 14, node_name, CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 1, 12)


# --- Tábua de venda ----------------------------------------------------------------------------

## Tábua comum de quem compra de você / vende a você. O vendedor já está na cena do topo (sem retrato aqui). Devolve [tábua, x inicial].
static func _plank_shell(body: Control, _who: Dictionary, rect: Rect2, node_name: String) -> Array:
	var plank := ShopV2.plank(body, rect, node_name)
	return [plank, ShopV2.PAD_X]


const SELL_PLANK_H := ShopV2.PAD_Y + ShopV2.STEP_H + ShopV2.ROW_GAP + ShopV2.BTN_H + ShopV2.PAD_Y  # linha do seletor + total, e o botão Vender embaixo


## Cena da banca com o item escolhido: o produto no pratinho, a plaquinha com nome e preço unitário e a fala do vendedor.
static func stage_sell(stage: StageScene, id: String, model: Dictionary, world_id: String) -> void:
	var scene := stage.scene_id
	if id == "":
		stage.track(model, "sell:")
		stage.set_showcase("", "", "")
		stage.say(StageScene.fala(scene, "empty"))
		return
	stage.track(model, "sell:" + id)
	var unit := GameState.sale_price(id, world_id)
	var shown := Database.item_name(id)
	stage.set_showcase(id, shown, "%d cada" % unit, "coin")
	stage.say(StageScene.fala(scene, "sell", {"item": shown, "price": unit}))


## Cena da aba Comprar (banca e carroça): o pacote escolhido no pratinho, nome e preço na plaquinha e a fala de venda.
static func stage_buy(stage: StageScene, scene_id: String, pack_id: String, model: Dictionary) -> void:
	if pack_id == "":
		stage.track(model, "buy:")
		stage.set_showcase("", "", "")
		stage.say(StageScene.fala(scene_id, "idle"))
		return
	stage.track(model, "buy:" + pack_id)
	var data: Dictionary = GameState.shop_pack(pack_id)
	var shown := str(data.name).trim_suffix(" (hoje)")
	var price := "%d moedas" % int(data.price)
	var items: Dictionary = data.get("items", {})
	if not items.is_empty():
		stage.set_showcase(str(items.keys()[0]), shown, price, "coin")
	else:
		var icon := pack_icon(data)
		var texture := icon.texture
		icon.free()
		stage.set_showcase("", shown, price, "coin", texture)
	if GameState.shop_item_locked(pack_id) != "":
		stage.say(StageScene.fala(scene_id, "locked"))
	else:
		stage.say(StageScene.fala(scene_id, "buy", {"item": shown}))


static func _sell_plank(body: Control, who: Dictionary, model: Dictionary, refresh: Callable, rect: Rect2, world_id: String) -> void:
	var id := str(model.selected)
	var owned := GameState.inventory.count(id)
	model.quantity = clampi(int(model.quantity), 1, owned)
	var qty := int(model.quantity)
	var unit := GameState.sale_price(id, world_id)
	var shell := _plank_shell(body, who, rect, "SellPanel")
	var plank: Control = shell[0]
	var x0: float = shell[1]
	var x1 := rect.size.x - ShopV2.PAD_X
	# Linha de cima: seletor de quantidade (− N + Máx) e o total; embaixo, o botão Vender na largura toda.
	var total := qty * unit
	var pill_w := 74.0
	ShopV2.stepper(plank, x0, x1, ShopV2.PAD_Y, qty, owned, func(value: int) -> void:
		model.quantity = value
		refresh.call(), pill_w)
	ShopV2.total_pill(plank, Rect2(x1 - pill_w, ShopV2.PAD_Y, pill_w, ShopV2.STEP_H), total, "SellTotal")
	var action_y := rect.size.y - ShopV2.PAD_Y - ShopV2.BTN_H
	var scene := StageScene.scene_for_screen("sell_" + world_id)
	var button_ref: Array[Button] = []
	var button := ShopV2.green(plank, "SellSelected", "Vender", Rect2(x0, action_y, x1 - x0, ShopV2.BTN_H), func() -> void:
		# Posições ANTES de vender: a lista se refaz logo em seguida e os nós antigos somem.
		var card := Engine.get_main_loop().root.find_child("Sell_" + id, true, false) as Control
		var pressed := button_ref[0] if not button_ref.is_empty() and is_instance_valid(button_ref[0]) else null
		var button_center := pressed.get_global_rect().get_center() if pressed else Vector2(180.0, 600.0)
		var card_center := card.get_global_rect().get_center() if card else button_center - Vector2(0.0, 120.0)
		var note_at := plank.get_global_rect() if is_instance_valid(plank) else Rect2(Vector2(0.0, 560.0), Vector2(360.0, 120.0))
		if scene != "":
			StageScene.queue_reaction(scene, StageScene.fala(scene, "sold"), "coins")
		var error := GameState.sell(id, qty, world_id)
		if error != "":
			StageScene.clear_reaction(scene)
			Events.toast_requested.emit(error)
		else:
			MarketFx.sold(id, qty, total, card_center, button_center, note_at)
			_pulse_card.call_deferred(id))
	button_ref.append(button)


## Depois da venda e da reconstrução da lista, o cartão do item dá um pulinho (se ainda sobrou algum).
static func _pulse_card(id: String) -> void:
	var card := Engine.get_main_loop().root.find_child("Sell_" + id, true, false) as Control
	if card:
		Motion.bounce(card)


# --- Comprar ----------------------------------------------------------------------------------

static func _buy_list(body: Control, ids: Array[String], model: Dictionary, refresh: Callable, rect: Rect2) -> void:
	var list := ShopV2.lane(body, rect, CARD_H + GAP, "Buy", model)
	var grid_w := ShopV2.lane_width(rect.size.x)
	var card_w := floorf((grid_w - GAP * (COLS - 1)) / COLS)
	var rows := ceili(ids.size() / float(COLS))
	var height := rows * CARD_H + (rows - 1) * GAP
	var note_rows: Array = []
	for note_id in ids:
		var left_today := GameState.shop_daily_left(note_id)
		if GameState.shop_item_locked(note_id) == "":
			note_rows.append([str(int(GameState.shop_pack(note_id).price)), "%d hoje" % left_today if left_today >= 0 else ""])
	var long_notes := _long_notes_fit(note_rows, card_w)
	var grid := ShopV2.plain(list.content, "BuyGrid", Rect2(4, 4, grid_w, height))
	for index in ids.size():
		var id := ids[index]
		var locked := GameState.shop_item_locked(id)
		var pos := Vector2((index % COLS) * (card_w + GAP), (index / COLS) * (CARD_H + GAP))
		var card := _buy_card(grid, id, id == str(model.buy_selected), Rect2(pos, Vector2(card_w, CARD_H)), locked, long_notes, func() -> void:
			if locked != "":
				Events.toast_requested.emit(locked)
				return
			model.buy_selected = id
			model.buy_qty = 1
			refresh.call())
		card.name = "Buy_" + id
	ShopV2.finish_lane(list, height + 8.0, model)


## Cartão do pacote: ícone, nome, "×N · preço" e "N hoje"; selo "Hoje" na oferta do dia. Bloqueado = apagado, com cadeado e o motivo curto.
static func _buy_card(parent: Control, id: String, selected: bool, rect: Rect2, locked: String, long_notes: bool, choose: Callable) -> Button:
	var data: Dictionary = GameState.shop_pack(id)
	var first_item := "" if data.get("items", {}).is_empty() else str(data.items.keys()[0])
	var button := ShopV2.tap(parent, "Buy", rect, choose, true)
	var face := button.get_node("Face") as Control
	button.set_meta("selected", selected)
	button.set_meta("locked", locked != "")
	var w := rect.size.x
	ShopV2.card_art(face, Rect2(Vector2.ZERO, rect.size), selected, locked != "")
	if selected:
		ShopV2.plain(face, "Selected", Rect2(Vector2.ZERO, rect.size))
	var shown_name := str(data.name)
	var rotating: bool = Database.progression.shop_items[id].has("rotation") and locked == ""
	if rotating:
		shown_name = shown_name.trim_suffix(" (hoje)")  # o selo "Hoje" já diz; sem repetir, o cartão cabe sem cortar
	var first_n := int(data.items[first_item]) if first_item != "" else 1
	if first_n > 1 and locked == "":
		shown_name = "×%d %s" % [first_n, shown_name]
	_pack_icon(face, data, Vector2(w / 2.0, 26.0), 32.0, locked != "")
	ShopV2.label(face, shown_name, Rect2(ShopV2.CARD_IN - 2.0, 44, w - (ShopV2.CARD_IN - 2.0) * 2.0, 28), 13, "Caption", CookV2.INK if locked == "" else CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 2, 12)
	if rotating:
		var seal := ShopV2.pill(face, Rect2(6, 6, 42, 18), "gold", "Hoje", 12, "TodaySealPill")
		(seal.get_node("Text") as Label).name = "TodaySeal"
	if locked != "":
		var reason_text := _short(locked)
		var rw := minf(CookPanel.text_width(reason_text, 12) + 2.0, w - 2.0 * ShopV2.CARD_IN - 14.0)
		ShopV2.lock_icon(face, Vector2(w / 2.0 - rw / 2.0 - 8.0, 82.0), 13.0)
		var reason := ShopV2.label(face, reason_text, Rect2(w / 2.0 - rw / 2.0 + 1.0, 74.0, rw, 16.0), 12, "LockText", CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 1, 12)
		reason.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS  # o motivo inteiro aparece ao tocar
		reason.clip_text = true
		reason.size = Vector2(rw, 16.0)
		reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return button
	var left := GameState.shop_daily_left(id)
	_price_row(face, str(int(data.price)), "%d hoje" % left if left >= 0 else "", w, 74.0, "Price", "DailyLeft", "%d/dia" % left if left >= 0 else "", long_notes)
	return button


## "Ganhe a vara de bambu" → "Vara de bambu" (cabe em 2 linhas).
static func _short(reason: String) -> String:
	var short := reason.trim_prefix("Ganhe a ").trim_prefix("Depois de: ")
	return short.substr(0, 1).to_upper() + short.substr(1)


## Ícone do pacote (ícone do item, ícone próprio ou a vara): pixel em escala inteira e nítido; ilustração reduzida e suave.
static func _pack_icon(parent: Control, data: Dictionary, center: Vector2, size: float, faded: bool) -> void:
	var items: Dictionary = data.get("items", {})
	if not items.is_empty():
		var holder := ShopV2.item_icon(parent, str(items.keys()[0]), center, size)
		holder.modulate.a = 0.55 if faded else 1.0
		return
	var icon := pack_icon(data)
	var texture := icon.texture
	icon.free()
	if texture == null:
		return
	var rect := CookV2.picture(parent, texture, center, Vector2(size, size), "Picture", 0.55 if faded else 1.0)
	if texture.get_width() <= 32:
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		var factor := maxf(1.0, roundf(size / float(texture.get_width())))
		rect.size = texture.get_size() * factor
		rect.position = center - rect.size / 2.0


## Altura da tábua do pacote escolhido: descrição (até 3 linhas), a linha do seletor + total (se vende mais de um) e o botão.
static func _buy_plank_height(id: String, inner: float) -> float:
	var data: Dictionary = GameState.shop_pack(id)
	var ctrl_w := inner - ShopV2.PAD_X * 2.0
	var height := ShopV2.PAD_Y
	if data.has("description"):
		height += minf(3.0, float(CookV2.line_count(str(data.description), ctrl_w, 13))) * 17.0 + 6.0
	if int(data.get("max", 10)) > 1:
		height += ShopV2.STEP_H + ShopV2.ROW_GAP
	return height + ShopV2.BTN_H + ShopV2.PAD_Y


## `day` (carroça) = o dia da oferta mostrada: se virou o dia, a compra recusa em vez de levar outro pacote. `scene_id` = a cena
## do topo (fala e animação da compra; vazio = a da banca do mundo escolhido).
static func _buy_plank(body: Control, who: Dictionary, model: Dictionary, refresh: Callable, rect: Rect2, day: int = -1, scene_id: String = "") -> void:
	var id := str(model.buy_selected)
	var data: Dictionary = GameState.shop_pack(id)
	var most := maxi(1, GameState.shop_max_qty(id))
	model.buy_qty = clampi(int(model.buy_qty), 1, most)
	var qty := int(model.buy_qty)
	if scene_id == "":
		scene_id = StageScene.scene_for_screen("sell_" + str(model.get("world", "village")))
	var shell := _plank_shell(body, who, rect, "SellPanel")
	var plank: Control = shell[0]
	var x0: float = shell[1]
	var x1 := rect.size.x - ShopV2.PAD_X
	var y := ShopV2.PAD_Y
	if data.has("description"):
		var lines := mini(3, CookV2.line_count(str(data.description), x1 - x0, 13))
		ShopV2.label(plank, str(data.description), Rect2(x0, y - 2.0, x1 - x0, lines * 17.0), 13, "PackDescription", CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_LEFT, 3, 12).vertical_alignment = VERTICAL_ALIGNMENT_TOP
		y += lines * 17.0 + 6.0
	var action_y := rect.size.y - ShopV2.PAD_Y - ShopV2.BTN_H
	var cost := int(data.price) * qty
	var error := GameState.buy_shop_item_error(id, qty)
	var pill_w := 74.0
	if int(data.get("max", 10)) > 1:
		ShopV2.stepper(plank, x0, x1, y, qty, most, func(value: int) -> void:
			model.buy_qty = value
			refresh.call(), pill_w if error == "" else 0.0)
	if error != "":
		var coin_icon: Texture2D = StepCardUi.tex("coin") if error.begins_with("Faltam") else null
		ShopV2.green(plank, "Locked_BuyItem", "Comprar", Rect2(x0, action_y, x1 - x0, ShopV2.BTN_H), func() -> void: Events.toast_requested.emit(error), error, coin_icon)
		return
	ShopV2.total_pill(plank, Rect2(x1 - pill_w, y, pill_w, ShopV2.STEP_H), cost, "BuyTotal")
	var button_ref: Array[Button] = []
	var button := ShopV2.green(plank, "BuyItem", "Comprar", Rect2(x0, action_y, x1 - x0, ShopV2.BTN_H), func() -> void:
		# Posições ANTES de comprar: a tela se refaz logo em seguida.
		var card := Engine.get_main_loop().root.find_child("Buy_" + id, true, false) as Control
		var pressed := button_ref[0] if not button_ref.is_empty() and is_instance_valid(button_ref[0]) else null
		var button_center := pressed.get_global_rect().get_center() if pressed else Vector2(180.0, 600.0)
		var card_center := card.get_global_rect().get_center() if card else button_center - Vector2(0.0, 120.0)
		var note_at := plank.get_global_rect() if is_instance_valid(plank) else Rect2(Vector2(0.0, 560.0), Vector2(360.0, 120.0))
		if scene_id != "":
			StageScene.queue_reaction(scene_id, StageScene.fala(scene_id, "bought"), "buy")
		var failure := GameState.buy_shop_item(id, qty, day, false)
		if failure != "":
			StageScene.clear_reaction(scene_id)
			Events.toast_requested.emit(failure)
		else:
			var picture := pack_icon(data)
			var texture := picture.texture if not data.get("items", {}).is_empty() else null
			picture.free()
			var label := str(data.name) + (" ×%d" % qty if qty > 1 else "")
			MarketFx.bought(texture, label, int(data.price) * qty, card_center, note_at)
			model.buy_qty = 1
			if data.has("ready"):
				_show_kit.call_deferred(data))
	button_ref.append(button)
