class_name RecipeBookPanel
extends Control
## Livro de receitas no molde da cozinha v2 (refeito em 03/12/2026): a mesma casca enxuta do fogão (`CookV2.compact_shell_geo`:
## cobre o HUD, que some enquanto ele está aberto; moldura sem placa; uma pílula "Livro de receitas" (`BookTitle`) e o X sobre a
## viga), a mesma coluna de conteúdo (`g.ix0`..`g.ix1`) e as mesmas peças `cv_*` do fogão (`CookV2`). Não é uma folha (`Sheet`):
## é um Control filho da casca (`Main`), z 4 absoluto (abaixo do HUD e das abas), com a linha 2 do HUD e a pílula do mundo
## escondidas enquanto aberto. Toque fora, X, Esc, abrir outra folha, trocar de aba ou viajar fecham.
##
## De cima para baixo: faixa do cozinheiro (`ChefCard`), abas de tipo (`BookTypes`, `BookType_<tipo>`), filtro (`BookFilters`,
## `BookFilter_<id>`) e a grade de pratos (`BookGrid`, `BookDish_<chave>`) que ocupa o resto da altura. Por cima, um painel de baixo
## (tábua `cv_plank` + fundo escurecido `BookDim`): prato (`BookDishSheet`), caminho do cozinheiro (`ChefPath`) ou receitas
## secretas (`BookSecretSheet`). Os dados vêm de `RecipeBookUi` e do `GameState`; nenhuma regra mora aqui.
##
## Nós para teste: `RecipeBookScreen` (esta), `RecipeBook` (camada), `ChefCard` (`ChefName`, `ChefPoints`, `ChefBar`, `ChefBadge`),
## `BookTypes`, `BookType_<tipo>` (metas `selected`, `locked`), `BookFilters`, `BookFilter_all|can|new` (meta `selected`), `BookGrid`
## (`BookScroll`, `BookBar`, `ListFade`), `BookDish_<chave>` (metas `known`, `can`; `DishBowl`, `DishName`, `DishStatus` com `DishStars`,
## `CanTick` ou `DishMissing`, `DishHint`, `DishIngredient_<i>`), `BookSecret`, `BookEmpty`, `BookInventNote`, `BookDim`, `BookDishSheet`
## (`BookDishBowl`, `BookDishName`, `BookDishTaste`, `BookLevels`, `LevelPill_<i>`, `LevelName_<i>`, `BookNextLevel`, `BookNeed_<ingrediente>`,
## `BookQueue`, `BookCookTogether`, `BookInvent`, `BookFetch`), `ChefPath` (`ChefTitle`, `ChefHow`, `ChefSkill_<id>`, `ChefTag`, `ChefNextBar`),
## `BookSecretSheet` (`BookSecret_<id>`, `SecretSee_<id>`, `SecretGo_<id>_<n>`) e `BookSheetClose`.

const INK := CookV2.INK
const SOFT := CookV2.INK_SOFT
const WARN := CookV2.RIBBON_OUTLINE
const CARD_H := 88.0
const CARD_GAP := 6.0
const CHEF_H := 44.0
const FILTER_H := 30.0
const ROW_GAP := 6.0
const LANE := CookLane.LANE
const SECRET_H := 54.0
const LIST_TOP := 6.0  # folga em cima da lista: o brilho do cartão dourado não é cortado
const NO_TEXT := Color(0, 0, 0, 0)
const FILTERS: Array = [["all", "Todas"], ["can", "Dá pra fazer"], ["new", "Novas"]]

static var _current: RecipeBookPanel

var type_id := ""
var filter := "all"
var panel_kind := ""  # "", "dish", "chef", "secret"
var dish_key := ""
var geo: CookV2.Geo
var closing := false

var _host: Control
var _layer: Control
var _content: Control
var _catcher: Control
var _blocked_main: Node
var _world_bar: CanvasItem
var _world_bar_was := false
var _layout_key := ""
var _sig := ""
var _grid_lane: CookLane
var _sheet_lane: CookLane
var _grid_offset := 0.0
var _sheet_offset := 0.0
var _dish_slack := 0.0  # espaço vazio da lista do painel do prato (a tábua encolhe por ele)
var _tabs_y := 0.0
var _tabs_scroll: CookScroll
var _tabs_step := 0.0


# --- Abrir / fechar ------------------------------------------------------------------------------

## Abre o livro (um só por vez; fecha o fogão e qualquer folha). `filter_value` = "secrets" abre as receitas secretas; um tipo
## de prato ("sopinha") ou filtro ("can", "new") escolhe a aba. Devolve o painel, ou null sem a casca.
static func open(filter_value: String = "") -> RecipeBookPanel:
	var tree := Engine.get_main_loop() as SceneTree
	var host := tree.root.find_child("Main", true, false) as Control
	if host == null:
		return null
	if is_instance_valid(_current):
		_current.close(true)
	CookPanel.close_current(true)
	NotebookPanel.close_current(true)
	FramePanel.close_current(true)
	ActionTray.close_current(true)
	Events.sheet_close_requested.emit()
	var panel := RecipeBookPanel.new()
	panel.name = "RecipeBookScreen"
	_current = panel
	panel._build(host, filter_value)
	return panel


static func current() -> RecipeBookPanel:
	return _current if is_instance_valid(_current) and not _current.closing else null


static func close_current(immediate: bool = false) -> void:
	var panel := current()
	if panel != null:
		panel.close(immediate)


func close(immediate: bool = false) -> void:
	if closing:
		return
	closing = true
	if _current == self:
		_current = null
	for pair: Array in [[Events.state_changed, _on_state], [Events.sheet_requested, _on_sheet], [Events.sheet_close_requested, _on_sheet_close], [Events.world_requested, _on_world]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])
	if is_instance_valid(_host) and _host.resized.is_connected(_apply_layout):
		_host.resized.disconnect(_apply_layout)
	if is_instance_valid(_blocked_main):
		_blocked_main.call("set_row2_blocker", "recipe_book", false)
		if _blocked_main.has_method("set_hud_hidden"):
			_blocked_main.call("set_hud_hidden", "recipe_book", false)
	if is_instance_valid(_world_bar) and _world_bar_was:
		_world_bar.visible = true  # a pílula do mundo e os rostos voltam
	_world_bar = null
	if is_instance_valid(_catcher):
		_catcher.queue_free()
	if immediate or Motion.reduced or not is_inside_tree():
		queue_free()
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, Motion.POP_OUT)
	tween.tween_callback(queue_free)


