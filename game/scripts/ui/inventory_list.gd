class_name InventoryList
extends VBoxContainer
## Mochila e depósitos. Filtros nesta instância; selo até a próxima abertura.

const FILTERS := [
	{"id": "all", "text": "Tudo", "icon": "tab_bag"},
	{"id": "food", "text": "Comidas", "icon": "need_hunger"},
	{"id": "crop", "text": "Colheitas", "icon": "item_carrot"},
	{"id": "material", "text": "Materiais", "icon": "item_wood"},
	{"id": "product", "text": "Produtos", "icon": "station_chest"},
	{"id": "find", "text": "Achados", "icon": "find_paw"},
	{"id": "trail", "text": "Passeio", "icon": "action_walk"},
	{"id": "keepsake", "text": "Para o Tiro", "icon": "tab_pet"},
]
var storage: String = ""
## Visual "madeira ilustrada" (aba Mochila, `BagUi`); os depósitos abertos de outros lugares seguem o liso.
var wood := false
const SIDE := 18
var category: String = "all"
var fresh: Dictionary = {}
var _opened := false
var _filter_scroll := 0
var _gifts_open := false
var _body: SheetBuilder.LiveBox


var _home := true  # sem depósito fixo (a aba Mochila)


func _init(only: String = "") -> void:
	storage = only
	_home = only == ""
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name = "InventoryList"


func _ready() -> void:
	_body = SheetBuilder.LiveBox.new(_build)
	add_child(_body)
	visibility_changed.connect(_visibility)
	_visibility.call_deferred()


func _visibility() -> void:
	if not is_visible_in_tree():
		_opened = false
		return
	if _opened: return
	_opened = true
	# A Mochila (sem depósito fixo) sempre reabre em "Tudo": um filtro esquecido escondia itens e prendia o guia.
	if wood and _home:
		storage = ""
		category = "all"
	fresh.clear()
	var keys: Array[String] = []
	for id: String in GameState.inventory.counts:
		if GameState.inventory.count(id) > 0 and not GameState.progress.seen.has("ui:bag:" + id):
			fresh[id] = true
			keys.append("ui:bag:" + id)
	if not keys.is_empty(): GameState.mark_seen(keys)
	_body.refresh()


func choose_category(id: String) -> void:
	category = id
	_body.refresh()


func choose_storage(id: String) -> void:
	storage = "" if storage == id else id
	category = "all"
	_body.refresh()


func toggle_gifts() -> void:
	_gifts_open = not _gifts_open
	_body.refresh()


## Guarda o que cabe dos presentes automáticos (nível, capítulo, vínculo). O resto continua esperando.
func store_gifts() -> void:
	var error := GameState.pending_reward_error()
	if error != "":
		Events.toast_requested.emit(error)
		return
	GameState.claim_pending_rewards()


## "Presentes para guardar (N)": só aparece quando há algo esperando; os detalhes ficam recolhidos.
## Cartão de papel de madeira: pratinho com o ícone, título, chips de madeira e botões de madeira (Ver/Ocultar amarelo,
## Guardar verde).
func _gifts_card() -> Control:
	var card := MissionUi.card("card", Vector4i(14, 12, 14, 12), "PendingGifts", 10)
	var inner := UiKit.vbox(8)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MissionUi.body(card).add_child(inner)
	inner.add_child(_card_head(UiKit.ui_icon("item_treat_box"), "Presentes para guardar (%d)" % GameState.pending_reward_total(), "GiftsTitle"))
	var summary := {}
	for receipt: Dictionary in GameState.economy.pending.values():
		for item_id: String in receipt.items:
			summary[item_id] = int(summary.get(item_id, 0)) + int(receipt.items[item_id])
	if _gifts_open:
		for id: String in GameState.economy.pending:
			var receipt: Dictionary = GameState.economy.pending[id]
			inner.add_child(_note(str(receipt.label)))
			inner.add_child(_gift_chips(receipt.items))
	else:
		inner.add_child(_gift_chips(summary))
	var hint := GameState.pending_reward_hint()
	var actions := UiKit.hbox(8)
	actions.add_child(WelcomeSheet._button("Ocultar" if _gifts_open else "Ver", false, 88.0, "GiftsToggle", toggle_gifts))
	if GameState.pending_reward_error() == "":
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		actions.add_child(spacer)
		actions.add_child(WelcomeSheet._button("Guardar", true, 120.0, "StoreGifts", store_gifts))
		inner.add_child(actions)
		if hint != "":
			inner.add_child(_note(hint))
	else:
		inner.add_child(actions)
		var lock := StepCardUi.lock_note(hint)
		lock.name = "GiftsBlocked"
		inner.add_child(lock)
	return card


