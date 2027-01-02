class_name PlayBox
extends Control
## Menu rápido de brincar e de truques: uma caixa igual à de sementes sobe por cima do mapa (sem escurecer), com quatro
## cartões animados. Tocar num deles já começa. Fecha no X, tocando fora, puxando para baixo ou no Esc.
## Três caixas (`MENUS`): o quintal (`YardPlay.open()`), o palco do Sítio (`TrickUi.open()`) e a Nina na Praça
## (`TrickUi.open_nina()`). Desenho e números em docs/plans/menu_brincar/README.md.

const WIDTH := 352.0
const CARDS_Y := 62.0             # onde os cartões começam
const TRICK := Vector2(98.0, 172.0)
const SHOW := Vector2(308.0, 102.0)
const NINA := Vector2(149.0, 124.0)
const CARDS_GAP := 10.0
const CARDS_FOOT := 26.0
const SLOP := 12.0
const PULL := 60.0                # puxou isto para baixo: fecha
const KEY := "play_box"
const LIFT := 170.0               # quanto o Tiro sobe quando o menu abre na tela dele
## node = nome da caixa; place = lugar do mapa para onde a câmera olha.
const MENUS := {
	"yard": {"title": "Do que vamos brincar?", "node": "YardMenu", "place": "week_yard"},
	"stage": {"title": "Qual truque hoje?", "node": "TrickNotebook", "place": "week_training"},
	"orchard": {"title": "", "node": "OrchardBox", "place": "orchard"},
	"nina": {"title": "Qual truque hoje?", "node": "NinaMenu", "place": ""},
}
const GAMES: Array[Dictionary] = [
	{"id": "ball", "node": "YardBall", "name": "Bolinha", "color": Color("ee4b43"), "edge": Color("a92a26"), "from": 0.3, "still": 0.3},
	{"id": "catch", "node": "YardCatch", "name": "Chuva de petiscos", "color": Color("f28a1c"), "edge": Color("a04d05"), "from": 1.0, "still": 1.2},
	{"id": "run", "node": "YardRun", "name": "Corrida", "color": Color("2f9be8"), "edge": Color("17588f"), "from": 0.5, "still": 1.28, "slide": true},
	{"id": "air", "node": "YardAir", "name": "Pega no ar!", "color": Color("8f59dc"), "edge": Color("553092"), "from": 1.5, "still": 1.5},
]
## Cor do cartão de cada truque (a da trilha dele, `edge` mais escura) e o fundo.
const TRICKS := {
	"sit": {"edge": Color("2f7a2b"), "bg": "sit", "from": 0.1},
	"paw": {"edge": Color("a8246c"), "bg": "paw", "from": 1.0},
	"lie_down": {"edge": Color("1c5ca0"), "bg": "lie_down", "from": 2.0},
	"talk": {"edge": Color("9c2b23"), "bg": "run", "from": 1.2},
	"roll": {"edge": Color("ab4f0b"), "bg": "sit", "from": 0.2},
	"jump": {"edge": Color("a9760c"), "bg": "paw", "from": 2.0},
	"spin": {"edge": Color("5c3399"), "bg": "lie_down", "from": 2.6},
}

static var _current: PlayBox

var kind := "yard"
var closing := false
var _host: Control
var _main: Node
var _room: RoomView
var _pet: Control
var _box: Control
var _nina: Teacher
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


## Abre por cima da tela à vista. A mesma já aberta: fecha (tocar de novo no quintal).
## A partida de uma fase do caminho acabou e o caminho deve reabrir (a `YardPlay` olha isto ao fechar).
static var back_to_path := false