func _exit_tree() -> void:
	if _current == self:
		_current = null
	if is_instance_valid(_catcher):
		_catcher.queue_free()


func _on_sheet(_title: String, _content_node: Control) -> void:
	close(true)


func _on_sheet_close() -> void:
	close(true)


func _on_world(_world: String, _place: String) -> void:
	close(true)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE:
		if panel_kind != "":
			close_sheet()
		else:
			close()
		get_viewport().set_input_as_handled()


func _build(host: Control, filter_value: String) -> void:
	_host = host
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 4
	z_as_relative = false
	_seed(filter_value)
	GameState.note_screen_opened("recipes")  # conta `open:recipes` (passo do capítulo 8)
	_catcher = CookV2.make_catcher(host, "BookCatcher", func() -> void: close())
	host.add_child(self)
	_apply_layout()
	host.resized.connect(_apply_layout)
	Events.state_changed.connect(_on_state)
	Events.sheet_requested.connect(_on_sheet)
	Events.sheet_close_requested.connect(_on_sheet_close)
	Events.world_requested.connect(_on_world)
	if host.has_method("set_row2_blocker"):
		_blocked_main = host
		host.call("set_row2_blocker", "recipe_book", true)  # a linha 2 do HUD dá lugar ao livro
		if host.has_method("set_hud_hidden"):
			host.call("set_hud_hidden", "recipe_book", true)  # o livro cobre o HUD inteiro
	_world_bar = host.find_child("WorldBar", true, false) as CanvasItem
	if _world_bar != null:
		_world_bar_was = _world_bar.visible
		_world_bar.visible = false
	if not Motion.reduced:
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.14)


func _seed(filter_value: String) -> void:
	var open_types := RecipeBookUi.all_types().filter(func(id: String) -> bool: return GameState.dish_type_open(id))
	type_id = str(open_types[0]) if not open_types.is_empty() else "papinha"
	filter = "all"
	if filter_value == "secrets":
		panel_kind = "secret"
	elif filter_value in ["can", "new"]:
		filter = filter_value
	elif filter_value in open_types:
		type_id = filter_value


# --- Montagem --------------------------------------------------------------------------------

## Refaz tudo só quando a geometria muda (tamanho da tela ou posição da tábua de abas).
func _apply_layout() -> void:
	if closing or not is_instance_valid(_host):
		return
	var g := CookV2.compact_shell_geo(_host)
	if g.key == _layout_key:
		return
	_layout_key = g.key
	geo = g
	position = Vector2.ZERO
	size = _host.size
	if is_instance_valid(_layer):
		remove_child(_layer)
		_layer.queue_free()
	_layer = _plain("RecipeBook", Vector2.ZERO, size)
	add_child(_layer)
	CookV2.build_compact_frame(_layer, g)
	_build_title(g)
	_content = null
	_rebuild_content()
	CookV2.build_compact_close(_layer, g, func() -> void: close())


## Pílula do cabeçalho (do tamanho do alternador do fogão), sobre a viga.
func _build_title(g: CookV2.Geo) -> void:
	var tg := g.toggle
	var title := _plain("BookTitle", tg.position, tg.size)
	_layer.add_child(title)
	CookV2.box(title, "filter", Rect2(Vector2.ZERO, tg.size), 50, tg.size.y / 96.0, "Track")
	CookV2.txt(title, "Livro de receitas", Rect2(Vector2.ZERO, tg.size), 16, INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, NO_TEXT, 0, "BookTitleText")


## Linhas, grade e painel de baixo (a moldura e o X ficam). Guarda a rolagem antes e a devolve depois.
func _rebuild_content() -> void:
	if geo == null or _layer == null:
		return
	_capture_offsets()
	if is_instance_valid(_content):
		_layer.remove_child(_content)
		_content.queue_free()
	_content = _plain("BookContent", Vector2.ZERO, size)
	_layer.add_child(_content)
	_layer.move_child(_content, 2)  # depois do fundo e da moldura, antes do título e do X
	var g := geo
	var y := g.shelf.position.y
	_chef_strip(Rect2(g.ix0, y, g.iw, CHEF_H))
	y += CHEF_H + ROW_GAP
	_tabs_y = y
	_type_tabs(y)
	y += g.disc + 20.0
	_filters(y)
	var grid_top := y + FILTER_H + 8.0
	_grid(grid_top, g.cream_bot - 6.0)
	if panel_kind != "":
		_sheet()
	_sig = _signature()


func _capture_offsets() -> void:
	if is_instance_valid(_grid_lane):
		_grid_offset = _grid_lane.scroll.offset
	if is_instance_valid(_sheet_lane):
		_sheet_offset = _sheet_lane.scroll.offset


func _plain(node_name: String, pos: Vector2, new_size: Vector2) -> Control:
	var node := Control.new()
	node.name = node_name
	node.position = pos
	node.size = new_size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## O que o livro mostra, em uma linha: se mudar, a tela é refeita (e só então).
func _signature() -> String:
	var chef := GameState.chef_info()
	var parts: Array[String] = [type_id, filter, panel_kind, dish_key, str(chef.score), str(GameState.content_day()), "sniff" if GameState.chef_skill("sniff") else ""]
	for entry: Dictionary in _shown():
		parts.append("%s:%s:%d:%d:%d" % [entry.key, entry.known, int(entry.missing), int(entry.stars), int(entry.level)])
	if panel_kind == "dish":
		var entry := RecipeBookUi.find_entry(dish_key)
		for item: String in entry.get("inputs", {}):
			parts.append("%s=%d" % [item, GameState.inventory.count(item)])
		parts.append(str(entry.get("level", -1)))
	elif panel_kind == "secret" or panel_kind == "":
		for id: String in Database.recipe_book.secrets:
			var secret := GameState.recipe_secret(id)
			parts.append("%s:%s:%d:%s" % [id, secret.state, (secret.pieces as Array).size(), secret.get("hinted", false)])
	return "|".join(PackedStringArray(parts))


func _on_state() -> void:
	if closing or not is_inside_tree():
		return
	if _signature() != _sig:
		_rebuild_content()


