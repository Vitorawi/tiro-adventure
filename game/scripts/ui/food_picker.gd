class_name FoodPicker
extends Control
## Seletor de comida da tela do Tiro (Cuidar > Comida): faixa compacta presa acima da barra de abas, no visual v2.
## Cabeçalho "Comidas" + alternador Refeições | Petiscos, duas fileiras de cartões que rolam para os lados (carrossel) e
## bolinhas de página. O toque no cartão e o arrasto até a cabeça do Tiro são do `PetCareTray` (cada cartão é `Care_<id>`).

signal layout_requested

const MARGIN_X := 17.0
const MARGIN_TOP := 16.0
const MARGIN_BOTTOM := 14.0
const HEADER_GAP := 10.0
const DOTS_GAP := 8.0
const HEADER_H := 44.0
const GAP := 10.0
const VGAP := 10.0
const CARD_H := 108.0
const CARD_W := 80.0
const PEEK := 16.0
const COLUMNS := 3
const DOTS_H := 10.0
const ICON_PX := 48.0  # altura da comida: os selos ficam acima (até ICON_TOP) e o nome abaixo, sem cobrir os ingredientes
const ICON_W := 62.0
const ICON_TOP := 20.0
const PILL_H := 16.0
const MAX_W := 400.0
const EMPTY_H := 98.0
const TABS_W := 190.0
const TASTE_PX := 20.0
const LINE_SOFT := Color8(214, 190, 152)

var scroll: ScrollContainer
## "meals" | "snacks": escolha mantida entre reconstruções.
var tab := "meals"
var rows := 2
var _meals: Array[Control] = []
var _snacks: Array[Control] = []
var _all_empty := false
var _art: Control
var _frame: Control
var _header: Control
var _columns: HBoxContainer
var _dots: HBoxContainer
var _hint: Label
var _empty: Control
var _empty_help: Control
var _width := 0.0
var _signature := ""
var _tween: Tween
var _reveal_id := ""


func _init() -> void:
	z_index = 4
	hide()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_meta("food_picker", true)
	_art = Control.new()
	_art.name = "Art"
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)
	_header = Control.new()
	_header.name = "FoodHeader"
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_header)
	scroll = ScrollContainer.new()
	scroll.name = "FoodScroll"
	scroll.set_meta("own_drag_scroll", true)  # o ícone é a pega de arrastar a comida; o gesto é do PetCareTray
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.clip_contents = true
	add_child(scroll)
	_columns = HBoxContainer.new()
	_columns.name = "FoodGrid"
	_columns.add_theme_constant_override("separation", int(GAP))
	scroll.add_child(_columns)
	_dots = HBoxContainer.new()
	_dots.name = "FoodPageDots"
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.alignment = BoxContainer.ALIGNMENT_BEGIN
	_dots.add_theme_constant_override("separation", 6)
	add_child(_dots)
	scroll.get_h_scroll_bar().value_changed.connect(func(_v: float) -> void: _sync_dots())


## Troca as comidas (cartões prontos de `FoodPicker.card`). `empty_help` = o que aparece quando não há nenhuma comida.
func set_cards(meals: Array[Control], snacks: Array[Control], empty_help: Control = null) -> void:
	for card: Control in _meals + _snacks:
		if card.get_parent() != null:
			card.get_parent().remove_child(card)
		card.queue_free()
	_meals = meals
	_snacks = snacks
	_all_empty = meals.is_empty() and snacks.is_empty()
	if _empty_help != null and is_instance_valid(_empty_help):
		_empty_help.queue_free()
	_empty_help = empty_help
	if tab == "meals" and meals.is_empty() and not snacks.is_empty():
		tab = "snacks"
	elif tab == "snacks" and snacks.is_empty() and not meals.is_empty():
		tab = "meals"
	_signature = ""


func clear_cards() -> void:
	var none: Array[Control] = []
	set_cards(none, none, null)


func current_cards() -> Array[Control]:
	return _meals if tab == "meals" else _snacks


func select_tab(id: String) -> void:
	if id == tab or id not in ["meals", "snacks"]:
		return
	tab = id
	_signature = ""
	scroll.scroll_horizontal = 0
	layout_requested.emit()


## Altura da faixa com `row_count` fileiras (ou a do estado vazio).
func height_for(row_count: int) -> float:
	var view := EMPTY_H if _all_empty else row_count * CARD_H + (row_count - 1) * VGAP
	var dots := 0.0 if _all_empty else DOTS_GAP + DOTS_H + DOTS_GAP
	return MARGIN_TOP + HEADER_H + HEADER_GAP + view + dots + MARGIN_BOTTOM