## Cabeçalho do cartão quente: pratinho com o ícone pixel (escala inteira) e o título em madeira.
func _card_head(icon: Texture2D, text: String, title_name: String) -> Control:
	var head := UiKit.hbox(10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(WelcomeSheet._plate(48.0, icon, "WarmPlate", 32.0))
	var title := StepCardUi.wood(text, 17)
	title.name = title_name
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.custom_minimum_size.x = 100.0
	head.add_child(title)
	return head


## Guarda o que cabe da bagagem do último passeio. O resto continua esperando, sem perder nada.
func store_baggage() -> void:
	var error := GameState.walk_baggage_error()
	if error != "":
		Events.toast_requested.emit(error)
		return
	GameState.claim_walk_baggage()


## "Achados do passeio (N)": o Tiro já voltou; a bagagem espera aqui e na Praça, sem prender nada.
func _baggage_card() -> Control:
	var card := MissionUi.card("card", Vector4i(14, 12, 14, 12), "WalkBaggage", 10)
	var inner := UiKit.vbox(8)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MissionUi.body(card).add_child(inner)
	inner.add_child(_card_head(UiKit.ui_icon("action_walk"), "Achados do passeio (%d)" % GameState.walk_state.baggage_count(), "BaggageTitle"))
	inner.add_child(_gift_chips(GameState.walk_state.baggage_left(), "Baggage_"))
	var error := GameState.walk_baggage_error()
	if error == "":
		# Um botão verde por tela: com presentes também esperando, este vira o amarelo calmo.
		var green := GameState.pending_reward_count() == 0 or GameState.pending_reward_error() != ""
		var save := WelcomeSheet._button("Guardar achados", green, 200.0, "StoreBaggage", store_baggage)
		inner.add_child(save)
		var hint := GameState.walk_baggage_hint()
		if hint != "":
			inner.add_child(_note(hint))
	else:
		var lock := StepCardUi.lock_note(error)
		lock.name = "BaggageBlocked"
		inner.add_child(lock)
	return card


## Itens esperando, tocáveis: levam ao depósito onde vão morar (se ele já tem limite).
func _gift_chips(items: Dictionary, prefix: String = "Gift_") -> Control:
	var row := UiKit.flow(6)
	for item_id: String in items:
		var depot := GameState.storage_of(item_id)
		var chip := StepCardUi.wood_chip(Database.item_icon(item_id), "×%d" % int(items[item_id]), "", func() -> void:
			if depot != "" and GameState.storage_active(depot):
				choose_storage(depot)
			else:
				Events.sheet_requested.emit(Database.item_name(item_id), SheetBuilder.item_detail(item_id)), prefix + item_id)
		row.add_child(chip)
	return row


func _build(box: VBoxContainer) -> void:
	if wood and GameState.has_upgrade("stove") and GameState.recipe_book_open():
		var book := UiKit.soft("Livro de receitas", PetNotebook.open.bind("recipes"), UiKit.ui_icon("station_stove"), true)
		book.name = "BagRecipeBook"
		_add(box, book)
	if GameState.walk_ready():
		_add(box, _baggage_card())
	if GameState.pending_reward_count() > 0:
		_add(box, _gifts_card())
	# Depósitos: mini-cartões 2×2. Acima do limite (estoque que já existia) o número fica vermelho, nada some.
	var depots_title: Label = BagUi.title("Depósitos") if wood else null
	if wood:
		_add(box, depots_title)
	var depots := GridContainer.new()
	depots.name = "Depots"
	depots.columns = 2
	depots.add_theme_constant_override("h_separation", 8)
	depots.add_theme_constant_override("v_separation", 8)
	for id: String in Database.progression.storage:
		if not GameState.storage_active(id) or (not GameState.has_upgrade(str(Database.progression.storage[id].building)) and GameState.storage_used(id) == 0): continue
		var data: Dictionary = Database.progression.storage[id]
		var building: Dictionary = Database.progression.upgrades.get(str(data.building), {})
		var depot_icon := UiKit.ui_icon(str(building.get("icon", "station_" + id)))
		var card := BagUi.depot_card(id, depot_icon, GameState.storage_name(id), GameState.storage_used(id), GameState.storage_capacity(id),
			storage == id, choose_storage.bind(id)) if wood else UiKit.depot_card(depot_icon, GameState.storage_name(id),
			GameState.storage_used(id), GameState.storage_capacity(id), storage == id, choose_storage.bind(id))
		card.name = "Storage_" + id
		depots.add_child(card)
	if depots.get_child_count() > 0:
		_add(box, depots)
		if wood:
			var expand := _expand_button()
			if expand != null:
				_add(box, expand)
	else:
		depots.free()
		if depots_title != null:
			depots_title.get_parent().free()  # a margem (`_add`) leva o título junto
	var categories: Array[String] = []
	for id: String in GameState.inventory.counts:
		if GameState.inventory.count(id) > 0 and (storage == "" or GameState.storage_of(id) == storage):
			categories.append(str(Database.items.get(id, {}).get("category", "product")))
			if bool(Database.items.get(id, {}).get("toy", false)):
				categories.append("keepsake")
	if category not in categories: category = "all"
	var options: Array[Dictionary] = []
	for entry: Dictionary in FILTERS:
		if entry.id == "all" or entry.id in categories:
			# O texto só na selecionada: com ícone nas outras cabem em 360 px.
			options.append({"id": entry.id, "text": entry.text if entry.id == category else "", "icon": UiKit.ui_icon(entry.icon)})
	var scroll: ScrollContainer
	if wood:
		for entry: Dictionary in options:
			entry.text = str(FILTERS.filter(func(f: Dictionary) -> bool: return f.id == entry.id)[0].text)
		var parts := BagUi.filter_plank(options, category, choose_category)
		scroll = parts.scroll
		box.add_child(parts.plank)
		# O título diz o que está na grade: a categoria escolhida, senão o depósito escolhido, senão "Mochila".
		var heading := "Mochila"
		if category != "all":
			heading = str(FILTERS.filter(func(f: Dictionary) -> bool: return f.id == category)[0].text)
		elif storage != "":
			heading = GameState.storage_name(storage)
		var grid_title := BagUi.title(heading)
		grid_title.name = "GridTitle"
		_add(box, grid_title)
	else:
		scroll = _plain_filters(options)
		_add(box, scroll)
	scroll.get_h_scroll_bar().value_changed.connect(func(value: float) -> void: _filter_scroll = int(value))
	scroll.set_deferred("scroll_horizontal", _filter_scroll)
	var grid := GridContainer.new()
	grid.name = "BagGrid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6 if wood else 8)
	grid.add_theme_constant_override("v_separation", 6 if wood else 8)
	for id: String in GameState.inventory.counts:
		if GameState.inventory.count(id) <= 0: continue
		if storage != "" and GameState.storage_of(id) != storage: continue
		if category != "all" and Database.items.get(id, {}).get("category", "product") != category:
			if category != "keepsake" or not bool(Database.items.get(id, {}).get("toy", false)): continue
		var open_item := func() -> void:
			Events.sheet_requested.emit(Database.item_name(id), SheetBuilder.item_detail(id))
		var tile := BagUi.item_tile(Database.item_name(id), Database.item_icon(id), GameState.inventory.count(id), fresh.has(id), open_item) \
			if wood else UiKit.bag_tile(Database.item_icon(id), GameState.inventory.count(id), fresh.has(id), open_item)
		tile.name = "Item_" + id
		tile.tooltip_text = Database.item_name(id)
		grid.add_child(tile)
	_add(box, grid)
	if grid.get_child_count() == 0:
		_add(box, UiKit.label("Nada por aqui ainda.", &"SmallLabel"))


## "Expandir <depósito>" logo abaixo dos cartões, só com um depósito escolhido e já construído: abre a folha de compra
## da PRÓXIMA ampliação (o que precisa, tem/falta e Construir ou o motivo). Verde quando dá para comprar agora,
## amarelo quando ainda falta algo. Some no último nível. Nó `ExpandStorage` (meta `upgrade`).
func _expand_button() -> Control:
	if storage == "" or not GameState.has_upgrade(str(Database.progression.storage.get(storage, {}).get("building", ""))):
		return null
	var upgrade := GameState.storage_next_upgrade(storage)
	if upgrade == "":
		return null
	var data: Dictionary = Database.progression.upgrades[upgrade]
	var ready := GameState.requirement_error(data.get("requirements", {})) == "" and GameState.upgrade_error(upgrade) == ""
	var button := WelcomeSheet._button("Expandir " + GameState.storage_name(storage), ready, 230.0, "ExpandStorage",
		func() -> void: Events.sheet_requested.emit(str(data.name), ProgressionUi.purchase(upgrade)))
	button.set_meta("upgrade", upgrade)
	var row := CenterContainer.new()
	row.name = "ExpandRow"
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(button)
	return row


## Na aba Mochila (madeira) a área que rola não tem margem lateral, para a tábua dos filtros encostar na moldura;
## o resto ganha a margem aqui.
func _add(box: VBoxContainer, child: Control) -> void:
	if not wood:
		box.add_child(child)
		return
	var pad := MarginContainer.new()
	pad.name = "Pad_" + child.name
	pad.mouse_filter = Control.MOUSE_FILTER_PASS
	pad.add_theme_constant_override("margin_left", SIDE)
	pad.add_theme_constant_override("margin_right", SIDE)
	pad.add_child(child)
	box.add_child(pad)


func _plain_filters(options: Array[Dictionary]) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "BagFilters"
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.add_child(UiKit.segmented(options, category, choose_category))
	return scroll


## Linha de nota em madeira que quebra de linha (nunca alarga o cartão).
func _note(text: String) -> Label:
	var label := StepCardUi.wood(text, 14, Color(Palette.WOOD_INK, 0.8))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 80.0
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label
