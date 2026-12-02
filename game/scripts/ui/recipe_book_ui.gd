class_name RecipeBookUi
extends RefCounted
## Livro de receitas, tela própria (refeito em 02/12/2026 com as peças ilustradas de `tools/recipe_book_art.py`).
## De cima para baixo: faixa do cozinheiro, abas redondas por tipo de prato (com a tigela do tipo), um filtro
## Todas · Dá pra fazer · Novas e a grade de cartões grandes em 2 colunas (só ela rola). Por cima, um painel de baixo
## (prato, caminho do cozinheiro ou receitas secretas). A Panela e a barra "Meus ingredientes" saíram (pedido do Vitor).
## O estado fica no `model` da folha: `book_type`, `book_filter`, `book_panel` ("", "dish", "chef", "secret"),
## `book_dish`, `book_grid` (rolagem). `book_pot` continua existindo, sempre vazio (as consultas aceitam ingredientes).

const PAPER := Color("fffaf0")
const CREAM := Color("f6ebd8")
const LINE := Color("d9b98a")
const MUTED := Color("806345")
const CAN := Color("4fa35b")
const NEED := Color("fde7cf")
const HAVE := Color("e7f5e1")
const LATE := Color("d9822b")  # "Falta N"
const RING_COLORS: Array[Color] = [Color("e5cda6"), Color("d9b98a"), Color("e8a33a"), Color("c98b1e")]
const TYPE_ORDER: Array[String] = ["papinha", "sopinha", "mingau", "petisco", "biscoito"]
const ART_DIR := "res://assets/sprites/ui/recipe_book/rb_"
const COLS := 2
const GAP := 8.0
const GUTTER := 10.0  # coluna da barra de rolagem: os cartões terminam antes dela
const CARD_H := 146.0
const CARD_PAD := 9.0
const BOWL := Vector2(92, 64)
const GLOW := 6.0  # folga em volta da grade para o brilho do cartão dourado não ser cortado
const CHEF_H := 44.0
const TYPES_H := 70.0
const TAB_DISC := 46.0
const FILTERS_H := 44.0
const SEP := 6.0
const FILTERS: Array[Dictionary] = [
	{"id": "all", "text": "Todas"},
	{"id": "can", "text": "Dá pra fazer"},
	{"id": "new", "text": "Novas"},
]
# Margens (px da textura) das peças que esticam.
const MARGINS := {
	"card": Vector4i(44, 44, 44, 44), "card_on": Vector4i(64, 64, 64, 64),
	"pill": Vector4i(82, 81, 82, 81), "segment": Vector4i(56, 56, 56, 56),
	"track": Vector4i(28, 27, 28, 27), "fill": Vector4i(29, 29, 29, 29),
}


## Altura que sobra para a grade depois das faixas fixas.
static func grid_height(size_y: float, _unused: bool = true) -> float:
	return maxf(120.0, size_y - (CHEF_H + TYPES_H + FILTERS_H + SEP * 3.0))


## `size` = área útil do caderninho (o corpo é um Control de tamanho fixo: só a grade e a barra rolam).
static func body(model: Dictionary, refresh: Callable, size: Vector2 = Vector2(290, 440)) -> Control:
	var root := Control.new()
	root.name = "RecipeBook"
	root.custom_minimum_size = size
	root.size = size
	root.clip_contents = true
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	_seed(model)
	_render(root, model, refresh, size)
	return root


static func _seed(model: Dictionary) -> void:
	var types := _types()
	if not model.has("book_type") or str(model.book_type) not in types:
		model["book_type"] = types[0] if not types.is_empty() else "papinha"
	model["book_pot"] = []
	if not model.has("book_filter"):
		model["book_filter"] = "all"
	if not model.has("book_panel"):
		model["book_panel"] = ""
	if not model.has("book_grid"):
		model["book_grid"] = {"scroll": 0}


# --- Dados ---------------------------------------------------------------------------------------

static func _types() -> Array[String]:
	var result: Array[String] = []
	var all: Array = DishRules.types()
	for id: String in TYPE_ORDER:
		if id in all and GameState.dish_type_open(id):
			result.append(id)
	for id: Variant in all:
		if str(id) not in result and str(id) not in TYPE_ORDER and GameState.dish_type_open(str(id)):
			result.append(str(id))
	return result


## Ingredientes que o jogador já pode ter visto (abertos no capítulo atual).
static func _shown_ingredients() -> Array:
	var open := DishRules.available(mini(11, GameState.content_day()))
	var result: Array = []
	for id: String in DishRules.order():
		if id in open:
			result.append(id)
	return result


static func _level(key: String) -> int:
	var name := str(GameState.recipe_mastery(key).get("name", ""))
	var rows: Array = Database.recipe_book.mastery
	for i in rows.size():
		if str(rows[i].name) == name:
			return i
	return 0


static func _missing(inputs: Dictionary) -> int:
	var total := 0
	for item: String in inputs:
		total += maxi(0, int(inputs[item]) - GameState.inventory.count(item))
	return total


## Pratos para mostrar: os conhecidos (receitas e pratos feitos) e os com nome ainda não feitos. Com a Panela
## vazia vale só o tipo da aba; com ingredientes na Panela entram os pratos de todos os tipos que levam todos eles.
static func entries(selected: Array, type_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var known_keys := {}
	for row: Dictionary in GameState.recipe_book_rows([]):
		known_keys[GameState.dish_key(str(row.type), row.ingredients)] = true
		if selected.is_empty() and str(row.type) != type_id:
			continue
		if not selected.all(func(id: String) -> bool: return id in row.ingredients):
			continue
		var entry := row.duplicate()
		entry["known"] = true
		entry["level"] = _level(str(row.key))
		result.append(entry)
	var open := _shown_ingredients()
	for named: Dictionary in Database.dishes.named:
		if bool(named.get("secret", false)):
			continue
		var type := str(named.type)
		var key := GameState.dish_key(type, named.ingredients)
		if known_keys.has(key) or not GameState.dish_type_open(type):
			continue
		if selected.is_empty() and type != type_id:
			continue
		if not selected.all(func(id: String) -> bool: return id in named.ingredients):
			continue
		if not named.ingredients.all(func(id: String) -> bool: return id in open):
			continue
		var ingredients := DishRules.canon(named.ingredients)
		var inputs := GameState.dish_inputs(ingredients)
		result.append({"key": key, "type": type, "ingredients": ingredients, "known": false, "level": -1,
			"name": "?", "item": DishRules.icon_item(type, ingredients), "inputs": inputs, "missing": _missing(inputs), "stars": 0})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var can_a := int(a.missing) == 0
		var can_b := int(b.missing) == 0
		if can_a != can_b:
			return can_a
		if bool(a.known) != bool(b.known):
			return bool(a.known)
		return str(a.name).naturalnocasecmp_to(str(b.name)) < 0)
	return result