## Pratos da aba e do filtro escolhidos.
func _shown() -> Array[Dictionary]:
	var list := RecipeBookUi.entries([], type_id)
	var shown: Array[Dictionary] = list
	if filter == "can":
		shown = list.filter(func(e: Dictionary) -> bool: return int(e.missing) == 0)
	elif filter == "new":
		shown = list.filter(func(e: Dictionary) -> bool: return not bool(e.known))
	return shown


func close_sheet() -> void:
	panel_kind = ""
	_sheet_offset = 0.0
	_rebuild_content()


func _open_sheet(kind: String, key: String = "") -> void:
	panel_kind = kind
	dish_key = key
	_sheet_offset = 0.0
	_rebuild_content()


# --- Faixa do cozinheiro ---------------------------------------------------------------------

func _chef_strip(rect: Rect2) -> void:
	var chef := GameState.chef_info()
	var card := _plain("ChefCard", rect.position, rect.size)
	_content.add_child(card)
	CookV2.box(card, "tray", Rect2(Vector2.ZERO, rect.size), 64, rect.size.y / 189.0, "Art")
	CookV2.contained(card, "chef_badge", Vector2(25, rect.size.y / 2.0), 36.0, "ChefBadge")
	var next := int(chef.next)
	var points := "%d/%d" % [int(chef.score), next] if next > 0 else "%d pts" % int(chef.score)
	var points_w := CookPanel.text_width(points, 12) + 6.0
	var left := 50.0
	var right := rect.size.x - 36.0
	CookV2.txt(card, str(chef.name), Rect2(left, 4, right - left - points_w - 4.0, 18), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 12, 1, NO_TEXT, 0, "ChefName")
	CookV2.txt(card, points, Rect2(right - points_w, 5, points_w, 16), 12, SOFT, HORIZONTAL_ALIGNMENT_RIGHT, 11, 1, NO_TEXT, 0, "ChefPoints")
	var base := int(chef.points)
	var fraction := float(int(chef.score) - base) / float(maxi(1, next - base)) if next > 0 else 1.0
	CookV2.progress_bar(card, Rect2(left, 26, right - left, 12), fraction, "ChefBar")
	var arrow := _plain("ChefArrow", Vector2(rect.size.x - 31.0, rect.size.y / 2.0 - 11.0), Vector2(22, 22))
	card.add_child(arrow)
	CookV2.contained(arrow, "arrow", Vector2(11, 11), 22.0, "Art")
	CookV2.tap_target(card, func() -> void: _open_sheet("chef"))


# --- Abas de tipo --------------------------------------------------------------------------------

func _type_tabs(y: float) -> void:
	var g := geo
	var types := RecipeBookUi.all_types()
	var lay := CookV2.tab_layout(g, types.size())
	_tabs_step = float(lay.step)
	var tabs := CookScroll.new()
	tabs.name = "BookTypes"
	tabs.vertical = false
	tabs.position = Vector2(float(lay.x), y)
	tabs.size = Vector2(float(lay.avail) + float(lay.pad) * 2.0, g.disc + 20.0)
	tabs.content.size = Vector2(float(lay.pad) * 2.0 + g.disc + float(types.size() - 1) * _tabs_step, g.disc + 20.0)
	_content.add_child(tabs)
	_tabs_scroll = tabs
	var label_width := float(lay.label)
	for i in types.size():
		var id := types[i]
		var locked := not GameState.dish_type_open(id)
		var def := DishRules.type_def(id)
		var card := CookV2.tab_card("BookType_" + id, str(def.name), CookV2.bowl_texture(id), str(def.get("icon_item", "")), locked, id == type_id and not locked, label_width, g.name_px, g.disc, g.name_min)
		card.position = Vector2(float(lay.pad) + i * _tabs_step, 0)
		card.set_meta("on_tap", _pick_type.bind(id, locked))
		tabs.content.add_child(card)
	var arrow := CookV2.button(_content, "BookTypeArrow", Rect2(float(lay.arrow_x), y + g.disc / 2.0 - g.arrow / 2.0, g.arrow, g.arrow), _scroll_types)
	CookV2.contained(arrow, "arrow", Vector2(g.arrow, g.arrow) / 2.0, g.arrow, "Art")


func _pick_type(id: String, locked: bool) -> void:
	if locked:
		Events.toast_requested.emit("Continue a História")
		return
	type_id = id
	filter = "all"
	_grid_offset = 0.0
	_rebuild_content()


## A seta ">" rola uma aba; no fim, volta ao começo.
func _scroll_types() -> void:
	if _tabs_scroll == null:
		return
	if _tabs_scroll.offset >= _tabs_scroll.max_offset() - 1.0:
		_tabs_scroll.scroll_to(0.0)
	else:
		_tabs_scroll.scroll_to(minf(_tabs_scroll.offset + _tabs_step, _tabs_scroll.max_offset()))


# --- Filtro --------------------------------------------------------------------------------------

func _filters(y: float) -> void:
	var g := geo
	var box := _plain("BookFilters", Vector2(g.ix0, y), Vector2(g.iw, FILTER_H))
	_content.add_child(box)
	CookV2.box(box, "filter", Rect2(0, 0, g.iw, FILTER_H), 50, FILTER_H / 96.0, "Track")
	var seg := g.iw / 3.0
	for j in FILTERS.size():
		if FILTERS[j][0] == filter:
			CookV2.box(box, "filter_on", Rect2(j * seg, 0, seg, FILTER_H), 50, FILTER_H / 96.0, "On")
	for j in FILTERS.size():
		var on: bool = FILTERS[j][0] == filter
		CookV2.txt(box, str(FILTERS[j][1]), Rect2(j * seg + 3.0, 0, seg - 6.0, FILTER_H), 13, INK if on else SOFT, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, NO_TEXT, 0, "Text%d" % j)
	# Divisórias entre os trechos que não encostam no escolhido.
	for boundary in [1, 2]:
		if FILTERS[boundary - 1][0] == filter or FILTERS[boundary][0] == filter:
			continue
		var line := ColorRect.new()
		line.name = "Line%d" % boundary
		line.color = CookV2.LINE
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.position = Vector2(boundary * seg - 0.5, 8)
		line.size = Vector2(1, 14)
		box.add_child(line)
	for j in FILTERS.size():
		var id: String = FILTERS[j][0]
		var node := CookV2.button(box, "BookFilter_" + id, Rect2(j * seg, 0, seg, FILTER_H), _pick_filter.bind(id))
		node.set_meta("selected", id == filter)


