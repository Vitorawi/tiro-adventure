class_name PetCareTray
extends Control
## Cuidados do Tiro: a fileira de botões que também são medidores (`CareRow`), o "Acordar", os gestos com o dedo e a
## comida. Gestos nunca alteram estado antes de validar o alvo.

const BATH_PLAIN := "bath"  ## o banho simples na roda do banho (não é um item)
const ChoiceWindow = preload("res://scripts/ui/care_choice_window.gd")
const SCRUB_STEP := 260.0
const SCRUB_TOTAL := 800.0
const THROW_SPEED := -180.0
const BRUSH_STEP := 200.0
const BRUSH_TOTAL := 600.0
## Escovar sozinho (toque): três passadas nas costas.
const BRUSH_AUTO_MS := 900.0
## Quanto a mãozinha do "Ir" e a do carinho ficam, se ninguém tocar.
const POINT_SECONDS := 5.0
const PAT_SECONDS := 3.0
## Voo do prato até a boca (o mesmo do protótipo).
const FLY_CURVE := [0.45, 0.05, 0.55, 0.95]
const FLY_SIZE := 92.0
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
var _menu: FoodWheel
var _flying := false
var _storing := false
var _brushing := false
var _warm_queue: Array[String] = []
var _warmed := ""
var _fly_ghost: TextureRect
var _choice: ChoiceWindow
var _choice_id := ""
var _sleep: CareTile
var _items: Dictionary = {}
var _pressed := ""
var _dragging := false
var _distance := 0.0
var _bubbles_at := 0.0
var _acted := false
var _hand: GuideHand
var _hand_turn := 0
var _pointed_item := ""
var _ghost: TextureRect
var _known: Dictionary = {}
var _asking := ""
var _guided := ""  # o botão da lição que está falando
var _asleep := false
var _night_seen := false  # a primeira olhada (jogo abrindo com ele dormindo) vai direto ao fim
var _wake_pulse: Tween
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
	_menu = FoodWheel.new()
	_menu.given.connect(_on_given)
	_menu.bowled.connect(_on_bowled)
	_menu.closed.connect(_on_food_closed)
	_menu.opened.connect(_offer)
	_menu.moved.connect(_offer)
	_menu.visibility_changed.connect(func() -> void:
		if not _menu.visible: _notify_pet.call_deferred())
	_mount_menu.call_deferred()
	_choice = ChoiceWindow.new()
	_choice.name = "CareChoice"
	pet_screen.add_child(_choice)
	_choice.close_requested.connect(close_food_menu)
	_choice.layout_requested.connect(func() -> void: _place_choice.call_deferred())
	resized.connect(func() -> void:
		_refresh_row()
		_place_choice.call_deferred())
	Events.state_changed.connect(refresh)
	Events.care_requested.connect(point_at)
	Events.dog_action.connect(func(action: StringName) -> void:
		if (action == &"bathe" and _pointed_item == "sponge") or (action == &"play" and _pointed_item == "ball"):
			clear_pointer())
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree(): cancel())
	Events.sheet_requested.connect(func(_title: String, _content: Control) -> void: cancel())
	refresh()


## Esquenta os desenhos da roda aos poucos (um prato por quadro), só com a aba do Tiro à vista.
func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not _warm_queue.is_empty():
		StationWood.food_texture(_warm_queue.pop_back())
		return
	set_process(false)
	if wheel_open() or not _menu.is_inside_tree():
		return
	var list := Pantry.entries()
	_sync_marks()
	_menu.setup(list, Pantry.best(list))
	_menu.warm()


func _notification(what: int) -> void:
	# A roda que nunca chegou a entrar na árvore não fica órfã.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_menu) and not _menu.is_inside_tree():
		_menu.free()


## A casca do jogo (quando há); nos testes isolados a roda mora na própria tela do Tiro.
func _shell() -> Control:
	var node: Node = pet_screen.get_parent()
	while node != null:
		if node is Control and node.has_method("set_row2_blocker"):
			return node as Control
		node = node.get_parent()
	return null