## Posiciona a faixa em `host`: base em `bottom`, sem passar do `top` (duas fileiras se couber, senão uma).
func place(host: Control, top: float, bottom: float, _heart_left: float = 0.0) -> void:
	var width := minf(MAX_W, host.size.x - 16.0)
	_layout(width, 2)
	position = Vector2(roundf((host.size.x - width) / 2.0), bottom - size.y)


func _layout(width: float, row_count: int) -> void:
	var signature := "%d:%d:%s:%d:%d:%s" % [int(width), row_count, tab, _meals.size(), _snacks.size(), str(_all_empty)]
	var height := height_for(row_count)
	size = Vector2(width, height)
	_art.size = size
	if signature == _signature and width == _width:
		return
	_signature = signature
	_width = width
	if _frame != null and is_instance_valid(_frame):
		_frame.queue_free()
	_frame = CookV2.box(_art, "plank", Rect2(Vector2.ZERO, size), 48, 0.40, "Frame")
	rows = row_count
	var inner := width - MARGIN_X * 2.0
	_build_header(inner)
	var view_h := EMPTY_H if _all_empty else row_count * CARD_H + (row_count - 1) * VGAP
	scroll.position = Vector2(MARGIN_X, MARGIN_TOP + HEADER_H + HEADER_GAP)
	scroll.size = Vector2(inner, view_h)
	scroll.custom_minimum_size = Vector2(inner, view_h)
	_build_columns(inner)
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.position = Vector2(MARGIN_X, scroll.position.y + view_h + DOTS_GAP)
	_dots.size = Vector2(inner, DOTS_H)
	_sync_dots()


# --- Cabeçalho -----------------------------------------------------------------------------

func _build_header(inner: float) -> void:
	for child: Node in _header.get_children():
		_header.remove_child(child)
		child.queue_free()
	_header.position = Vector2(MARGIN_X, MARGIN_TOP)
	_header.size = Vector2(inner, HEADER_H)
	var bowl := CookV2.item(_header, "dog_food", Vector2(14, HEADER_H / 2.0), 24.0, "FoodTitleIcon")
	bowl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tabs_w := minf(TABS_W, inner - 104.0)
	CookV2.txt(_header, "Comidas", Rect2(30, 0, inner - tabs_w - 36.0, HEADER_H), 18, CookV2.INK, HORIZONTAL_ALIGNMENT_LEFT, 14, 1, Color(0, 0, 0, 0), 0, "FoodTitle")
	_build_tabs(Rect2(inner - tabs_w, 0, tabs_w, HEADER_H))


## Alternador Refeições | Petiscos: cada metade com alvo de 44 px de altura, texto de 14 px e ícone (sol / biscoito).
func _build_tabs(rect: Rect2) -> void:
	var holder := ShopV2.plain(_header, "FoodTabs", rect)
	CookV2.box(holder, "filter", Rect2(Vector2.ZERO, rect.size), 50, rect.size.y / 96.0, "Track")
	var half := rect.size.x / 2.0
	var entries: Array[Dictionary] = [{"id": "meals", "text": "Refeições"}, {"id": "snacks", "text": "Petiscos"}]
	for index in entries.size():
		if str(entries[index].id) == tab:
			CookV2.box(holder, "filter_on", Rect2(index * half, 0, half, rect.size.y), 50, rect.size.y / 96.0, "On")
	for index in entries.size():
		var id: String = str(entries[index].id)
		var on := id == tab
		var button := ShopV2.tap(holder, "NotebookTab_" + id, Rect2(index * half, 0, half, rect.size.y), select_tab.bind(id))
		button.set_meta("selected", on)
		var face := button.get_node("Face") as Control
		var ink := CookV2.INK if on else CookV2.INK_SOFT
		var label_x := 24.0
		var icon_center := Vector2(14.0, rect.size.y / 2.0)
		if id == "meals":
			var sun := UiKit.ctl("sun", 18, ink)
			sun.position = icon_center - Vector2(9, 9)
			sun.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face.add_child(sun)
		else:
			CookV2.item(face, "apple_biscuit", icon_center, 18.0, "SnackIcon")
		CookV2.txt(face, str(entries[index].text), Rect2(label_x, 0, half - label_x - 4.0, rect.size.y), 15, ink, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, Color(0, 0, 0, 0), 0, "Text")


