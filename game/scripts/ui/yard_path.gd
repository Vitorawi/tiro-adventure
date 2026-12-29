class_name YardPath
extends PlayBox
## Caminho do quintal: a caixa de brincar do Sítio em forma de trilha de fases (docs/plans/caminho_quintal).
## Cada fase é a Bolinha ou a Chuva num nível; as patinhas da partida viram estrelas; a cada cinco fases, uma
## porteira pede estrelas e guarda um baú. As regras moram no `GameState.yard_path()`; aqui é só a tela.
## Herda da `PlayBox` para valer tudo o que já olha `PlayBox.current()` (avisos, guia, câmera, abas).

const TALL := 520.0               # altura da caixa (encolhe em tela baixa)
const FOOT := 78.0                # barra de baixo
const VIEW_X := 12.0
const VIEW_TOP := 54.0
const STEP := 92.0                # de uma fase à outra, no caminho
const GATE_ROOM := 112.0
const SWING: Array[float] = [-76.0, 0.0, 76.0, 0.0]
const PICS := "res://assets/sprites/ui/missions/"
const BONE := "res://assets/sprites/ui/yard/rain/treat_bone.png"
const DOG := "res://assets/sprites/ui/map/tirinho_%d.png"
const GRASS := Color("9ccf62")
const ROAD := Color("f1dfae")
const ROAD_EDGE := Color("c79b5c")
const GREEN := Color("62b23c")
const GREEN_EDGE := Color("3d7d22")
const NAMES := {"ball": "Bolinha", "catch": "Chuva de petiscos"}

## O que a pessoa foi jogar: na volta, as estrelas novas saltam e o Tiro anda até a fase que abriu.
static var _went := {}

var _high := TALL
var _view: Control                # janela arredondada do caminho
var _track: Control               # o caminho inteiro; anda para cima e para baixo
var _more: Control                # as outras brincadeiras
var _head: Control
var _path := {}
var _spots: Array[Vector2] = []   # meio de cada fase, no caminho
var _gate_spots: Array[Vector2] = []
var _total := 0.0
var _stages: Array[Button] = []
var _gates: Array[Button] = []
var _balloon: Control
var _dog: TextureRect
var _dog_frame := 0.0
var _dog_walks := false
var _drag := Vector2.INF
var _speed := 0.0
var _tabs := {}


func _build(shell: Control) -> void:
	_host = shell
	name = "PlayBox"
	z_index = 7
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_STOP
	_host.add_child(self)
	size = _host.size
	_high = clampf(_host.size.y - FOOT - 196.0, 360.0, TALL)
	_box = Control.new()
	_box.name = str(MENUS[kind].node)
	_box.size = Vector2(WIDTH, _high)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_box)
	_place()
	_make_foot()
	wood(_box)
	_make_view()
	_make_head()
	_make_more()
	_fill()
	_main = _host if _host.has_method("set_row2_blocker") else null
	if _main != null:
		_main.call("set_row2_blocker", KEY, true)
		_main.call("set_tabs_down", true)
	_look(true)
	_host.resized.connect(_on_resized)
	Events.sheet_requested.connect(_on_sheet)
	Events.sheet_close_requested.connect(close)
	Events.world_requested.connect(_on_world)
	Events.state_changed.connect(_on_state)
	if Motion.reduced:
		while not _pending.is_empty():
			_load_next()
	else:
		_box.position.y = _host.size.y + 24.0
		_slide_to(_rest_y, 0.34, true)
	_welcome_back()


func _place() -> void:
	_rest_y = _host.size.y - FOOT - _high
	_box.position = Vector2(roundf((_host.size.x - WIDTH) / 2.0), _rest_y)


## Sem chegar a câmera: a caixa é alta e o quintal ficaria espremido. Só tira do caminho o que fala por cima.
func _look(on: bool) -> void:
	if _room == null:
		return
	if on:
		_bar = _host.find_child("WorldBar", true, false) as CanvasItem
		if _bar != null:
			_bar_was = _bar.visible
			_bar.visible = false
		_room.hush_balloons(true)
	elif is_instance_valid(_room):
		_room.hush_balloons(false)
		if is_instance_valid(_bar) and _bar_was:
			_bar.visible = true
		_bar = null


# --- Peças --------------------------------------------------------------------------

func _plain(node_name: String, rect: Rect2, parent: Control) -> Control:
	var node := Control.new()
	node.name = node_name
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