## Na casca, logo antes da folha: recebe o toque antes do topo e das abas e fica abaixo das folhas e do guia.
func _mount_menu() -> void:
	if not is_instance_valid(_menu) or _menu.is_inside_tree():
		return
	var shell := _shell()
	if shell != null and shell.has_node("Sheet"):
		shell.add_child(_menu)
		shell.move_child(_menu, shell.get_node("Sheet").get_index())
	else:
		pet_screen.add_child(_menu)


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


## "Ir" para um cuidado ou para o desejo: o botão pulsa e a mãozinha aponta até o primeiro toque (ou `POINT_SECONDS`).
func point_at(id: String) -> void:
	clear_pointer()
	if id == "feed":
		if not food_open():
			open_food_menu()
		return
	if id == "wish" and pet_screen.has_method("asking_tile"):
		# Sem desejo agora, mas com um cuidado pedindo: a mãozinha mostra esse cuidado (o Ir nunca fica mudo).
		id = str({"FoodButton": "food", "Care_sponge": "sponge", "Care_ball": "ball", "SleepButton": "sleep"}.get(pet_screen.call("asking_tile"), "wish"))
	var target: Control = pet_screen.find_child("WishBubble", true, false) if id == "wish" else _items.get(id)
	if id != "wish": _refresh_row()
	if target == null or (id != "wish" and not target.is_visible_in_tree()): return
	close_food_menu()
	_pointed_item = id
	_sync_hot()
	if _lesson_on(): return
	if id == "ball" and _play_menu_ready():
		# O Ir de brincar já chega com o menu aberto (o caminho do quintal ou a janelinha); só a bolinha = a mãozinha.
		choose_care("ball")
		return
	# O balão do desejo pode estar esperando a fala dele acabar: a mãozinha aparece junto com o balão.
	_show_hand(POINT_SECONDS if target.is_visible_in_tree() else POINT_SECONDS * 2.0).tap(func() -> Vector2:
		return target.get_global_rect().get_center() if is_instance_valid(target) and target.is_visible_in_tree() else Vector2.INF)


## Há mais de uma brincadeira para escolher agora? (dormindo ou passeando, nada abre)
func _play_menu_ready() -> bool:
	return not GameState.dog.sleeping and not GameState.walking() and (GameState.yard_open("ball") or GameState.hide_unlocked())


## A mãozinha mostra o carinho na cabeça dele.
func show_pat() -> void:
	clear_pointer()
	if _lesson_on(): return
	_show_hand(PAT_SECONDS).pat(func() -> Vector2: return (pet_screen.call("head_rect") as Rect2).get_center())


## Uma lição está na tela? Só a mãozinha dela aparece (nunca duas).
func _lesson_on() -> bool:
	var shell := _shell()
	var guide := shell.find_child("WeekTutorial", true, false) as Control if shell != null else null
	return guide != null and guide.visible


## A mãozinha desta tela, por `seconds`.
func _show_hand(seconds: float) -> GuideHand:
	if _hand == null:
		_hand = GuideHand.new()
		_hand.name = "CareHand"
		_hand.z_index = Motion.WORLD_FX_Z
		_hand.z_as_relative = false
		pet_screen.add_child(_hand)
	_hand_turn += 1
	get_tree().create_timer(seconds).timeout.connect(_hand_over.bind(_hand_turn))
	return _hand


func _hand_over(turn: int) -> void:
	if turn == _hand_turn: clear_pointer()


func clear_pointer() -> void:
	_hand_turn += 1
	if _hand != null: _hand.rest()
	if _pointed_item != "":
		_pointed_item = ""
		_sync_hot()


func food_ids() -> Array[String]:
	return Pantry.owned()


