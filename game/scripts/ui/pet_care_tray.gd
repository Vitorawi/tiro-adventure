class_name PetCareTray
extends Control
## Faixa permanente de cuidados. Gestos nunca alteram estado antes de validar o alvo.

const ChoiceWindow = preload("res://scripts/ui/care_choice_window.gd")
const FOOD_TILE := ChoiceWindow.TILE
const SCRUB_STEP := 260.0
const SCRUB_TOTAL := 800.0
const THROW_SPEED := -180.0
const BRUSH_STEP := 200.0
const BRUSH_TOTAL := 600.0
var pet_screen: Control
var gesture := DragGhost.new()
var _row: Control
var _play_hint: Label
var _scroll: ScrollContainer
var _foods: GridContainer
var _food_button: Button
var _meal_bowl: TextureRect
var _menu: ChoiceWindow
var _choice: ChoiceWindow
var _choice_id := ""
var _sleep: Button
var _items: Dictionary = {}
var _food_ids: Array[String] = []
var _pressed := ""
var _dragging := false
var _distance := 0.0
var _bubbles_at := 0.0
var _acted := false
var _scrolling := false
var _foods_ready := false
var _food_phase := ""
var _care_button: Button
var _ask: Button
var _ask_icon: TextureRect
var _pointer: Polygon2D
var _pointed_item := ""
## Ângulos (graus) dos discos visíveis no leque, na ordem de `_row`; o fundo de madeira e as tachinhas usam o mesmo.
var _wheel_angles: Array[float] = []
## Discos já mostrados alguma vez e os que acabaram de entrar (ganham destaque curto quando a roleta abre).
var _known_discs: Dictionary = {}
var _new_discs: Array[String] = []

const HEART_SIZE := Vector2(64, 62)
const WHEEL_RADIUS := 190.0
## Lado do cartão ilustrado de cada cuidado na roleta.
const WHEEL_CARD := 66.0
## Cartão de cada cuidado (IUREF/roleta; o Escovar usa o cartão vazio com o ícone por cima).
const WHEEL_CARDS := {"FoodButton": "food", "Care_sponge": "bath", "BrushTile": "blank", "Care_ball": "play", "SleepButton": "sleep"}
## Recurso (progression.json → features) que mostra cada disco: o Ato 1 revela um cuidado por passo da história.
const WHEEL_FEATURES := {"FoodButton": "care_food", "Care_sponge": "care_bath", "Care_ball": "care_play", "SleepButton": "care_sleep"}
## Faixa de madeira atrás dos cartões: contorno, madeira e o filete claro do meio.
const BAND_WIDTH := 84.0
const WOOD_EDGE := Color("6b3a1c")
const WOOD_BAND := Color("c98b4e")
const WOOD_LIGHT := Color("e3ac6c")


func _ready() -> void:
	name = "CareTray"
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_row = Control.new()
	_row.name = "CareWheelOpen"
	_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_row.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_row)
	_row.draw.connect(_draw_wheel)
	_row.gui_input.connect(_on_veil_input)
	_row.hide()
	_care_button = UiKit.care_disc(UiKit.ui_icon("heart"), "Cuidar", _toggle_wheel, 72, true)
	_care_button.name = "CareButton"
	_care_button.custom_minimum_size = Vector2(72, 72)
	_care_button.size = Vector2(72, 72)
	_care_button.z_index = 2
	add_child(_care_button)
	_care_button.custom_minimum_size = HEART_SIZE
	_care_button.size = HEART_SIZE
	_build_care_art()
	var picture := _care_button.find_child("CareIcon", true, false) as TextureRect
	picture.custom_minimum_size = Vector2(42, 42)
	_ask = UiKit.icon_button(null, _asked_care, 44)
	_ask.name = "CareAsk"
	_ask.mouse_filter = Control.MOUSE_FILTER_STOP
	_ask.size = Vector2(44, 44)
	for phase: String in ["normal", "hover", "pressed", "focus"]:
		_ask.add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	var ask_disc := Panel.new()
	ask_disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ask_disc.position = Vector2(7, 7)
	ask_disc.size = Vector2(30, 30)
	var ask_style := UiKit.surface(Palette.ALERT_SOFT, 15)
	ask_style.border_color = Palette.CARD
	ask_style.set_border_width_all(2)
	ask_disc.add_theme_stylebox_override("panel", ask_style)
	ask_disc.visible = false  # o selinho de madeira do coração faz o papel do disco
	_ask.add_child(ask_disc)
	_ask_icon = UiKit.icon(null, 16)
	_ask_icon.name = "CareAskIcon"
	_ask_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ask_icon.position = Vector2(14, 14)
	_ask.add_child(_ask_icon)
	_care_button.add_child(_ask)
	_ask.position = Vector2(36, -16)  # centro no centro do selinho (58, 6)
	_play_hint = UiKit.label("", &"SmallLabel")
	_play_hint.name = "PlayGrowthTimer"
	_play_hint.hide()
	add_child(_play_hint)
	_food_button = UiKit.care_disc(Database.item_icon("dog_food"), "Comida", open_food_menu)
	_food_button.name = "FoodButton"
	_row.add_child(_food_button)
	_wheel_card(_food_button)
	_menu = ChoiceWindow.new()
	_menu.name = "FoodMenu"
	pet_screen.add_child(_menu)
	_menu.layout_requested.connect(func() -> void: _place_menu.call_deferred())
	_scroll = _menu.scroll
	_foods = _menu.grid
	_meal_bowl = UiKit.icon(preload("res://assets/sprites/ui/home/bowl_empty.png"), 54)
	_meal_bowl.name = "TutorialMealBowl"
	# Marcador invisível do ponto de soltar: arrastar comida é "até o Tiro" (a tigela é só o lugar da comida guardada).
	_meal_bowl.modulate.a = 0.0
	_meal_bowl.hide()
	pet_screen.add_child(_meal_bowl)
	_choice = ChoiceWindow.new()
	_choice.name = "CareChoice"
	pet_screen.add_child(_choice)
	_choice.layout_requested.connect(func() -> void: _place_menu.call_deferred())
	for entry: Array in [["sponge", "action_sponge", "Banho"], ["ball", "action_play", "Brincar"]]:
		var item := UiKit.care_disc(UiKit.ui_icon(entry[1]), entry[2], func() -> void: pass)
		item.name = "Care_" + str(entry[0])
		item.mouse_filter = Control.MOUSE_FILTER_STOP
		item.gui_input.connect(_on_item_input.bind(str(entry[0])))
		_items[entry[0]] = item
		_row.add_child(item)
		_wheel_card(item)
	_sleep = UiKit.care_disc(UiKit.ui_icon("action_sleep"), "Dormir", func() -> void:
		if not GameState.walking(): GameState.set_sleeping(not GameState.dog.sleeping)
		close_wheel())
	_sleep.name = "SleepButton"
	_row.add_child(_sleep)
	_wheel_card(_sleep)
	resized.connect(func() -> void:
		_refresh_wheel()
		_place_menu.call_deferred())
	Events.state_changed.connect(refresh)
	Events.care_requested.connect(point_at)
	Events.dog_action.connect(func(action: StringName) -> void:
		if (action == &"bathe" and _pointed_item == "sponge") or (action == &"play" and _pointed_item == "ball"):
			clear_pointer())
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree(): cancel())
	Events.sheet_requested.connect(func(_title: String, _content: Control) -> void: cancel())
	refresh()