# --- Carrossel ----------------------------------------------------------------------------

func _build_columns(inner: float) -> void:
	var cards: Array[Control] = []
	for list: Array[Control] in [_meals, _snacks]:
		for card: Control in list:
			if card.get_parent() != null:
				card.get_parent().remove_child(card)
	for child: Node in _columns.get_children():
		_columns.remove_child(child)
		child.queue_free()
	if _empty != null and is_instance_valid(_empty):
		_empty.get_parent().remove_child(_empty)
		_empty.queue_free()
	_empty = null
	cards = current_cards()
	if _all_empty:
		_columns.hide()
		_empty = Control.new()
		_empty.name = "FoodEmpty"
		_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scroll.get_parent().add_child(_empty)
		_empty.position = scroll.position
		_empty.size = scroll.size
		if _empty_help != null and is_instance_valid(_empty_help):
			if _empty_help.get_parent() != null:
				_empty_help.get_parent().remove_child(_empty_help)
			_empty.add_child(_empty_help)
			_empty_help.size = Vector2(_empty.size.x, EMPTY_H - 30.0)
			_empty_help.position = Vector2(0, 30)
		CookV2.txt(_empty, "Sem comida por enquanto.", Rect2(0, 0, inner, 26), 16, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 14, 1, Color(0, 0, 0, 0), 0, "FoodEmptyText")
		scroll.hide()
		return
	scroll.show()
	_columns.show()
	if cards.is_empty():
		_build_empty_tab(inner)
		return
	var column_count := ceili(float(cards.size()) / rows)
	var card_w := CARD_W
	if column_count <= COLUMNS:
		card_w = minf(maxf(CARD_W, (inner - GAP * 2.0) / COLUMNS), 104.0)
	else:
		card_w = maxf(CARD_W, (inner - GAP * COLUMNS - PEEK) / COLUMNS)
	for index in column_count:
		var column := VBoxContainer.new()
		column.name = "FoodColumn_%d" % index
		column.add_theme_constant_override("separation", int(VGAP))
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_columns.add_child(column)
		for row in rows:
			var at := index * rows + row
			if at >= cards.size():
				break
			var card := cards[at]
			card.custom_minimum_size = Vector2(card_w, CARD_H)
			card.size = Vector2(card_w, CARD_H)
			column.add_child(card)
	set_meta("card_w", card_w)


## A metade escolhida está vazia (a outra tem comida): recado curto e botão para ir cozinhar/buscar.
func _build_empty_tab(inner: float) -> void:
	_empty = Control.new()
	_empty.name = "FoodEmpty"
	_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.get_parent().add_child(_empty)
	_empty.position = scroll.position
	_empty.size = scroll.size
	var snacks := tab == "snacks"
	var message := "Sem petiscos agora." if snacks else "Sem refeições agora."
	CookV2.txt(_empty, message, Rect2(0, _empty.size.y / 2.0 - 40.0, inner, 28), 16, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 14, 1, Color(0, 0, 0, 0), 0, "FoodEmptyText")
	var go := ShopV2.yellow(_empty, "FoodEmptyGo", "Ir cozinhar", Rect2((inner - 150.0) / 2.0, _empty.size.y / 2.0 - 6.0, 150.0, 44.0), func() -> void:
		Events.world_requested.emit("house", "place:stove"))
	go.set_meta("go", true)


func _build_hint(inner: float, y: float) -> void:
	if _hint != null and is_instance_valid(_hint):
		_hint.get_parent().remove_child(_hint)
		_hint.queue_free()
	_hint = null
	if _all_empty:
		return
	_hint = CookV2.txt(self, "Arraste até o Tiro", Rect2(MARGIN_X + inner - 118.0, y - 3.0, 118.0, DOTS_H + 6.0), 12, CookV2.INK_SOFT, HORIZONTAL_ALIGNMENT_RIGHT, 12, 1, Color(0, 0, 0, 0), 0, "FoodHint")


# --- Rolagem e bolinhas -------------------------------------------------------------------

func _step() -> float:
	return float(get_meta("card_w", CARD_W)) + GAP


func page_count() -> int:
	var cards := current_cards()
	if _all_empty or cards.is_empty():
		return 0
	var column_count := ceili(float(cards.size()) / rows)
	return maxi(1, ceili(float(column_count) / COLUMNS))


func current_page() -> int:
	var page_w := _step() * COLUMNS
	return clampi(roundi(float(scroll.scroll_horizontal) / maxf(1.0, page_w)), 0, maxi(0, page_count() - 1))


