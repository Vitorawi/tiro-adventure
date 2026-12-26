class_name PlayBox
extends Control
## Menu rápido de brincar: uma caixa igual à de sementes sobe por cima do Sítio (sem escurecer), com as quatro
## brincadeiras animadas. Tocar numa delas já começa. Fecha no X, tocando fora, puxando para baixo ou no Esc.
## Desenho e números em docs/plans/menu_brincar/README.md. Abre por `YardPlay.open()` (o quintal ou o botão Brincar).

const WIDTH := 352.0
const HEIGHT := 318.0
const BOTTOM := 6.0
const SLOP := 12.0
const PULL := 60.0                # puxou isto para baixo: fecha
const TITLE := "Do que vamos brincar?"
const KEY := "play_box"
const LIFT := 170.0               # quanto o Tiro sobe quando o menu abre na tela dele
const GAMES: Array[Dictionary] = [
	{"id": "ball", "node": "YardBall", "name": "Bolinha", "color": Color("ee4b43"), "edge": Color("a92a26"), "from": 0.3, "still": 0.3},
	{"id": "catch", "node": "YardCatch", "name": "Chuva de petiscos", "color": Color("f28a1c"), "edge": Color("a04d05"), "from": 1.0, "still": 1.2},
	{"id": "run", "node": "YardRun", "name": "Corrida", "color": Color("2f9be8"), "edge": Color("17588f"), "from": 0.5, "still": 1.28, "slide": true},
	{"id": "air", "node": "YardAir", "name": "Pega no ar!", "color": Color("8f59dc"), "edge": Color("553092"), "from": 1.5, "still": 1.5},
]

static var _current: PlayBox

var closing := false
var _host: Control
var _main: Node
var _room: RoomView
var _pet: Control
var _box: Control
var _cards: Array[PlayCard] = []
var _pending: Array = []          # [cartão, caminho] que falta carregar, um por quadro
var _rest_y := 0.0
var _slide: Tween
var _picked := false
var _press := Vector2.INF
var _pull := 0.0
var _moved := false
var _bar: CanvasItem
var _bar_was := false
var _age := 0.0


## Abre por cima da tela à vista. Já aberta: fecha (tocar de novo no quintal).
static func open() -> PlayBox:
	if current() != null:
		current().close()
		return null
	var shell := GameState.get_tree().root.get_node_or_null("Main") as Control
	var room: RoomView = null
	for node: Node in GameState.get_tree().get_nodes_in_group("room_views"):
		if node is RoomView and (node as RoomView).is_visible_in_tree():
			room = node
	if shell == null and room != null:
		shell = room.get_parent() as Control
	if shell == null:
		return null
	Events.sheet_close_requested.emit()
	if room != null:
		room.close_tray()
	if is_instance_valid(_current):
		_current.free()
	var box := PlayBox.new()
	_current = box
	box._room = room
	box._build(shell)
	return box


static func current() -> PlayBox:
	return _current if is_instance_valid(_current) and not _current.closing else null


static func close_current(immediate: bool = false) -> void:
	if current() != null:
		_current.close(immediate)


## Topo da caixa na tela (com o título): o aviso fica acima disto.
func screen_top() -> float:
	return _host.global_position.y + _rest_y - 22.0


func _build(shell: Control) -> void:
	_host = shell
	name = "PlayBox"
	z_index = 7
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_host.add_child(self)
	size = _host.size
	_box = Control.new()
	_box.name = "YardMenu"
	_box.size = Vector2(WIDTH, HEIGHT)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_box)
	_place()
	wood(_box)
	for i in GAMES.size():
		var card := PlayCard.new()
		_box.add_child(card)
		card.setup(GAMES[i], GameState.yard_lock_text(GAMES[i].id) if not GameState.yard_open(GAMES[i].id) else "", i)
		card.position = Vector2(12.0 + (i % 2) * 168.0, 32.0 + (i / 2) * 142.0)
		card.set_meta("home", card.position)
		card.visible = false
		card.button_down.connect(_squeeze.bind(card, true))
		card.button_up.connect(_squeeze.bind(card, false))
		card.pressed.connect(_pick.bind(card))
		_cards.append(card)
		for path in card.art_paths():
			_pending.append([card, path])
	title(_box, TITLE, WIDTH / 2.0 - 12.0)
	_make_close()
	_main = _host if _host.has_method("set_row2_blocker") else null
	if _main != null:
		_main.call("set_row2_blocker", KEY, true)
		_main.call("set_tabs_down", true)
	_look(true)
	_host.resized.connect(_on_resized)
	Events.sheet_requested.connect(_on_sheet)
	Events.sheet_close_requested.connect(close)
	Events.world_requested.connect(_on_world)
	if Motion.reduced:
		while not _pending.is_empty():
			_load_next()
	else:
		_box.position.y = _host.size.y + 24.0
		_slide_to(_rest_y, 0.32, true)