## Seta junto do botão, sem capturar toque; acompanha o controle em qualquer resolução.
func point_at(id: String) -> void:
	clear_pointer()
	if id == "feed":
		if not _menu.visible:
			open_food_menu()
		return
	if id != "wish": open_wheel()
	var tile: Control = pet_screen.find_child("WishBubble", true, false) if id == "wish" else _items.get(id)
	if tile == null or not tile.is_visible_in_tree(): return
	close_food_menu()
	_pointed_item = id
	_pointer = Polygon2D.new()
	_pointer.name = "CarePointer"
	_pointer.z_index = Motion.WORLD_FX_Z
	_pointer.z_as_relative = false
	_pointer.color = Palette.HONEY
	_pointer.polygon = PackedVector2Array([Vector2(-8, -16), Vector2(8, -16), Vector2(0, -4)])
	var pin := Panel.new()
	pin.position = Vector2(-20, -52)
	pin.size = Vector2(40, 40)
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiKit.surface(Palette.CARD, 20, true)
	style.border_color = Palette.HONEY
	style.set_border_width_all(3)
	pin.add_theme_stylebox_override("panel", style)
	_pointer.add_child(pin)
	var icon := UiKit.icon(WishUi.icon(GameState.balloon_wish()) if id == "wish" else UiKit.ui_icon({"sponge": "action_sponge", "ball": "action_play", "brush": "action_brush"}.get(id, "heart")), 24)
	icon.position = Vector2(8, 8)
	pin.add_child(icon)
	tile.add_child(_pointer)
	_pointer.position = Vector2(tile.size.x * 0.5, 0)
	tile.resized.connect(func() -> void:
		if is_instance_valid(_pointer) and _pointed_item == id:
			_pointer.position.x = tile.size.x * 0.5)
	if not Motion.reduced:
		var bounce := _pointer.create_tween().set_loops()
		bounce.tween_property(_pointer, "position:y", -6.0, 0.4).set_trans(Tween.TRANS_SINE)
		bounce.tween_property(_pointer, "position:y", 0.0, 0.4).set_trans(Tween.TRANS_SINE)


func clear_pointer() -> void:
	if is_instance_valid(_pointer):
		_pointer.get_parent().remove_child(_pointer)
		_pointer.queue_free()
	_pointer = null
	_pointed_item = ""


func food_ids() -> Array[String]:
	var result: Array[String] = []
	# Database preserva a ordem de declaração de items.json: o catálogo define a posição.
	# Só o estoque filtra a lista; usar/remover/repor não altera a ordem relativa.
	for id: String in Database.items:
		if Database.items[id].has("feed") and GameState.inventory.count(id) > 0:
			result.append(id)
	return result


## O Escovar só existe com a escovinha: o quinto cuidado entra entre o Banho e o Brincar.
func _sync_brush() -> void:
	var owned := GameState.brush_owned()
	if owned and not _items.has("brush"):
		var tile := UiKit.care_disc(UiKit.ui_icon("action_brush"), "Escovar", func() -> void: pass)
		tile.name = "BrushTile"
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		tile.gui_input.connect(_on_item_input.bind("brush"))
		_items["brush"] = tile
		_row.add_child(tile)
		_row.move_child(tile, (_items.sponge as Control).get_index() + 1)
		_wheel_card(tile, UiKit.ui_icon("action_brush"))
	elif not owned and _items.has("brush"):
		var old := _items.brush as Control
		_row.remove_child(old)
		old.queue_free()
		_items.erase("brush")


## Muda quando a fase ou os sabores provados mudam (selos e "Nova!" da guia).
func _phase_key() -> String:
	# A metade do dia e o ✓ dela também mudam o desenho da guia (selos e contorno verde das refeições).
	var meal := "" if not GameState.food_clock_on() else GameState.meal_period_now() + str(GameState.meal_current_done())
	return GameState.growth.phase + ":" + str(GameState.growth.tastes.size()) + ":" + meal


## A bandeja tem `visible` próprio (some no passeio), por isso o que vale é a tela do Tiro (o pai): escondida
## (outra aba), não refaz nada; a `PetScreen` chama `refresh` de novo quando reaparece.
func refresh() -> void:
	var perf := PerfRecorder.begin()
	var host := get_parent() as CanvasItem
	if is_inside_tree() and host != null and not host.is_visible_in_tree():
		PerfRecorder.end("care.refresh", perf)
		return
	_refresh_inner()
	PerfRecorder.end("care.refresh", perf)