func _bare(node_name: String, rect: Rect2, parent: Control, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	for phase: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(phase, StyleBoxEmpty.new())
	button.position = rect.position
	button.size = rect.size
	button.pivot_offset = rect.size / 2.0
	button.button_down.connect(func() -> void: button.scale = Vector2.ONE * 0.93)
	button.button_up.connect(func() -> void: button.scale = Vector2.ONE)
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button


static func _pic(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## A barra de madeira de baixo, igual à da cozinha e à dos passeios: Caminho, Mais e Sair.
func _make_foot() -> void:
	var bar := _plain("PathBar", Rect2(0, _high, WIDTH, FOOT), _box)
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	var wide := _host.size.x + 24.0
	var board := SeedBox.pic(bar, HomeUi.tex("tabbar"), Rect2((WIDTH - wide) / 2.0, 0, wide, 112), "Board")
	board.stretch_mode = TextureRect.STRETCH_SCALE
	var list: Array[Array] = [
		["PathTab", "Caminho", PICS + "star.png", _show_more.bind(false)],
		["MoreTab", "Mais", PICS + "ball.png", _show_more.bind(true)],
		["CloseBox", "Sair", KitchenPanel.KDIR + "tab_out.png", close]]
	for i in list.size():
		var x := WIDTH / 2.0 + (i - 1) * 104.0 - KitchenPanel.TAB_W / 2.0
		var one := _bare(str(list[i][0]), Rect2(x, 3, KitchenPanel.TAB_W, 74), bar, list[i][3])
		_tabs[str(list[i][0])] = KitchenPanel.tab_face(one, {"id": "path", "text": list[i][1], "icon": list[i][2]})
	_mark_tabs(false)


func _mark_tabs(more: bool) -> void:
	for id: String in _tabs:
		var chosen := id == ("MoreTab" if more else "PathTab")
		(_tabs[id].on as Control).visible = chosen
		(_tabs[id].off as Control).visible = not chosen


func _make_view() -> void:
	var frame := Panel.new()
	frame.name = "PathView"
	frame.position = Vector2(VIEW_X, VIEW_TOP)
	frame.size = Vector2(WIDTH - VIEW_X * 2.0, _high - VIEW_TOP - 14.0)
	frame.add_theme_stylebox_override("panel", SeedBox._pill(GRASS, 22, Color("5b3413"), 0))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(frame)
	_view = frame
	var rim := Panel.new()
	rim.name = "PathRim"
	rim.position = frame.position - Vector2(3, 3)
	rim.size = frame.size + Vector2(6, 6)
	var style := SeedBox._pill(Color(0, 0, 0, 0), 25, Color("5b3413"), 4)
	style.draw_center = false
	rim.add_theme_stylebox_override("panel", style)
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(rim)


## No alto: quantas estrelas já tem e quanto falta para a próxima porteira.
func _make_head() -> void:
	_head = _plain("PathHead", Rect2(16, 12, WIDTH - 32, 38), _box)
	var pill := Panel.new()
	pill.name = "StarPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", SeedBox._pill(Color("6e3b1a"), 17, SeedBox.CREAM, 3))
	pill.size = Vector2(84, 34)
	_head.add_child(pill)
	SeedBox.pic(pill, _pic(PICS + "star.png"), Rect2(7, 4, 28, 26), "Star")
	HomeUi.text(pill, "0", Rect2(34, 0, 44, 33), 18, SeedBox.CREAM, Palette.WOOD_INK, 0, "PathStars")
	var goal := HomeUi.text(_head, "", Rect2(94, -1, WIDTH - 32 - 94, 20), 14, SeedBox.CREAM, Color("2c0f02"), 5, "PathGoal")
	goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var trough := Panel.new()
	trough.name = "GoalBar"
	trough.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trough.add_theme_stylebox_override("panel", SeedBox._pill(Color("4a2409"), 6, Color("4a2409"), 0))
	trough.position = Vector2(94, 21)
	trough.size = Vector2(WIDTH - 32 - 94, 12)
	_head.add_child(trough)
	var fill := Panel.new()
	fill.name = "Fill"
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.add_theme_stylebox_override("panel", SeedBox._pill(Color("ffcf3f"), 4, Color("ffcf3f"), 0))
	fill.position = Vector2(2, 2)
	fill.size = Vector2(0, 8)
	trough.add_child(fill)


## As brincadeiras que não têm fases (Corrida e Pega no ar): os mesmos cartões animados da caixa de sempre.
func _make_more() -> void:
	_more = _plain("PathMore", Rect2(0, VIEW_TOP, WIDTH, _high - VIEW_TOP), _box)
	_more.visible = false
	var at := 0
	for game: Dictionary in items("yard"):
		if GameState.PATH_KINDS.has(str(game.id)):
			continue
		var card := PlayCard.new()
		_more.add_child(card)
		card.setup(game, str(game.reason), at)
		card.position = Vector2(12.0 + at * 168.0, 8.0)
		card.set_meta("home", card.position)
		card.visible = false
		card.button_down.connect(_squeeze.bind(card, true))
		card.button_up.connect(_squeeze.bind(card, false))
		card.pressed.connect(_pick_more.bind(card))
		_cards.append(card)
		for path in card.art_paths():
			_pending.append([card, path])
		at += 1
	var note := HomeUi.text(_more, "Estas não têm fases: é só brincar.", Rect2(0, 160, WIDTH, 22), 14, SeedBox.CREAM, Color("2c0f02"), 5, "MoreNote")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _pick_more(card: PlayCard) -> void:
	_went = {}
	PlayBox.back_to_path = false
	# O cartão cresce a partir da caixa: a `PlayBox` espera que ele seja filho direto dela.
	var at := card.global_position - _box.global_position
	_more.remove_child(card)
	_box.add_child(card)
	card.position = at
	_pick(card)


func _show_more(on: bool) -> void:
	if closing or _picked:
		return
	_close_balloon()
	_more.visible = on
	_view.visible = not on
	(_box.get_node("PathRim") as Control).visible = not on
	_mark_tabs(on)
	Haptics.tap()


# --- O caminho ------------------------------------------------------------------------

func _fill() -> void:
	_path = GameState.yard_path()
	var stages: Array = _path.stages
	var per := int(GameState.yard_path_rules().per_gate)
	var wide := _view.size.x
	var up := 78.0
	var from_bottom: Array[Vector2] = []
	var gates_bottom: Array[Vector2] = []
	for i in stages.size():
		from_bottom.append(Vector2(wide / 2.0 + SWING[i % 4], up))
		up += STEP
		if (i + 1) % per == 0 and (i + 1) / per <= (_path.gates as Array).size():
			gates_bottom.append(Vector2(wide / 2.0, up + 6.0))
			up += GATE_ROOM
	_total = up + 40.0
	_spots.clear()
	_gate_spots.clear()
	for spot in from_bottom:
		_spots.append(Vector2(spot.x, _total - spot.y))
	for spot in gates_bottom:
		_gate_spots.append(Vector2(spot.x, _total - spot.y))
	_track = Road.new()
	_track.name = "PathTrack"
	_track.size = Vector2(wide, _total)
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(_track as Road).setup(self)
	_view.add_child(_track)
	for i in stages.size():
		_stages.append(_make_stage(stages[i]))
	for i in _gate_spots.size():
		_gates.append(_make_gate(i))
	_dog = SeedBox.pic(_track, _pic(DOG % 0), Rect2(0, 0, 62, 54), "PathTiro")
	_dog.pivot_offset = Vector2(31, 50)
	_put_dog(int(_path.here))
	_refresh()
	_scroll_to(_spots[int(_path.here)].y, true)


func _make_stage(stage: Dictionary) -> Button:
	var index := int(stage.index)
	var button := _bare("Stage_%d" % index, Rect2(_spots[index] - Vector2(40, 40), Vector2(80, 96)), _track, Callable())
	button.pivot_offset = Vector2(40, 40)
	button.pressed.connect(_tap_stage.bind(index))
	SeedBox.pic(button, _pic(PICS + "ui_slot.png"), Rect2(6, 6, 68, 68), "Disc")
	var now := SeedBox.pic(button, _pic(PICS + "ui_slot_now.png"), Rect2(-4, -4, 88, 88), "Now")
	now.visible = false
	var icon := SeedBox.pic(button, _pic(PICS + "ball.png") if stage.kind == "ball" else _pic(BONE), Rect2(21, 20, 38, 38), "Icon")
	icon.pivot_offset = Vector2(19, 19)
	var tag := Panel.new()
	tag.name = "Number"
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_stylebox_override("panel", SeedBox._pill(Color("6e3b1a"), 11, SeedBox.CREAM, 2))
	tag.position = Vector2(-2, 0)
	tag.size = Vector2(26, 22)
	button.add_child(tag)
	HomeUi.text(tag, str(index + 1), Rect2(0, 0, 26, 21), 13, SeedBox.CREAM)
	for star in 3:
		var one := SeedBox.pic(button, _pic(PICS + "star.png"), Rect2(7.0 + star * 22.0, 68.0 + (4.0 if star == 1 else 0.0), 22, 21), "Star_%d" % star)
		one.pivot_offset = Vector2(11, 11)
	return button


func _make_gate(index: int) -> Button:
	var button := _bare("Gate_%d" % index, Rect2(_gate_spots[index] - Vector2(110, 40), Vector2(220, 84)), _track, Callable())
	button.pressed.connect(_tap_gate.bind(index))
	var fence := Fence.new()
	fence.name = "Fence"
	fence.size = button.size
	fence.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(fence)
	var pill := Panel.new()
	pill.name = "Need"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size = Vector2(96, 30)
	pill.position = Vector2(62, 22)
	pill.pivot_offset = Vector2(48, 15)
	button.add_child(pill)
	SeedBox.pic(pill, _pic(PICS + "star.png"), Rect2(8, 4, 24, 22), "Star")
	var count := HomeUi.text(pill, "", Rect2(32, 0, 58, 29), 15, SeedBox.CREAM, Palette.WOOD_INK, 0, "Count")
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var chest := SeedBox.pic(button, _pic(PICS + "chest.png"), Rect2(168, 4, 46, 42), "Chest")
	chest.pivot_offset = Vector2(23, 40)
	var place := HomeUi.text(button, str(_path.gates[index].name), Rect2(0, 62, 220, 20), 14, SeedBox.CREAM, Color("2c0f02"), 5, "Place")
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return button


## Põe cada fase e cada porteira como o jogo está agora (sem animar).
func _refresh() -> void:
	_path = GameState.yard_path()
	var here := int(_path.here)
	for i in _stages.size():
		var stage: Dictionary = _path.stages[i]
		var button := _stages[i]
		var open := bool(stage.open)
		button.set_meta("open", open)
		button.set_meta("stars", int(stage.stars))
		(button.get_node("Disc") as CanvasItem).modulate = Color.WHITE if open else Color(0.78, 0.8, 0.72, 0.9)
		(button.get_node("Icon") as CanvasItem).modulate = Color.WHITE if open else Color(0.45, 0.5, 0.42, 0.55)
		(button.get_node("Number") as CanvasItem).modulate.a = 1.0 if open else 0.6
		(button.get_node("Now") as CanvasItem).visible = i == here and int(stage.stars) == 0
		for star in 3:
			var one := button.get_node("Star_%d" % star) as CanvasItem
			one.visible = open
			one.modulate = Color.WHITE if star < int(stage.stars) else Color(0.3, 0.2, 0.1, 0.5)
	for i in _gates.size():
		var gate: Dictionary = _path.gates[i]
		var button := _gates[i]
		var state := "open" if bool(gate.open) else ("ready" if bool(gate.ready) else "shut")
		button.set_meta("state", state)
		(button.get_node("Fence") as Fence).open = 1.0 if state == "open" else 0.0
		(button.get_node("Fence") as Control).queue_redraw()
		var pill := button.get_node("Need") as Panel
		pill.visible = state != "open"
		pill.add_theme_stylebox_override("panel", SeedBox._pill(GREEN if state == "ready" else Color("6e3b1a"), 15, Color("e9ffd0") if state == "ready" else SeedBox.CREAM, 3))
		(pill.get_node("Count") as Label).text = "Abrir!" if state == "ready" else "%d/%d" % [mini(int(_path.stars), int(gate.need)), int(gate.need)]
		(button.get_node("Chest") as CanvasItem).visible = state != "open"
		(button.get_node("Place") as CanvasItem).visible = false
	(_head.find_child("PathStars", true, false) as Label).text = str(int(_path.stars))
	var goal := _head.get_node("PathGoal") as Label
	var fill := _head.get_node("GoalBar/Fill") as Control
	var room := (_head.get_node("GoalBar") as Control).size.x - 4.0
	var next := int(_path.next_gate)
	if next < 0:
		goal.text = "Todas as porteiras abertas!"
		fill.size.x = room
	else:
		var need := int(_path.gates[next].need)
		var missing := need - int(_path.stars)
		goal.text = "Abra a porteira!" if missing <= 0 else ("Falta 1 para a porteira" if missing == 1 else "Faltam %d para a porteira" % missing)
		var base := int(_path.gates[next - 1].need) if next > 0 else 0
		fill.size.x = room * clampf(float(int(_path.stars) - base) / maxf(1.0, float(need - base)), 0.0, 1.0)
	_head.set_meta("goal", goal.text)


func _put_dog(index: int) -> void:
	_dog.position = _spots[index] + Vector2(30, -58)
	_dog.set_meta("at", index)


func _scroll_to(spot_y: float, at_once: bool) -> void:
	var want := clampf(_view.size.y * 0.55 - spot_y, _view.size.y - _total, 0.0)
	if at_once or Motion.reduced:
		_track.position.y = want
		return
	var tween := _track.create_tween()
	tween.tween_property(_track, "position:y", want, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# --- Tocar ------------------------------------------------------------------------------

func _tap_stage(index: int) -> void:
	if _moved or closing or _picked:
		return
	var stage: Dictionary = _path.stages[index]
	var button := _stages[index]
	if _balloon != null and int(_balloon.get_meta("stage", -1)) == index:
		_close_balloon()
		return
	Haptics.tap()
	if not bool(stage.open):
		Motion.shake(button)
		_open_balloon(index, "Fase %d" % (index + 1), "Passe pela porteira primeiro." if _gate_before(index) else "Ganhe uma estrela na fase anterior.", "")
		return
	var text := str(stage.text)
	_open_balloon(index, "%s · nível %d" % [NAMES[stage.kind], int(stage.level)], text, "Jogar" if int(stage.stars) == 0 else "Jogar de novo")


## A fase está logo depois de uma porteira fechada?
func _gate_before(index: int) -> bool:
	var per := int(GameState.yard_path_rules().per_gate)
	return index % per == 0 and index > 0 and GameState.yard_gates_open() < index / per \
			and int(_path.stages[index - 1].stars) > 0


func _open_balloon(index: int, head: String, text: String, action: String, at: Vector2 = Vector2.INF) -> void:
	_close_balloon()
	var wide := 216.0
	var font := load(HomeUi.FONT) as Font
	var lines := maxi(1, int(ceilf(font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, wide - 44.0, 13).y / font.get_height(13)))) if text != "" else 0
	var high := 40.0 + lines * 17.0 + (52.0 if action != "" else 8.0)
	var card := Panel.new()
	card.name = "StageBalloon"
	card.set_meta("stage", index)
	card.add_theme_stylebox_override("panel", SeedBox._pill(Color("fff6dc"), 18, Color("6e3b1a"), 3))
	card.size = Vector2(wide, high)
	var spot := _spots[index] if at == Vector2.INF else at
	var above := spot.y - 44.0 - high + _track.position.y > 4.0
	card.position = Vector2(clampf(spot.x - wide / 2.0, 6.0, _track.size.x - wide - 6.0), spot.y - 46.0 - high if above else spot.y + 60.0)
	card.pivot_offset = Vector2(spot.x - card.position.x, high if above else 0.0)
	_track.add_child(card)
	_balloon = card
	HomeUi.text(card, head, Rect2(8, 8, wide - 16, 22), 16, Color("6e3b1a"), Palette.WOOD_INK, 0, "Head")
	if text != "":
		var body := HomeUi.text(card, text, Rect2(14, 32, wide - 28, lines * 17.0 + 4.0), 13, Color("7a5230"), Palette.WOOD_INK, 0, "Text")
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(wide - 28, 0)
		body.size = Vector2(wide - 28, lines * 17.0 + 4.0)
		body.position = Vector2(14, 32)
	if action != "":
		var play := _bare("StagePlay", Rect2(wide / 2.0 - 78.0, high - 50.0, 156, 42), card, _play.bind(index))
		var face := Panel.new()
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.add_theme_stylebox_override("panel", SeedBox._pill(GREEN, 20, GREEN_EDGE, 3))
		face.size = play.size
		play.add_child(face)
		HomeUi.text(face, action, Rect2(0, 0, 156, 40), 17, Color.WHITE, GREEN_EDGE, 4, "Text")
	if not Motion.reduced:
		card.scale = Vector2.ONE * 0.4
		var tween := card.create_tween()
		tween.tween_property(card, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# O balão inteiro à vista.
	var top := card.position.y + _track.position.y
	if top < 6.0:
		_track.position.y = minf(0.0, _track.position.y + 6.0 - top)
	elif top + high > _view.size.y - 6.0:
		_track.position.y = maxf(_view.size.y - _total, _track.position.y - (top + high - _view.size.y + 6.0))


func _close_balloon() -> void:
	if is_instance_valid(_balloon):
		_balloon.get_parent().remove_child(_balloon)
		_balloon.queue_free()
	_balloon = null


## Jogar a fase `index` (também é a porta dos testes).
func play_stage(index: int) -> void:
	_play(index)


func _play(index: int) -> void:
	if closing or _picked:
		return
	var stage: Dictionary = _path.stages[index]
	var kind_id := str(stage.kind)
	var problem := GameState.yard_error(kind_id)
	if problem == "":
		problem = GameState.yard_stage_error(kind_id, int(stage.level))
	if problem != "":
		Events.toast_requested.emit(problem)
		return
	Haptics.tap()
	_went = {"index": index, "stars": int(stage.stars), "here": int(_path.here), "total": int(_path.stars)}
	PlayBox.back_to_path = true
	_picked = true
	if Motion.reduced or not is_inside_tree():
		close(true)
		YardPlay.start(kind_id, "", int(stage.level))
		return
	# A fase cresce até cobrir a tela: a brincadeira abre por baixo dela.
	var cover := Panel.new()
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_theme_stylebox_override("panel", SeedBox._pill(Color("fff0c4"), 40, ROAD_EDGE, 4))
	var from := _stages[index].global_position - global_position + Vector2(6, 6)
	cover.position = from
	cover.size = Vector2(68, 68)
	cover.z_index = 9
	cover.z_as_relative = false
	add_child(cover)
	var grow := create_tween().set_parallel(true)
	grow.tween_property(cover, "position", Vector2(-20, -20), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	grow.tween_property(cover, "size", size + Vector2(40, 40), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_slide_to(_host.size.y + 24.0, 0.3, false)
	await grow.finished
	if not is_inside_tree():
		return
	await get_tree().process_frame
	YardPlay.start(kind_id, "", int(stage.level))
	_leave(true)
	var fade := create_tween()
	fade.tween_property(cover, "modulate:a", 0.0, 0.2)
	fade.tween_callback(queue_free)


func _tap_gate(index: int) -> void:
	if _moved or closing or _picked:
		return
	var button := _gates[index]
	var state := str(button.get_meta("state"))
	if state == "open":
		return
	if _balloon != null and int(_balloon.get_meta("stage", -1)) == -2 - index:
		_close_balloon()
		return
	_close_balloon()
	if state != "ready":
		Haptics.tap()
		Motion.shake(button)
		if state == "shut" and index == GameState.yard_gates_open():
			var missing := int(_path.gates[index].need) - int(_path.stars)
			_open_balloon(-2 - index, "Porteira do baú", ("Falta 1 estrela." if missing == 1 else "Faltam %d estrelas." % missing) + " Jogue de novo para ganhar mais.", "", _gate_spots[index] + Vector2(0, 4))
		else:
			_open_balloon(-2 - index, "Porteira do baú", GameState.open_yard_gate_error(index), "", _gate_spots[index] + Vector2(0, 4))
		return
	var result := GameState.open_yard_gate(index)
	if result.has("error"):
		Events.toast_requested.emit(str(result.error))
		return
	Haptics.success()
	var fence := button.get_node("Fence") as Fence
	var chest := button.get_node("Chest") as Control
	var origin := chest.global_position + chest.size / 2.0
	_refresh()
	if Motion.reduced:
		Events.items_gained.emit({}, int(result.coins), origin)
		return
	# A porteira abre, o baú pula e solta as moedas; o Tiro segue se a fase de cima já estiver aberta.
	fence.open = 0.0
	chest.visible = true
	var tween := create_tween()
	tween.tween_property(fence, "open", 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(chest, "scale", Vector2.ONE * 1.35, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: Events.items_gained.emit({}, int(result.coins), origin))
	tween.tween_property(chest, "modulate:a", 0.0, 0.3)
	tween.tween_callback(func() -> void:
		chest.visible = false
		chest.modulate.a = 1.0
		chest.scale = Vector2.ONE
		_walk_dog(int(_path.here)))


func _on_state() -> void:
	if closing or _picked or _track == null:
		return
	_refresh()


# --- A volta da brincadeira ---------------------------------------------------------------

## Voltou de uma fase: as estrelas novas saltam uma a uma, a conta sobe e o Tiro anda até a fase que abriu.
func _welcome_back() -> void:
	var went := _went
	_went = {}
	if went.is_empty():
		return
	var index := int(went.index)
	if index >= _stages.size():
		return
	var stars := int(_path.stages[index].stars)
	var before := int(went.stars)
	_scroll_to(_spots[index].y, true)
	if stars <= before:
		return
	_put_dog(mini(int(went.here), _stages.size() - 1))
	if Motion.reduced:
		_put_dog(int(_path.here))
		_scroll_to(_spots[int(_path.here)].y, true)
		return
	var button := _stages[index]
	var count := _head.find_child("PathStars", true, false) as Label
	count.text = str(int(went.total))
	var tween := create_tween()
	tween.tween_interval(0.45)
	for star in range(before, stars):
		var one := button.get_node("Star_%d" % star) as Control
		one.modulate = Color(0.3, 0.2, 0.1, 0.5)
		tween.tween_callback(func() -> void:
			one.modulate = Color.WHITE
			one.scale = Vector2.ONE * 2.2
			Haptics.tap()
			count.text = str(int(went.total) + star - before + 1)
			count.pivot_offset = count.size / 2.0
			count.scale = Vector2.ONE * 1.4
			var pop := one.create_tween().set_parallel(true)
			pop.tween_property(one, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			pop.tween_property(count, "scale", Vector2.ONE, 0.25))
		tween.tween_interval(0.26)
	tween.tween_callback(func() -> void:
		count.text = str(int(_path.stars))
		_walk_dog(int(_path.here)))


func _walk_dog(to: int) -> void:
	var from := int(_dog.get_meta("at", to))
	if to == from or not is_instance_valid(_dog):
		_pulse_ready_gate()
		return
	_dog.set_meta("at", to)
	_dog_walks = true
	var target := _spots[to] + Vector2(30, -58)
	_dog.flip_h = target.x < _dog.position.x
	var tween := _dog.create_tween()
	tween.tween_property(_dog, "position", target, clampf(_dog.position.distance_to(target) / 150.0, 0.4, 1.4))
	tween.tween_callback(func() -> void:
		_dog_walks = false
		_dog.texture = _pic(DOG % 0)
		_pulse_ready_gate())
	_scroll_to(_spots[to].y, false)


## Porteira que já dá para abrir chama a atenção.
func _pulse_ready_gate() -> void:
	for i in _gates.size():
		if str(_gates[i].get_meta("state")) == "ready":
			_scroll_to(_gate_spots[i].y, false)
			return


# --- Quadro a quadro e dedo -----------------------------------------------------------------

func _process(delta: float) -> void:
	super._process(delta)
	if closing or _track == null:
		return
	if _dog_walks:
		_dog_frame += delta * 14.0
		_dog.texture = _pic(DOG % (int(_dog_frame) % 9))
	elif not Motion.reduced:
		_dog.scale = Vector2(1.0, 1.0 + sin(_age * 3.2) * 0.035)
	if not Motion.reduced:
		for i in _stages.size():
			var now := _stages[i].get_node("Now") as Control
			if now.visible:
				now.pivot_offset = now.size / 2.0
				now.scale = Vector2.ONE * (1.0 + sin(_age * 4.0) * 0.06)
				(_stages[i].get_node("Icon") as Control).rotation = sin(_age * 2.4) * 0.18
		for gate in _gates:
			if str(gate.get_meta("state")) == "ready":
				(gate.get_node("Need") as Control).scale = Vector2.ONE * (1.0 + sin(_age * 5.0) * 0.07)
	if _drag == Vector2.INF and absf(_speed) > 4.0:
		_track.position.y = clampf(_track.position.y + _speed * delta, _view.size.y - _total, 0.0)
		_speed = lerpf(_speed, 0.0, minf(1.0, delta * 5.0))


## O dedo no caminho rola a trilha (no lugar de puxar a caixa para fechar).
func _input(event: InputEvent) -> void:
	if closing or _picked or _track == null or not _view.visible:
		return
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		if click.pressed:
			_moved = false
			_speed = 0.0
			_drag = click.position if _view.get_global_rect().has_point(click.position) else Vector2.INF
		else:
			_drag = Vector2.INF
		return
	var motion := event as InputEventMouseMotion
	if motion == null or _drag == Vector2.INF:
		return
	if not _moved and motion.position.distance_to(_drag) > SLOP:
		_moved = true
		_close_balloon()
	if _moved:
		_track.position.y = clampf(_track.position.y + motion.relative.y, _view.size.y - _total, 0.0)
		_speed = lerpf(_speed, motion.velocity.y, 0.5)


func _leave(immediate: bool) -> void:
	if Events.state_changed.is_connected(_on_state):
		Events.state_changed.disconnect(_on_state)
	super._leave(immediate)


func _on_resized() -> void:
	size = _host.size
	if not closing and not _picked:
		_place()


## O chão: grama, a estrada de areia que liga as fases e umas flores.
class Road extends Control:
	var _owner: YardPath

	func setup(path: YardPath) -> void:
		_owner = path

	func _draw() -> void:
		var spots: Array[Vector2] = []
		var gate := 0
		var per := int(GameState.yard_path_rules().per_gate)
		for i in _owner._spots.size():
			spots.append(_owner._spots[i])
			if (i + 1) % per == 0 and gate < _owner._gate_spots.size():
				spots.append(_owner._gate_spots[gate])
				gate += 1
		spots.append(Vector2(size.x / 2.0, 0.0))
		spots.insert(0, Vector2(spots[0].x, size.y))
		# Faixas de cor: cada trecho depois de uma porteira tem o seu tom.
		const TINTS: Array[Color] = [Color("a6d66a"), Color("8fcf7a"), Color("9fd8a0"), Color("c3dc74"), Color("b7e08a")]
		var bottom := size.y
		for i in _owner._gate_spots.size() + 1:
			var top := _owner._gate_spots[i].y if i < _owner._gate_spots.size() else 0.0
			draw_rect(Rect2(0, top, size.x, bottom - top), TINTS[i % TINTS.size()])
			bottom = top
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in int(size.y / 26.0):
			var at := Vector2(rng.randf_range(10.0, size.x - 10.0), rng.randf_range(0.0, size.y))
			draw_circle(at, rng.randf_range(7.0, 16.0), Color(1, 1, 1, 0.07))
			var blade := Vector2(rng.randf_range(10.0, size.x - 10.0), rng.randf_range(0.0, size.y))
			draw_line(blade, blade + Vector2(-3, -7), Color(0.2, 0.45, 0.12, 0.35), 2.0, true)
			draw_line(blade, blade + Vector2(3, -6), Color(0.2, 0.45, 0.12, 0.35), 2.0, true)
		var line := PackedVector2Array()
		for i in spots.size() - 1:
			var a := spots[i]
			var b := spots[i + 1]
			for step in 12:
				var t := step / 12.0
				var ease := t * t * (3.0 - 2.0 * t)
				line.append(Vector2(lerpf(a.x, b.x, ease), lerpf(a.y, b.y, t)))
		line.append(spots[spots.size() - 1])
		draw_polyline(line, ROAD_EDGE, 34.0, true)
		draw_polyline(line, ROAD, 26.0, true)
		for point in line:
			draw_circle(point, 13.0, ROAD)
		var bloom := YardPath._pic("res://assets/sprites/ui/marks/bloom.png")
		var fly := YardPath._pic("res://assets/sprites/ui/map/borboleta.png")
		for i in int(size.y / 150.0):
			var side := 1.0 if i % 2 == 0 else -1.0
			var y := 60.0 + i * 150.0
			var x := size.x / 2.0 + side * rng.randf_range(118.0, 140.0)
			var art := fly if i % 3 == 2 else bloom
			if art != null:
				draw_texture_rect(art, Rect2(x - 13, y, 26, 26.0 * art.get_height() / art.get_width()), false)


## A porteira: dois mourões e duas folhas de tábua que giram para abrir.
class Fence extends Control:
	var open := 0.0:
		set(value):
			open = value
			queue_redraw()

	func _draw() -> void:
		const WOOD := Color("a8672f")
		const DARK := Color("6e3b1a")
		var mid := size.x / 2.0
		for side: float in [-1.0, 1.0]:
			var post := mid + side * 96.0
			draw_set_transform(Vector2(post, 44.0), -side * open * 0.5, Vector2(1.0 - open * 0.72, 1.0))
			var leaf := Rect2(0.0 if side < 0.0 else -88.0, -22.0, 88.0, 12.0)
			for row in 2:
				var board := Rect2(leaf.position + Vector2(0, row * 20.0), leaf.size)
				draw_rect(board.grow(2.0), DARK)
				draw_rect(board, WOOD)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var pole := Rect2(post - 8.0, 8.0, 16.0, 56.0)
			draw_rect(pole.grow(2.0), DARK)
			draw_rect(pole, Color("c58140"))
			draw_circle(Vector2(post, 8.0), 10.0, DARK)
			draw_circle(Vector2(post, 8.0), 8.0, Color("d99a55"))