static func find_entry(key: String) -> Dictionary:
	for type_id: String in _types():
		for entry: Dictionary in entries([], type_id):
			if str(entry.key) == key:
				return entry
	return {}


## Pratos com nome (sem os secretos) de um tipo: [feitos, total].
static func type_progress(type_id: String) -> Vector2i:
	var known := {}
	for row: Dictionary in GameState.recipe_book_rows([]):
		known[GameState.dish_key(str(row.type), row.ingredients)] = true
	var done := 0
	var total := 0
	for named: Dictionary in Database.dishes.named:
		if str(named.type) != type_id or bool(named.get("secret", false)):
			continue
		total += 1
		if known.has(GameState.dish_key(type_id, named.ingredients)):
			done += 1
	return Vector2i(done, total)


## Combinações sem nome ainda por inventar (do tipo, ou de todos com a Panela cheia).
static func invent_count(selected: Array, type_id: String) -> int:
	var known := {}
	for row: Dictionary in GameState.recipe_book_rows([]):
		known[GameState.dish_key(str(row.type), row.ingredients)] = true
	var total := 0
	for entry: Dictionary in GameState._recipe_combinations():
		if selected.is_empty() and str(entry.type) != type_id:
			continue
		if not selected.all(func(id: String) -> bool: return id in entry.ingredients):
			continue
		if known.has(GameState.dish_key(str(entry.type), entry.ingredients)):
			continue
		if not DishRules.named(str(entry.type), entry.ingredients).is_empty():
			continue
		total += 1
	return total


# --- Peças ---------------------------------------------------------------------------------------

