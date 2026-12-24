class_name PetCareTray
extends Control
## Cuidados do Tiro: a fileira de botões que também são medidores (`CareRow`), o "Acordar", os gestos com o dedo e a
## comida. Gestos nunca alteram estado antes de validar o alvo.

const ChoiceWindow = preload("res://scripts/ui/care_choice_window.gd")
const SCRUB_STEP := 260.0
const SCRUB_TOTAL := 800.0
const THROW_SPEED := -180.0
const BRUSH_STEP := 200.0
const BRUSH_TOTAL := 600.0
## Topo da fileira contado do pé da tela (protótipo: y 602 em 780).
const ROW_ABOVE_BOTTOM := 178.0
## Cor da água de cada botão.
const COLORS := {"FoodButton": Color("ffc23d"), "Care_sponge": Color("7fd0cf"), "Care_ball": Color("ff9a55"), "SleepButton": Color("8aa5e6"), "BrushTile": Color("f5a3b6")}
## Recurso (progression.json → features) que mostra cada botão: o Ato 1 revela um cuidado por passo da história.
const FEATURES := {"FoodButton": "care_food", "Care_sponge": "care_bath", "Care_ball": "care_play", "SleepButton": "care_sleep"}
## Necessidade que cada botão mede (a escovinha mede o tempo desde a última escovada).
const NEEDS := {"FoodButton": "hunger", "Care_sponge": "hygiene", "Care_ball": "happiness", "SleepButton": "energy"}
const ASK_ROW := [0.3, 1.35, 0.5, 1.0]
var pet_screen: Control
var gesture := DragGhost.new()
var anim: HomeAnim
var _row: Control
var _wake: Button
var _food_button: CareTile
var _menu: FoodPicker
var _lift_target := 0.0
var _choice: ChoiceWindow
var _choice_id := ""
var _sleep: CareTile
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
var _pointer: Polygon2D
var _pointed_item := ""
var _ghost: TextureRect
var _known: Dictionary = {}
var _asking := ""
var _asleep := false
var _row_ready := false