func _pick_filter(id: String) -> void:
	filter = id
	_grid_offset = 0.0
	_rebuild_content()


# --- Grade de pratos -------------------------------------------------------------------------

func _grid(top: float, bottom: float) -> void:
	var g := geo
	var grid_w := g.iw - LANE - 5.0
	var card_w := (grid_w - CARD_GAP) / 2.0
	var lane := CookLane.new()
	_content.add_child(lane)
	lane.setup(Rect2(g.ix0 - 4.0, top - 4.0, grid_w + 8.0, bottom - top + 4.0), g.ix1 - LANE / 2.0, CARD_H + CARD_GAP, "Book")
	lane.name = "BookGrid"
	_grid_lane = lane
	var shown := _shown()
	var name_px := _names_px(shown, card_w - 58.0)
	var y := LIST_TOP
	for i in shown.size():
		var card := _dish_card(shown[i], card_w, name_px)
		card.position = Vector2(4.0 + (i % 2) * (card_w + CARD_GAP), y + (i / 2) * (CARD_H + CARD_GAP))
		lane.content.add_child(card)
	var rows := int(ceil(shown.size() / 2.0))
	y += rows * (CARD_H + CARD_GAP)
	if shown.is_empty():
		var empty := CookV2.txt(lane.content, "Nada por aqui ainda.", Rect2(4, y + 8.0, grid_w, 20), 13, SOFT, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, NO_TEXT, 0, "BookEmpty")
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		y += 36.0
	var more := RecipeBookUi.invent_count([], type_id)
	if more > 0:
		CookV2.txt(lane.content, "+%d combinações para inventar" % more, Rect2(4, y, grid_w, 18), 11, SOFT, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, NO_TEXT, 0, "BookInventNote")
		y += 22.0
	y = _pages_cards(lane.content, y, grid_w)
	y = _secret_card(lane.content, y, grid_w)
	lane.finish(y + 4.0)
	lane.scroll.move_to(_grid_offset)
	lane.sync()


## Cartão do prato (88 px, igual para todos): tigela do tipo à esquerda, nome (até 2 linhas), ingredientes em ícones pequenos e, embaixo,
## estrelas + ✓ (dá para fazer agora: cartão dourado) ou "Falta N" + !. Prato por descobrir: tigela "?" e a pista.
func _dish_card(entry: Dictionary, width: float, name_px: int) -> Control:
	var known := bool(entry.known)
	var can := int(entry.missing) == 0
	var card := _plain("BookDish_" + str(entry.key).replace(":", "_"), Vector2.ZERO, Vector2(width, CARD_H))
	card.set_meta("known", known)
	card.set_meta("can", can)
	CookV2.box(card, "card_on" if can else "card", Rect2(0, 0, width, CARD_H), 40, 0.30, "Art")
	if known:
		var bowl := RecipeBookUi.bowl_texture(str(entry.type))
		CookV2.picture(card, bowl, Vector2(27, 27), Vector2(40, 40), "DishBowl")
	else:
		var mystery := CookV2.tex("mystery_bowl")
		CookV2.picture(card, mystery, Vector2(27, 27), Vector2(38, 38.0 * mystery.get_height() / mystery.get_width()), "DishBowl")
	var title := _title(entry)
	CookV2.txt(card, title, Rect2(52, 4, width - 58.0, 42), name_px, INK, HORIZONTAL_ALIGNMENT_LEFT, name_px, 2 if name_px >= 12 else 3, NO_TEXT, 0, "DishName")
	if known:
		var seen: Array[String] = []
		for id: String in entry.ingredients:
			if id not in seen:
				seen.append(id)
		for i in mini(seen.size(), 4):
			_tiny_icon(card, DishRules.main_item(seen[i]), Vector2(60.0 + i * 19.0, 55.0), "DishIngredient_%d" % i)
	else:
		_hint_row(card, entry)
	var status := _plain("DishStatus", Vector2(0, 64), Vector2(width, 22))
	card.add_child(status)
	if known:
		CookV2.stars(status, int(entry.get("stars", 0)), Vector2(9, 5), 12.0)
	if can:
		CookV2.contained(status, "check", Vector2(width - 16.0, 11), 20.0, "CanTick")
	else:
		CookV2.contained(status, "alert", Vector2(width - 16.0, 11), 20.0, "MissingBadge")
		if known:
			CookV2.txt(status, "Falta %d" % int(entry.missing), Rect2(width - 30.0 - 46.0, 3, 46, 16), 12, WARN, HORIZONTAL_ALIGNMENT_RIGHT, 11, 1, NO_TEXT, 0, "DishMissing")
	card.set_meta("on_tap", _open_sheet.bind("dish", str(entry.key)))
	return card


## Nome mostrado no cartão: o do prato conhecido ou "<Tipo> nova" enquanto não foi descoberto.
func _title(entry: Dictionary) -> String:
	return str(entry.name) if bool(entry.known) else "%s nova" % str(DishRules.type_def(str(entry.type)).name)


## Maior fonte (12 ou 11 px) em que todos os nomes da grade cabem: 12 px em até 2 linhas, 11 px em até 3. A mesma em todos os cartões.
func _names_px(shown: Array[Dictionary], width: float) -> int:
	for entry: Dictionary in shown:
		if CookV2.line_count(_title(entry), width, 12) > 2:
			return 11
	return 12


## Ícone de ingrediente pequeno (16 px) centrado em `center`.
func _tiny_icon(parent: Control, item: String, center: Vector2, node_name: String) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = node_name
	icon.texture = Database.item_icon(item)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size = Vector2(16, 16)
	icon.position = center - icon.size / 2.0
	parent.add_child(icon)
	return icon


## Pista do prato novo: o primeiro ingrediente quando o Faro de cozinha está ativo; senão "? + ?".
func _hint_row(card: Control, entry: Dictionary) -> void:
	var row := _plain("DishHint", Vector2(52, 46), Vector2(card.size.x - 58.0, 18))
	card.add_child(row)
	var ingredients: Array = entry.ingredients
	if GameState.chef_skill("sniff") and not ingredients.is_empty():
		_tiny_icon(row, DishRules.main_item(str(ingredients[0])), Vector2(8, 9), "HintIcon")
		CookV2.txt(row, "+ ?", Rect2(20, 0, 30, 18), 12, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 11, 1, NO_TEXT, 0, "HintText")
	else:
		CookV2.txt(row, "? + ?", Rect2(0, 0, 50, 18), 12, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 11, 1, NO_TEXT, 0, "HintText")