## O Escovar só existe com a escovinha: o quinto cuidado entra entre o Banho e o Brincar.
func _sync_brush() -> void:
	var owned := GameState.brush_owned()
	if owned and not _items.has("brush"):
		var tile := _make_tile("BrushTile", "", true)
		tile.gui_input.connect(_on_item_input.bind("brush"))
		tile.pressed.connect(auto_brush)
		_items["brush"] = tile
		_row.move_child(tile, (_items.sponge as Control).get_index() + 1)
	elif not owned and _items.has("brush"):
		var old := _items.brush as Control
		_row.remove_child(old)
		old.queue_free()
		_items.erase("brush")
		_known.erase("BrushTile")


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
	_sync_night()
	if GameState.dog.sleeping or GameState.walking():
		close_food_menu()
	elif wheel_open():
		_sync_wheel()
	else:
		var owned := Pantry.owned()
		var signature := ",".join(owned)
		if signature != _warmed:
			_warmed = signature
			_warm_queue = owned
			set_process(true)
	_place_choice.call_deferred()


# --- Roda de comidas ------------------------------------------------------------------------------

func food_open() -> bool:
	return wheel_open() and _menu.mode == "food"


## A roda está aberta, com as comidas ou com os xampus do banho.
func wheel_open() -> bool:
	return is_instance_valid(_menu) and _menu.is_open


func open_food_menu() -> void:
	if GameState.dog.sleeping or _flying:
		return
	if GameState.walking():
		Events.toast_requested.emit(GameState.away_text())
		return
	if food_open():
		close_food_menu()
		return
	var list := Pantry.entries()
	_open_wheel(list, Pantry.best(list), "food")


## A roda do banho: a mesma da comida, com o banho simples e os xampus que a pessoa tem.
func open_bath_menu() -> void:
	if _flying:
		return
	var list := bath_entries()
	_open_wheel(list, 1 if _shampoo_asked() else 0, "bath")


func _open_wheel(list: Array[Dictionary], best: int, mode: String) -> void:
	close_food_menu()
	_mount_menu()
	if not _menu.is_inside_tree():
		return
	_sync_marks()
	_menu.setup(list, best, mode)
	_menu.open()
	if mode == "food" and is_instance_valid(PetAnimator.home):
		PetAnimator.home.warm(PetAnimator.FEEDING)  # a refeição carrega enquanto a pessoa escolhe o prato
	_row_away(true)  # a roda ocupa o lugar dos botões
	pet_screen.call("set_lift", _menu.lift)
	_notify_pet()
	var shell := _shell()
	if shell != null:
		shell.call("set_row2_blocker", "food_wheel", true)
		shell.call("set_food_wheel", true, _menu.all_cards().size())
	_offer()


func close_food_menu() -> void:
	if wheel_open():
		_menu.close(not is_visible_in_tree())
	_choice.hide()
	_choice.name = "CareChoice"
	_choice_id = ""


## Atualiza a roda aberta sem recomeçar (o prato da frente continua).
func _sync_wheel() -> void:
	var bath := _menu.mode == "bath"
	var list := bath_entries() if bath else Pantry.entries()
	if bath and list.size() < 2:
		close_food_menu()  # o xampu acabou: não há mais o que escolher
		return
	_sync_marks()
	var before := _menu.lift
	_menu.setup(list, 0 if bath else Pantry.best(list), _menu.mode)
	if not is_equal_approx(before, _menu.lift):
		pet_screen.call("set_lift", _menu.lift)
	var shell := _shell()
	if shell != null:
		shell.call("set_food_wheel", true, _menu.all_cards().size())


## Patas e topo da cabeça do Tiro, na tela (zero = as contas padrão da roda).
func _sync_marks() -> void:
	var top := pet_screen.global_position.y - (_menu.global_position.y if _menu.is_inside_tree() else 0.0)
	_menu.paws = top + float(pet_screen.call("paws_y")) if pet_screen.has_method("paws_y") else 0.0
	_menu.head = top + float(pet_screen.call("head_top")) if pet_screen.has_method("head_top") else 0.0