func _ready() -> void:
	name = "CareTray"
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	anim = HomeAnim.new()
	add_child(anim)
	_row = Control.new()
	_row.name = "CareRow"
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_food_button = _make_tile("FoodButton", "nova_ic_food", false)
	_food_button.pressed.connect(open_food_menu)
	_items["food"] = _food_button
	for entry: Array in [["sponge", "Care_sponge", "nova_ic_bath"], ["ball", "Care_ball", "nova_ic_play"]]:
		var item := _make_tile(str(entry[1]), str(entry[2]), false)
		item.pressed.connect(choose_care.bind(str(entry[0])))
		_items[entry[0]] = item
	_sleep = _make_tile("SleepButton", "nova_ic_sleep", false)
	_sleep.pressed.connect(toggle_sleep)
	_items["sleep"] = _sleep
	for id: String in ["food", "sleep", "sponge", "ball"]:
		(_items[id] as Control).gui_input.connect(_on_item_input.bind(id))
	_build_wake()
	_menu = FoodPicker.new()
	_menu.name = "FoodMenu"
	pet_screen.add_child(_menu)
	_menu.layout_requested.connect(func() -> void: _place_menu.call_deferred())
	_choice = ChoiceWindow.new()
	_choice.name = "CareChoice"
	pet_screen.add_child(_choice)
	_choice.layout_requested.connect(func() -> void: _place_menu.call_deferred())
	resized.connect(func() -> void:
		_refresh_row()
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


func _make_tile(tile_name: String, art: String, pixel: bool) -> CareTile:
	var tile := CareTile.make(anim, COLORS[tile_name], HomeUi.tex(art) if art != "" else UiKit.ui_icon("action_brush"), pixel)
	tile.name = tile_name
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	_row.add_child(tile)
	return tile


## O botão "Acordar" (só dormindo): sobe de baixo quando os cuidados caem.
func _build_wake() -> void:
	_wake = Button.new()
	_wake.name = "WakeButton"
	_wake.focus_mode = Control.FOCUS_NONE
	_wake.custom_minimum_size = Vector2(150, 56)
	_wake.size = _wake.custom_minimum_size
	_wake.pivot_offset = _wake.size / 2.0
	for style: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		_wake.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	var art := UiKit.icon(load("res://assets/sprites/ui/home/mission_claim.png"), 56)
	art.name = "Art"
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.size = Vector2(150, 56)
	_wake.add_child(art)
	var sun := TextureRect.new()
	sun.texture = load("res://assets/sprites/ui/icons/action_wake.png")
	sun.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sun.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sun.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sun.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sun.position = Vector2(16, 9)
	sun.size = Vector2(36, 36)
	_wake.add_child(sun)
	HomeUi.text(_wake, "Acordar", Rect2(52, 0, 92, 52), 20, Color.WHITE, Color("2f6a08"), 4, "WakeText")
	Motion.press(_wake)
	_wake.pressed.connect(wake_up)
	_wake.hide()
	add_child(_wake)


func wake_up() -> void:
	if GameState.dog.sleeping and not GameState.walking():
		GameState.set_sleeping(false)


func toggle_sleep() -> void:
	if not GameState.walking() and _disc_open(_sleep):
		GameState.set_sleeping(not GameState.dog.sleeping)


## Seta junto do botão, sem capturar toque; acompanha o controle em qualquer resolução.
func point_at(id: String) -> void:
	clear_pointer()
	if id == "feed":
		if not _menu.visible:
			open_food_menu()
		return
	var tile: Control = pet_screen.find_child("WishBubble", true, false) if id == "wish" else _items.get(id)
	if id != "wish": _refresh_row()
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
		var tile := _make_tile("BrushTile", "", true)
		tile.gui_input.connect(_on_item_input.bind("brush"))
		tile.pressed.connect(func() -> void: Events.toast_requested.emit("Passe a escova nas costas dele"))
		_items["brush"] = tile
		_row.move_child(tile, (_items.sponge as Control).get_index() + 1)
	elif not owned and _items.has("brush"):
		var old := _items.brush as Control
		_row.remove_child(old)
		old.queue_free()
		_items.erase("brush")
		_known.erase("BrushTile")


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
	_sync_brush()
	_refresh_row()
	var ids := food_ids()
	# Não libera o controle que ainda recebe o gesto; só atualiza as quantidades.
	if (not _foods_ready or ids != _food_ids or _food_phase != _phase_key()) and _pressed == "":
		_food_phase = _phase_key()
		_foods_ready = true
		for id in _food_ids: _items.erase(id)
		_food_ids = ids
		_fill_foods(ids)
		_place_menu.call_deferred()
	for id: String in _food_ids:
		var item: Control = _items.get(id)
		if item == null: continue
		item.modulate.a = 0.45 if GameState.dog.sleeping else 1.0
		(item.find_child("Caption", true, false) as Label).text = Database.item_name(id)
		(item.find_child("Quantity", true, false) as Label).text = "×%d" % GameState.inventory.count(id)
		var badge := item.get_node_or_null("Badge") as Control
		if badge: badge.visible = GameState.wish_wants_item(id)
	_refresh_seals()
	_sync_night()
	if GameState.dog.sleeping or GameState.walking(): close_food_menu()
	_place_menu.call_deferred()


## Tigela guardada no canto esquerdo da Comida e sol/lua (com o ✓) no canto direito.
func _refresh_seals() -> void:
	var host := _food_button.badge_host()
	var lid := host.get_node_or_null("StoredLid") as TextureRect
	if lid == null:
		lid = UiKit.icon(load("res://assets/sprites/ui/home/bowl_stored.png"), 28)  # a tigela coberta com o paninho
		lid.name = "StoredLid"
		lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lid.position = Vector2(-7, -8)
		lid.size = Vector2(28, 28)
		host.add_child(lid)
	lid.visible = not GameState.stored_meal().is_empty()
	var seal := host.get_node_or_null("MealDay") as Button
	if seal == null:
		seal = MealUi.day_button()
		host.add_child(seal)
		MealUi.place_day(seal, Vector2(CareTile.SIZE.x - 6.5, 6.5))
	MealUi.sync_day(seal)


## Refeições e petiscos (carinho, não refeição) ficam em abas do `FoodPicker`; dentro de cada grupo vale a ordem do catálogo.
func _fill_foods(ids: Array[String]) -> void:
	var meals: Array[Control] = []
	var snacks: Array[Control] = []
	for id: String in ids:
		var item := _food_item(id)
		if GameState.is_meal_item(id): meals.append(item)
		else: snacks.append(item)
	var help: Control = SheetBuilder.food_help() if ids.is_empty() else null
	_menu.set_cards(meals, snacks, help)


## Cartão da comida (arte e selos em `FoodPicker.card`): o ícone é a pega de arrasto até a cabeça; tocar dá a comida.
func _food_item(id: String) -> Control:
	var item := FoodPicker.card(id)
	item.name = "Care_" + id
	item.gui_input.connect(_on_item_input.bind(id))
	_items[id] = item
	return item


func open_food_menu() -> void:
	if GameState.walking() or GameState.dog.sleeping:
		Events.toast_requested.emit(GameState.away_text() if GameState.walking() else "Shh... ele está dormindo.")
		return
	if _menu.visible:
		close_food_menu()
		return
	close_food_menu()
	refresh()
	_menu.show()
	_menu.scroll.scroll_horizontal = 0
	_row_away(true)  # a faixa de comidas ocupa o lugar dos botões
	_place_menu()
	Motion.pop_in(_menu)
	pet_screen.call("food_changed")


func close_food_menu() -> void:
	if _menu.visible or _lift_target > 0.0:
		_lift_target = 0.0
		pet_screen.call("set_lift", 0.0)
	var was := _menu.visible
	_menu.hide()
	if was:
		_row_away(false)
		pet_screen.call("food_changed")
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
	if _menu.visible:
		# Duas fileiras sempre: o quarto e o Tiro sobem o bastante para a cabeça ficar acima da faixa (folga de 8 px).
		var current: float = pet_screen.get("lift")
		var rest_end := top - 8.0 + current
		var strip_top := bottom + 4.0 - _menu.height_for(2)
		var target := maxf(0.0, rest_end + 8.0 - strip_top)
		if not is_equal_approx(target, _lift_target):
			_lift_target = target
			pet_screen.call("set_lift", target)
			_place_menu.call_deferred()  # o layout pode ter mudado (resolução, abas): confere de novo
	_menu.place(pet_screen, top, bottom + 4.0, pet_screen.size.x - 8.0)
	_choice.place(pet_screen, top, _row.position.y - 8.0, pet_screen.size.x - 8.0)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or (not _menu.visible and not _choice.visible) or _pressed != "": return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var window: Control = _menu if _menu.visible else _choice
		if not window.get_global_rect().has_point(event.global_position):
			# Tocar num botão da fileira fecha a janelinha e já vale o toque.
			var on_tile := _choice.visible and _row.get_children().any(func(tile: Node) -> bool: return (tile as Control).visible and (tile as Control).get_global_rect().has_point(event.global_position))
			close_food_menu()
			if not on_tile: get_viewport().set_input_as_handled()


func item_center(id: String) -> Vector2:
	var item: Control = _items.get(id)
	return item.global_position + Vector2(item.size.x / 2.0, 38) if item and Database.items.has(id) else (item.global_position + item.size / 2.0 if item else Vector2.ZERO)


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
	if _items.get(id) is CareTile: (_items[id] as CareTile).set_down(true)
	var food: Dictionary = Database.items.get(id, {}).get("growth", {})
	if not food.is_empty() and GameState.growth.phase not in food.get("phases", []):
		get_tree().create_timer(0.65).timeout.connect(func() -> void:
			if _pressed == id and not _dragging and not _scrolling:
				Events.toast_requested.emit("Ele prefere outra coisa agora"))


func move_item(point: Vector2) -> void:
	if _pressed == "" or GameState.dog.sleeping or GameState.walking(): return
	if _pressed in ["food", "sleep"]:  # esses só se tocam
		gesture.move(point)
		return
	var crossed := gesture.move(point)
	if not _dragging and crossed and Database.items.has(_pressed) and absf(point.x - gesture.start.x) > absf(point.y - gesture.start.y):  # horizontal rola o carrossel; o resto arrasta a comida
		_scrolling = true
	if _scrolling:
		_menu.scroll_by(-(point.x - gesture.previous.x))
		return
	if not _dragging:
		if not crossed: return
		_dragging = true
		_begin_ghost(_pressed)
		if Database.items.has(_pressed): _menu.modulate.a = 0.3
	_follow_ghost()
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
			_drop_ghost()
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
			_drop_ghost()


## O desenho que acompanha o dedo (o mesmo lugar do `DragGhost`: um pouco acima dele).
func _begin_ghost(id: String) -> void:
	_drop_ghost()
	var texture: Texture2D
	var side := 60.0
	match id:
		"sponge":
			texture = load("res://assets/sprites/ui/icons/action_sponge.png")
			side = 70.0
		"ball":
			texture = load("res://assets/sprites/ui/yard/ball/ball_tennis.png")
			side = 44.0
		"brush":
			texture = load("res://assets/sprites/ui/icons/action_brush.png")
		_:
			texture = Database.item_icon(id)
			side = 56.0
	_ghost = TextureRect.new()
	_ghost.name = "Ghost"
	_ghost.texture = texture
	_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if texture != null and texture.get_width() <= 32 else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.size = Vector2.ONE * side
	_ghost.z_index = 9
	pet_screen.add_child(_ghost)


func _follow_ghost() -> void:
	if is_instance_valid(_ghost):
		_ghost.global_position = gesture.target() - _ghost.size / 2.0


func _drop_ghost() -> void:
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null


## Soltou no lugar errado: o desenho volta para o botão.
func _return_ghost(id: String) -> void:
	if not is_instance_valid(_ghost) or not _items.has(id) or not (_items[id] is CareTile):
		_drop_ghost()
		return
	var back := _ghost
	_ghost = null
	var home: Vector2 = (_items[id] as CareTile).center() - back.size / 2.0
	back.pivot_offset = back.size / 2.0
	var start := back.global_position
	anim.run(back, 260, func(p: float) -> void:
		if is_instance_valid(back):
			back.global_position = start.lerp(home, p)
			back.scale = Vector2.ONE * (1.0 - 0.5 * p)
			back.modulate.a = 1.0 - p, HomeAnim.EASE_IN, 0.0, func() -> void:
				if is_instance_valid(back): back.queue_free())


func release_item(point: Vector2) -> void:
	if _pressed == "": return
	var id := _pressed
	# Marca como consumido antes da ação: state_changed pode reconstruir a faixa.
	var dragged := _dragging
	var acted := _acted
	var scrolling := _scrolling
	if scrolling: _menu.snap()
	_pressed = ""
	_dragging = false
	if _items.get(id) is CareTile: (_items[id] as CareTile).set_down(false)
	var landed := false
	if not acted and not scrolling:
		if not dragged:
			var tile := _items.get(id) as CareTile
			if tile == null or Rect2(tile.global_position, tile.size).grow(6.0).has_point(point):
				if id == "brush" and care_options(id).size() <= 1: Events.toast_requested.emit("Passe a escova nas costas dele")
				elif id == "food": open_food_menu()
				elif id == "sleep": toggle_sleep()
				else: choose_care(id)
		elif id == "ball":
			if gesture.release_velocity().y < THROW_SPEED and point.y < gesture.start.y - DragGhost.SLOP:
				landed = true
				_act(id)
		elif id not in ["sponge", "brush"]:
			var head: Rect2 = pet_screen.call("head_rect")
			var drop := point - Vector2(0, DragGhost.LIFT)
			if head.has_point(drop):
				landed = true
				_act(id)
	if acted or landed: _drop_ghost()
	else: _return_ghost(id)
	gesture.finish()
	if id == "brush": pet_screen.call("brush_cleanup")
	_menu.modulate.a = 1.0
	refresh()


func cancel() -> void:
	clear_pointer()
	if _items.get(_pressed) is CareTile: (_items[_pressed] as CareTile).set_down(false)
	_pressed = ""
	_dragging = false
	gesture.finish()
	_drop_ghost()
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


## ---------- a fileira ----------

## O botão já foi revelado pela história? (a Escova entra sozinha com a escovinha.)
func _disc_open(disc: Control) -> bool:
	var feature: String = FEATURES.get(str(disc.name), "")
	return feature == "" or GameState.progress.feature_unlocked(feature)


## Quem aparece: os liberados; durante o passeio pela casa (nada liberado ainda), a Comida apresenta o lugar.
func _tile_shown(tile: CareTile) -> bool:
	if _disc_open(tile): return true
	return tile == _food_button and not _disc_open(_food_button) and GameState.home_tour_shows_care()


func _level_of(tile: CareTile) -> float:
	var now := GameState.now()
	var need: String = NEEDS.get(str(tile.name), "")
	if need != "":
		return GameState.dog.get_need(need, now)
	# Escovar: cheio hoje, esvaziando nos dias sem escovar.
	var days := 999
	var today := Time.get_date_string_from_unix_time(GameState.call("_local_time"))
	for day: String in GameState.growth.brush_days:
		days = mini(days, int((Time.get_unix_time_from_datetime_string(today) - Time.get_unix_time_from_datetime_string(day)) / 86400.0))
	return 100.0 if days <= 0 else (35.0 if days == 1 else 8.0)


func _row_top() -> float:
	return size.y - ROW_ABOVE_BOTTOM - PetBackdrop.tab_extra(size.x)


func _refresh_row() -> void:
	if _row == null or size.x <= 0.0: return
	_row.position = Vector2(0, _row_top())
	_row.size = Vector2(size.x, CareTile.SIZE.y)
	var shown: Array[CareTile] = []
	for child: Node in _row.get_children():
		var tile := child as CareTile
		if tile == null: continue
		var visible_now := _tile_shown(tile)
		tile.visible = visible_now
		if visible_now: shown.append(tile)
	var count := shown.size()
	var gap := 6.0 if count > 4 else (18.0 if count > 3 else 26.0)
	var total := count * CareTile.SIZE.x + maxf(count - 1, 0) * gap
	for i in count:
		var tile := shown[i]
		var x := floorf((size.x - total) / 2.0) + i * (CareTile.SIZE.x + gap)
		var fresh := not _known.has(tile.name)
		if fresh:
			anim.stop([tile.get_instance_id(), ^"position:x"])
			tile.position = Vector2(x, 0)
			# O primeiro cálculo só registra os que já estavam lá; depois, cada botão novo entra pulando.
			if _row_ready and GameState.progress.stat("arrival_box") > 0:
				tile.pop_show()
			_known[tile.name] = true
		elif not is_equal_approx(tile.position.x, x):
			anim.to(tile, ^"position:x", x, 450, ASK_ROW)
		tile.set_level(_level_of(tile))
		tile.set_hot(str(tile.name) == _asking and not GameState.dog.sleeping)
	# Antes da caixinha tudo aparece pela regra "save sem caixinha": não conta como já visto.
	if GameState.progress.stat("arrival_box") > 0 or count > 0:
		_row_ready = true


## Só o botão do pedido atual pulsa ("" = nenhum).
func set_asking(tile_name: String) -> void:
	_asking = tile_name
	for child: Node in _row.get_children():
		var tile := child as CareTile
		if tile != null: tile.set_hot(str(tile.name) == _asking and not GameState.dog.sleeping)


## A faixa de comidas abre: os botões saem de cena.
func _row_away(away: bool) -> void:
	for child: Node in _row.get_children():
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE if away else Control.MOUSE_FILTER_STOP
	anim.to(_row, ^"position:y", _row_top() + (70.0 if away else 0.0), 300)
	anim.to(_row, ^"modulate:a", 0.0 if away else 1.0, 200)
	_row.visible = true
	if away:
		get_tree().create_timer(0.0 if Motion.reduced else 0.3).timeout.connect(func() -> void:
			if is_instance_valid(_row) and _menu.visible: _row.visible = false)
		if Motion.reduced: _row.visible = false


## Dormindo: os botões caem um a um e o "Acordar" sobe; de manhã, o contrário. Fora da tela vai direto ao fim.
func _sync_night() -> void:
	var sleeping := GameState.dog.sleeping
	if sleeping == _asleep or not _row_ready:
		return
	_asleep = sleeping
	var instant := not is_visible_in_tree()
	var tiles: Array[CareTile] = []
	for child: Node in _row.get_children():
		var tile := child as CareTile
		if tile == null: continue
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE if sleeping else Control.MOUSE_FILTER_STOP
		if tile.visible: tiles.append(tile)
	var rest := size.y - 172.0 - PetBackdrop.tab_extra(size.x)
	_wake.position.x = (size.x - _wake.size.x) / 2.0
	anim.stop([_wake.get_instance_id(), ^"position:y"])
	if sleeping:
		_wake.show()
		_wake.position.y = rest if instant else rest + 230.0
		for i in tiles.size():
			if instant: tiles[i].set_fallen()
			else: tiles[i].fall(i * 40.0)
		if not instant:
			anim.to(_wake, ^"position:y", rest, 500, [0.3, 1.3, 0.5, 1.0], 700.0)
		return
	for i in tiles.size():
		if instant: tiles[i].settle()
		else: tiles[i].rise(300.0 + i * 70.0)
	if instant or Motion.reduced:
		_wake.hide()
		return
	anim.to(_wake, ^"position:y", rest + 230.0, 300, HomeAnim.EASE_IN)
	get_tree().create_timer(0.3).timeout.connect(func() -> void:
		if is_instance_valid(_wake) and not GameState.dog.sleeping: _wake.hide())


## O fundo PASS não deve impedir o carinho ou o balão, que são irmãos.
func _has_point(_point: Vector2) -> bool:
	return false