## Páginas por assunto (`recipe_book.json → pages`, ex.: "Da lagoa funda"): um cartão por página aberta, com quantos pratos dela já foram feitos.
func _pages_cards(content: Control, y: float, width: float) -> float:
	for page: Dictionary in GameState.recipe_book_pages():
		var card := _plain("BookPage_" + str(page.id), Vector2(4, y), Vector2(width, SECRET_H))
		content.add_child(card)
		var complete := int(page.done) >= int(page.total)
		CookV2.box(card, "card_on" if complete else "card", Rect2(0, 0, width, SECRET_H), 40, 0.30, "Art")
		var bowl := RecipeBookUi.bowl_texture("sopinha")
		CookV2.picture(card, bowl, Vector2(24, SECRET_H / 2.0), Vector2(30, 30), "PageBowl")
		CookV2.txt(card, str(page.name), Rect2(46, 6, width - 46.0 - 52.0, 20), 13, INK, HORIZONTAL_ALIGNMENT_LEFT, 11, 1, NO_TEXT, 0, "PageTitle")
		CookV2.txt(card, str(page.hint), Rect2(46, 26, width - 46.0 - 8.0, 22), 11, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 11, 2, NO_TEXT, 0, "PageHint")
		CookV2.txt(card, "%d/%d" % [int(page.done), int(page.total)], Rect2(width - 52.0, 6, 44, 20), 13, INK, HORIZONTAL_ALIGNMENT_RIGHT, 11, 1, NO_TEXT, 0, "PageCount")
		y += SECRET_H + 4.0
	return y


## Receita secreta no fim da grade: cadeado, título e as páginas já achadas (`cv_page` cheia ou tracejada).
func _secret_card(content: Control, y: float, width: float) -> float:
	var secrets: Array = []
	for id: String in Database.recipe_book.secrets:
		secrets.append(GameState.recipe_secret(id))
	if secrets.is_empty():
		return y
	var pending: Dictionary = secrets[0]
	for secret: Dictionary in secrets:
		if secret.state in ["pista", "desconhecida"]:
			pending = secret
			break
	var pieces: Array = pending.pieces
	var total := (Database.recipe_book.secrets[str(pending.id)].pieces as Array).size()
	var card := _plain("BookSecret", Vector2(4, y), Vector2(width, SECRET_H))
	content.add_child(card)
	CookV2.box(card, "card", Rect2(0, 0, width, SECRET_H), 40, 0.30, "Art")
	var lock := CookV2.file_texture(HomeUi.DIR + "farm_lock.png")
	CookV2.picture(card, lock, Vector2(24, SECRET_H / 2.0), Vector2(22, 22.0 * lock.get_height() / lock.get_width()), "SecretLock")
	var pages_w := total * 21.0
	CookV2.txt(card, "Receita secreta", Rect2(44, 8, width - 44.0 - pages_w - 16.0, 20), 13, INK, HORIZONTAL_ALIGNMENT_LEFT, 11, 1, NO_TEXT, 0, "SecretTitle")
	CookV2.txt(card, "páginas %d/%d" % [pieces.size(), total], Rect2(44, 28, width - 44.0 - pages_w - 16.0, 16), 11, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 11, 1, NO_TEXT, 0, "SecretCount")
	for i in total:
		var found := i in pieces
		CookV2.contained(card, "page" if found else "page_empty", Vector2(width - 14.0 - pages_w + 10.5 + i * 21.0, SECRET_H / 2.0), 18.0, "SecretPage_%d" % i).set_meta("found", found)
	card.set_meta("on_tap", _open_sheet.bind("secret"))
	return y + SECRET_H + 4.0


# --- Painéis de baixo --------------------------------------------------------------------------

## Fundo escurecido + tábua `cv_plank` do fim da fileira de tipos até o fim do creme (como a janelinha de ingredientes do fogão).
func _sheet(shrink: float = 0.0) -> void:
	var g := geo
	var dim := ColorRect.new()
	dim.name = "BookDim"
	dim.color = Color8(60, 30, 10, 90)
	dim.position = Vector2(0, CookV2.dim_top(g))
	dim.size = Vector2(g.w, g.cream_bot + 3.0 - CookV2.dim_top(g))
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.on_tap(dim, close_sheet)
	_content.add_child(dim)
	var sheet_top := _tabs_y + g.disc + 16.0
	var plank := Rect2(g.ix0 - 3.0, sheet_top + shrink, g.iw + 6.0, g.cream_bot - 4.0 - sheet_top - shrink)
	var sheet := _plain({"dish": "BookDishSheet", "chef": "ChefPath", "secret": "BookSecretSheet"}[panel_kind], plank.position, plank.size)
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP  # o toque dentro da tábua nunca chega ao fundo escurecido
	_content.add_child(sheet)
	CookV2.box(sheet, "plank", Rect2(Vector2.ZERO, plank.size), 48, CookV2.Geo.PLANK_K, "Panel")
	var x0 := CookV2.Geo.P_IN
	var x1 := plank.size.x - CookV2.Geo.P_IN
	var top := CookV2.Geo.P_IN
	var bottom := plank.size.y - CookV2.Geo.P_IN
	match panel_kind:
		"dish":
			_dish_sheet(sheet, x0, x1, top, bottom)
		"chef":
			_chef_sheet(sheet, x0, x1, top, bottom)
		_:
			_secret_sheet(sheet, x0, x1, top, bottom)
	var close_rect := Rect2(x1 - 28.0, top + 1.0, 28.0, 28.0)
	var close_node := CookV2.button(sheet, "BookSheetClose", close_rect, close_sheet)
	CookV2.contained(close_node, "close", close_rect.size / 2.0, 28.0, "Art")
	# Painel do prato: a tábua só sobe até onde o conteúdo pede; sobrou espaço → refaz mais baixa.
	if panel_kind == "dish" and shrink == 0.0 and _dish_slack > 1.0:
		var slack := _dish_slack
		_content.remove_child(dim)
		dim.queue_free()
		_content.remove_child(sheet)
		sheet.queue_free()
		_sheet(floorf(slack))


