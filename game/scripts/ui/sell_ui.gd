class_name SellUi
extends RefCounted
## Porta de entrada da banca (`build` devolve a tela cheia `MarketStall`; `open_tab`/`open_pack`/`last_tab` dizem a aba) e
## peças de madeira que outras telas usam: `nine` (NinePatch em escala 1/3), `scrolled`, `style_bar`, `item_icon`, `place`...
## As imagens `sell_*.png` vêm de `tools/sell_art.gd`.

const FRAME_MARGINS := Vector4i(340, 353, 329, 198)  # esq, topo, dir, base do NinePatch da moldura (px guardados, 3x)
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
const GOLD := Color("e8a33a")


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
static var open_item := ""  # vender: produto que já entra na cesta (`Places.go({..., "place": "market:sell", "item": id})`)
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


## Pacotes liberados ficam "vistos" ao abrir a aba (o "!" some na próxima reconstrução).
static func _mark_packs_seen(buy_ids: Array[String]) -> void:
	var keys: Array[String] = []
	for id in buy_ids:
		if GameState.shop_item_locked(id) == "" and not GameState.progress.seen.has("shop_item:" + id):
			keys.append("shop_item:" + id)
	if not keys.is_empty():
		GameState.mark_seen.call_deferred(keys)


## Linha de compra de um pacote da carroça dentro de outra bandeja (muda de batata-doce, no pomar).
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


# --- Banca (tela cheia) ------------------------------------------------------------------------

## A banca do Sítio ou do Feirante: `MarketStall`, com a aba da última vez ou a que o "Ir" pediu.
static func build(world_id: String) -> Control:
	var tab := last_tab
	var pack := ""
	if open_tab != "":
		tab = open_tab
		pack = open_item if tab == "sell" else open_pack
		open_tab = ""
		open_pack = ""
		open_item = ""
	var stall := MarketStall.make(world_id, tab, pack)
	last_tab = stall.mode
	return stall


## "Ganhe a vara de bambu" → "Vara de bambu" (cabe em 2 linhas).
static func _short(reason: String) -> String:
	var short := reason.trim_prefix("Ganhe a ").trim_prefix("Depois de: ")
	return short.substr(0, 1).to_upper() + short.substr(1)