func _refresh_inner() -> void:
	_refresh_care_choice()
	visible = not GameState.walking()
	_play_hint.text = str(GameState.play_growth_info().status)
	_play_hint.hide()
	_sync_brush()
	_refresh_wheel()
	var ids := food_ids()
	# Não libera o controle que ainda recebe o gesto; só atualiza as quantidades.
	if (not _foods_ready or ids != _food_ids or _food_phase != _phase_key()) and _pressed == "":
		_food_phase = _phase_key()
		_foods_ready = true
		for id in _food_ids: _items.erase(id)
		for child in _foods.get_children():
			_foods.remove_child(child)
			child.queue_free()
		_food_ids = ids
		_menu.placeholder_height = 112.0 if ids.is_empty() else 0.0
		_fill_foods(ids)
		_place_menu.call_deferred()
		if ids.is_empty():
			_foods.add_child(SheetBuilder.food_help())
	for id: String in _items:
		var item: Control = _items[id]
		item.modulate.a = 0.45 if GameState.dog.sleeping else 1.0
		var caption := item.find_child("Caption", true, false) as Label
		if Database.items.has(id):
			caption.text = Database.item_name(id)
			(item.find_child("Quantity", true, false) as Label).text = "×%d" % GameState.inventory.count(id)
		else: caption.text = {"sponge": "Banho", "brush": "Escovar"}.get(id, "Brincar")
		if GameState.dog.sleeping: caption.text = "Zzz"
		var badge := item.get_node_or_null("Badge") as Control
		if badge: badge.visible = GameState.wish_wants_item(id)
	_food_button.modulate.a = 0.45 if GameState.dog.sleeping else 1.0
	(_food_button.find_child("Caption", true, false) as Label).text = "Zzz" if GameState.dog.sleeping else "Comida"
	# Tampinha com relógio: há uma refeição guardada esperando a janela (Deixar pronto).
	var lid := _food_button.get_node_or_null("StoredLid") as Control
	if lid == null:
		lid = UiKit.icon(preload("res://assets/sprites/ui/home/bowl_stored.png"), 28)  # a tigela coberta com o paninho
		lid.name = "StoredLid"
		lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lid.size = Vector2(28, 28)
		lid.position = Vector2(0, -2)
		_food_button.add_child(lid)
	lid.visible = not GameState.stored_meal().is_empty()
	if GameState.dog.sleeping or GameState.walking(): close_food_menu()
	(_sleep.find_child("Caption", true, false) as Label).text = "Acordar" if GameState.dog.sleeping else "Dormir"
	(_sleep.find_child("CareIcon", true, false) as TextureRect).texture = UiKit.ui_icon("action_wake" if GameState.dog.sleeping else "action_sleep")
	_sleep.disabled = GameState.walking()
	_place_menu.call_deferred()


## Refeições primeiro; depois de uma divisória com coração, os petiscos (carinho, não refeição). Dentro de cada grupo vale a
## ordem do catálogo. Sem os dois grupos não há divisória. A guia tem 3 colunas: a divisória ocupa uma linha inteira.
func _fill_foods(ids: Array[String]) -> void:
	var meals: Array[String] = []
	var snacks: Array[String] = []
	for id: String in ids:
		if GameState.is_meal_item(id):
			meals.append(id)
		else:
			snacks.append(id)
	for id: String in meals:
		_foods.add_child(_food_item(id))
	if not meals.is_empty() and not snacks.is_empty():
		for i in (ChoiceWindow.COLUMNS - meals.size() % ChoiceWindow.COLUMNS) % ChoiceWindow.COLUMNS:
			_foods.add_child(_food_gap(i))
		for i in ChoiceWindow.COLUMNS:
			_foods.add_child(_food_divider(i))
	for id: String in snacks:
		_foods.add_child(_food_item(id))