## Lista que rola dentro da tábua entre `top` e `bottom` (mesma faixa de 14 px da grade) com a largura útil `x0`..`x1`.
func _sheet_lane_in(sheet: Control, x0: float, x1: float, top: float, bottom: float, step: float) -> CookLane:
	var grid_w := (x1 - x0) - LANE - 5.0
	var lane := CookLane.new()
	sheet.add_child(lane)
	lane.setup(Rect2(x0 - 4.0, top, grid_w + 8.0, bottom - top), x1 - LANE / 2.0, step, "Sheet")
	_sheet_lane = lane
	return lane


## Largura útil do conteúdo de uma lista de tábua (sem a faixa de rolagem).
func _lane_width(x0: float, x1: float) -> float:
	return (x1 - x0) - LANE - 5.0


# --- Painel do prato ---------------------------------------------------------------------------

func _dish_sheet(sheet: Control, x0: float, x1: float, top: float, bottom: float) -> void:
	var entry := RecipeBookUi.find_entry(dish_key)
	if entry.is_empty():
		CookV2.txt(sheet, "Prato não encontrado.", Rect2(x0, top, x1 - x0 - 34.0, 22), 14, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 11, 1, NO_TEXT, 0, "BookDishName")
		return
	var known := bool(entry.known)
	var can := int(entry.missing) == 0
	var level := int(entry.level)
	var key := str(entry.key)
	# Cabeçalho fixo: prato na caixa de ingrediente, nome (até 3 linhas, 12 px no mínimo) e sabor.
	var frame := CookV2.box(sheet, "ingredient", Rect2(x0, top, 48, 48), 30, 0.2, "BookDishFrame")
	frame.set_meta("kind", "picture")
	if known:
		CookV2.picture(sheet, RecipeBookUi.bowl_texture(str(entry.type)), Vector2(x0 + 24.0, top + 24.0), Vector2(38, 38), "BookDishBowl")
	else:
		var mystery := CookV2.tex("mystery_bowl")
		CookV2.picture(sheet, mystery, Vector2(x0 + 24.0, top + 24.0), Vector2(36, 36.0 * mystery.get_height() / mystery.get_width()), "BookDishBowl")
	var name_left := x0 + 56.0
	var name_w := x1 - 34.0 - name_left
	var title := str(entry.name) if known else "%s ainda não feita" % str(DishRules.type_def(str(entry.type)).name)
	var taste := RecipeBookUi.taste_line(entry) if known else "Descubra no Inventar"
	var two := CookV2.line_count(title, name_w, 14) <= 2
	var name_h := 34.0 if two else 46.0
	var name_node := CookV2.txt(sheet, title, Rect2(name_left, top, name_w, name_h), 14 if two else 12, INK, HORIZONTAL_ALIGNMENT_LEFT, 12, 2 if two else 3, NO_TEXT, 0, "BookDishName")
	name_node.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var taste_lines := mini(2, CookV2.line_count(taste, name_w, 11))
	CookV2.txt(sheet, taste, Rect2(name_left, top + name_h + 1.0, name_w, 14.0 * taste_lines), 11, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 11, taste_lines, NO_TEXT, 0, "BookDishTaste")
	var head_h := maxf(48.0, name_h + 2.0 + 14.0 * taste_lines)
	# Botões fixos embaixo.
	var button_y := bottom - geo.btn_h
	var pair_ref: Array = []
	var shake := func(index: int) -> void:
		if pair_ref.size() > index:
			Motion.shake(pair_ref[index])
	var missing_reason := "Falta %d ingrediente%s" % [int(entry.missing), "" if int(entry.missing) == 1 else "s"]
	var left: Dictionary
	var right: Dictionary
	if not known:
		left = {"name": "BookInvent", "text": "Inventar", "icon": "hat", "action": RecipeBookUi.open_kitchen.bind("invent")}
		right = {"name": "BookCookTogether", "text": "Cozinhar junto", "icon": "heart", "locked": true, "action": func() -> void:
			Events.toast_requested.emit("Descubra no Inventar")
			shake.call(1)}
	elif can:
		left = {"name": "BookQueue", "text": "Colocar na fila", "icon": "hat", "action": RecipeBookUi.queue_entry.bind(entry)}
		right = {"name": "BookCookTogether", "text": "Cozinhar junto", "icon": "heart", "action": RecipeBookUi.open_kitchen.bind("together:" + key)}
	else:
		left = {"name": "BookQueue", "text": "Colocar na fila", "icon": "hat", "locked": true, "action": func() -> void:
			Events.toast_requested.emit(missing_reason)
			shake.call(0)}
		right = {"name": "BookCookTogether", "text": "Cozinhar junto", "icon": "heart", "locked": true, "action": func() -> void:
			Events.toast_requested.emit(missing_reason)
			shake.call(1)}
	var pair := CookV2.two_buttons(sheet, x0, x1, button_y, left, right, geo.btn_h)
	pair_ref.assign(pair)
	# Lista do meio (rola só se não couber): maestria, ganho do próximo nível e ingredientes.
	var lane := _sheet_lane_in(sheet, x0, x1, top + head_h + 6.0, button_y - 6.0, 60.0)
	var width := _lane_width(x0, x1)
	var content := lane.content
	var cy := 4.0
	if known:
		cy = _levels(content, key, level, 4.0, cy, width)
	var need_row_y := cy
	cy = _ingredients(content, entry, known, can, 4.0, need_row_y, width)
	lane.finish(cy + 4.0)
	_dish_slack = maxf(0.0, lane.area_rect.size.y - (cy + 4.0))
	lane.scroll.move_to(_sheet_offset)
	lane.sync()