func _sync_dots() -> void:
	for child: Node in _dots.get_children():
		_dots.remove_child(child)
		child.queue_free()
	var pages := page_count()
	_dots.visible = pages > 1
	if pages <= 1:
		return
	var page := current_page()
	for index in pages:
		var dot := Panel.new()
		dot.name = "FoodDot_%d" % index
		dot.custom_minimum_size = Vector2(10, 10)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := StyleBoxFlat.new()
		style.bg_color = Palette.HONEY if index == page else LINE_SOFT
		style.set_corner_radius_all(5)
		dot.add_theme_stylebox_override("panel", style)
		_dots.add_child(dot)


## Rola `dx` pixels (arrasto horizontal sobre um cartão).
func scroll_by(dx: float) -> void:
	scroll.scroll_horizontal = clampi(scroll.scroll_horizontal + roundi(dx), 0, int(scroll.get_h_scroll_bar().max_value))


## Ao soltar, encaixa na coluna mais próxima.
func snap() -> void:
	var step := _step()
	var target := clampi(roundi(float(scroll.scroll_horizontal) / step) * int(step), 0, int(scroll.get_h_scroll_bar().max_value))
	if _tween != null:
		_tween.kill()
	if Motion.reduced or not is_inside_tree():
		scroll.scroll_horizontal = target
		return
	_tween = create_tween()
	_tween.tween_property(scroll, "scroll_horizontal", target, 0.14)


# --- Cartão de comida ---------------------------------------------------------------------

## Cartão de uma comida (nome `Care_<id>` é dado pelo chamador). Só duas marcas sobre ele: cima-esquerda = carinha do paladar
## (coração da favorita) ou "Nova!"; cima-direita = quantidade. A comida ocupa o meio, o nome (até 2 linhas) fica embaixo.
## Sobre o cartão só: carinha do paladar (ou "Nova!"), "×N", ícone e nome. `CountsRing`/`CountsCheck`/`GrowthSeal`/`MealSeal` ficam escondidos, só como dado.
static func card(id: String) -> Control:
	var item := Control.new()
	item.mouse_filter = Control.MOUSE_FILTER_STOP
	item.set_meta("food_id", id)
	_fill(item, id, CARD_W)
	return item


## Monta (ou remonta, com a largura final da coluna) o conteúdo do cartão.
static func _fill(item: Control, id: String, width: float) -> void:
	for child: Node in item.get_children():
		item.remove_child(child)
		child.free()
	item.set_meta("fill_w", width)
	item.custom_minimum_size = Vector2(width, CARD_H)
	item.size = Vector2(width, CARD_H)
	var art := CookV2.box(item, "card", Rect2(0, 0, width, CARD_H), 40, 0.25, "FoodDisc")
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := CookV2.item(item, id, Vector2(width / 2.0, ICON_TOP + ICON_PX / 2.0), ICON_PX, "CareIcon")
	# Comida ilustrada preenche a caixa sem deformar (o prato montado é mais largo que alto); pixel de 32 fica 1:1.
	var native := icon.texture.get_size() if icon.texture != null else Vector2.ONE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size = native if native.x <= 32.0 else Vector2(ICON_W, ICON_PX)
	icon.position = (Vector2(width / 2.0, ICON_TOP + ICON_PX / 2.0) - icon.size / 2.0).round()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CookV2.txt(item, Database.item_name(id), Rect2(1, ICON_TOP + ICON_PX + 1.0, width - 2.0, 36), 14, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 13, 2, Color(0, 0, 0, 0), 0, "Caption")
	var pill := CookV2.box(item, "pill_neutral", Rect2(width - 35.0, 3, 30, PILL_H), 38, PILL_H / 78.0, "QuantityPill")
	var quantity := CookV2.txt(pill, "×%d" % GameState.inventory.count(id), Rect2(0, 0, 30, PILL_H), 13, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 12, 1, Color(0, 0, 0, 0), 0, "Quantity")
	quantity.position = Vector2(1, 0)
	var growth: Dictionary = Database.items[id].get("growth", {})
	var for_growth: bool = GameState.growth.phase in growth.get("phases", [])
	if not for_growth and not growth.is_empty():
		item.tooltip_text = "Ele prefere outra coisa agora"
	_taste_mark(item, id)
	var counts := _meal_marks(item, id)
	if for_growth:
		_band(item, "GrowthSeal", Palette.HONEY, counts)