func _on_food_closed() -> void:
	pet_screen.call("set_lift", 0.0)
	_row_away(false)
	_menu.bowl = Rect2()
	var feeder := _feeder()
	if feeder != null:
		feeder.call("stop_offer")
	var shell := _shell()
	if shell != null:
		shell.call("set_row2_blocker", "food_wheel", false)
		shell.call("set_food_wheel", false)
	_notify_pet()


func _notify_pet() -> void:
	if is_instance_valid(pet_screen):
		pet_screen.call("food_changed")


## O comedouro do quarto (quando ele existe e está à vista).
func _feeder() -> Control:
	var feeder: Variant = pet_screen.get("feeder")
	if feeder is Control and is_instance_valid(feeder) and (feeder as Control).is_visible_in_tree():
		return feeder as Control
	return null


## Diz à roda onde fica o comedouro (já com o quarto levantado) e pede que ele se ofereça para o prato da frente.
func _offer() -> void:
	if not food_open() or _storing:
		return
	var feeder := _feeder()
	if feeder == null:
		_menu.bowl = Rect2()
		return
	if _menu.front_item() != "":
		feeder.call("offer", _menu.front_item())
	else:
		feeder.call("stop_offer")
	# Tigelas e plaquinha "Guardar", onde vão parar depois que o quarto subir.
	var rect: Rect2 = feeder.call("bowl_rect") if feeder.has_method("bowl_rect") else feeder.get_global_rect()
	rect.position.y -= _menu.lift - float(pet_screen.get("lift"))
	_menu.bowl = rect


func _on_bowled(item: String, from: Vector2) -> void:
	if _storing or _flying:
		return
	var feeder := _feeder()
	var error := GameState.store_meal_error(item)
	if error == "" and feeder != null:
		_storing = true
		feeder.call("store", item, from)
		get_tree().create_timer(0.0 if Motion.reduced else 0.7).timeout.connect(func() -> void:
			_storing = false
			if food_open(): _menu.close())
	elif error != "" and GameState.is_meal_item(item) and GameState.meal_current_done() and error.begins_with("A tigela"):
		if feeder != null:
			feeder.call("refuse")
		Events.toast_requested.emit(error)
	else:  # com fome agora, petisco, ração ou antes da aula: vale como dar
		_menu.close()
		_on_given(item, from)


## A roda já fechou: o prato voa até a boca e só então ele come.
func _on_given(item: String, from: Vector2) -> void:
	if _flying:
		return
	var bath := _menu.mode == "bath"
	var act := _act.bind("sponge", "" if item == BATH_PLAIN else item) if bath else _act.bind(item)
	if Motion.reduced or not is_visible_in_tree() or item == BATH_PLAIN:
		act.call()
		return
	_flying = true
	pet_screen.call("_sync_ask")  # o balão não pede comida com o prato já a caminho
	var texture: Texture2D = BagModel.picture(item) if bath else StationWood.food_texture(item)
	if texture == null:
		texture = Database.item_icon(item)
	var ghost := _ghost_node(texture, FLY_SIZE)
	ghost.name = "FoodFly"
	ghost.pivot_offset = ghost.size / 2.0
	_fly_ghost = ghost
	var head: Rect2 = pet_screen.call("head_rect")
	# A boca com o quarto já de volta ao lugar.
	var mouth := Vector2(head.get_center().x, head.position.y + head.size.y * 0.75 + float(pet_screen.get("lift")))
	var delta := mouth - from
	var half := ghost.size / 2.0
	var near := absf(delta.y) < FLY_SIZE
	ghost.global_position = from - half
	ghost.scale = Vector2.ONE * 0.4
	anim.run(&"fly", 200.0 if near else 560.0, func(p: float) -> void:
		if not is_instance_valid(ghost): return
		var mid := Vector2(delta.x * 0.4, minf(delta.y * 0.4, 0.0) - 46.0)
		ghost.global_position = from - half + (HomeAnim.keys([0.0, 0.45, 1.0], [Vector2.ZERO, mid, delta], p) as Vector2)
		ghost.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.45, 1.0], [0.4, 1.25, 0.55], p)), FLY_CURVE, 0.0, func() -> void:
			_stop_flight()
			act.call())