func _place() -> void:
	_rest_y = _host.size.y - BOTTOM - HEIGHT
	_box.position = Vector2(roundf((_host.size.x - WIDTH) / 2.0), _rest_y)


## No Sítio a câmera chega perto do quintal; na aba do Tiro ele sobe um pouco para continuar à vista.
func _look(on: bool) -> void:
	if _room != null:
		if on:
			_bar = _host.find_child("WorldBar", true, false) as CanvasItem
			if _bar != null:
				_bar_was = _bar.visible
				_bar.visible = false
			var yard := _room.place_bounds("week_yard")
			if yard.size.x > 0.0:
				var top := _host.global_position.y + Hud.ROW2_TOP
				_room.frame_spot(yard, Rect2(_host.global_position.x + 16.0, top, _host.size.x - 32.0, screen_top() - top - 8.0))
			_room.hush_balloons(true)
		elif is_instance_valid(_room):
			_room.unframe_plots()
			_room.hush_balloons(false)
			if is_instance_valid(_bar) and _bar_was:
				_bar.visible = true
			_bar = null
		return
	if on:
		_pet = _host.find_child("PetScreen", true, false) as Control
		if _pet != null and not _pet.is_visible_in_tree():
			_pet = null
	if is_instance_valid(_pet):
		_pet.call("set_lift", LIFT if on else 0.0)


# --- Peças --------------------------------------------------------------------------

## A madeira da caixa de sementes, do tamanho de `box`, com a sombra.
static func wood(box: Control) -> void:
	var shadow := Panel.new()
	var style := SeedBox._pill(SeedBox.INK, 32, SeedBox.INK, 0)
	style.shadow_color = Color(0.2, 0.08, 0.02, 0.4)
	style.shadow_size = 14
	style.shadow_offset = Vector2(0, -3)
	shadow.add_theme_stylebox_override("panel", style)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.position = Vector2(6, 6)
	shadow.size = box.size - Vector2(12, 12)
	box.add_child(shadow)
	# A madeira da caixa de sementes tem 3 pixels por ponto e 276 de altura: só o miolo estica.
	var planks := NinePatchRect.new()
	planks.name = "Wood"
	planks.texture = SeedBox.art("box2")
	planks.patch_margin_top = 72
	planks.patch_margin_bottom = 72
	planks.size = box.size * 3.0
	planks.scale = Vector2.ONE / 3.0
	planks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(planks)


## O título numa pílula presa na borda de cima da caixa, com o meio em `middle`.
static func title(box: Control, value: String, middle: float) -> void:
	var font := load(HomeUi.FONT) as Font
	var width := ceilf(font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x) + 36.0
	var pill := Panel.new()
	pill.name = "BoxTitle"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", SeedBox._pill(Color("6e3b1a"), 17, SeedBox.CREAM, 3))
	pill.size = Vector2(width, 34)
	pill.position = Vector2(roundf(middle - width / 2.0), -14.0)
	box.add_child(pill)
	HomeUi.text(pill, value, Rect2(0, 0, width, 33), 17, SeedBox.CREAM)


func _make_close() -> void:
	var button := Button.new()
	button.name = "CloseBox"
	button.focus_mode = Control.FOCUS_NONE
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	button.position = Vector2(308, -24)
	button.size = Vector2(52, 52)
	button.pivot_offset = button.size / 2.0
	SeedBox.pic(button, SeedBox.art("close"), Rect2(6, 6, 40, 40), "Picture")
	button.button_down.connect(func() -> void: button.scale = Vector2.ONE * 0.9)
	button.button_up.connect(func() -> void: button.scale = Vector2.ONE)
	button.pressed.connect(close)
	_box.add_child(button)


func _squeeze(card: PlayCard, on: bool) -> void:
	if _picked or not card.ready_to_show:
		return
	card.scale = Vector2.ONE * (0.94 if on else 1.0)


# --- Abrir, tocar e fechar ----------------------------------------------------------

func _slide_to(y: float, seconds: float, bounce: bool) -> Tween:
	if is_instance_valid(_slide):
		_slide.kill()
	_slide = create_tween()
	_slide.tween_property(_box, "position:y", y, seconds).set_trans(Tween.TRANS_BACK if bounce else Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_OUT if bounce else Tween.EASE_IN)
	return _slide


