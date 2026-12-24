class_name InventoryList
extends VBoxContainer
## Mochila e depósitos, no visual v2 (moldura do fogão). Um único estado: `storage` ("" = Tudo, id do depósito ou "special").
## Uma fileira de filtros (bolinhas com nome), seções por depósito e quadradinhos iguais em 4 colunas. A aba Mochila põe a
## fileira fora da rolagem (`filter_host`); a folha de um depósito aberta no mapa (`InventoryList.new("silo")`) não tem filtros.

const SPECIAL := "special"
## Ordem dos filtros e das seções; depósitos novos do JSON entram depois.
const ORDER: Array[String] = ["fridge", "silo", "warehouse", "chest"]
const COLUMNS := 4
const GAP := 8.0
const TILE_H := 98.0
const ART_TOP := 6.0  # o desenho começa abaixo do meio da pílula "×N"
const ART := 60.0  # caixa do ícone no quadradinho
const FILTER_H := 78.0
const DISC := 44.0
const HEADER_H := 44.0
const GROUP_NAMES := {
	"eat": "Para comer", "ingredient": "Ingredientes", "tiro": "Para o Tiro", "find": "Achados", "other": "Outros"}

var storage: String = ""
var fresh: Dictionary = {}
## Onde a fileira de filtros é desenhada (fora da rolagem); null = no alto da própria lista.
var filter_host: Control
var _only := ""  # folha de um depósito: sem filtros
var _opened := false
var _gifts_open := false
var _baggage_open := false
var _green_used := false
var _built_width := 0.0
var _filter_sig := ""
var _reset_scroll := false
var _body: SheetBuilder.LiveBox


func _init(only: String = "") -> void:
	storage = only
	_only = only
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	name = "InventoryList"


func _ready() -> void:
	_body = SheetBuilder.LiveBox.new(_build)
	_body.set_meta("tick_refresh", false)  # nada aqui muda só com o relógio
	_body.add_theme_constant_override("separation", 6)
	add_child(_body)
	visibility_changed.connect(_visibility)
	resized.connect(func() -> void:
		if absf(size.x - _built_width) > 2.0 and is_visible_in_tree():
			_body.refresh())
	_visibility.call_deferred()


func _visibility() -> void:
	if not is_visible_in_tree():
		_opened = false
		return
	if _opened:
		return
	_opened = true
	# A Mochila (sem depósito fixo) sempre reabre em "Tudo", no topo: um filtro esquecido escondia itens e prendia o guia.
	if _only == "":
		storage = ""
		_reset_scroll = true
	fresh.clear()
	var keys: Array[String] = []
	for id: String in GameState.inventory.counts:
		if GameState.inventory.count(id) > 0 and not GameState.progress.seen.has("ui:bag:" + id):
			fresh[id] = true
			keys.append("ui:bag:" + id)
	if not keys.is_empty():
		GameState.mark_seen(keys)
	_body.refresh()


## Refaz (ex.: a casca mediu a largura de novo).
func refresh_layout() -> void:
	_filter_sig = ""
	if _body != null:
		_body.refresh()


## Escolhe um depósito (ou "special"); tocar de novo no escolhido volta para Tudo ("").
func choose_storage(id: String) -> void:
	_show_storage("" if storage == id else id)


func _show_storage(id: String) -> void:
	storage = id
	_reset_scroll = true
	_body.refresh()


func toggle_gifts() -> void:
	_gifts_open = not _gifts_open
	_body.refresh()


func toggle_baggage() -> void:
	_baggage_open = not _baggage_open
	_body.refresh()


## Guarda o que cabe dos presentes automáticos (nível, capítulo, vínculo). O resto continua esperando.
func store_gifts() -> void:
	var error := GameState.pending_reward_error()
	if error != "":
		Events.toast_requested.emit(error)
		return
	GameState.claim_pending_rewards()


## Guarda o que cabe da bagagem do último passeio. O resto continua esperando, sem perder nada.
func store_baggage() -> void:
	var error := GameState.walk_baggage_error()
	if error != "":
		Events.toast_requested.emit(error)
		return
	GameState.claim_walk_baggage()


# --- Montagem --------------------------------------------------------------------------------------