## Os quatro níveis de maestria em pílulas iguais (douradas até o atual) e a frase do próximo ganho; devolve o y seguinte.
func _levels(content: Control, key: String, level: int, x: float, y: float, width: float) -> float:
	var rows: Array = Database.recipe_book.mastery
	var box := _plain("BookLevels", Vector2(x, y), Vector2(width, 18))
	content.add_child(box)
	var gap := 4.0
	var seg := (width - gap * (rows.size() - 1)) / rows.size()
	for i in rows.size():
		var reached := i <= level
		var rect := Rect2(i * (seg + gap), 0, seg, 18)
		var pill := CookV2.box(box, "pill_gold" if reached else "pill_neutral", rect, 38, 18.0 / 77.0, "LevelPill_%d" % i)
		pill.set_meta("reached", reached)
		var label := CookV2.txt(box, str(rows[i].name), Rect2(rect.position.x + 2.0, 0, seg - 4.0, 18), 10, INK if i == level else (INK if reached else SOFT), HORIZONTAL_ALIGNMENT_CENTER, 8, 1, NO_TEXT, 0, "LevelName_%d" % i)
		label.set_meta("tag", true)
		if i == level:
			label.set_meta("current", true)
	var mastery := GameState.recipe_mastery(key)
	var next := int(mastery.next)
	var line := "Nível máximo: Especialidade!"
	if next > 0:
		var left := next - int(mastery.score)
		line = "mais %d %s → %s: %s" % [left, "preparo" if left == 1 else "preparos", str(rows[level + 1].name), RecipeBookUi.level_gain(level + 1)]
	var lines := CookV2.line_count(line, width, 11)
	CookV2.txt(content, line, Rect2(x, y + 22.0, width, 14.0 * lines), 11, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 11, lines, NO_TEXT, 0, "BookNextLevel").vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return y + 22.0 + 14.0 * lines + 8.0


## Cartões de ingrediente do prato (iguais aos da tábua do fogão: 50 px, ícone e pílula tem/precisa; toque = Como fazer ou ir buscar).
## Ingrediente ainda escondido vira "?". Falta algo: botãozinho "Buscar" ao lado (ou embaixo, se não couber).
func _ingredients(content: Control, entry: Dictionary, known: bool, can: bool, x: float, y: float, width: float) -> float:
	var ingredients: Array = entry.ingredients
	var distinct: Array[String] = []
	for id: String in ingredients:
		if id not in distinct:
			distinct.append(id)
	var sniff := GameState.chef_skill("sniff")
	for index in distinct.size():
		var id := distinct[index]
		var pos := Vector2(x + index * 55.0, y)
		var visible_one := known or (sniff and index == 0)
		var card := _plain("BookNeed_" + id if visible_one else "BookNeedHidden_%d" % index, pos, Vector2(50, 50))
		content.add_child(card)
		CookV2.box(card, "ingredient", Rect2(0, 0, 50, 50), 30, 0.2, "Art")
		if visible_one:
			var item := DishRules.main_item(id)
			var need := ingredients.count(id)
			var have := GameState.recipe_ingredient_stock(id)
			var ok := have >= need
			card.set_meta("ok", ok)
			CookV2.item(card, item, Vector2(25, 19), 28.0, "Icon")
			CookV2.box(card, "pill_ok" if ok else "pill_missing", Rect2(6, 33, 38, 14), 34, 14.0 / 75.0, "Pill")
			CookV2.at(card, "%d/%d" % [have, need], 25.0, 40.0, 11, CookV2.WHITE, "c", 11, 36.0, NO_TEXT, 0, "Count")
			card.set_meta("on_tap", RecipeBookUi.fetch_item.bind(item, id))
		else:
			CookV2.txt(card, "?", Rect2(0, 6, 50, 38), 24, SOFT, HORIZONTAL_ALIGNMENT_CENTER, 14, 1, NO_TEXT, 0, "Mark")
	var end_y := y + 50.0
	if not can:
		var fetch_w := 70.0
		var used := distinct.size() * 55.0
		var rect := Rect2(x + width - fetch_w, y + 9.0, fetch_w, 32.0)
		if used > width - fetch_w - 4.0:
			rect = Rect2(x + width - fetch_w, y + 54.0, fetch_w, 32.0)
			end_y = y + 86.0
		CookV2.small_button(content, "BookFetch", "Buscar", rect, RecipeBookUi.fetch_missing.bind(entry), false, true)
	return end_y


# --- Caminho do cozinheiro -----------------------------------------------------------------------

func _chef_sheet(sheet: Control, x0: float, x1: float, top: float, bottom: float) -> void:
	var chef := GameState.chef_info()
	var rows: Array = GameState.chef_levels()
	var level := int(chef.level)
	var text_w := x1 - x0 - 34.0
	CookV2.txt(sheet, "Nível: %s" % str(chef.name), Rect2(x0, top, text_w, 22), 15, INK, HORIZONTAL_ALIGNMENT_LEFT, 12, 1, NO_TEXT, 0, "ChefTitle")
	var how := "%d pontos · +1 por prato, +2 por prato novo e as estrelas do Cozinhar junto" % int(chef.score)
	var how_lines := mini(2, CookV2.line_count(how, text_w, 11))
	CookV2.txt(sheet, how, Rect2(x0, top + 24.0, text_w, 14.0 * how_lines), 11, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 11, how_lines, NO_TEXT, 0, "ChefHow").vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var list_top := top + 24.0 + 14.0 * how_lines + 6.0
	var lane := _sheet_lane_in(sheet, x0, x1, list_top, bottom, 56.0)
	lane.scroll.name = "ChefScroll"
	var width := _lane_width(x0, x1)
	var y := 4.0
	for i in rows.size():
		y += _chef_row(lane.content, rows, i, level, int(chef.score), Vector2(4, y), width) + 4.0
	lane.finish(y + 2.0)
	lane.scroll.move_to(_sheet_offset)
	lane.sync()