static func _t(value: String, px: int, color: Color = Palette.WOOD_INK, wrap: bool = false) -> Label:
	var label := StepCardUi.wood(value, px, color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


static func _box(color: Color, border: Color, radius: int, border_width: int = 1, pad: Vector4 = Vector4(6, 4, 6, 4)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad.x
	style.content_margin_top = pad.y
	style.content_margin_right = pad.z
	style.content_margin_bottom = pad.w
	return style


static func _panel(style: StyleBoxFlat, node_name: String = "") -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	if node_name != "":
		panel.name = node_name
	return panel


## Toque que vira ação só se o dedo não arrastou (as listas rolam por baixo). Aceita toque e mouse; o mesmo gesto
## que chega pelos dois (toque + mouse emulado) conta uma vez só.
static func _tap(control: Control, action: Callable) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_PASS
	control.gui_input.connect(func(event: InputEvent) -> void:
		var pressed := false
		var at := Vector2.ZERO
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			pressed = (event as InputEventMouseButton).pressed
			at = (event as InputEventMouseButton).position
		elif event is InputEventScreenTouch:
			pressed = (event as InputEventScreenTouch).pressed
			at = (event as InputEventScreenTouch).position
		else:
			return
		var global_at := control.get_global_transform_with_canvas() * at
		if pressed:
			control.set_meta("tap_from", global_at)
		elif control.has_meta("tap_from"):
			var from: Vector2 = control.get_meta("tap_from")
			control.remove_meta("tap_from")
			var now := Time.get_ticks_msec()
			if now - int(control.get_meta("tap_at", -1000)) < 250:
				return
			if from.distance_to(global_at) < 14.0 and Rect2(Vector2.ZERO, control.size).has_point(at):
				control.set_meta("tap_at", now)
				action.call())


static func _ignore(node: Node) -> void:
	for child: Node in node.get_children():
		if child is Control and not (child as Control).has_meta("keep_mouse"):
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore(child)


static func _pic(item: String, px: float) -> TextureRect:
	return StationWood.item_pic(item, Database.item_icon(item), px)


## Ícone reduzido para caber no quadrado (nunca passa dele, ao contrário do pixel em tamanho original).
static func _small_pic(item: String, px: float) -> TextureRect:
	var rect := TextureRect.new()
	var food := StationWood.food_texture(item)
	rect.texture = food if food != null else Database.item_icon(item)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.custom_minimum_size = Vector2(px, px)
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Linha com a mesma folga à direita (a coluna da barra de rolagem fica livre).
## Faixa do topo: largura toda (a grade guarda a mesma folga dos dois lados, então tudo fica centrado).
static func _row(control: Control) -> Control:
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_child(control)
	return margin


static func _button(caption: String, green: bool, node_name: String, action: Callable) -> Button:
	var button := WelcomeSheet._button(caption, green, 120.0, node_name, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.x = 100.0
	return button


# --- Arte ----------------------------------------------------------------------------------------

static func art(name: String) -> Texture2D:
	var path := ART_DIR + name + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## Fundo que estica (NinePatch) na escala `scale`: só o miolo liso estica, os cantos ficam na razão da arte.
## `grow` = quanto a arte passa para fora do retângulo (o brilho do cartão escolhido).
static func _bg(name: String, scale: float, grow: float = 0.0, node_name: String = "Art") -> Control:
	var holder := Control.new()
	holder.name = node_name
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var patch := NinePatchRect.new()
	patch.name = "Patch"
	patch.texture = art(name)
	var margins: Vector4i = MARGINS[name]
	patch.patch_margin_left = margins.x
	patch.patch_margin_top = margins.y
	patch.patch_margin_right = margins.z
	patch.patch_margin_bottom = margins.w
	patch.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	patch.scale = Vector2.ONE * scale
	holder.add_child(patch)
	var fit := func() -> void:
		patch.position = -Vector2(grow, grow)
		patch.size = (holder.size + Vector2(grow, grow) * 2.0) / scale
	holder.resized.connect(fit)
	fit.call()
	return holder


## Painel com a peça `name` atrás e o conteúdo numa margem (`_inner(shell)`).
static func _shell(name: String, scale: float, node_name: String, pad: Vector4, grow: float = 0.0) -> PanelContainer:
	var shell := PanelContainer.new()
	shell.name = node_name
	shell.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	shell.mouse_filter = Control.MOUSE_FILTER_PASS
	shell.add_child(_bg(name, scale, grow))
	var inner := MarginContainer.new()
	inner.name = "Inner"
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("margin_left", int(pad.x))
	inner.add_theme_constant_override("margin_top", int(pad.y))
	inner.add_theme_constant_override("margin_right", int(pad.z))
	inner.add_theme_constant_override("margin_bottom", int(pad.w))
	shell.add_child(inner)
	return shell


static func _inner(shell: Control) -> MarginContainer:
	return shell.get_node("Inner") as MarginContainer


static func _picture(texture: Texture2D, px: Vector2, node_name: String = "") -> TextureRect:
	var rect := TextureRect.new()
	if node_name != "":
		rect.name = node_name
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.custom_minimum_size = px
	rect.size = px
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Tigela ilustrada do tipo (ou a da receita nova); tipo sem arte própria usa o ícone do prato.
static func bowl_texture(type_id: String, known: bool = true) -> Texture2D:
	var texture := art("bowl_" + type_id) if known else art("bowl_new")
	if texture != null:
		return texture
	var item := str(DishRules.type_def(type_id).get("icon_item", ""))
	var food := StationWood.food_texture(item)
	return food if food != null else Database.item_icon(item)


## Barra de progresso ilustrada (trilho + preenchimento mel).
static func _bar(fraction: float, height: float, node_name: String = "Bar") -> Control:
	var bar := Control.new()
	bar.name = node_name
	bar.custom_minimum_size = Vector2(0, height)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track := _bg("track", height / 55.0, 0.0, "Track")
	bar.add_child(track)
	track.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fill := _bg("fill", height / 58.0, 0.0, "Fill")
	bar.add_child(fill)
	bar.set_meta("fraction", clampf(fraction, 0.0, 1.0))
	var place := func() -> void:
		var width := bar.size.x * clampf(fraction, 0.0, 1.0)
		fill.visible = width >= height * 0.8
		fill.position = Vector2.ZERO
		fill.size = Vector2(maxf(width, height), height)
	bar.resized.connect(place)
	return bar


# --- Tela ----------------------------------------------------------------------------------------

static func _render(root: Control, model: Dictionary, refresh: Callable, size: Vector2) -> void:
	for child: Node in root.get_children():
		root.remove_child(child)
		child.queue_free()
	var again := _render.bind(root, model, refresh, size)
	var type_id := str(model.book_type)
	var main := UiKit.vbox(int(SEP))
	main.name = "BookMain"
	main.custom_minimum_size = size
	main.size = size
	main.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(main)
	main.add_child(_row(_chef_card(model, again)))
	main.add_child(_row(_type_tabs(model, again, size.x)))
	var list := entries([], type_id)
	main.add_child(_row(_filters(model, again)))
	var filter := str(model.book_filter)
	var shown: Array[Dictionary] = list
	if filter == "can":
		shown = list.filter(func(e: Dictionary) -> bool: return int(e.missing) == 0)
	elif filter == "new":
		shown = list.filter(func(e: Dictionary) -> bool: return not bool(e.known))
	main.add_child(_grid(model, again, shown, type_id, size))
	var panel := str(model.book_panel)
	if panel != "":
		_open_panel(root, model, again, size, panel)


static func _close(model: Dictionary, again: Callable) -> void:
	model["book_panel"] = ""
	again.call()


static func _reset_grid(model: Dictionary) -> void:
	model["book_grid"] = {"scroll": 0}


# --- Faixa do cozinheiro -------------------------------------------------------------------------

static func _chef_card(model: Dictionary, again: Callable) -> Control:
	var chef := GameState.chef_info()
	var card := _shell("pill", CHEF_H / 162.0, "ChefCard", Vector4(14, 4, 16, 5))
	card.custom_minimum_size = Vector2(0, CHEF_H)
	var row := UiKit.hbox(8)
	_inner(card).add_child(row)
	var hat := _picture(art("chef_hat"), Vector2(30, 30), "ChefHat")
	hat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hat)
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := UiKit.hbox(4)
	var name := _t(str(chef.name), 14)
	name.name = "ChefName"
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	top.add_child(name)
	var next := int(chef.next)
	var count := _t("%d/%d" % [int(chef.score), next] if next > 0 else "%d pts" % int(chef.score), 12, MUTED)
	count.name = "ChefPoints"
	top.add_child(count)
	text.add_child(top)
	var base := int(chef.points)
	var fraction := float(int(chef.score) - base) / float(maxi(1, next - base)) if next > 0 else 1.0
	text.add_child(_bar(fraction, 9.0, "ChefBar"))
	row.add_child(text)
	var chevron := UiKit.ctl("chev", 16, MUTED)
	chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chevron)
	_ignore(card)
	_tap(card, func() -> void:
		model["book_panel"] = "chef"
		again.call())
	return card


# --- Abas de tipo --------------------------------------------------------------------------------

static func _type_tabs(model: Dictionary, again: Callable, width: float) -> Control:
	var row := UiKit.hbox(0)
	row.name = "BookTypes"
	var types := _types()
	# Cada aba ganha a mesma fatia inteira; o nome usa a maior fonte (12 a 10 px) em que todos cabem na fatia.
	var slot := floorf(width / maxf(1.0, types.size()))
	row.custom_minimum_size = Vector2(slot * types.size(), TYPES_H)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_px := 10
	for px: int in [12, 11, 10]:
		name_px = px
		var font := HomeUi.theme(px).default_font
		if types.all(func(t: String) -> bool: return font.get_string_size(str(DishRules.type_def(t).name), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= slot - 2.0):
			break
	for id: String in types:
		var picked := id == str(model.book_type)
		var tab := VBoxContainer.new()
		tab.name = "BookType_" + id
		tab.set_meta("selected", picked)
		tab.add_theme_constant_override("separation", 2)
		tab.custom_minimum_size = Vector2(slot, TYPES_H)
		tab.alignment = BoxContainer.ALIGNMENT_CENTER
		var disc := Control.new()
		disc.name = "Disc"
		disc.custom_minimum_size = Vector2(TAB_DISC, TAB_DISC)
		disc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		# A aba escolhida tem brilho em volta: a arte é maior que o disco (275 × 223 px da fonte).
		var ring_px := TAB_DISC * (275.0 / 223.0 if picked else 1.0)
		var ring := _picture(art("tab_on" if picked else "tab"), Vector2(ring_px, ring_px), "Ring")
		ring.position = Vector2.ONE * (TAB_DISC - ring_px) / 2.0
		disc.add_child(ring)
		var bowl_px := Vector2(TAB_DISC - 10.0, TAB_DISC - 10.0)
		var bowl := _picture(bowl_texture(id), bowl_px, "Bowl")
		bowl.position = (Vector2(TAB_DISC, TAB_DISC) - bowl_px) / 2.0 + Vector2(0, 1)
		disc.add_child(bowl)
		tab.add_child(disc)
		var title := _t(str(DishRules.type_def(id).name), name_px, Palette.HONEY_INK if picked else Palette.WOOD_INK)
		title.name = "TypeName"
		title.custom_minimum_size.x = 0.0
		title.clip_text = true
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab.add_child(title)
		_ignore(tab)
		_tap(tab, func() -> void:
			model["book_type"] = id
			model["book_filter"] = "all"
			_reset_grid(model)
			again.call())
		row.add_child(tab)
	return row


# --- Filtro --------------------------------------------------------------------------------------

static func _filters(model: Dictionary, again: Callable) -> Control:
	var bar := _shell("pill", FILTERS_H / 162.0, "BookFilters", Vector4(2, 0, 2, 0))
	bar.custom_minimum_size = Vector2(0, FILTERS_H)
	var row := UiKit.hbox(0)
	_inner(bar).add_child(row)
	for option: Dictionary in FILTERS:
		var id := str(option.id)
		var picked := id == str(model.book_filter)
		var segment := PanelContainer.new()
		segment.name = "BookFilter_" + id
		segment.set_meta("selected", picked)
		segment.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.custom_minimum_size = Vector2(0, FILTERS_H)
		if picked:
			# O alvo é a altura toda da faixa; a pílula mel fica 5 px para dentro.
			var inset := MarginContainer.new()
			inset.name = "Picked"
			inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
				inset.add_theme_constant_override(side, 5)
			inset.add_child(_bg("segment", (FILTERS_H - 10.0) / 112.0))
			segment.add_child(inset)
		var label := _t(str(option.text), 14 if picked else 13, Palette.WOOD_INK if picked else MUTED)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		segment.add_child(label)
		_ignore(segment)
		_tap(segment, func() -> void:
			model["book_filter"] = id
			_reset_grid(model)
			again.call())
		row.add_child(segment)
	return bar


# --- Grade de pratos -----------------------------------------------------------------------------

static func _dish_name(entry: Dictionary) -> String:
	return str(entry.name) if bool(entry.known) else "%s nova" % str(DishRules.type_def(str(entry.type)).name)


## Maior fonte (14 a 11 px) em que todos os nomes da grade cabem em 2 linhas: a mesma para todos os cartões.
static func _names_px(shown: Array[Dictionary], width: float) -> int:
	for px: int in [14, 13, 12, 11]:
		var font := HomeUi.theme(px).default_font
		var fits := true
		for entry: Dictionary in shown:
			var text := _dish_name(entry)
			var paragraph := TextParagraph.new()
			paragraph.add_string(text, font, px)
			paragraph.width = width
			var widest := 0.0
			for word: String in text.split(" "):
				widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
			if paragraph.get_line_count() > 2 or widest > width:
				fits = false
				break
		if fits:
			return px
	return 11


static func _grid(model: Dictionary, again: Callable, shown: Array[Dictionary], type_id: String, size: Vector2) -> Control:
	var width := size.x
	var height := grid_height(size.y)
	# A barra de rolagem mora na coluna da direita (GUTTER): a mesma folga à esquerda deixa os cartões centrados.
	var column := width - GUTTER * 2.0
	var card_w := floorf((column - GLOW * 2.0 - GAP * (COLS - 1)) / COLS)
	var holder := VBoxContainer.new()
	holder.name = "BookGridBox"
	holder.add_theme_constant_override("separation", 8)
	holder.custom_minimum_size.x = column
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	# Folga em cima: o brilho do cartão escolhido não encosta no filtro.
	var top := Control.new()
	top.custom_minimum_size.y = GLOW
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(top)
	var grid := GridContainer.new()
	grid.name = "BookGrid"
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", int(GAP))
	grid.add_theme_constant_override("v_separation", int(GAP))
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	var sides := MarginContainer.new()
	sides.name = "BookGridSides"
	sides.mouse_filter = Control.MOUSE_FILTER_PASS
	sides.add_theme_constant_override("margin_left", int(GLOW))
	sides.add_theme_constant_override("margin_right", int(GLOW))
	sides.add_child(grid)
	holder.add_child(sides)
	var name_px := _names_px(shown, card_w - CARD_PAD * 2.0 - 4.0)
	for entry: Dictionary in shown:
		grid.add_child(_dish_card(entry, card_w, name_px, model, again))
	if shown.is_empty():
		var empty := _t("Nada por aqui ainda.", 14, MUTED, true)
		empty.name = "BookEmpty"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.custom_minimum_size = Vector2(column, 60)
		holder.add_child(empty)
	var more := invent_count([], type_id)
	if more > 0:
		var note := _t("+%d combinações para inventar" % more, 13, MUTED, true)
		note.name = "BookInventNote"
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		holder.add_child(note)
	var strip := _secret_strip(model, again)
	if strip != null:
		holder.add_child(strip)
	var indent := MarginContainer.new()
	indent.name = "BookGridIndent"
	indent.mouse_filter = Control.MOUSE_FILTER_PASS
	indent.add_theme_constant_override("margin_left", int(GUTTER))
	indent.add_child(holder)
	var area := SellUi.scrolled(indent, width, height, true, model.book_grid, "BookScroll", "BookBar", GUTTER)
	area.name = "BookGridArea"
	area.custom_minimum_size = Vector2(width, height)
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return area


## Cartão do prato: tigela grande, nome e uma linha de estado. Dá para fazer agora = cartão dourado com brilho.
static func _dish_card(entry: Dictionary, width: float, name_px: int, model: Dictionary, again: Callable) -> Control:
	var known := bool(entry.known)
	var can := int(entry.missing) == 0
	var card := Control.new()
	card.name = "BookDish_" + str(entry.key).replace(":", "_")
	card.custom_minimum_size = Vector2(width, CARD_H)
	card.size = card.custom_minimum_size
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card.set_meta("known", known)
	card.set_meta("can", can)
	var scale := 0.42
	var back := _bg("card_on" if can else "card", scale, 24.0 * scale if can else 0.0, "CardArt")
	card.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bowl := _picture(bowl_texture(str(entry.type), known), BOWL, "DishBowl")
	bowl.position = Vector2((width - BOWL.x) / 2.0, CARD_PAD)
	card.add_child(bowl)
	if known:
		# Os ingredientes ao pé da tigela, como na arte do conceito.
		var seen: Array[String] = []
		for id: String in entry.ingredients:
			if id not in seen:
				seen.append(id)
		for i in mini(seen.size(), 2):
			# Disquinho creme com o ingrediente, ao pé da tigela (o segundo à esquerda do primeiro).
			var disc := Panel.new()
			disc.name = "DishIngredient_%d" % i
			disc.add_theme_stylebox_override("panel", _box(PAPER, LINE, 14, 1, Vector4.ZERO))
			disc.size = Vector2(28, 28)
			disc.custom_minimum_size = disc.size
			disc.position = Vector2(width / 2.0 + BOWL.x / 2.0 - 22.0 - i * 24.0, CARD_PAD + BOWL.y - 24.0)
			var pic := _small_pic(DishRules.main_item(seen[i]), 22.0)
			pic.size = Vector2(22, 22)
			pic.position = Vector2(3, 3)
			disc.add_child(pic)
			card.add_child(disc)
	var inner_w := width - CARD_PAD * 2.0
	var label := _t(_dish_name(entry), name_px, Palette.WOOD_INK, true)
	label.name = "DishName"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.max_lines_visible = 2
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var name_h := float(name_px + 5) * 2.0
	label.position = Vector2(CARD_PAD, CARD_PAD + BOWL.y + 3.0)
	label.size = Vector2(inner_w, name_h)
	label.custom_minimum_size = label.size
	card.add_child(label)
	var status := _status_row(entry, known, can)
	status.position = Vector2(CARD_PAD, CARD_H - CARD_PAD - 20.0)
	status.size = Vector2(inner_w, 20.0)
	status.custom_minimum_size = status.size
	card.add_child(status)
	_ignore(card)
	_tap(card, func() -> void:
		model["book_dish"] = str(entry.key)
		model["book_panel"] = "dish"
		again.call())
	return card


## Linha de baixo do cartão: estrelas do prato e, à direita, ✓ (dá para fazer) ou "Falta N". Prato novo: a pista.
static func _status_row(entry: Dictionary, known: bool, can: bool) -> Control:
	if not known:
		return _hint_row(entry)
	var row := UiKit.hbox(4)
	row.name = "DishStatus"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stars_texture := CookPanel.stars_texture(int(entry.get("stars", 0)), false)
	var stars_w := 18.0 * stars_texture.get_width() / maxf(1.0, stars_texture.get_height())
	var stars := _picture(stars_texture, Vector2(stars_w, 18), "DishStars")
	stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(stars)
	if can:
		# Disco de tamanho fixo (um PanelContainer cresce com o tema da folha).
		var tick := Panel.new()
		tick.name = "CanTick"
		tick.add_theme_stylebox_override("panel", _box(CAN, Color.WHITE, 9, 1, Vector4.ZERO))
		tick.custom_minimum_size = Vector2(18, 18)
		tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var check := _picture(UiKit.ctl_icon("check"), Vector2(12, 12), "Check")
		check.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		check.position = Vector2(3, 3)
		tick.add_child(check)
		row.add_child(tick)
	else:
		var late := _t("Falta %d" % int(entry.missing), 12, LATE)
		late.name = "DishMissing"
		late.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(late)
	return row


## Pista do prato novo: o primeiro ingrediente quando o Faro de cozinha está ativo; senão "? + ?".
static func _hint_row(entry: Dictionary) -> Control:
	var row := UiKit.hbox(3)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.name = "DishHint"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ingredients: Array = entry.ingredients
	if GameState.chef_skill("sniff") and not ingredients.is_empty():
		row.add_child(_small_pic(DishRules.main_item(str(ingredients[0])), 18.0))
		var plus := _t("+ ?", 13, MUTED)
		plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(plus)
	else:
		var unknown := _t("? + ?", 13, MUTED)
		unknown.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(unknown)
	return row


# --- Secreta -------------------------------------------------------------------------------------

static func _secret_strip(model: Dictionary, again: Callable) -> Control:
	var secrets: Array = []
	for id: String in Database.recipe_book.secrets:
		secrets.append(GameState.recipe_secret(id))
	if secrets.is_empty():
		return null
	var pending: Dictionary = secrets[0]
	for secret: Dictionary in secrets:
		if secret.state in ["pista", "desconhecida"]:
			pending = secret
			break
	var total := (Database.recipe_book.secrets[str(pending.id)].pieces as Array).size()
	var strip := _shell("card", 0.3, "BookSecret", Vector4(12, 8, 12, 8))
	strip.custom_minimum_size = Vector2(0, 50)
	var row := UiKit.hbox(8)
	_inner(strip).add_child(row)
	var icon := UiKit.icon(UiKit.ui_icon("item_map_piece"), 26)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var text := _t("Receita secreta · páginas %d/%d" % [(pending.pieces as Array).size(), total], 13, Palette.WOOD_INK, true)
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(text)
	var chevron := UiKit.ctl("chev", 16, MUTED)
	chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chevron)
	_ignore(strip)
	_tap(strip, func() -> void:
		model["book_panel"] = "secret"
		again.call())
	return strip


# --- Painéis de baixo ----------------------------------------------------------------------------

static func _open_panel(root: Control, model: Dictionary, again: Callable, size: Vector2, kind: String) -> void:
	var dim := ColorRect.new()
	dim.name = "BookDim"
	dim.color = Color(0.24, 0.14, 0.04, 0.42)
	dim.size = size
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_tap(dim, _close.bind(model, again))
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", _sheet_style())
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	var content: Control
	match kind:
		"chef":
			sheet.name = "ChefPath"
			content = _chef_path(model, again, size)
		"secret":
			sheet.name = "BookSecretSheet"
			content = _secret_sheet(model, again, size)
		_:
			sheet.name = "BookDishSheet"
			content = _dish_sheet(model, again, size)
	sheet.add_child(content)
	sheet.custom_minimum_size.x = size.x
	sheet.size.x = size.x
	root.add_child(sheet)
	# Cola no pé do corpo: a altura vem do conteúdo (mínimo calculado no próximo quadro).
	var place := func() -> void:
		if not is_instance_valid(sheet):
			return
		# Cobre Panela, filtros, grade e barra; se o conteúdo não couber, cobre também as abas por inteiro (nunca pela metade).
		var room := _sheet_room(size)
		var need := sheet.get_combined_minimum_size().y
		var height := room if need <= room else maxf(need, size.y - CHEF_H - SEP)
		sheet.size = Vector2(size.x, height)
		sheet.position = Vector2(0, size.y - sheet.size.y)
	place.call()
	sheet.resized.connect(place)
	place.call_deferred()


## Altura máxima do painel de baixo: começa logo abaixo do cartão do cozinheiro e das abas (cobre o resto de forma limpa).
static func _sheet_room(size: Vector2) -> float:
	return size.y - (CHEF_H + TYPES_H + SEP * 2.0)


static func _sheet_style() -> StyleBoxFlat:
	var style := _box(PAPER, Color("8a5a32"), 20, 3, Vector4(12, 10, 12, 10))
	style.corner_radius_bottom_left = 0
	style.corner_radius_bottom_right = 0
	return style


static func _handle(model: Dictionary, again: Callable) -> Control:
	var bar := Panel.new()
	bar.custom_minimum_size = Vector2(44, 6)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("panel", _box(LINE, LINE, 3, 0, Vector4.ZERO))
	bar.name = "BookHandle"
	return bar


# --- Painel do prato ---------------------------------------------------------------------------

static func _level_gain(index: int) -> String:
	var rows: Array = Database.recipe_book.mastery
	var row: Dictionary = rows[index]
	var before: Dictionary = rows[index - 1]
	var parts: Array[String] = []
	if int(row.stars) > int(before.stars):
		parts.append("%d estrelas" % int(row.stars))
	if float(row.time) < float(before.time):
		parts.append("%d%% menos tempo" % roundi((1.0 - float(row.time)) * 100.0))
	if int(row.get("gift_every", 0)) > 0 and int(row.get("gift_every", 0)) != int(before.get("gift_every", 0)):
		parts.append("porção extra a cada %d" % int(row.gift_every))
	if float(row.get("gesture_scale", 1.0)) > float(before.get("gesture_scale", 1.0)):
		parts.append("Cozinhar junto mais fácil")
	return ", ".join(parts)


static func _dish_sheet(model: Dictionary, again: Callable, size: Vector2) -> Control:
	var entry := find_entry(str(model.book_dish))
	var column := UiKit.vbox(8)
	column.add_child(_handle(model, again))
	if entry.is_empty():
		column.add_child(_t("Prato não encontrado.", 14, MUTED))
		return column
	var known := bool(entry.known)
	var can := int(entry.missing) == 0
	var level := int(entry.level)
	var key := str(entry.key)
	var head := UiKit.hbox(10)
	var bowl := _picture(bowl_texture(str(entry.type), known), Vector2(84, 66), "BookDishBowl")
	bowl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(bowl)
	var text := UiKit.vbox(2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name := _t(str(entry.name) if known else "%s ainda não feita" % str(DishRules.type_def(str(entry.type)).name), 17, Palette.WOOD_INK, true)
	name.name = "BookDishName"
	text.add_child(name)
	var taste := _t(_taste_line(entry) if known else "Descubra no Inventar", 12, MUTED, true)
	taste.name = "BookDishTaste"
	text.add_child(taste)
	head.add_child(text)
	column.add_child(head)
	if known:
		column.add_child(_levels(key, level, size.x - 24.0))
	column.add_child(_need_row(entry, known, model, again))
	var actions := UiKit.hbox(8)
	actions.name = "BookActions"
	if can:
		if known:
			actions.add_child(_button("Cozinhar junto", true, "BookCookTogether", open_kitchen.bind("together:" + key)))
			actions.add_child(_button("Pôr na fila", false, "BookQueue", _queue.bind(entry)))
		else:
			actions.add_child(_button("Inventar", true, "BookInvent", open_kitchen.bind("invent")))
	else:
		if not known:
			actions.add_child(_button("Inventar", true, "BookInvent", open_kitchen.bind("invent")))
		actions.add_child(_button("Buscar o que falta", false, "BookFetch", _fetch.bind(entry)))
	column.add_child(actions)
	return column


static func _taste_line(entry: Dictionary) -> String:
	var taste := str(Database.dishes.tastes.get(DishRules.taste(entry.ingredients), ""))
	var tasted := str(GameState.week.recipe_book.get("tasted", {}).get(GameState._book_taste_key(str(entry.key)), ""))
	var reaction := GameState.taste_line(tasted) if tasted != "" else ""
	return "%s · %s" % [taste, reaction] if reaction != "" else taste


static func _levels(key: String, level: int, width: float) -> Control:
	var rows: Array = Database.recipe_book.mastery
	var box := UiKit.vbox(3)
	box.name = "BookLevels"
	var bars := UiKit.hbox(4)
	for i in rows.size():
		var segment := Panel.new()
		segment.custom_minimum_size = Vector2(0, 10)
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.add_theme_stylebox_override("panel", _box(RING_COLORS[i] if i <= level else Color("e5cda6"), Color("c9a974") if i <= level else Color("e5cda6"), 5, 1, Vector4.ZERO))
		segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.add_child(segment)
	box.add_child(bars)
	var names := UiKit.hbox(4)
	var segment := (width - 4.0 * (rows.size() - 1)) / rows.size()
	var level_px := 10
	for candidate: int in [10, 9, 8]:
		level_px = candidate
		var widest := 0.0
		for row: Dictionary in rows:
			widest = maxf(widest, HomeUi.theme(candidate).default_font.get_string_size(str(row.name), HORIZONTAL_ALIGNMENT_LEFT, -1, candidate).x)
		if widest <= segment - 2.0:
			break
	for i in rows.size():
		var label := _t(str(rows[i].name), level_px, Palette.WOOD_INK if i == level else MUTED)
		label.custom_minimum_size.x = segment
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.theme = HomeUi.theme(level_px, Palette.WOOD_INK if i == level else MUTED)
		label.name = "LevelName_%d" % i
		if i == level:
			label.set_meta("current", true)
		names.add_child(label)
	box.add_child(names)
	var mastery := GameState.recipe_mastery(key)
	var next := int(mastery.next)
	var line := "Nível máximo: Especialidade!"
	if next > 0:
		var left := next - int(mastery.score)
		line = "mais %d %s → %s: %s" % [left, "preparo" if left == 1 else "preparos", str(rows[level + 1].name), _level_gain(level + 1)]
	var note := _t(line, 12, MUTED, true)
	note.name = "BookNextLevel"
	box.add_child(note)
	return box


static func _need_row(entry: Dictionary, known: bool, model: Dictionary, again: Callable) -> Control:
	var row := UiKit.hbox(8)
	row.name = "BookNeeds"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var ingredients: Array = entry.ingredients
	var seen := {}
	var distinct: Array[String] = []
	for id: String in ingredients:
		if not seen.has(id):
			seen[id] = true
			distinct.append(id)
	var sniff := GameState.chef_skill("sniff")
	for index in distinct.size():
		var id := distinct[index]
		var need := ingredients.count(id)
		var stock := GameState.recipe_ingredient_stock(id)
		var visible := known or (sniff and index == 0)
		var good := stock >= need
		var tile := _panel(_box(HAVE if good else NEED, Color("9ccf94") if good else Color("e0a96b"), 12, 2, Vector4(4, 4, 4, 4)), "BookNeed_" + id if visible else "BookNeedHidden_%d" % index)
		tile.custom_minimum_size = Vector2(84, 96)
		var content := UiKit.vbox(2)
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		if visible:
			var picture := _pic(DishRules.main_item(id), 48.0)
			picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			content.add_child(picture)
			var label := _t(str(DishRules.ingredient(id).name), 12)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			content.add_child(label)
			var count := _t("%d / %d" % [stock, need], 12, Palette.GO_INK if good else Palette.HONEY_INK)
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			content.add_child(count)
		else:
			var mark := _t("?", 38, Color("a08868"))
			mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mark.custom_minimum_size.y = 48
			content.add_child(mark)
			var hidden_label := _t("descubra", 12, MUTED)
			hidden_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			content.add_child(hidden_label)
		tile.add_child(content)
		_ignore(tile)
		if visible:
			_tap(tile, _fetch_item.bind(DishRules.main_item(id), id))
		row.add_child(tile)
		if index < distinct.size() - 1:
			var plus := _t("+", 20, MUTED)
			plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(plus)
	return row


static func _queue(entry: Dictionary) -> void:
	var recipe := str(entry.get("recipe", ""))
	var error := GameState.cook_known_dish(str(entry.key)) if recipe == "" else GameState.cook(recipe)
	Events.toast_requested.emit("Prato na fila!" if error == "" else error)


## Leva à origem de um ingrediente (ou explica de onde vem).
static func _fetch_item(item: String, ingredient: String) -> void:
	var origin: Dictionary = Database.recipe_book.ingredients.get(ingredient, {})
	if not origin.is_empty():
		Places.go(origin.go)
	else:
		TaskHelp.open("item", item)


## Leva à origem do primeiro ingrediente que falta (ou explica de onde vem).
static func _fetch(entry: Dictionary) -> void:
	var inputs: Dictionary = entry.inputs
	for item: String in inputs:
		if GameState.inventory.count(item) >= int(inputs[item]):
			continue
		var ingredient := DishRules.ingredient_of_item(item)
		var origin: Dictionary = Database.recipe_book.ingredients.get(ingredient, {})
		if not origin.is_empty():
			Places.go(origin.go)
		else:
			TaskHelp.open("item", item)
		return


# --- Caminho do cozinheiro -----------------------------------------------------------------------

## Anel tracejado do próximo nível.
class DashRing extends Control:
	var color := Palette.HONEY_EDGE

	func _draw() -> void:
		var center := size / 2.0
		var radius := minf(size.x, size.y) / 2.0 - 2.0
		var dashes := 16
		for i in dashes:
			var from := TAU * float(i) / dashes
			draw_arc(center, radius, from, from + TAU / dashes * 0.55, 6, color, 2.5, true)


static func _chef_path(model: Dictionary, again: Callable, size: Vector2) -> Control:
	var chef := GameState.chef_info()
	var rows: Array = GameState.chef_levels()
	var level := int(chef.level)
	var column := UiKit.vbox(6)
	column.add_child(_handle(model, again))
	var title := _t("Nível: %s" % str(chef.name), 17)
	title.name = "ChefTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var how := _t("%d pontos · +1 por prato, +2 por prato novo e as estrelas do Cozinhar junto" % int(chef.score), 12, MUTED, true)
	how.name = "ChefHow"
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(how)
	var list := UiKit.vbox(0)
	list.name = "ChefLevels"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.custom_minimum_size.x = size.x - 24.0
	for i in rows.size():
		list.add_child(_chef_row(rows, i, level, int(chef.score), i < rows.size() - 1))
	var scroll := ScrollContainer.new()
	scroll.name = "ChefScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var room := _sheet_room(size) - 130.0
	scroll.custom_minimum_size = Vector2(size.x - 24.0, minf(room, 9.0 * 62.0))
	scroll.add_child(list)
	column.add_child(scroll)
	return column


static func _chef_row(rows: Array, index: int, level: int, score: int, connect: bool) -> Control:
	var row: Dictionary = rows[index]
	var skill: Dictionary = row.skill
	var got := index <= level
	var next := index == level + 1
	var holder := HBoxContainer.new()
	holder.name = "ChefSkill_" + str(skill.id)
	holder.add_theme_constant_override("separation", 10)
	holder.custom_minimum_size = Vector2(0, 62)
	holder.set_meta("state", "got" if got else ("next" if next else "locked"))
	holder.modulate.a = 1.0 if got or next else 0.6
	var badge_box := Control.new()
	badge_box.custom_minimum_size = Vector2(48, 62)
	badge_box.size_flags_vertical = Control.SIZE_FILL
	# A linha liga os círculos por trás deles, centrada: meia linha em cima e meia embaixo.
	for half: int in [0, 1]:
		if (half == 0 and index == 0) or (half == 1 and not connect):
			continue
		var line := ColorRect.new()
		line.color = Palette.HONEY if (got if half == 0 else index + 1 <= level) else Color("e5cda6")
		line.anchor_left = 0.5
		line.anchor_right = 0.5
		line.anchor_top = 0.0 if half == 0 else 0.5
		line.anchor_bottom = 0.5 if half == 0 else 1.0
		line.offset_left = -2.0
		line.offset_right = 2.0
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_box.add_child(line)
	var disc := _panel(_box(Palette.HONEY if got else (Color("fff3d6") if next else Color("efe6d8")), Palette.HONEY_EDGE if got else Color("efe6d8"), 22, 2 if got else 0, Vector4.ZERO))
	disc.anchor_left = 0.5
	disc.anchor_right = 0.5
	disc.anchor_top = 0.5
	disc.anchor_bottom = 0.5
	disc.offset_left = -22.0
	disc.offset_right = 22.0
	disc.offset_top = -22.0
	disc.offset_bottom = 22.0
	var picture: Control
	if got or next:
		var icon := TextureRect.new()
		icon.texture = UiKit.ui_icon(str(skill.icon))
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.custom_minimum_size = Vector2(32, 32)
		picture = icon
	else:
		picture = UiKit.ctl("lock", 20, Palette.INK_SOFT)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	disc.add_child(picture)
	badge_box.add_child(disc)
	if next:
		var ring := DashRing.new()
		ring.anchor_left = 0.5
		ring.anchor_right = 0.5
		ring.anchor_top = 0.5
		ring.anchor_bottom = 0.5
		ring.offset_left = -24.0
		ring.offset_right = 24.0
		ring.offset_top = -24.0
		ring.offset_bottom = 24.0
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_box.add_child(ring)
	holder.add_child(badge_box)
	var text := UiKit.vbox(1)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name := _t(str(skill.name), 13, Palette.WOOD_INK, true)
	text.add_child(name)
	text.add_child(_t(str(skill.text), 11, MUTED, true))
	# O selo (nível ganho ou pontos que faltam) fica em linha própria, sem encostar no nome.
	var tag := _t("✓ %s" % str(row.name) if got else "%d pts" % int(row.points), 11, Palette.GO_INK if got else MUTED, true)
	tag.name = "ChefTag"
	text.add_child(tag)
	if next:
		var base := int(rows[index - 1].points)
		var bar := UiKit.bar(100.0 * float(score - base) / float(maxi(1, int(row.points) - base)), Palette.HONEY, 6)
		bar.name = "ChefNextBar"
		text.add_child(bar)
	holder.add_child(text)
	_ignore(holder)
	return holder


# --- Receitas secretas ---------------------------------------------------------------------------

static func _secret_sheet(model: Dictionary, again: Callable, size: Vector2) -> Control:
	var column := UiKit.vbox(6)
	column.add_child(_handle(model, again))
	var title := _t("Receitas secretas", 17)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var list := UiKit.vbox(6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.custom_minimum_size.x = size.x - 24.0
	for id: String in Database.recipe_book.secrets:
		list.add_child(_secret_card(GameState.recipe_secret(id), model, again))
	var scroll := ScrollContainer.new()
	scroll.name = "SecretScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.custom_minimum_size = Vector2(size.x - 24.0, minf(_sheet_room(size) - 90.0, 4.0 * 108.0))
	scroll.add_child(list)
	column.add_child(scroll)
	return column


static func _secret_card(secret: Dictionary, model: Dictionary, again: Callable) -> Control:
	var card := UiKit.vbox(3)
	var panel := _panel(_box(CREAM, LINE, 12, 1, Vector4(9, 7, 9, 7)), "BookSecret_" + str(secret.id))
	panel.add_child(card)
	var header := UiKit.hbox(6)
	var name := _t(str(secret.name), 14)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name)
	var pieces: Array = secret.pieces
	var total := (Database.recipe_book.secrets[str(secret.id)].pieces as Array).size()
	for i in total:
		var piece := UiKit.icon(UiKit.ui_icon("item_map_piece"), 18)
		piece.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		piece.modulate.a = 1.0 if i in pieces else 0.24
		header.add_child(piece)
	card.add_child(header)
	card.add_child(_t("%d/%d páginas" % [pieces.size(), total], 12, MUTED))
	var waiting: bool = secret.state in ["pista", "desconhecida"]
	if not waiting:
		var see := _button("Ver receita", false, "SecretSee_" + str(secret.id), func() -> void:
			model["book_dish"] = str(secret.key)
			model["book_panel"] = "dish"
			again.call())
		card.add_child(see)
	if not (secret.revealed as Array).is_empty() and waiting:
		var names: Array[String] = []
		for id: String in secret.revealed:
			names.append(str(DishRules.ingredient(id).name))
		card.add_child(_t("Ingredientes da pista · " + ", ".join(names), 12, Palette.WOOD_INK, true))
	var hint: Dictionary = secret.hint
	if bool(secret.hinted):
		card.add_child(_t("“%s”" % str(hint.text), 12, Palette.WOOD_INK, true))
	elif waiting:
		card.add_child(_destination(str(hint.label), hint.go))
	var next: Dictionary = secret.next
	if not next.is_empty():
		card.add_child(_t("Próxima página · faltam %d" % int(next.left), 12, MUTED, true))
		card.add_child(_destination(str(next.label), next.go))
	return panel


static func _destination(title: String, target: Dictionary) -> Control:
	var row := UiKit.hbox(8)
	var label := _t(title, 12, Palette.WOOD_INK, true)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	var go := StepCardUi.go_button("Ir", Places.go.bind(target))
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	go.custom_minimum_size.x = 64.0
	row.add_child(go)
	return row


## Abre o Livro na tela própria (mesma folha de madeira do caderninho, sem as abas do lado). `filter` = "secrets"
## abre direto as receitas secretas.
static func open(filter: String = "") -> void:
	PetNotebook.visit("recipes")
	Events.sheet_requested.emit("Livro de receitas", CodexUi.build("recipes", filter))


static func open_kitchen(focus: String) -> void:
	Places.go({"world": "house", "place": "cookbook:" + focus})