func _stop_flight() -> void:
	_flying = false
	anim.stop(&"fly")
	if is_instance_valid(_fly_ghost):
		_fly_ghost.queue_free()
	_fly_ghost = null


## Toque na escova: ela passa três vezes nas costas e a escovada vale.
func auto_brush() -> void:
	if _brushing or GameState.dog.sleeping:
		return
	close_food_menu()
	if GameState.walking() or GameState.brush_error() != "" or Motion.reduced:
		_act("brush")
		return
	_brushing = true
	_begin_ghost("brush")
	var back: Rect2 = pet_screen.call("back_rect")
	var passes := [0]
	var sweep := func(p: float) -> void:
		if not is_instance_valid(_ghost): return
		var phase := minf(p * 3.0, 2.999)
		var side := int(phase)
		var t := phase - side
		var x := back.position.x + back.size.x * (t if side % 2 == 0 else 1.0 - t)
		var at := Vector2(x, back.get_center().y + sin(t * PI) * 12.0)
		_ghost.global_position = at - _ghost.size / 2.0
		pet_screen.call("brush_stroke")
		if side > int(passes[0]):
			passes[0] = side
			pet_screen.call("brush_knot_off", at)
	var brushed := func() -> void:
		_stop_brush()
		_act("brush")
	anim.run(&"brush", BRUSH_AUTO_MS, sweep, HomeAnim.LINEAR, 0.0, brushed)


func _stop_brush() -> void:
	if not _brushing:
		return
	_brushing = false
	anim.stop(&"brush")
	_drop_ghost()
	pet_screen.call("brush_cleanup")


func _place_choice() -> void:
	var top := (pet_screen.call("head_rect") as Rect2).end.y - pet_screen.global_position.y + 8.0
	_choice.place(pet_screen, top, _row.position.y - 8.0, pet_screen.size.x - 8.0)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _hand != null and _hand.kind != "": clear_pointer()
	if not is_visible_in_tree() or not _choice.visible or _pressed != "": return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _choice.get_global_rect().has_point(event.global_position):
			# Tocar num botão da fileira fecha a janelinha e já vale o toque.
			var on_tile := _row.get_children().any(func(tile: Node) -> bool: return (tile as Control).visible and (tile as Control).get_global_rect().has_point(event.global_position))
			close_food_menu()
			if not on_tile: get_viewport().set_input_as_handled()


## Nas comidas o nó é o prato da roda (girando até ele); nos cuidados, o botão da fileira.
func item_node(id: String) -> Control:
	if Database.items.has(id):
		return _menu.reveal(id)
	return _items.get(id) as Control


func item_center(id: String) -> Vector2:
	var item := item_node(id)
	if item == null:
		return Vector2.ZERO
	if Database.items.has(id):
		return item.get_global_transform() * Vector2(56, 67)
	return item.global_position + item.size / 2.0