static func open(which: String = "yard") -> PlayBox:
	if current() != null:
		var same := current().kind == which
		current().close(not same)
		if same:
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
	# O quintal é o caminho das fases e o pomar tem as árvores; palco e Nina seguem na caixa de cartões.
	var own := str({"yard": "res://scripts/ui/yard_path.gd", "orchard": "res://scripts/ui/orchard_box.gd"}.get(which, ""))
	var box: PlayBox = (load(own) as GDScript).new() if own != "" else PlayBox.new()
	_current = box
	box.kind = which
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
	_box.name = str(MENUS[kind].node)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	var list := items(kind)
	_box.size = Vector2(WIDTH, CARDS_Y + (TRICK.y + CARDS_GAP + SHOW.y if kind == "stage" else ceilf(list.size() / 2.0) * (NINA.y + CARDS_GAP) - CARDS_GAP) + CARDS_FOOT)
	if kind == "nina":
		_nina = Teacher.new()
		add_child(_nina)
	add_child(_box)
	_place()
	var art := PopBox.wood()
	_box.add_child(art)
	art.size = _box.size
	for i in list.size():
		_add_card(list[i], i)
	var label := HomeUi.text(_box, "", Rect2(114.0 if kind == "stage" else 44.0, 21, 0, 32), PopBox.TITLE_PX, SeedBox.INK, SeedBox.INK, 0, "BoxTitle")
	label.size.x = WIDTH - 44.0 - label.position.x
	PopBox.fit_heading(label, str(MENUS[kind].title))
	_make_close()
	if kind == "stage":
		_make_cookies()
	_main = _host if _host.has_method("set_row2_blocker") else null
	if _main != null:
		_main.call("set_row2_blocker", KEY, true)
	_look(true)
	_host.resized.connect(_on_resized)
	Events.sheet_requested.connect(_on_sheet)
	Events.sheet_close_requested.connect(close)
	Events.world_requested.connect(_on_world)
	if Motion.reduced:
		while not _pending.is_empty():
			_load_next()
	else:
		_box.position.y = _rest_y + 90.0
		_box.modulate.a = 0.0
		create_tween().tween_property(_box, "modulate:a", 1.0, 0.14)
		_slide_to(_rest_y, 0.32, true)


## No palco, três fotos lado a lado e o Show do Tiro largo embaixo; na Nina, duas por linha.
func _add_card(info: Dictionary, i: int) -> void:
	var show := str(info.id) == "show"
	var area := SHOW if show else (TRICK if kind == "stage" else NINA)
	var left := (WIDTH - (SHOW.x if kind == "stage" else NINA.x * 2.0 + CARDS_GAP)) / 2.0
	var card := PlayCard.new()
	_box.add_child(card)
	card.setup(info, str(info.reason), i, area, 90.0 if show or kind == "stage" else 68.0, show)
	if show:
		card.position = Vector2(left, CARDS_Y + TRICK.y + CARDS_GAP)
	elif kind == "stage":
		card.position = Vector2(left + i * (TRICK.x + 7.0), CARDS_Y)
	else:
		card.position = Vector2(left + (i % 2) * (NINA.x + CARDS_GAP), CARDS_Y + (i / 2) * (NINA.y + CARDS_GAP))
	card.set_meta("home", card.position)
	card.visible = false
	card.button_down.connect(_squeeze.bind(card, true))
	card.button_up.connect(_squeeze.bind(card, false))
	card.pressed.connect(_pick.bind(card))
	_cards.append(card)
	for path in card.art_paths():
		_pending.append([card, path])


# --- O que cada caixa oferece -------------------------------------------------------