## Faixinha de 30e 30×5 px na base do cartão (sem glifo). Com as duas, ficam lado a lado.
static func _band(item: Control, node_name: String, color: Color, shared: bool) -> void:
	var band := Panel.new()
	band.name = node_name
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	band.add_theme_stylebox_override("panel", style)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.hide()  # só dado: nada de faixinha colorida sobre o cartão
	band.size = Vector2(30, 5)
	var x := item.size.x / 2.0 - 15.0
	if shared:
		x = item.size.x / 2.0 + (3.0 if node_name == "CountsCheck" else -33.0)
	band.position = Vector2(x, CARD_H - 7.0)
	item.add_child(band)




## Canto de cima à esquerda: "Nova!" se ainda não provou; senão o coração (favorita) ou a carinha da reação.
static func _taste_mark(item: Control, id: String) -> void:
	var tried := GameState.growth.tastes.has(id)
	if not tried:
		item.set_meta("new_taste", true)
		var star := CookV2.box(item, "pill_gold", Rect2(4, 3, 40, PILL_H), 38, PILL_H / 77.0, "NewTaste")
		CookV2.txt(star, "Nova!", Rect2(0, 0, 40, PILL_H), 12, CookV2.INK, HORIZONTAL_ALIGNMENT_CENTER, 11, 1, Color(0, 0, 0, 0), 0, "NewTasteText")
		return
	var reaction := str(GameState.growth.tastes.get(id, ""))
	var loved := reaction == "loved" or (GameState.favorite_found() and id == GameState.favorite_food())
	var face := UiKit.taste_face("heart" if loved else reaction, TASTE_PX)
	face.position = Vector2(4, 1)
	item.add_child(face)
	item.set_meta("taste", "heart" if loved else reaction)




static func _counts(id: String) -> bool:
	return GameState.food_clock_on() and GameState.is_meal_item(id) and GameState.meal_error(id) == "" and not GameState.meal_current_done()


## Refeição que conta como ✓ agora: contorno verde no cartão (`CountsRing`) e a faixinha verde da base (`CountsCheck`, sem glifo).
## O selo sol/lua (`MealSeal`) saiu da vista: fica só como nó escondido com o período em meta. Devolve se contou.
static func _meal_marks(item: Control, id: String) -> bool:
	if not GameState.food_clock_on() or not GameState.is_meal_item(id):
		return false
	var period := GameState.meal_period_now()
	var counts := GameState.meal_error(id) == "" and not GameState.meal_current_done()
	var seal := Control.new()
	seal.name = "MealSeal"
	seal.set_meta("period", period)
	seal.hide()
	item.add_child(seal)
	if not counts:
		return false
	item.set_meta("counts", true)
	var ring := Panel.new()
	ring.name = "CountsRing"
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(0, 0, 0, 0)
	ring_style.border_color = Color(Palette.GO, 0.55)
	ring_style.set_border_width_all(2)
	ring_style.set_corner_radius_all(12)
	ring.add_theme_stylebox_override("panel", ring_style)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.hide()  # só dado: nada de contorno colorido sobre o cartão
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	item.add_child(ring)
	_band(item, "CountsCheck", Palette.GO, false)
	return true


## Todos os cartões (refeições e depois petiscos), nas duas abas.
func all_cards() -> Array[Control]:
	return _meals + _snacks


## Mostra o cartão `Care_<id>`: troca para a aba dele e rola até ele ficar inteiro à vista (depois do próximo layout).
func reveal(id: String) -> void:
	var name_to_find := "Care_" + id
	for card: Control in _snacks:
		if card.name == name_to_find and tab != "snacks":
			select_tab("snacks")
	for card: Control in _meals:
		if card.name == name_to_find and tab != "meals":
			select_tab("meals")
	_reveal_id = name_to_find
	layout_requested.emit()
	_reveal_now.call_deferred()
	_reveal_now.call_deferred()


func _reveal_now() -> void:
	if _reveal_id == "" or not is_inside_tree():
		return
	for card: Control in current_cards():
		if card.name == _reveal_id and card.is_inside_tree() and card.size.x > 0.0:
			scroll.ensure_control_visible(card)
			_reveal_id = ""
			return


## Cartões da aba que não está à vista (e a ajuda do estado vazio) ficam fora da árvore: libera junto com a faixa.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	var orphans: Array[Control] = _meals + _snacks
	if _empty_help != null:
		orphans.append(_empty_help)
	for node: Control in orphans:
		if is_instance_valid(node) and node.get_parent() == null:
			node.free()