func _on_item_input(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed: press_item(id, event.global_position)
		else: release_item(event.global_position)
	elif event is InputEventMouseMotion and _pressed == id:
		move_item(event.global_position)
	if _items.has(id): (_items[id] as Control).accept_event()


func press_item(id: String, point: Vector2) -> void:
	if _pressed != "" or _brushing or not _items.has(id): return
	_pressed = id
	gesture.press(point)
	_distance = 0.0
	_bubbles_at = 0.0
	_acted = false
	if _items[id] is CareTile: (_items[id] as CareTile).set_down(true)


func move_item(point: Vector2) -> void:
	if _pressed == "" or GameState.dog.sleeping or GameState.walking(): return
	if _pressed in ["food", "sleep"]:  # esses só se tocam
		gesture.move(point)
		return
	var crossed := gesture.move(point)
	if not _dragging:
		if not crossed: return
		_dragging = true
		_begin_ghost(_pressed)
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
			texture = UiKit.ui_icon("action_play")  # nada da pasta yard na home (ela baixa só quando usada)
			side = 44.0
		"brush":
			texture = load("res://assets/sprites/ui/icons/action_brush.png")
	_ghost = _ghost_node(texture, side)
	_ghost.name = "Ghost"


func _ghost_node(texture: Texture2D, side: float) -> TextureRect:
	var ghost := TextureRect.new()
	ghost.texture = texture
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if texture != null and texture.get_width() <= 32 else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.size = Vector2.ONE * side
	ghost.z_index = 9
	pet_screen.add_child(ghost)
	return ghost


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
	# Marca como consumido antes da ação: state_changed pode mudar a fileira.
	var dragged := _dragging
	var acted := _acted
	_pressed = ""
	_dragging = false
	if _items.get(id) is CareTile: (_items[id] as CareTile).set_down(false)
	var landed := false
	var tapped := false
	if not acted:
		if not dragged:
			var tile := _items.get(id) as CareTile
			if tile == null or Rect2(tile.global_position, tile.size).grow(6.0).has_point(point):
				tapped = true
		elif id == "ball":
			if gesture.release_velocity().y < THROW_SPEED and point.y < gesture.start.y - DragGhost.SLOP:
				landed = true
				_act(id)
	if acted or landed: _drop_ghost()
	else: _return_ghost(id)
	gesture.finish()
	if id == "brush": pet_screen.call("brush_cleanup")
	if tapped:
		match id:
			"food": open_food_menu()
			"sleep": toggle_sleep()
			"brush": auto_brush()
			_: choose_care(id)
	refresh()


func cancel() -> void:
	clear_pointer()
	if _items.get(_pressed) is CareTile: (_items[_pressed] as CareTile).set_down(false)
	_pressed = ""
	_dragging = false
	gesture.finish()
	_stop_brush()
	_stop_flight()
	_drop_ghost()
	close_food_menu()


## `shampoo` = o xampu escolhido para o banho ("" = banho simples).
func _act(id: String, shampoo: String = "") -> void:
	var error := ""
	if GameState.walking(): error = GameState.away_text()
	elif GameState.dog.sleeping: return  # o Zz e o botão Acordar já dizem
	elif id == "sponge":
		close_food_menu()
		if GameState.bathe(shampoo != "", shampoo):
			pet_screen.call("care_bubbles", (pet_screen.call("dog_rect") as Rect2).get_center())
		else:
			error = "Falta xampu"
	elif id == "brush":
		close_food_menu()
		error = GameState.brush()
		pet_screen.call("brush_cleanup")
	elif id == "ball":
		close_food_menu()
		var before := GameState.play_growth_info()
		if GameState.play():
			pet_screen.call("throw_ball")
			pet_screen.call("play_growth_feedback", before, GameState.play_growth_info())
		else: error = "Tiro está cansado demais para brincar."
	else:
		SheetBuilder.request_food(id, func() -> void:
			close_food_menu()
			pet_screen.call("food_effects", id))
	if error != "":
		Events.toast_requested.emit(error)
		if _items.has(id): Motion.shake(_items[id])


## O que a roda do banho mostra: o banho simples e um frasco por tipo de xampu guardado.
func bath_entries() -> Array[Dictionary]:
	var list: Array[Dictionary] = [{"key": BATH_PLAIN, "item": BATH_PLAIN, "items": [BATH_PLAIN], "count": 1, "type": "", "name": "Banho simples",
		"icon": HomeUi.tex("nova_ic_bath"), "mark": ""}]
	for id: String in GameState.SHAMPOOS:
		var count := GameState.inventory.count(id)
		if count > 0:
			list.append({"key": id, "item": id, "items": [id], "count": count, "type": "", "name": Database.item_name(id), "icon": BagModel.picture(id), "mark": ""})
	return list


## Um desejo ou uma missão pede banho de xampu agora: a roda já para no frasco.
func _shampoo_asked() -> bool:
	if GameState.balloon_wish() == "shampoo":
		return true
	for id: String in GameState.progress.active_steps().values():
		for goal: Dictionary in Database.quests[id].goals:
			if str(goal.get("key", "")) == "shampoo_bath":
				return true
	return false


## Brincar com mais de uma opção usa a janelinha; o arrasto mantém o gesto direto (banho simples / bola).
func care_options(id: String) -> Array[Dictionary]:
	match id:
		"ball":
			var options: Array[Dictionary] = [{"name": "PlayBall", "label": "Bola", "caption": "Bola", "icon": UiKit.ui_icon("action_play"), "action": _act.bind("ball")}]
			if GameState.yard_open("ball"):
				options.push_front({"name": "PlayYard", "label": "Quintal", "caption": "Quintal", "icon": load("res://assets/sprites/ui/yard/menu_ball.png"), "action": YardPlay.open})
			if GameState.hide_unlocked():
				var treats := GameState.hide_treats()
				options.append({"name": "PlayCups", "label": "Copinhos", "caption": "Copinhos", "icon": Database.item_icon(treats[0]) if not treats.is_empty() else null, "quantity": "×%d" % GameState.inventory.count(treats[0]) if not treats.is_empty() else "×0", "action": start_hide_and_seek.bind(treats[0] if not treats.is_empty() else ""), "locked": "Copinhos: falta um petisco" if treats.is_empty() else ""})
			return options
	return []


func choose_care(id: String) -> void:
	if GameState.dog.sleeping or GameState.walking():
		_act(id)
		return
	if id == "ball" and GameState.farm_week_active():
		# Na semana do filhote o Quintal, quando a história o apresenta, é a brincadeira; antes, a bolinha de sempre.
		if GameState.yard_open("ball"):
			close_food_menu()
			YardPlay.open()
		else:
			_act(id)
		return
	if id == "sponge":
		if bath_entries().size() > 1: open_bath_menu()
		else: _act(id)  # sem xampu não há o que escolher
		return
	var options := care_options(id)
	# Só abre a janelinha quando há mais de uma opção LIBERADA; com uma só, faz a ação padrão direto
	# (a bolinha) — opção trancada não vira menu.
	var open := options.filter(func(option: Dictionary) -> bool: return str(option.get("locked", "")) == "")
	if open.size() > 1:
		_open_care_choice(id, options)
	else:
		_act(id)


func _open_care_choice(id: String, options: Array[Dictionary]) -> void:
	close_food_menu()
	_choice_id = id
	_choice.name = "PlayChoice" if id == "ball" else "CareChoice_" + id
	for child: Node in _choice.grid.get_children():
		_choice.grid.remove_child(child)
		child.queue_free()
	for option: Dictionary in options:
		var button := ChoiceWindow.tile(option.icon, "", _choose_option.bind(str(option.name))) as Button
		_choice.grid.add_child(button)
		_sync_care_option(button, option)
		ChoiceWindow.name_tile(button, str(option.caption))
	_choice.show()
	_choice.scroll.scroll_vertical = 0
	_place_choice()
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
		lock.position = Vector2(46, 4)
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
	var open := _disc_open(tile) or (tile == _food_button and GameState.home_tour_shows_care())
	return open and (_known.has(tile.name) or not HomePace.holding())  # botão novo espera ele terminar o cuidado de agora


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
		else:
			anim.stop([tile.get_instance_id(), ^"position:x"])  # uma animação antiga para outro lugar não continua
		tile.set_level(_level_of(tile))
		tile.set_hot(str(tile.name) == _calling() and not GameState.dog.sleeping)
	# Antes da caixinha tudo aparece pela regra "save sem caixinha": não conta como já visto, para cada botão
	# chegar pulando no passo dele.
	if GameState.progress.stat("arrival_box") == 0:
		_known.clear()
	if GameState.progress.stat("arrival_box") > 0 or count > 0:
		_row_ready = true


## Só o botão do pedido atual pulsa ("" = nenhum).
func set_asking(tile_name: String) -> void:
	_asking = tile_name
	_sync_hot()


## A lição aponta um botão: é ele que pulsa.
func set_guided(tile_name: String) -> void:
	if tile_name == _guided:
		return
	_guided = tile_name
	_sync_hot()
	pet_screen.call("_sync_ask")


## Botão que está chamando → a animação que ele vai pedir.
const TILE_CLIPS := {"FoodButton": &"eat_enter", "Care_sponge": &"bath", "Care_ball": &"play_ball", "SleepButton": &"sleep_enter"}
var _warm_tile := ""


## Quem pulsa: o da lição, o que o "Ir" apontou ou o do pedido.
func _calling() -> String:
	if _guided != "": return _guided
	var pointed := _items.get(_pointed_item) as Control
	return str(pointed.name) if pointed != null else _asking


func _sync_hot() -> void:
	var calling := _calling()
	if calling != _warm_tile and not GameState.dog.sleeping and is_instance_valid(PetAnimator.home):
		_warm_tile = calling
		if TILE_CLIPS.has(calling): PetAnimator.home.warm([TILE_CLIPS[calling]])
	for child: Node in _row.get_children():
		var tile := child as CareTile
		if tile != null: tile.set_hot(str(tile.name) == calling and not GameState.dog.sleeping)


## A roda abre: os botões saem de cena.
func _row_away(away: bool) -> void:
	for child: Node in _row.get_children():
		(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE if away else Control.MOUSE_FILTER_STOP
	anim.to(_row, ^"position:y", _row_top() + (70.0 if away else 0.0), 300)
	anim.to(_row, ^"modulate:a", 0.0 if away else 1.0, 200)
	_row.visible = true
	if away:
		get_tree().create_timer(0.0 if Motion.reduced else 0.3).timeout.connect(func() -> void:
			if is_instance_valid(_row) and food_open(): _row.visible = false)
		if Motion.reduced: _row.visible = false


## Dormindo: os botões caem um a um e o "Acordar" sobe; de manhã, o contrário. Fora da tela vai direto ao fim.
func _sync_night() -> void:
	var sleeping := GameState.dog.sleeping
	_sync_wake_pulse(sleeping and GameState.growth.pending_reveal != "")
	if not _row_ready:
		return
	var instant := not _night_seen or not is_visible_in_tree()
	_night_seen = true
	var rest := size.y - 172.0 - PetBackdrop.tab_extra(size.x)
	_wake.position.x = (size.x - _wake.size.x) / 2.0
	if sleeping == _asleep:
		if sleeping and not anim.busy([_wake.get_instance_id(), ^"position:y"]): _wake.position.y = rest  # a tela mudou de tamanho
		return
	_asleep = sleeping
	var tiles: Array[CareTile] = []
	for child: Node in _row.get_children():
		var tile := child as CareTile
		if tile == null: continue
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE if sleeping else Control.MOUSE_FILTER_STOP
		if tile.visible: tiles.append(tile)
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


## Cresceu dormindo: o "Acordar" pulsa até alguém tocar.
func _sync_wake_pulse(on: bool) -> void:
	var pulsing := _wake_pulse != null and _wake_pulse.is_valid()
	if on and not pulsing and not Motion.reduced:
		_wake_pulse = Motion.pulse(_wake)
	elif not on and pulsing:
		_wake_pulse.kill()
		_wake.scale = Vector2.ONE


## O fundo PASS não deve impedir o carinho ou o balão, que são irmãos.
func _has_point(_point: Vector2) -> bool:
	return false