## Uma habilidade: disco `cv_tab` com o ícone, nome, texto que quebra e, à direita, ✓ (já ganha) ou os pontos que pedem.
## Devolve a altura da linha.
func _chef_row(content: Control, rows: Array, index: int, level: int, score: int, pos: Vector2, width: float) -> float:
	var row: Dictionary = rows[index]
	var skill: Dictionary = row.skill
	var got := index <= level
	var next := index == level + 1
	var text_w := width - 52.0 - 56.0
	var lines := CookV2.line_count(str(skill.text), text_w, 11)
	var height := maxf(50.0, 24.0 + 13.0 * lines + 8.0 + (9.0 if next else 0.0))
	var holder := _plain("ChefSkill_" + str(skill.id), pos, Vector2(width, height))
	holder.set_meta("state", "got" if got else ("next" if next else "locked"))
	content.add_child(holder)
	CookV2.box(holder, "tray", Rect2(0, 0, width, height), 64, minf(height, 56.0) / 189.0, "Art")
	CookV2.contained(holder, "tab_on" if got else "tab", Vector2(26, height / 2.0), 40.0, "Disc")
	if got or next:
		CookV2.picture(holder, UiKit.ui_icon(str(skill.icon)), Vector2(26, height / 2.0), Vector2(26, 26), "SkillIcon")
	else:
		var lock := CookV2.file_texture(HomeUi.DIR + "farm_lock.png")
		CookV2.picture(holder, lock, Vector2(26, height / 2.0), Vector2(18, 18.0 * lock.get_height() / lock.get_width()), "LockIcon")
	CookV2.txt(holder, str(skill.name), Rect2(52, 5, text_w, 18), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 12, 1, NO_TEXT, 0, "SkillName")
	var detail := CookV2.txt(holder, str(skill.text), Rect2(52, 23, text_w, 13.0 * lines), 11, SOFT if not got else INK, HORIZONTAL_ALIGNMENT_LEFT, 11, lines, NO_TEXT, 0, "SkillText")
	detail.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if got:
		CookV2.contained(holder, "check", Vector2(width - 22.0, 18), 22.0, "ChefDone")
	else:
		CookV2.txt(holder, "%d pts" % int(row.points), Rect2(width - 52.0, 9, 44, 16), 11, SOFT, HORIZONTAL_ALIGNMENT_RIGHT, 11, 1, NO_TEXT, 0, "ChefTag")
	if next:
		var base := int(rows[index - 1].points)
		CookV2.progress_bar(holder, Rect2(52, 23.0 + 13.0 * lines + 3.0, width - 52.0 - 12.0, 6), float(score - base) / float(maxi(1, int(row.points) - base)), "ChefNextBar")
	if not got and not next:
		holder.modulate.a = 0.75
	return height


# --- Receitas secretas -------------------------------------------------------------------------

func _secret_sheet(sheet: Control, x0: float, x1: float, top: float, bottom: float) -> void:
	CookV2.txt(sheet, "Receitas secretas", Rect2(x0, top, x1 - x0 - 34.0, 22), 15, INK, HORIZONTAL_ALIGNMENT_LEFT, 12, 1, NO_TEXT, 0, "BookSecretTitle")
	var lane := _sheet_lane_in(sheet, x0, x1, top + 30.0, bottom, 80.0)
	lane.scroll.name = "SecretScroll"
	var width := _lane_width(x0, x1)
	var y := 4.0
	for id: String in Database.recipe_book.secrets:
		y += _secret_entry(lane.content, GameState.recipe_secret(id), Vector2(4, y), width) + 6.0
	lane.finish(y)
	lane.scroll.move_to(_sheet_offset)
	lane.sync()


## Uma receita secreta numa bandeja: título + páginas, contagem, o que a pista já revelou e cada próximo passo com o "Ir" amarelo.
func _secret_entry(content: Control, secret: Dictionary, pos: Vector2, width: float) -> float:
	var card := _plain("BookSecret_" + str(secret.id), pos, Vector2(width, 100))
	content.add_child(card)
	var inner := width - 20.0
	var pieces: Array = secret.pieces
	var total := (Database.recipe_book.secrets[str(secret.id)].pieces as Array).size()
	var pages_w := total * 26.0
	var y := 8.0
	CookV2.txt(card, str(secret.name), Rect2(10, y, inner - pages_w - 4.0, 24), 14, INK, HORIZONTAL_ALIGNMENT_LEFT, 12, 1, NO_TEXT, 0, "SecretName")
	for i in total:
		var found := i in pieces
		CookV2.contained(card, "page" if found else "page_empty", Vector2(width - 10.0 - pages_w + 13.0 + i * 26.0 - 2.0, y + 12.0), 22.0, "SecretPage_%d" % i).set_meta("found", found)
	y += 26.0
	CookV2.txt(card, "%d/%d páginas" % [pieces.size(), total], Rect2(10, y, inner, 14), 11, SOFT, HORIZONTAL_ALIGNMENT_LEFT, 11, 1, NO_TEXT, 0, "SecretCount")
	y += 18.0
	var waiting: bool = secret.state in ["pista", "desconhecida"]
	var step := 0
	if not waiting:
		CookV2.small_button(card, "SecretSee_" + str(secret.id), "Ver receita", Rect2(width - 10.0 - 96.0, y, 96, 32), func() -> void: _open_sheet("dish", str(secret.key)), false, true)
		y += 36.0
	if not (secret.revealed as Array).is_empty() and waiting:
		var names: Array[String] = []
		for id: String in secret.revealed:
			names.append(str(DishRules.ingredient(id).name))
		y = _note(card, "Ingredientes da pista · " + ", ".join(names), y, inner, INK)
	var hint: Dictionary = secret.hint
	if bool(secret.hinted):
		y = _note(card, "“%s”" % str(hint.text), y, inner, INK)
	elif waiting:
		y = _destination(card, "SecretGo_%s_%d" % [secret.id, step], str(hint.label), hint.go, y, width)
		step += 1
	var next: Dictionary = secret.next
	if not next.is_empty():
		y = _note(card, "Próxima página · faltam %d" % int(next.left), y, inner, SOFT)
		y = _destination(card, "SecretGo_%s_%d" % [secret.id, step], str(next.label), next.go, y, width)
	var height := y + 6.0
	card.size.y = height
	var art := CookV2.box(card, "tray", Rect2(0, 0, width, height), 64, 56.0 / 189.0, "Art")
	card.move_child(art, 0)
	return height


func _note(card: Control, text: String, y: float, inner: float, color: Color) -> float:
	var lines := CookV2.line_count(text, inner, 11)
	var label := CookV2.txt(card, text, Rect2(10, y, inner, 14.0 * lines), 11, color, HORIZONTAL_ALIGNMENT_LEFT, 11, lines, NO_TEXT, 0, "SecretNote")
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return y + 14.0 * lines + 4.0


## Linha "texto … [Ir]": o texto quebra à esquerda e o botãozinho amarelo (64×32, toque de 44) fica à direita.
func _destination(card: Control, node_name: String, text: String, target: Dictionary, y: float, width: float) -> float:
	var text_w := width - 20.0 - 72.0
	var lines := CookV2.line_count(text, text_w, 11)
	var height := maxf(32.0, 14.0 * lines)
	var label := CookV2.txt(card, text, Rect2(10, y, text_w, height), 11, INK, HORIZONTAL_ALIGNMENT_LEFT, 11, lines, NO_TEXT, 0, "SecretStep")
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	CookV2.small_button(card, node_name, "Ir", Rect2(width - 10.0 - 64.0, y + (height - 32.0) / 2.0, 64, 32), Places.go.bind(target), false, true)
	return y + height + 4.0