static func items(which: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if which == "yard":
		for game: Dictionary in GAMES:
			list.append(game.merged({"reason": "" if GameState.yard_open(game.id) else GameState.yard_lock_text(game.id)}))
		return list
	var asked := asked_trick() if which == "stage" else ""
	for id: String in Database.progression.tricks:
		if GameState.trick_is_lesson(id) != (which == "stage"):
			continue
		var look: Dictionary = TRICKS[id]
		var card := {"id": id, "node": ("LessonTrain_" if which == "stage" else "Train_") + id, "name": str(Database.progression.tricks[id].name),
			"color": Color(str(TrickPlay.trick_def(id).color)), "edge": look.edge, "bg": look.bg, "from": look.from, "still": 1.7}
		if which == "stage":
			card["reason"] = GameState.trick_closed_text(id)
			card["stars"] = GameState.trick_level(id)
			card.merge(GameState.trick_progress(id))
			card["asked"] = id == asked
		else:
			var known := bool(GameState.progress.tricks.get(id, false))
			card["reason"] = "" if known else GameState.trick_closed_text(id)
			card["note"] = "Já sabe" if known else "Novo!"
		list.append(card)
	if which == "stage":
		list.append({"id": "show", "node": "OpenTrickShow", "name": "Show do Tiro", "color": Color("d8433f"), "edge": Color("8d2220"),
			"from": 1.5, "still": 1.7, "reason": GameState.trick_show_closed_text(),
			"stars": int(GameState.show_progress().level), "asked": asked == "show"})
	return list


## O cartão que a missão da vez está pedindo ("show" = o Show do Tiro; "" = nenhum).
static func asked_trick() -> String:
	for quest: String in GameState.progress.active_steps().values():
		for goal: Dictionary in Database.quests[quest].goals:
			var key := str(goal.get("key", ""))
			if GameState.goal_value(goal) >= int(goal.get("target", 1)):
				continue
			if key.begins_with("trick:"):
				return key.trim_prefix("trick:")
			if key == "trick_show":
				return "show"
	return ""


func _place() -> void:
	_rest_y = PopBox.tabs_top(_host) - PopBox.LIFT - _box.size.y
	_box.position = Vector2(roundf((_host.size.x - WIDTH) / 2.0), _rest_y)
	if _nina != null:
		_nina.follow(_box.position, 0.0)


## No Sítio a câmera chega perto do quintal; na aba do Tiro ele sobe um pouco para continuar à vista.
func _look(on: bool) -> void:
	if _room != null:
		if on:
			_bar = _host.find_child("WorldBar", true, false) as CanvasItem
			if _bar != null:
				_bar_was = _bar.visible
				_bar.visible = false
			var yard := _room.place_bounds(str(MENUS[kind].place))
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
	button.position = PopBox.close_at(WIDTH)
	button.size = Vector2(48, 48)
	button.pivot_offset = button.size / 2.0
	SeedBox.pic(button, SeedBox.art("close"), Rect2(4, 4, 40, 40), "Picture")
	button.button_down.connect(func() -> void: button.scale = Vector2.ONE * 0.9)
	button.button_up.connect(func() -> void: button.scale = Vector2.ONE)
	button.pressed.connect(close)
	_box.add_child(button)


## Na caixa do palco: quantos biscoitos ele tem (cada aula gasta um). Tocar diz como conseguir.
func _make_cookies() -> void:
	var count := 0
	for item: String in GameState.trick_lesson_cookies():
		count += GameState.inventory.count(item)
	var button := Button.new()
	button.name = "CookieCount"
	button.focus_mode = Control.FOCUS_NONE
	button.set_meta("count", count)
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	button.position = Vector2(22, 13)
	button.size = Vector2(76, 50)
	button.pivot_offset = button.size / 2.0
	var pill := Panel.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", SeedBox._pill(Color("fffdf7") if count > 0 else Color("ffd9cf"), 17, Color("e3cfa6") if count > 0 else Palette.ALERT_INK, 2))
	pill.position = Vector2(0, 8)
	pill.size = Vector2(70, 34)
	button.add_child(pill)
	SeedBox.pic(pill, Database.item_icon("apple_biscuit"), Rect2(4, 2, 30, 30), "Picture")
	if count > 0:
		HomeUi.text(pill, str(count), Rect2(34, 0, 32, 33), 18, SeedBox.INK)
		button.pressed.connect(TaskHelp.open.bind("item", "apple_biscuit"))
	else:
		# Sem biscoito não há aula: o próprio contador leva a fazer.
		HomeUi.text(pill, "Fazer", Rect2(35, 0, 50, 33), 15, Palette.ALERT_INK)
		pill.size.x = 90.0
		button.size.x = 94.0
		button.pressed.connect(func() -> void:
			close(true)
			Places.go({"world": "house", "place": "recipe:week_oat_biscuit"}))
	_box.add_child(button)


func _squeeze(card: PlayCard, on: bool) -> void:
	if _picked or not card.ready_to_show:
		return
	card.scale = Vector2.ONE * (0.94 if on else 1.0) * float(card.get_meta("fit", 1.0))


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
	tween.tween_property(card, "scale", Vector2.ONE * float(card.get_meta("fit", 1.0)), 0.28).set_delay(wait).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_age += delta
	if _nina != null:
		_nina.follow(_box.position, _box.position.y - _rest_y)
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
	var problem := _problem(id)
	if problem != "":
		var cookies := _box.get_node_or_null("CookieCount") as Control
		if cookies != null and int(cookies.get_meta("count")) == 0 and id != "show":
			Motion.shake(cookies)
		Events.toast_requested.emit(problem)
		return
	Haptics.tap()
	if Motion.reduced or kind == "nina":
		if _nina != null and not Motion.reduced:
			_picked = true
			_nina.happy = true
			await get_tree().create_timer(0.3).timeout
			if closing or not is_inside_tree():
				return
		close(true)
		_start(id)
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
	_start(id)
	_leave(true)
	# A foto fica no lugar até a brincadeira terminar de carregar: sem ela aparecia um fundo liso.
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var limit := Time.get_ticks_msec() + 4000
	await get_tree().process_frame
	while is_inside_tree() and _loading() and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	var fade := create_tween()
	fade.tween_property(card, "modulate:a", 0.0, 0.2)
	fade.tween_callback(queue_free)


func _loading() -> bool:
	return _host.find_child("TrickLoading", true, false) != null


## O que impede agora (dormindo, passeando, sem biscoito): o cartão está aberto, mas não dá neste momento.
func _problem(id: String) -> String:
	if kind == "yard":
		return GameState.yard_error(id)
	if id == "show":
		return GameState.trick_show_error()
	if kind == "stage":
		return GameState.trick_lesson_error(id)
	return GameState.perform_trick_error(id) if bool(GameState.progress.tricks.get(id, false)) else GameState.learn_trick_error(id)


func _start(id: String) -> void:
	if kind == "yard":
		YardPlay.start(id)
	elif id == "show":
		TrickUi.start_show()
	elif kind == "stage":
		TrickUi.start_lesson(id)
	else:
		TrickUi.start(id)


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
	create_tween().tween_property(_box, "modulate:a", 0.0, 0.18)
	_slide_to(_box.position.y + 90.0, 0.2, false).tween_callback(queue_free)


## Devolve a tela como estava: faixa, abas, câmera e botões.
func _leave(immediate: bool) -> void:
	if closing:
		return
	closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "PlayBoxClosing"
	_box.name = _box.name + "Closing"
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


## A barra de abas continua à vista e recebendo o dedo.
func _has_point(point: Vector2) -> bool:
	return point.y < PopBox.tabs_top(_host) - 14.0 if is_instance_valid(_host) else true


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


## A Nina atrás da caixa: acena, bate palma e chama com um balão.
class Teacher extends Control:
	const HIGH := 244.0
	const FOOT_X: Array[float] = [163.0 / 249.0, 152.0 / 257.0, 103.0 / 237.0, 117.0 / 260.0]   # o corpo no mesmo lugar
	const LINES := ["Escolhe um que", "eu ensino!"]
	var happy := false
	var _time := 0.0
	var _art: Array[Texture2D] = []
	var _balloon: Control

	func _init() -> void:
		name = "NinaTeacher"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in 4:
			_art.append(load(PlayActs.DIR + "nina_%d.png" % i) as Texture2D)
		_balloon = Control.new()
		_balloon.name = "NinaBalloon"
		_balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_balloon.size = Vector2(158, 62)
		_balloon.position = Vector2(22, -110)
		_balloon.pivot_offset = Vector2(170, 40)
		_balloon.draw.connect(_draw_balloon)
		add_child(_balloon)
		for i in 2:
			var line := HomeUi.text(_balloon, LINES[i], Rect2(0, 7 + i * 22, 158, 24), 17, SeedBox.INK)
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if not Motion.reduced:
			_balloon.scale = Vector2.ZERO

	## `box` = canto da caixa; `dip` = quanto ela ainda está abaixo do lugar (a Nina desce um pouco menos).
	func follow(box: Vector2, dip: float) -> void:
		position = Vector2(box.x - 4.0, box.y - dip * 0.2)

	func _process(delta: float) -> void:
		if Motion.reduced:
			return
		_time += delta
		var p := clampf((_time - 0.24) / 0.24, 0.0, 1.0)
		_balloon.scale = Vector2.ONE * (0.0 if happy else 1.0 + 2.7 * pow(p - 1.0, 3.0) + 1.7 * pow(p - 1.0, 2.0))
		queue_redraw()

	func _draw() -> void:
		var u := fmod(_time, 6.0)
		var clap := u > 3.0 and u < 4.2
		var i := 3 if happy else (2 if clap else (1 if u < 1.4 or u > 5.0 else 0))
		var texture := _art[i]
		var area := texture.get_size() * HIGH / 494.0
		var foot := Vector2(268.0, 96.0 - (absf(sin(u * 11.0)) * 4.0 if clap else 0.0))
		draw_set_transform(foot, 0.0, Vector2(1.0, 1.0 + sin(_time * 2.6) * 0.008))
		draw_texture_rect(texture, Rect2(-area * Vector2(FOOT_X[i], 1.0), area), false)

	func _draw_balloon() -> void:
		var tail := PackedVector2Array([Vector2(150, 22), Vector2(184, 14), Vector2(152, 44)])
		_balloon.draw_colored_polygon(tail, Color("fffaf0"))
		_balloon.draw_polyline(tail, SeedBox.INK, 2.5, true)
		_balloon.draw_style_box(SeedBox._pill(Color("fffaf0"), 22, SeedBox.INK, 2), Rect2(Vector2.ZERO, _balloon.size))
		_balloon.draw_colored_polygon(PackedVector2Array([Vector2(146, 24), Vector2(158, 21), Vector2(158, 40), Vector2(146, 42)]), Color("fffaf0"))