## Um desenho por quadro: a caixa sobe lisa e cada cartão salta quando a cena dele está pronta.
func _load_next() -> void:
	if _pending.is_empty():
		return
	var next: Array = _pending.pop_front()
	PlayActs.fetch(str(next[1]))
	var card := next[0] as PlayCard
	if _pending.is_empty() or _pending[0][0] != card:
		card.show_art()
		_enter(card)


func _enter(card: PlayCard) -> void:
	card.visible = true
	if Motion.reduced:
		return
	card.scale = Vector2.ONE * 0.01
	var wait := maxf(0.0, 0.05 + card.turn * 0.035 - _age)
	var tween := card.create_tween()
	tween.tween_property(card, "scale", Vector2.ONE, 0.28).set_delay(wait).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_age += delta
	if closing:
		return
	var budget := Time.get_ticks_usec() + 5000
	while not _pending.is_empty():
		_load_next()
		if Time.get_ticks_usec() > budget:
			break
	if _picked:
		return
	if (_room != null and (not is_instance_valid(_room) or not _room.is_visible_in_tree())) \
			or (_pet != null and not _pet.is_visible_in_tree()):
		close(true)


func _pick(card: PlayCard) -> void:
	if _picked or closing or _moved:
		return
	if card.reason != "":
		card.refuse()
		return
	var id := str(card.data.id)
	var problem := GameState.yard_error(id)
	if problem != "":
		Events.toast_requested.emit(problem)
		return
	Haptics.tap()
	if Motion.reduced:
		close(true)
		YardPlay.start(id)
		return
	# O cartão cresce até virar a brincadeira: ela abre por baixo dele e ele some.
	_picked = true
	var from := card.global_position - global_position
	_box.remove_child(card)
	add_child(card)
	card.position = from
	card.z_index = 9
	card.z_as_relative = false
	_slide_to(_host.size.y + 24.0, 0.3, false)
	await card.grow(size, 0.34).finished
	if not is_inside_tree():
		return
	await get_tree().process_frame
	YardPlay.start(id)
	_leave(true)
	var fade := create_tween()
	fade.tween_property(card, "modulate:a", 0.0, 0.2)
	fade.tween_callback(queue_free)


func close(immediate: bool = false) -> void:
	if closing or (_picked and not immediate):
		return
	immediate = immediate or Motion.reduced or not is_inside_tree()
	_leave(immediate)
	if immediate:
		queue_free()
		return
	for button: Node in _box.find_children("*", "Button", true, false):
		(button as Button).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slide_to(_host.size.y + 24.0, 0.2, false).tween_callback(queue_free)


## Devolve a tela como estava: faixa, abas, câmera e botões.
func _leave(immediate: bool) -> void:
	if closing:
		return
	closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "PlayBoxClosing"
	_box.name = "YardMenuClosing"
	for connection: Array in [[Events.sheet_requested, _on_sheet], [Events.sheet_close_requested, close], [Events.world_requested, _on_world]]:
		if (connection[0] as Signal).is_connected(connection[1]):
			(connection[0] as Signal).disconnect(connection[1])
	if is_instance_valid(_host) and _host.resized.is_connected(_on_resized):
		_host.resized.disconnect(_on_resized)
	if is_instance_valid(_main):
		_main.call("set_row2_blocker", KEY, false)
		_main.call("set_tabs_down", false, immediate)
	if is_instance_valid(_host):
		_look(false)


func _exit_tree() -> void:
	if not closing:
		closing = true
	if _current == self:
		_current = null
		PlayActs.release()


func _on_sheet(_title: String, _node: Control) -> void:
	close(true)


func _on_world(_world: String, _place: String) -> void:
	close(true)


func _on_resized() -> void:
	size = _host.size
	if not closing and not _picked:
		_place()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		close()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


## Tocar fora da caixa fecha.
func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not click.pressed and _age > 0.25 and not _moved:
			close()


## Puxar a caixa para baixo acompanha o dedo; passou de `PULL`, fecha.
func _input(event: InputEvent) -> void:
	if closing or _picked:
		return
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			_moved = false
			_press = click.position if _box.get_global_rect().grow_individual(0, 20, 0, 0).has_point(click.position) else Vector2.INF
			return
		if _press != Vector2.INF and _pull > 0.0:
			if _pull > PULL:
				close()
			else:
				_slide_to(_rest_y, 0.2, true)
		_press = Vector2.INF
		_pull = 0.0
		return
	var motion := event as InputEventMouseMotion
	if motion == null or _press == Vector2.INF:
		return
	if motion.position.distance_to(_press) > SLOP:
		_moved = true
	if _moved:
		_pull = maxf(0.0, motion.position.y - _press.y - SLOP)
		if is_instance_valid(_slide):
			_slide.kill()
		_box.position.y = _rest_y + _pull