func _build(box: VBoxContainer) -> void:
	var scroll := _scroll_parent()
	var keep := 0 if scroll == null or _reset_scroll else scroll.scroll_vertical
	_reset_scroll = false
	_built_width = size.x
	_green_used = false
	var items := _section_items()
	var depots := _shown_depots()
	if _only == "":
		var choices: Array[String] = [""]
		choices.append_array(depots)
		if not (items.get(SPECIAL, []) as Array).is_empty():
			choices.append(SPECIAL)
		if storage not in choices:
			storage = ""
		_update_filters(box, choices)
		if GameState.walk_ready():
			box.add_child(_baggage_card())
		if GameState.pending_reward_count() > 0:
			box.add_child(_gifts_card())
	var any := false
	if storage != "":
		any = true
		box.add_child(_section(storage, items.get(storage, []), true, storage in depots))
	else:
		for id: String in _section_order():
			if (items.get(id, []) as Array).is_empty():
				continue
			any = true
			box.add_child(_section(id, items[id], false, id in depots))
	if not any:
		box.add_child(_empty_label())
	if scroll != null:
		scroll.set_deferred("scroll_vertical", keep)


func _scroll_parent() -> ScrollContainer:
	var node := get_parent()
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	return node as ScrollContainer


func _width() -> float:
	return size.x if size.x > 100.0 else ShopV2.inner_width()


func _section_order() -> Array[String]:
	var order: Array[String] = ORDER.duplicate()
	for id: String in Database.progression.storage:
		if id not in order:
			order.append(id)
	order.append(SPECIAL)
	return order


## Depósitos que aparecem (mesma condição de sempre): ligados e já construídos ou com algo guardado.
func _shown_depots() -> Array[String]:
	var result: Array[String] = []
	for id: String in _section_order():
		if id == SPECIAL or not Database.progression.storage.has(id) or not GameState.storage_active(id):
			continue
		if not GameState.has_upgrade(str(Database.progression.storage[id].building)) and GameState.storage_used(id) == 0:
			continue
		result.append(id)
	return result


## {seção: itens em ordem estável}. Sem depósito = "special". A ordem é a do items.json; pratos inventados no fim das comidas.
func _section_items() -> Dictionary:
	var index := {}
	var at := 0
	for id: String in Database.items:
		index[id] = at
		at += 1
	var result := {}
	for id: String in GameState.inventory.counts:
		if GameState.inventory.count(id) <= 0:
			continue
		var section := GameState.storage_of(id)
		if section == "":
			section = SPECIAL
		if not result.has(section):
			result[section] = []
		(result[section] as Array).append(id)
	for section: String in result:
		(result[section] as Array).sort_custom(func(a: String, b: String) -> bool:
			var ga := _group_rank(section, a)
			var gb := _group_rank(section, b)
			if ga != gb:
				return ga < gb
			var da := a.begins_with(DishRules.PREFIX)
			var db := b.begins_with(DishRules.PREFIX)
			if da != db:
				return db
			if da:
				return a < b
			return int(index.get(a, 9999)) < int(index.get(b, 9999)))
	return result


static func _group(section: String, id: String) -> String:
	var item: Dictionary = Database.items.get(id, {})
	var category := str(item.get("category", "product"))
	if section == "fridge":
		return "eat" if category == "food" else "ingredient"
	if section == SPECIAL:
		if category == "keepsake" or bool(item.get("toy", false)):
			return "tiro"
		return "find" if category == "find" else "other"
	return ""


static func _group_rank(section: String, id: String) -> int:
	return ["", "eat", "ingredient", "tiro", "find", "other"].find(_group(section, id))


func _section(id: String, items: Array, chosen: bool, depot: bool) -> Control:
	var block := UiKit.vbox(6)
	block.name = "Block_" + id
	block.mouse_filter = Control.MOUSE_FILTER_PASS
	block.add_child(_header(id, chosen, depot))
	if items.is_empty():
		block.add_child(_empty_label())
		return block
	# Grupos (só com um depósito escolhido e mais de um grupo na mão).
	var groups: Array[String] = []
	for item_id: String in items:
		var group := _group(id, item_id)
		if group not in groups:
			groups.append(group)
	var split := chosen and groups.size() > 1
	var grid: GridContainer
	var current := "?"
	for item_id: String in items:
		var group := _group(id, item_id) if split else ""
		if group != current:
			current = group
			if split:
				var caption := StepCardUi.wood(str(GROUP_NAMES[group]), 13, CookV2.INK_SOFT)
				caption.name = "Group_" + group
				block.add_child(caption)
			grid = GridContainer.new()
			grid.name = ("BagGrid_" + group) if split else ("BagGrid" if chosen else "BagGrid_" + id)
			grid.columns = COLUMNS
			grid.mouse_filter = Control.MOUSE_FILTER_PASS
			grid.add_theme_constant_override("h_separation", int(GAP))
			grid.add_theme_constant_override("v_separation", int(GAP))
			block.add_child(grid)
		grid.add_child(_tile(item_id))
	# Linha incompleta: preenche com vazios para os quadradinhos ficarem sempre do mesmo tamanho.
	for child: Node in block.get_children():
		if child is GridContainer:
			while child.get_child_count() < COLUMNS:
				var filler := Control.new()
				filler.name = "Filler"
				filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
				filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				child.add_child(filler)
	return block