func _food_gap(index: int) -> Control:
	var gap := Control.new()
	gap.name = "FoodGap_%d" % index
	gap.custom_minimum_size = Vector2(FOOD_TILE, 0.0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


## Uma das três células da divisória: linha, coração no meio, linha (a linha de petiscos é carinho).
func _food_divider(index: int) -> Control:
	var cell := Control.new()
	cell.name = "FoodDivider_%d" % index
	cell.custom_minimum_size = Vector2(FOOD_TILE, 20.0)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if index == 1:
		var heart := UiKit.icon(UiKit.ui_icon("heart"), 18)
		heart.name = "SnackHeart"
		heart.set_anchors_preset(Control.PRESET_CENTER)
		heart.offset_left = -9.0
		heart.offset_right = 9.0
		heart.offset_top = -9.0
		heart.offset_bottom = 9.0
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(heart)
		return cell
	var line := ColorRect.new()
	line.color = Color(Palette.WOOD_INK, 0.28)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.anchor_top = 0.5
	line.anchor_bottom = 0.5
	line.anchor_right = 1.0
	line.offset_top = -1.0
	line.offset_bottom = 1.0
	line.offset_left = -4.0 if index == 2 else 0.0
	line.offset_right = 0.0 if index == 2 else 4.0
	cell.add_child(line)
	return cell


## Selo sol/lua da refeição (a metade em que ele está) e, quando ela contaria como ✓ agora, o contorno verde com ✓.
func _meal_marks(item: Control, id: String) -> void:
	if not GameState.food_clock_on() or not GameState.is_meal_item(id):
		return
	var period := GameState.meal_period_now()
	var counts := GameState.meal_error(id) == "" and not GameState.meal_current_done()
	var seal := Panel.new()
	seal.name = "MealSeal"
	seal.set_meta("period", period)
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.WOOD_CREAM
	style.border_color = Palette.GO_EDGE if counts else Color("c9935f")
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	seal.add_theme_stylebox_override("panel", style)
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.size = Vector2(16, 16)
	seal.position = Vector2(FOOD_TILE - 18.0, 2.0)  # canto de cima à direita: quantidade, favorita e crescimento ficam nos outros
	var glyph := UiKit.ctl(MealUi.period_icon(period), 11, Palette.WOOD_INK)
	glyph.position = Vector2(2.5, 2.5)
	seal.add_child(glyph)
	item.add_child(seal)
	if not counts:
		return
	item.set_meta("counts", true)
	var ring := Panel.new()
	ring.name = "CountsRing"
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(0, 0, 0, 0)
	ring_style.border_color = Palette.GO
	ring_style.set_border_width_all(3)
	ring_style.set_corner_radius_all(12)
	ring.add_theme_stylebox_override("panel", ring_style)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	item.add_child(ring)
	var check := Panel.new()
	check.name = "CountsCheck"
	var check_style := StyleBoxFlat.new()
	check_style.bg_color = Palette.GO
	check_style.border_color = Color.WHITE
	check_style.set_border_width_all(1)
	check_style.set_corner_radius_all(9)
	check.add_theme_stylebox_override("panel", check_style)
	check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check.size = Vector2(16, 16)
	check.position = Vector2((FOOD_TILE - 16.0) / 2.0 - 2.0, 1.0)
	var mark := UiKit.ctl("check", 11, Color.WHITE)
	mark.position = Vector2(2.5, 2.5)
	check.add_child(mark)
	item.add_child(check)


## Quadradinho de madeira só com o ícone: o ícone é a pega de arrasto até a cabeça. Quantidade embaixo à direita,
## estrela "Nova" (ou coração da favorita) em cima à esquerda, selo da fase embaixo à esquerda, pedido em cima à direita.
func _food_item(id: String) -> Control:
	var item := ChoiceWindow.tile(Database.item_icon(id))
	item.name = "Care_" + id
	var caption := UiKit.short_label("", &"SmallLabel")
	caption.name = "Caption"
	caption.hide()
	item.add_child(caption)
	var badge := UiKit.icon(UiKit.ui_icon("heart"), 16)
	badge.name = "Badge"
	badge.hide()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_child(badge)
	item.gui_input.connect(_on_item_input.bind(id))
	_items[id] = item
	var fresh := not GameState.growth.tastes.has(id)
	if fresh:
		item.set_meta("new_taste", true)
		var star := PanelContainer.new()
		star.name = "NewTaste"
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star.add_theme_stylebox_override("panel", UiKit.surface(Palette.HONEY_SOFT, 10))
		star.position = Vector2(2, 2)
		star.add_child(UiKit.ctl("spark", 14, Palette.HONEY_INK))
		item.add_child(star)
	badge.anchor_left = 0.0
	badge.anchor_right = 0.0
	badge.offset_left = 0.0
	badge.position = Vector2(FOOD_TILE - 20.0, 2)
	var growth: Dictionary = Database.items[id].get("growth", {})
	if GameState.growth.phase in growth.get("phases", []):
		var seal := UiKit.icon(UiKit.ui_icon("pillar_body"), 18)
		seal.name = "GrowthSeal"
		seal.position = Vector2(3, FOOD_TILE - 21.0)
		seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(seal)
	elif not growth.is_empty():
		item.tooltip_text = "Ele prefere outra coisa agora"
	_meal_marks(item, id)
	if item.get_node_or_null("MealSeal") != null:
		badge.position.y = 20.0  # o pedido (coração) desce: o canto de cima agora tem o selo sol/lua
	if GameState.favorite_found() and id == GameState.favorite_food():
		var heart := UiKit.icon(UiKit.ui_icon("heart"), 18)
		heart.name = "FavoriteHeart"
		heart.position = Vector2(3, 3)
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(heart)
	return item


func open_food_menu() -> void:
	if GameState.walking() or GameState.dog.sleeping:
		Events.toast_requested.emit(GameState.away_text() if GameState.walking() else "Shh... ele está dormindo.")
		return
	if _menu.visible:
		close_food_menu()
		return
	close_food_menu()
	close_wheel()
	refresh()
	_menu.show()
	_meal_bowl.visible = WeekTutorial.enrolled() and (GameState.progress.stat("feed") == 0 or GameState.food_lesson_running()) and food_ids().any(GameState.is_meal_item)
	_scroll.scroll_vertical = 0
	_place_menu()
	Motion.pop_in(_menu)


func close_food_menu() -> void:
	_menu.hide()
	_meal_bowl.hide()
	_choice.hide()
	_choice.name = "CareChoice"
	_choice_id = ""


## Base da guia de comidas: logo acima da tábua das abas (o botão Cuidar fica ao lado dela, não embaixo).
func _menu_bottom() -> float:
	var bar := get_tree().root.find_child("TabBar", true, false) as Control if is_inside_tree() else null
	if bar != null and bar.size.y > 0.0:
		return bar.global_position.y - pet_screen.global_position.y - 8.0
	return pet_screen.size.y - 112.0


func _place_menu() -> void:
	# A cabeça é o alvo de soltar a comida: a lista só usa a faixa abaixo dela,
	# terminando acima das abas, ao lado de Cuidar. O restante é acessível por rolagem.
	var top := (pet_screen.call("head_rect") as Rect2).end.y - pet_screen.global_position.y + 8.0
	var bottom := _menu_bottom()
	var heart_left := _care_button.global_position.x - pet_screen.global_position.x - 8.0
	_menu.place(pet_screen, top, bottom, heart_left)
	_choice.place(pet_screen, top, bottom, heart_left)
	var head: Rect2 = pet_screen.call("head_rect")
	var x := clampf(head.end.x + 8.0, 12.0, pet_screen.size.x - 65.0)
	_meal_bowl.position = Vector2(x, head.get_center().y) - pet_screen.global_position


func meal_bowl_rect() -> Rect2:
	if _meal_bowl.visible:
		return _meal_bowl.get_global_rect()
	return pet_screen.call("head_rect")

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or (not _menu.visible and not _choice.visible) or _pressed != "": return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var window: Control = _menu if _menu.visible else _choice
		if not window.get_global_rect().has_point(event.global_position) and not _care_button.get_global_rect().has_point(event.global_position):
			close_food_menu()
			get_viewport().set_input_as_handled()


func item_center(id: String) -> Vector2:
	var item: Control = _items.get(id)
	return item.global_position + Vector2(28, 28) if item and Database.items.has(id) else (item.global_position + item.size / 2.0 if item else Vector2.ZERO)


func item_node(id: String) -> Control:
	return _items.get(id) as Control


func _on_item_input(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return  # deixa a roda chegar ao ScrollContainer
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed: press_item(id, event.global_position)
		else: release_item(event.global_position)
	elif event is InputEventMouseMotion and _pressed == id:
		move_item(event.global_position)
	if _items.has(id): (_items[id] as Control).accept_event()


func press_item(id: String, point: Vector2) -> void:
	if _pressed != "": return
	_pressed = id
	gesture.press(point)
	_distance = 0.0
	_bubbles_at = 0.0
	_acted = false
	_scrolling = false
	var food: Dictionary = Database.items.get(id, {}).get("growth", {})
	if not food.is_empty() and GameState.growth.phase not in food.get("phases", []):
		get_tree().create_timer(0.65).timeout.connect(func() -> void:
			if _pressed == id and not _dragging and not _scrolling:
				Events.toast_requested.emit("Ele prefere outra coisa agora"))


func move_item(point: Vector2) -> void:
	if _pressed == "" or GameState.dog.sleeping or GameState.walking(): return
	var crossed := gesture.move(point)
	if not _dragging and crossed and Database.items.has(_pressed) and gesture.start.x - (_items[_pressed] as Control).global_position.x > 64 and absf(point.y - gesture.start.y) > absf(point.x - gesture.start.x):
		_scrolling = true
	if _scrolling:
		_scroll.scroll_vertical -= roundi(point.y - gesture.previous.y)
		return
	if not _dragging:
		if not crossed: return
		_dragging = true
		var texture := UiKit.ui_icon({"sponge": "action_sponge", "ball": "action_play", "brush": "action_brush"}[_pressed]) if _pressed in ["sponge", "ball", "brush"] else Database.item_icon(_pressed)
		gesture.begin(pet_screen, texture)
		_menu.modulate.a = 0.3
		_row.modulate.a = 0.3
	gesture.follow(pet_screen)
	if _pressed == "brush" and not _acted:
		var back: Rect2 = pet_screen.call("back_rect")
		if back.has_point(gesture.target()) and back.has_point(gesture.previous - Vector2(0, DragGhost.LIFT)):
			_distance += gesture.finger.distance_to(gesture.previous)
			pet_screen.call("brush_stroke")
		if _distance - _bubbles_at >= BRUSH_STEP:
			_bubbles_at = _distance
			pet_screen.call("brush_knot_off", gesture.target())
		if _distance >= BRUSH_TOTAL:
			_acted = true
			_act("brush")
			gesture.finish()
	if _pressed == "sponge" and not _acted:
		var dog: Rect2 = pet_screen.call("dog_rect")
		if dog.has_point(gesture.target()) and dog.has_point(gesture.previous - Vector2(0, DragGhost.LIFT)):
			_distance += gesture.finger.distance_to(gesture.previous)
		if _distance - _bubbles_at >= SCRUB_STEP:
			_bubbles_at = _distance
			pet_screen.call("care_bubbles", gesture.target())
		if _distance >= SCRUB_TOTAL:
			_acted = true
			_act("sponge")
			gesture.finish()


func release_item(point: Vector2) -> void:
	if _pressed == "": return
	var id := _pressed
	# Marca como consumido antes da ação: state_changed pode reconstruir a faixa.
	var dragged := _dragging
	var acted := _acted
	var scrolling := _scrolling
	_pressed = ""
	_dragging = false
	if not acted and not scrolling:
		if not dragged:
			if id == "brush" and care_options(id).size() <= 1: Events.toast_requested.emit("Passe a escova nas costas dele")
			else: choose_care(id)
		elif id == "ball":
			if gesture.release_velocity().y < THROW_SPEED and point.y < gesture.start.y - DragGhost.SLOP:
				_act(id)
		elif id not in ["sponge", "brush"]:
			var head: Rect2 = pet_screen.call("head_rect")
			var drop := point - Vector2(0, DragGhost.LIFT)
			if head.has_point(drop) or (_meal_bowl.visible and meal_bowl_rect().has_point(drop)):
				_act(id)
	close_wheel()
	gesture.finish()
	if id == "brush": pet_screen.call("brush_cleanup")
	_menu.modulate.a = 1.0
	refresh()


func cancel() -> void:
	close_wheel()
	clear_pointer()
	_pressed = ""
	_dragging = false
	gesture.finish()
	_menu.modulate.a = 1.0
	close_food_menu()


func _act(id: String, with_shampoo: bool = false) -> void:
	var error := ""
	if GameState.walking(): error = GameState.away_text()
	elif GameState.dog.sleeping: error = "Shh... ele está dormindo."
	elif id == "sponge":
		close_food_menu()
		if GameState.bathe(with_shampoo):
			pet_screen.call("care_bubbles", (pet_screen.call("dog_rect") as Rect2).get_center())
		else:
			error = "Falta xampu"
	elif id == "brush":
		close_food_menu()
		error = GameState.brush()
		pet_screen.call("brush_cleanup")
	elif id == "ball":
		close_food_menu()
		# O Quintal (minijogos) só abre quando a história já o apresentou; antes disso é a bolinha de sempre.
		if GameState.farm_week_active() and GameState.yard_open("ball"):
			close_wheel()
			YardPlay.open()
			return
		var before := GameState.play_growth_info()
		if GameState.play():
			pet_screen.call("throw_ball")
			pet_screen.call("play_growth_feedback", before, GameState.play_growth_info())
		else: error = "Tiro está cansado demais para brincar."
	elif GameState.meal_ask_allowed(id):
		# Refeição fora da hora: Dar agora ou Deixar pronto para a próxima janela.
		close_food_menu()
		MealUi.store_choice(id, func() -> void:
			SheetBuilder.request_food(id, func() -> void: pet_screen.call("food_effects", id)))
	else:
		SheetBuilder.request_food(id, func() -> void:
			close_food_menu()
			pet_screen.call("food_effects", id))
	if error != "":
		Events.toast_requested.emit(error)
		if _items.has(id): Motion.shake(_items[id])


## Catálogo único: todo cuidado com mais de uma opção usa a mesma janelinha.
## O arrasto mantém o gesto direto (banho comum / bola); o toque permite escolher.
func care_options(id: String) -> Array[Dictionary]:
	match id:
		"sponge":
			var shampoo := GameState.bath_shampoo()
			var count := GameState.inventory.count(shampoo)
			var label := "Banho caprichado" if shampoo == "puppy_shampoo" or GameState.farm_week_active() else "Com xampu"
			return [
				{"name": "BathPlain", "label": "Sem xampu", "caption": "Banho", "icon": UiKit.ui_icon("action_sponge"), "action": _act.bind("sponge", false)},
				{"name": "BathShampoo", "label": label, "caption": "Xampu", "icon": Database.item_icon(shampoo), "action": _act.bind("sponge", true), "quantity": "×%d" % count, "locked": "Falta xampu" if count < 1 else ""},
			]
		"ball":
			var options: Array[Dictionary] = [{"name": "PlayBall", "label": "Bola", "icon": UiKit.ui_icon("action_play"), "action": _act.bind("ball")}]
			if GameState.hide_unlocked():
				var treats := GameState.hide_treats()
				options.append({"name": "PlayCups", "label": "Copinhos", "icon": Database.item_icon(treats[0]) if not treats.is_empty() else null, "quantity": "×%d" % GameState.inventory.count(treats[0]) if not treats.is_empty() else "×0", "action": start_hide_and_seek.bind(treats[0] if not treats.is_empty() else ""), "locked": "Copinhos: falta um petisco" if treats.is_empty() else ""})
			return options
	return []


func choose_care(id: String) -> void:
	if GameState.dog.sleeping or GameState.walking():
		_act(id)
		return
	if id == "ball" and GameState.farm_week_active():
		_act(id)
		return
	var options := care_options(id)
	# Só abre a janelinha quando há mais de uma opção LIBERADA; com uma só, faz a ação padrão direto
	# (banho sem xampu, bolinha) — opção trancada não vira menu.
	var open := options.filter(func(option: Dictionary) -> bool: return str(option.get("locked", "")) == "")
	if open.size() > 1:
		_open_care_choice(id, options)
	else:
		_act(id)


func _open_care_choice(id: String, options: Array[Dictionary]) -> void:
	close_food_menu()
	close_wheel()
	_choice_id = id
	_choice.name = "BathChoice" if id == "sponge" else "PlayChoice" if id == "ball" else "CareChoice_" + id
	for child: Node in _choice.grid.get_children():
		_choice.grid.remove_child(child)
		child.queue_free()
	for option: Dictionary in options:
		var button := ChoiceWindow.tile(option.icon, "", _choose_option.bind(str(option.name))) as Button
		_choice.grid.add_child(button)
		_sync_care_option(button, option)
		if option.has("caption"):
			var icon := button.get_node("CareIcon") as TextureRect
			icon.size = Vector2(32, 32)
			icon.position = Vector2(12, 3)
			var label := MissionUi.text(str(option.caption), 11, Palette.WOOD_CREAM, 3)
			label.position = Vector2(0, 37)
			label.size = Vector2(56, 16)
			button.add_child(label)
			var quantity := button.get_node("Quantity") as Label
			quantity.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_choice.show()
	_choice.scroll.scroll_vertical = 0
	_place_menu()
	Motion.pop_in(_choice)


func _choose_option(option_name: String) -> void:
	if not _choice.visible: return
	# Estoque/fase podem ter mudado desde a abertura; a ação usa o catálogo atual.
	for option: Dictionary in care_options(_choice_id):
		if str(option.name) != option_name: continue
		if str(option.get("locked", "")) != "": return
		var action: Callable = option.action
		close_food_menu()
		action.call()
		return


func _sync_care_option(button: Button, option: Dictionary) -> void:
	var locked := str(option.get("locked", "")) != ""
	button.name = str(option.name) + ("Locked" if locked else "")
	button.tooltip_text = str(option.get("locked", "")) if locked else str(option.label)
	button.disabled = locked
	button.modulate.a = 0.45 if locked else 1.0
	(button.get_node("CareIcon") as TextureRect).texture = option.icon
	(button.get_node("Quantity") as Label).text = str(option.get("quantity", ""))
	var lock := button.get_node_or_null("OptionLock") as Control
	if lock == null:
		lock = UiKit.ctl("lock", 14, Palette.WOOD_INK)
		lock.name = "OptionLock"
		lock.position = Vector2(40, 2)
		button.add_child(lock)
	lock.visible = locked


func _refresh_care_choice() -> void:
	if not _choice.visible or _choice_id == "": return
	var options := care_options(_choice_id)
	if options.size() != _choice.grid.get_child_count():
		close_food_menu()
		return
	for i in options.size():
		_sync_care_option(_choice.grid.get_child(i) as Button, options[i])

func open_play_choice() -> void:
	choose_care("ball")


func start_hide_and_seek(treat: String) -> void:
	var game := HideSeekUi.new()
	game.name = "HideSeek"
	Events.sheet_requested.emit("Esconde-esconde", game)
	var error := game.start(treat)
	if error != "":
		Events.toast_requested.emit(error)
		Events.sheet_close_requested.emit()


## A roleta é só apresentação: as ações continuam nos mesmos métodos do motor.
func _toggle_wheel() -> void:
	if GameState.dog.sleeping:
		GameState.set_sleeping(false)
	elif _row.visible: close_wheel()
	else: open_wheel()


func open_wheel() -> void:
	if GameState.dog.sleeping or GameState.walking(): return
	var popover := pet_screen.get_node_or_null("PopoverCatcher")
	if popover: popover.free()
	close_food_menu()
	_row.show()
	_row.modulate.a = 1.0
	_refresh_wheel()
	Motion.stagger_in(_row.get_children())
	if not Motion.reduced:
		var center := _care_button.position + _care_button.size / 2.0
		for disc: Control in _row.get_children():
			var target := disc.position
			disc.position = center - disc.size / 2.0
			disc.scale = Vector2.ONE * 0.6
			var tween := disc.create_tween().set_parallel()
			tween.tween_property(disc, "position", target, Motion.POP_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.tween_property(disc, "scale", Vector2.ONE, Motion.POP_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flash_new_discs()
	pet_screen.call("wheel_changed", true)


## "Novo!" do disco que acabou de entrar: pulinho e uma estrela por alguns segundos, sem cartão modal.
func _flash_new_discs() -> void:
	for disc_name: String in _new_discs:
		var disc := _row.get_node_or_null(disc_name) as Control
		if disc == null or not disc.visible:
			continue
		var star := disc.get_node_or_null("NewDiscStar") as Control
		if star == null:
			star = UiKit.spark(22)
			star.name = "NewDiscStar"
			star.position = Vector2(-6, -6)
			star.z_index = 3
			disc.add_child(star)
		star.visible = true
		if Motion.reduced:
			continue
		disc.pivot_offset = disc.size / 2.0
		var tween := disc.create_tween()
		tween.tween_interval(Motion.POP_IN + 0.1)  # depois da entrada em leque
		for i in 3:
			tween.tween_property(disc, "scale", Vector2.ONE * 1.18, 0.28).set_trans(Tween.TRANS_SINE)
			tween.tween_property(disc, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_SINE)
	_new_discs.clear()


func close_wheel() -> void:
	for star: Node in _row.find_children("NewDiscStar", "Control", true, false):
		star.queue_free()
	_row.hide()
	_row.modulate.a = 1.0
	_refresh_wheel()
	pet_screen.call("wheel_changed", false)


func _on_veil_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close_wheel()
		_row.accept_event()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and event.relative.y > 0:
		close_wheel()
		_row.accept_event()


func _asked_care() -> void:
	# O selinho faz parte do coração: só abre/fecha os cuidados.
	# A ação exige escolher o ícone correspondente na roleta.
	_toggle_wheel()


## Desenha o coração de madeira do botão Cuidar (arte do protótipo): selinho com a tigela e a etiqueta "Cuidar".
func _build_care_art() -> void:
	HomeUi.pic(_care_button, "care_heart", Rect2(Vector2.ZERO, HEART_SIZE), "CareHeartArt")
	HomeUi.pic(_care_button, "badge", Rect2(46, -6, 24, 24), "CareBadge")
	HomeUi.pic(_care_button, "care_label", Rect2(-4, 64, 72, 24), "CareLabelArt")


## Troca o disco do cuidado pelo cartão ilustrado (sem legenda: o desenho já diz o que é).
func _wheel_card(disc: Button, icon: Texture2D = null) -> void:
	(disc.find_child("Circle", true, false) as Control).hide()
	(disc.find_child("CaptionPill", true, false) as Control).hide()
	disc.custom_minimum_size = Vector2(WHEEL_CARD, WHEEL_CARD)
	disc.size = Vector2(WHEEL_CARD, WHEEL_CARD)
	var card := _wheel_picture(load(HomeUi.DIR + "wheel_%s.png" % WHEEL_CARDS[str(disc.name)]) as Texture2D, "WheelCard")
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	disc.add_child(card)
	disc.move_child(card, 0)
	if icon != null:
		var picture := _wheel_picture(icon, "WheelIcon")
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
		card.add_child(picture)


func _wheel_picture(texture: Texture2D, node_name: String) -> TextureRect:
	var result := TextureRect.new()
	result.name = node_name
	result.texture = texture
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


## Onde o botão fica: borda direita, acima da tábua das abas (protótipo: coração a 218 px do fim em 780 de altura).
func _care_spot() -> Vector2:
	var bar := get_tree().root.find_child("TabBar", true, false) as Control if is_inside_tree() else null
	var extra := (bar.size.y - 104.0) if bar != null and bar.size.y > 0.0 else 0.0
	return Vector2(size.x - 14.0 - HEART_SIZE.x, size.y - 218.0 - extra)


## O disco já foi revelado pela história? (a Escova entra sozinha com a escovinha.)
func _disc_open(disc: Control) -> bool:
	var feature: String = WHEEL_FEATURES.get(str(disc.name), "")
	return feature == "" or GameState.progress.feature_unlocked(feature)


## Ângulos do leque para `count` discos: o último fica sempre em 100° (logo acima do botão Cuidar) e os outros
## abrem para a esquerda de 30° em 30°; com cinco discos (Escova) o leque fecha em 90° de 25° em 25°.
static func fan_angles(count: int) -> Array[float]:
	var result: Array[float] = []
	if count >= 5:
		for i in count:
			result.append(190.0 - 25.0 * i)
		return result
	for i in count:
		result.append(100.0 + 30.0 * (count - 1 - i))
	return result


func _refresh_wheel() -> void:
	_care_button.position = _care_spot()
	_care_button.visible = GameState.progress.feature_unlocked("care_food") or GameState.home_tour_shows_care()
	var sleeping := GameState.dog.sleeping
	(_care_button.find_child("CareIcon", true, false) as TextureRect).texture = UiKit.ui_icon("action_wake" if sleeping else "heart")
	(_care_button.find_child("Caption", true, false) as Label).text = "Acordar" if sleeping else "Cuidar"
	# Acordado: coração de madeira e "Cuidar" desenhado; dormindo: o disco antigo com o ícone de acordar.
	(_care_button.find_child("CaptionPill", true, false) as Control).visible = sleeping and not _row.visible
	for art_name: String in ["CareHeartArt", "CareLabelArt"]:
		(_care_button.find_child(art_name, true, false) as Control).visible = not sleeping
	(_care_button.find_child("CareIcon", true, false) as Control).visible = sleeping
	var style := UiKit.surface(Color(Palette.CARD, 0.9), 36, true)
	style.border_color = Palette.HONEY
	style.set_border_width_all(4)
	style.shadow_color = Color(Palette.HONEY, 0.22) if _row.visible else Palette.SHADOW
	style.shadow_size = 12 if _row.visible else 8
	if not sleeping:
		style = StyleBoxFlat.new()
		style.bg_color = Color(0, 0, 0, 0)
	(_care_button.find_child("Circle", true, false) as PanelContainer).add_theme_stylebox_override("panel", style)
	var need := GameState.asking_need()
	_ask.visible = need != "" and not sleeping
	# O selinho só existe quando o Tiro pede algo (e mostra o ícone do pedido, o mesmo do CareAsk).
	(_care_button.find_child("CareBadge", true, false) as Control).visible = _ask.visible
	_ask_icon.texture = Database.item_icon("dog_food") if need == "hunger" else UiKit.ui_icon({"hygiene": "action_sponge", "happiness": "action_play", "energy": "action_sleep"}.get(need, "heart"))
	# O botão Cuidar mora na borda direita: os cuidados abrem em leque para cima e para a esquerda (190° a 90°).
	var center := _care_button.position + _care_button.size / 2.0
	var discs: Array[Control] = []
	for child: Node in _row.get_children():
		var unlocked := _disc_open(child as Control)
		(child as Control).visible = unlocked
		if not unlocked:
			continue
		discs.append(child as Control)
		if not _known_discs.has(child.name) and GameState.progress.stat("arrival_box") > 0:
			# O primeiro cálculo só registra os que já estavam lá; depois, cada disco novo ganha o "Novo!".
			# (Antes da caixinha tudo aparece pela regra "save sem caixinha": não conta como já visto.)
			if not _known_discs.is_empty() and str(child.name) not in _new_discs:
				_new_discs.append(str(child.name))
			_known_discs[child.name] = true
	_wheel_angles = fan_angles(discs.size())
	var angles := _wheel_angles
	for i in discs.size():
		var disc := discs[i]
		disc.position = center + Vector2(cos(deg_to_rad(angles[i])), -sin(deg_to_rad(angles[i]))) * WHEEL_RADIUS - disc.size / 2.0
		var asking: bool = {"FoodButton": "hunger", "Care_sponge": "hygiene", "Care_ball": "happiness", "SleepButton": "energy"}.get(str(disc.name), "") == need and need != ""
		var circle := disc.find_child("Circle", true, false) as PanelContainer
		var surface := UiKit.surface(Color(Palette.ALERT_SOFT, 0.92) if asking else Color(Palette.CARD, 0.82), 32, true)
		surface.border_color = Palette.CARD
		surface.set_border_width_all(2)
		circle.add_theme_stylebox_override("panel", surface)
		var dot := disc.get_node_or_null("AskDot") as Control
		if dot == null:
			# Tamanho fixo: o Label de UiKit.dot cresce com a fonte do tema.
			dot = Panel.new()
			dot.name = "AskDot"
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.size = Vector2(16, 16)
			dot.position = Vector2(WHEEL_CARD - 20.0, 4.0)
			dot.z_index = 2
			var dot_style := UiKit.surface(Palette.ALERT, 8)
			dot_style.border_color = Palette.CARD
			dot_style.set_border_width_all(2)
			dot.add_theme_stylebox_override("panel", dot_style)
			disc.add_child(dot)
		dot.visible = asking
		# Comida usa só o pedido vermelho, sem o brilho que o cobria.
		if disc == _food_button: continue
		var spark := disc.get_node_or_null("MomentSpark") as Control
		if spark == null:
			spark = UiKit.spark()
			spark.name = "MomentSpark"
			spark.position = Vector2(4, 4)
			disc.add_child(spark)
		var pillar: String = {"Care_sponge": "coat", "Care_ball": "smart"}.get(str(disc.name), "")
		spark.visible = (asking and GameState.need_pillar(need) == pillar and pillar != "")
	_row.queue_redraw()


func _draw_wheel() -> void:
	var center := _care_button.position + _care_button.size / 2.0
	_row.draw_rect(Rect2(Vector2.ZERO, size), Color(Palette.INK, 0.18 if Motion.reduced else 0.10))
	if not Motion.reduced:
		for i in 20:
			_row.draw_circle(center, 320.0 - i * 16.0, Color(Palette.INK, 0.008), true, -1, true)
	# Faixa de madeira lisa em volta do coração, com pontas arredondadas e tachinhas douradas entre os cartões.
	if _wheel_angles.is_empty():
		return
	var count := _wheel_angles.size()
	var from := deg_to_rad(-_wheel_angles[0])
	var to := deg_to_rad(-(_wheel_angles[count - 1] - (10.0 if count >= 5 else 16.0)))
	for layer: Array in [[WOOD_EDGE, BAND_WIDTH + 6.0], [WOOD_BAND, BAND_WIDTH - 2.0], [WOOD_LIGHT, BAND_WIDTH - 22.0], [WOOD_BAND, BAND_WIDTH - 30.0]]:
		_row.draw_arc(center, WHEEL_RADIUS, from, to, 96, layer[0], layer[1], true)
		for end: float in [from, to]:
			_row.draw_circle(center + Vector2(cos(end), sin(end)) * WHEEL_RADIUS, layer[1] / 2.0, layer[0], true, -1, true)
	var tacks: Array[float] = []
	for i in count - 1:
		tacks.append((_wheel_angles[i] + _wheel_angles[i + 1]) / 2.0)
	for angle: float in tacks:
		for edge: float in [-1.0, 1.0]:
			var at := center + Vector2(cos(deg_to_rad(angle)), -sin(deg_to_rad(angle))) * (WHEEL_RADIUS + edge * (BAND_WIDTH / 2.0 - 7.0))
			_row.draw_circle(at, 3.5, Palette.WOOD_GLOW, true, -1, true)


## O fundo PASS não deve impedir o carinho ou o balão, que são irmãos.
func _has_point(_point: Vector2) -> bool:
	return false