func _empty_label() -> Label:
	var label := StepCardUi.wood("Nada por aqui ainda.", 14, CookV2.INK_SOFT)
	label.name = "BagEmpty"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.y = 40.0
	return label


# --- Cabeçalho da seção ----------------------------------------------------------------------------

func _header(id: String, chosen: bool, depot: bool) -> Control:
	var title := "Especiais" if id == SPECIAL else GameState.storage_name(id)
	var line := UiKit.hbox(6)
	line.name = "Line"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.custom_minimum_size.y = 32.0
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = BagUi.icon("keepsake" if id == SPECIAL else id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(26, 26)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(icon)
	var name_label := StepCardUi.wood(title, 16)
	name_label.name = "SectionName"
	name_label.visible = _only == ""  # na folha do mapa o título já diz o depósito
	line.add_child(name_label)
	var taken := 26.0 + 12.0 + (FrameCard.text_w(title, 16) if name_label.visible else 0.0)
	if depot and id != SPECIAL:
		var used := GameState.storage_used(id)
		var capacity := GameState.storage_capacity(id)
		line.add_child(_meter(float(used) / maxf(1.0, float(capacity)), used >= capacity * 0.9))
		var amount := StepCardUi.wood("%d/%d" % [used, capacity], 15, Palette.ALERT_INK if used > capacity else CookV2.INK)
		amount.name = "DepotAmount"
		line.add_child(amount)
		taken += FrameCard.text_w(amount.text, 15) + 30.0 + 12.0
	else:
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(spacer)
	if not chosen:
		if _only != "":
			line.name = "Section_" + id
			return line
		var tap := BagUi.plain_button(choose_storage.bind(id))
		tap.name = "Section_" + id
		tap.custom_minimum_size = Vector2(0, HEADER_H)
		var arrow := TextureRect.new()
		arrow.name = "Arrow"
		arrow.texture = UiKit.ctl_icon("chev")
		arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		arrow.custom_minimum_size = Vector2(16, 16)
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		arrow.self_modulate = CookV2.INK_SOFT
		arrow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(arrow)
		tap.add_child(line)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return tap
	var expand := _expand_button(id)
	var section := UiKit.vbox(2)
	section.name = "Section_" + id
	section.mouse_filter = Control.MOUSE_FILTER_PASS
	section.add_child(line)
	if expand != null:
		if taken + expand.custom_minimum_size.x + 6.0 <= _width():
			line.custom_minimum_size.y = HEADER_H
			line.add_child(expand)
		else:
			expand.size_flags_horizontal = Control.SIZE_SHRINK_END
			section.add_child(expand)
	return section


## Barrinha de "quão cheio" entre o nome e o número (vermelha a partir de 90%).
func _meter(fraction: float, hot: bool) -> Control:
	var meter := Control.new()
	meter.name = "DepotBar"
	meter.custom_minimum_size = Vector2(30, 10)
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter.resized.connect(func() -> void:
		for child: Node in meter.get_children():
			meter.remove_child(child)
			child.queue_free()
		if meter.size.x > 8.0:
			_bar(meter, Rect2(0, 0, meter.size.x, 10), fraction, hot))
	return meter


static func _bar(parent: Control, rect: Rect2, fraction: float, hot: bool) -> void:
	var bar := CookV2.progress_bar(parent, rect, fraction, "Bar")
	var fill := bar.get_node_or_null("Fill") as Control
	if fill != null and hot:
		fill.modulate = Color(1.0, 0.5, 0.45)


## "Ampliar" do depósito escolhido e já construído: abre a compra da PRÓXIMA ampliação. Verde quando dá para comprar agora,
## amarelo quando falta algo; some no último nível. Nó `ExpandStorage` (meta `upgrade`).
func _expand_button(id: String) -> Button:
	var data: Dictionary = Database.progression.storage.get(id, {})
	if data.is_empty() or not GameState.has_upgrade(str(data.building)):
		return null
	var upgrade := GameState.storage_next_upgrade(id)
	if upgrade == "":
		return null
	var info: Dictionary = Database.progression.upgrades[upgrade]
	var ready := not _green_used and GameState.requirement_error(info.get("requirements", {})) == "" and GameState.upgrade_error(upgrade) == ""
	_green_used = _green_used or ready
	var button := FrameCard.button("Ampliar", "green" if ready else "yellow", 80.0, "ExpandStorage",
		func() -> void: Events.sheet_requested.emit(str(info.name), ProgressionUi.purchase(upgrade)))
	button.set_meta("upgrade", upgrade)
	return button


# --- Quadradinho -----------------------------------------------------------------------------------

func _tile(id: String) -> Button:
	var open_item := func() -> void:
		Events.sheet_requested.emit(Database.item_name(id), SheetBuilder.item_detail(id))
	var tile := BagUi.plain_button(open_item)
	tile.name = "Item_" + id
	tile.tooltip_text = Database.item_name(id)
	tile.custom_minimum_size = Vector2(0, TILE_H)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.pressed.connect(func() -> void: Motion.bounce(tile))
	var card := Panel.new()
	card.name = "Card"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", FrameCard.card_style(false, 0.0, 0.0))
	tile.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art := _picture(id)
	tile.add_child(art)
	art.anchor_left = 0.5
	art.anchor_right = 0.5
	var art_size := art.size
	art.offset_left = -art_size.x / 2.0
	art.offset_right = art_size.x / 2.0
	art.offset_top = ART_TOP + (ART - 2.0 - art_size.y) / 2.0
	art.offset_bottom = art.offset_top + art_size.y
	var name_label := StepCardUi.wood(Database.item_name(id), 12)
	name_label.name = "ItemName"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.max_lines_visible = 2
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.add_theme_constant_override("line_spacing", -3)
	tile.add_child(name_label)
	name_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	# A maior margem em que o nome ainda cabe em duas linhas: quebra antes de encostar na borda, sem reticências.
	var inner := (_width() - GAP * (COLUMNS - 1)) / COLUMNS
	var side := 1.0
	for margin: float in [6.0, 5.0, 4.0, 3.0, 2.0]:
		var fits := CookV2.line_count(name_label.text, inner - margin * 2.0, 12) <= 2
		for word: String in name_label.text.split(" "):
			fits = fits and FrameCard.text_w(word, 12) <= inner - margin * 2.0
		if fits:
			side = margin
			break
	name_label.offset_left = side
	name_label.offset_right = -side
	name_label.offset_top = -34.0
	name_label.offset_bottom = -3.0
	var count := "×%d" % GameState.inventory.count(id)
	var width := maxf(28.0, ceilf(FrameCard.text_w(count, 12)) + 14.0)
	var pill := Control.new()
	pill.name = "QuantityPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(pill)
	pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pill.offset_left = -width - 2.0
	pill.offset_right = -2.0
	pill.offset_top = 3.0
	pill.offset_bottom = 23.0
	CookV2.box(pill, "pill_neutral", Rect2(0, 0, width, 20), 38, 20.0 / 77.0, "Art")
	CookV2.txt(pill, count, Rect2(0, 0, width, 20), 12, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, Color(0, 0, 0, 0), 0, "Quantity")
	if fresh.has(id):
		var dot := TextureRect.new()
		dot.name = "NewBadge"
		dot.texture = BagUi.tex("new")
		dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(dot)
		dot.offset_left = 2.0
		dot.offset_right = 16.0
		dot.offset_top = 2.0
		dot.offset_bottom = 16.0
	return tile


## Ícone grande do item: comida ilustrada e arte suave em 52 px; pixel art só em escala inteira (NEAREST), sem a folga vazia.
static func _picture(id: String) -> TextureRect:
	var result := TextureRect.new()
	result.name = "Picture"
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var food := StationWood.food_texture(id)
	var texture := food if food != null else Database.item_icon(id)
	result.size = Vector2(54, 54)
	if texture == null:
		return result
	var pixel := food == null and UiKit.is_pixel(texture)
	result.texture = CookV2.cropped(texture, ("food:" if food != null else "bag:") + id)
	if pixel:
		var native := result.texture.get_size()
		var factor := maxf(1.0, floorf(ART / maxf(native.x, native.y)))
		result.size = native * factor
		result.stretch_mode = TextureRect.STRETCH_SCALE
		result.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return result


# --- Filtros ---------------------------------------------------------------------------------------

func _update_filters(box: VBoxContainer, choices: Array[String]) -> void:
	var width := _width()
	if filter_host != null:
		width = filter_host.size.x
		var sig := "%s|%.0f" % [storage, width]
		for id: String in choices:
			if id != "" and id != SPECIAL:
				sig += "|%s:%s:%d:%d" % [id, GameState.storage_name(id), GameState.storage_used(id), GameState.storage_capacity(id)]
			else:
				sig += "|" + id
		if sig == _filter_sig and filter_host.get_child_count() > 0:
			return
		_filter_sig = sig
		for child: Node in filter_host.get_children():
			filter_host.remove_child(child)
			child.queue_free()
		_fill_filters(filter_host, choices, width)
		return
	var row := Control.new()
	row.name = "BagFilters"
	row.custom_minimum_size = Vector2(0, FILTER_H)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(row)
	_fill_filters(row, choices, width)


## Bolinhas com o nome embaixo, todas inteiras e com a MESMA distância entre os centros (nomes compridos e curtos se
## alternam). Embaixo do nome, quanto tem e quanto cabe (vermelho acima do limite); depósito lotado ganha o selo "!".
func _fill_filters(row: Control, choices: Array[String], width: float) -> void:
	var captions: Array[String] = []
	var halves: Array[float] = []
	for id: String in choices:
		var caption := "Tudo" if id == "" else ("Especiais" if id == SPECIAL else GameState.storage_name(id).get_slice(" ", 0))
		captions.append(caption)
		halves.append(maxf(DISC, ceilf(FrameCard.text_w(caption, 12)) + 2.0) / 2.0)
	var steps := choices.size() - 1
	var span: float = width - halves[0] - halves.back()
	var step := minf(span / maxi(1, steps), 68.0)
	var first: float = halves[0] + (span - step * steps) / 2.0
	for i in choices.size():
		var id := choices[i]
		var key := "all" if id == "" else id
		var on := storage == id
		var cell := BagUi.plain_button(_show_storage.bind("") if id == "" else choose_storage.bind(id))
		cell.name = "NotebookTab_" + key
		cell.set_meta("selected", on)
		cell.focus_mode = Control.FOCUS_NONE
		cell.custom_minimum_size = Vector2.ZERO
		var cell_w := clampf(step, DISC, halves[i] * 2.0)
		cell.position = Vector2(first + step * i - cell_w / 2.0, 0)
		cell.size = Vector2(cell_w, FILTER_H)
		row.add_child(cell)
		var center := Vector2(cell_w / 2.0, DISC / 2.0 + 1.0)
		CookV2.contained(cell, "tab_on" if on else "tab", center, DISC, "Art")
		var art := BagUi.icon("keepsake" if id == SPECIAL else key)
		CookV2.picture(cell, art, center, Vector2(30, 30), "Icon")
		CookV2.txt(cell, captions[i], Rect2(cell_w / 2.0 - halves[i], DISC + 3.0, halves[i] * 2.0, 16), 12, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, Color(0, 0, 0, 0), 0, "Name")
		if id != "" and id != SPECIAL:
			var used := GameState.storage_used(id)
			var capacity := GameState.storage_capacity(id)
			CookV2.txt(cell, "%d/%d" % [used, capacity], Rect2(cell_w / 2.0 - 30.0, DISC + 18.0, 60, 15), 12,
				Palette.ALERT_INK if used > capacity else CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, Color(0, 0, 0, 0), 0, "Amount")
			if used >= capacity:
				CookV2.contained(cell, "alert", Vector2(center.x + DISC / 2.0 - 5.0, 8.0), 16.0, "FullBadge")


# --- Presentes e bagagem ---------------------------------------------------------------------------

## Faixa baixa: ícone, "N ... para guardar", setinha (abre os itens) e o botão verde "Guardar" (ou o bloqueado com o motivo).
func _strip(node_name: String, icon: Texture2D, title: String, title_name: String, toggle_name: String, open: bool,
		on_toggle: Callable, store_name: String, on_store: Callable, error: String, blocked_name: String, green: bool) -> Array:
	var card := FrameCard.card(node_name, true, 8.0, 8.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var inner := UiKit.vbox(6)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(inner)
	var row := UiKit.hbox(4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(row)
	var picture := UiKit.icon(icon, 28)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(picture)
	var label := StepCardUi.wood(title, 14)
	label.name = title_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = 60.0
	label.add_theme_constant_override("line_spacing", -2)
	row.add_child(label)
	row.add_child(_toggle(toggle_name, open, on_toggle))
	if error == "":
		row.add_child(FrameCard.button("Guardar", "green" if green else "yellow", 90.0, store_name, on_store))
		_green_used = _green_used or green
	else:
		inner.add_child(_blocked(error, blocked_name))
	return [card, inner]


## Setinha que abre e fecha os itens da faixa (alvo de 44 px).
func _toggle(node_name: String, open: bool, on_toggle: Callable) -> Button:
	var result := BagUi.plain_button(on_toggle)
	result.name = node_name
	result.tooltip_text = "Ocultar" if open else "Ver"
	result.custom_minimum_size = Vector2(44, 44)
	result.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var arrow := TextureRect.new()
	arrow.name = "Arrow"
	arrow.texture = UiKit.ctl_icon("down")
	arrow.flip_v = open
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arrow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	arrow.self_modulate = CookV2.INK
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.position = Vector2(12, 12)
	arrow.size = Vector2(20, 20)
	result.add_child(arrow)
	return result


## Motivo de não caber: cadeado e texto na própria faixa.
func _blocked(reason: String, node_name: String) -> Control:
	var row := UiKit.hbox(6)
	row.name = node_name
	row.set_meta("reason", reason)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lock := TextureRect.new()
	lock.name = "LockIcon"
	lock.texture = CookV2.file_texture(HomeUi.DIR + "farm_lock.png")
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lock.custom_minimum_size = Vector2(28, 22)
	lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lock)
	var text := _note(reason)
	text.name = "LockText"
	text.theme = HomeUi.theme(13, Palette.ALERT_INK)
	text.add_theme_constant_override("line_spacing", -2)
	row.add_child(text)
	return row


func _gifts_card() -> Control:
	var error := GameState.pending_reward_error()
	var total := GameState.pending_reward_total()
	var parts := _strip("PendingGifts", UiKit.ui_icon("item_treat_box"), "%d %s para guardar" % [total, "presente" if total == 1 else "presentes"],
		"GiftsTitle", "GiftsToggle", _gifts_open, toggle_gifts, "StoreGifts", store_gifts, error, "GiftsBlocked", true)
	var inner := parts[1] as VBoxContainer
	if _gifts_open:
		for id: String in GameState.economy.pending:
			var receipt: Dictionary = GameState.economy.pending[id]
			inner.add_child(_note(str(receipt.label)))
			inner.add_child(_gift_chips(receipt.items))
		var hint := GameState.pending_reward_hint()
		if error == "" and hint != "":
			inner.add_child(_note(hint))
	return parts[0]


## "N achados do passeio": o Tiro já voltou; a bagagem espera aqui e na Praça, sem prender nada.
func _baggage_card() -> Control:
	var error := GameState.walk_baggage_error()
	var count := GameState.walk_state.baggage_count()
	# Um botão verde por tela: com presentes também esperando (e cabendo), este vira o amarelo calmo.
	var green := GameState.pending_reward_count() == 0 or GameState.pending_reward_error() != ""
	var parts := _strip("WalkBaggage", UiKit.ui_icon("action_walk"), "%d %s do passeio" % [count, "achado" if count == 1 else "achados"],
		"BaggageTitle", "BaggageToggle", _baggage_open, toggle_baggage, "StoreBaggage", store_baggage, error, "BaggageBlocked", green)
	var inner := parts[1] as VBoxContainer
	if _baggage_open:
		inner.add_child(_gift_chips(GameState.walk_state.baggage_left(), "Baggage_"))
		var hint := GameState.walk_baggage_hint()
		if error == "" and hint != "":
			inner.add_child(_note(hint))
	return parts[0]


## Itens esperando, tocáveis: levam ao depósito onde vão morar (se ele já tem limite).
func _gift_chips(items: Dictionary, prefix: String = "Gift_") -> Control:
	var row := UiKit.flow(6)
	for item_id: String in items:
		var depot := GameState.storage_of(item_id)
		row.add_child(FrameCard.pill("×%d" % int(items[item_id]), Database.item_icon(item_id), "neutral", prefix + item_id, func() -> void:
			if depot != "" and GameState.storage_active(depot):
				_show_storage(depot)
			else:
				Events.sheet_requested.emit(Database.item_name(item_id), SheetBuilder.item_detail(item_id)), 15))
	return row


## Linha de nota que quebra de linha (nunca alarga o cartão).
func _note(text: String) -> Label:
	var label := StepCardUi.wood(text, 13, CookV2.INK_SOFT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 80.0
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label
