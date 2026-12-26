class_name BagBalloon
extends Control
## O balão da coisa escolhida na Mochila (340×182, o mesmo das Missões): o nome e quantas tem na etiqueta, uma frase, as
## bolinhas do que dá para fazer com ela, um botão só, as setas para a vizinha e o X. Serve também para "Ampliar" (a barra de
## lugares ou os materiais no lugar das bolinhas). Só mostra: quem faz é a `BagPage`.
##
## Conteúdo: {name, count, acts: [as do `BagModel.acts`], note, arrows, bar: [de, para, cor] ou [], coin: preço ou -1}

signal chosen(index: int)
signal action(index: int)
signal turned(direction: int)
signal closed

const SIZE := Vector2(340.0, 182.0)
const LANE := Rect2(12.0, 45.0, 316.0, 68.0)
const STEP := 62.0
const PX := 52.0
const LANE_PAD := 6.0
const TEXTS: Array[int] = [23, 21, 19, 17]
const LONG: Array[int] = [18, 17, 16, 15, 14]
const RED := Color("b3341f")

var content: Dictionary = {}
var current := 0
var _anim := HomeAnim.new()
var _holder := Control.new()
var _inside := Control.new()
var _text: Label
var _lane := Control.new()
var _rail := Control.new()
var _sockets: Array[Button] = []
var _bar := BagSpace.Bar.new()
var _go: Button
var _coin: TextureRect
var _prev: Button
var _next: Button
var _close: Button
var _tag: Panel
var _tag_name: Label
var _tag_count: Label
var _slide := 0.0
var _slide_max := 0.0
var _drag_x := INF
var _drag_from := 0.0
var _dragged := false


func _init() -> void:
	name = "BagBalloon"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	add_child(_anim)
	_holder.name = "BalloonHolder"
	_holder.mouse_filter = Control.MOUSE_FILTER_PASS
	_holder.size = SIZE
	_holder.pivot_offset = Vector2(SIZE.x / 2.0, 0.0)
	add_child(_holder)
	var art := MissionBalloon._picture(TextureRect.new(), _holder, "BalloonArt")
	art.texture = MissionBalloon.BALLOON
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.position = -Vector2.ONE * 12.0
	art.size = SIZE + Vector2.ONE * 24.0
	_inside.name = "BalloonInside"
	_inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inside.size = SIZE
	_holder.add_child(_inside)
	_text = HomeUi.text(_inside, "", Rect2(), 23, Palette.WOOD_INK, Palette.WOOD_INK, 0, "BalloonText")
	_lane.name = "Sockets"
	_lane.clip_contents = true
	_lane.mouse_filter = Control.MOUSE_FILTER_PASS
	_lane.position = LANE.position
	_lane.size = LANE.size
	_lane.gui_input.connect(_lane_input)
	_inside.add_child(_lane)
	_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lane.add_child(_rail)
	_bar.name = "PlacesBar"
	_bar.position = Vector2(38.0, 70.0)
	_bar.size = Vector2(264.0, 20.0)
	_inside.add_child(_bar)
	_go = _button("BagGo", Rect2(91.0, 114.0, 158.0, 56.0), _inside)
	var go_art := MissionBalloon._picture(TextureRect.new(), _go, "Art")
	go_art.size = _go.size
	go_art.stretch_mode = TextureRect.STRETCH_SCALE
	HomeUi.text(_go, "", Rect2(0.0, 0.0, 158.0, 53.0), 23, Color.WHITE, Color("8a3f00"), 3, "Caption")
	_coin = MissionBalloon._picture(TextureRect.new(), _go, "Coin")
	_coin.texture = load("res://assets/sprites/ui/missions/coin.png")
	_coin.size = Vector2(29.0, 29.0)
	_go.pressed.connect(func() -> void: action.emit(current))
	_prev = _arrow("BagPrev", Vector2(20.0, 119.0), true)
	_prev.pressed.connect(func() -> void: turned.emit(-1))
	_next = _arrow("BagNext", Vector2(274.0, 119.0), false)
	_next.pressed.connect(func() -> void: turned.emit(1))
	var tail := MissionBalloon._picture(TextureRect.new(), _holder, "BalloonTail")
	tail.texture = MissionBalloon.TAIL
	tail.position = Vector2(174.0, -13.0)
	tail.size = Vector2(32.0, 18.0)
	_tag = HomeUi.patch(_holder, Rect2(22.0, -15.0, 60.0, 27.0), Palette.WOOD_INK, 14)
	_tag.name = "BalloonName"
	_tag_name = HomeUi.text(_tag, "", Rect2(), 17, Palette.WOOD_CREAM, Palette.WOOD_INK, 0, "ItemTitle")
	_tag_count = HomeUi.text(_tag, "", Rect2(), 17, MissionBalloon.GOLD_TEXT, Palette.WOOD_INK, 0, "ItemCount")
	_close = _button("CloseButton", Rect2(299.0, -22.0, 48.0, 48.0), _holder)
	var cross := MissionBalloon._picture(TextureRect.new(), _close, "Art")
	cross.texture = CookV2.file_texture("res://assets/sprites/ui/cook_v2/cv_close.png")
	cross.position = Vector2(3.0, 3.0)
	cross.size = Vector2(42.0, 42.0)
	_close.pressed.connect(func() -> void: closed.emit())


static func _button(node_name: String, rect: Rect2, host: Control) -> Button:
	var button := Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	button.position = rect.position
	button.size = rect.size
	button.pivot_offset = rect.size / 2.0
	for style: String in ["normal", "hover", "disabled", "focus", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	Motion.press(button)
	host.add_child(button)
	return button


func _arrow(node_name: String, at: Vector2, mirrored: bool) -> Button:
	var button := _button(node_name, Rect2(at, Vector2(46.0, 46.0)), _inside)
	var picture := MissionBalloon._picture(TextureRect.new(), button, "Art")
	picture.texture = load("res://assets/sprites/ui/cook_v2/cv_arrow.png")
	picture.position = Vector2.ONE
	picture.size = Vector2(44.0, 44.0)
	picture.flip_h = mirrored
	return button


# --- O que a tela pede -------------------------------------------------------------------------------------------

## `direction` 0: troca no lugar; 1 ou -1: o de antes sai por um lado e o novo entra pelo outro.
func set_content(next: Dictionary, direction: int = 0) -> void:
	content = next
	if not visible:
		visible = true
		_put()
		_open()
		return
	if direction == 0 or Motion.reduced:
		_put()
		return
	_anim.run(&"turn", 130.0, func(p: float) -> void:
		_inside.position.x = -70.0 * direction * p
		_inside.modulate.a = 1.0 - p, HomeAnim.EASE_IN, 0.0, func() -> void:
		_put()
		_anim.run(&"turn", 240.0, func(p: float) -> void:
			_inside.position.x = 70.0 * direction * (1.0 - p)
			_inside.modulate.a = p))


func _open() -> void:
	_anim.stop(&"leave")
	_inside.position.x = 0.0
	_inside.modulate.a = 1.0
	_anim.run(&"open", 380.0, func(p: float) -> void:
		var at := [0.0, 0.68, 1.0]
		_holder.position.y = float(HomeAnim.keys(at, [50.0, -5.0, 0.0], p))
		_holder.scale = Vector2.ONE * float(HomeAnim.keys(at, [0.86, 1.02, 1.0], p))
		_holder.modulate.a = minf(1.0, p / 0.4))


func leave() -> void:
	if not visible or _anim.busy(&"leave"):
		return
	_anim.stop(&"open")
	_anim.run(&"leave", 190.0, func(p: float) -> void:
		_holder.position.y = 50.0 * p
		_holder.scale = Vector2.ONE * lerpf(1.0, 0.86, p)
		_holder.modulate.a = 1.0 - p, HomeAnim.EASE_IN, 0.0, func() -> void: visible = false)


func leaving() -> bool:
	return _anim.busy(&"leave")


## Escolhe uma bolinha: a frase e o botão mudam.
func choose(index: int, animate: bool = true) -> void:
	var acts: Array = content.get("acts", [])
	if acts.is_empty():
		return
	current = clampi(index, 0, acts.size() - 1)
	var act: Dictionary = acts[current]
	for i in _sockets.size():
		var on := i == current
		var art := _sockets[i].get_node("Art") as TextureRect
		var pad := 10.0 if on else 2.0
		art.texture = MissionBalloon.SLOT_NOW if on else MissionBalloon.SLOT
		art.position = -Vector2.ONE * pad
		art.size = Vector2.ONE * (PX + pad * 2.0)
	if not bool(content.get("fixed", false)):
		_say(str(act.text))
		_dress(str(act.btn), bool(act.green), -1)
	if animate:
		var y := _text.position.y
		_anim.run(&"text", 170.0, func(p: float) -> void:
			_text.position.y = y + 7.0 * (1.0 - p)
			_text.modulate.a = p)
		_anim.run(_go, 200.0, func(p: float) -> void:
			_go.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [0.93, 1.04, 1.0], p)))
		var socket := _sockets[current]
		_anim.run(socket, 260.0, func(p: float) -> void:
			if is_instance_valid(socket):
				socket.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.35, 0.7, 1.0], [1.0, 1.22, 0.94, 1.0], p)))
		if _slide_max > 0.0:
			_anim.to(self, ^"_slide", clampf(current * STEP - LANE.size.x / 2.0 + PX / 2.0, 0.0, _slide_max), 250.0)
			_anim.run(&"rail", 260.0, func(_p: float) -> void: _place_rail(), HomeAnim.LINEAR)
	chosen.emit(current)


## Só a quantidade mudou.
func recount(amount: int) -> void:
	content["count"] = amount
	_put_tag()
	_tag.pivot_offset = _tag.size / 2.0
	_anim.run(&"tag", 260.0, func(p: float) -> void:
		_tag.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.35, 0.7, 1.0], [1.0, 1.12, 0.97, 1.0], p)))


## O botão treme: faltou moeda ou material.
func refuse() -> void:
	_anim.run(_go, 260.0, func(p: float) -> void:
		_go.scale = Vector2.ONE
		_go.position.x = 91.0 + float(HomeAnim.keys([0.0, 0.25, 0.5, 0.75, 1.0], [0.0, -7.0, 7.0, -5.0, 0.0], p)))


func go_point() -> Vector2:
	return _go.get_global_rect().get_center()


func _say(text: String) -> void:
	var alone: bool = (content.get("acts", []) as Array).is_empty() and (content.get("bar", []) as Array).is_empty()
	var one := HomeText.width_of(text, TEXTS[-1]) <= 306.0
	if one and not alone:
		HomeText.fit(_text, text, 306.0, TEXTS, 1)
		_text.position = Vector2(17.0, 12.0)
		_text.size = Vector2(306.0, 32.0)
	else:
		HomeText.fit(_text, text, 296.0, LONG if not alone else ([22, 20, 18, 17] as Array[int]), 2 if not alone else 4)
		_text.add_theme_constant_override("line_spacing", -4 if not alone else -1)
		_text.position = Vector2(22.0, 8.0 if not alone else 22.0)
		_text.size = Vector2(296.0, 40.0 if not alone else 84.0)


func _dress(caption: String, green: bool, coin: int) -> void:
	_go.visible = caption != "" or coin >= 0
	_go.scale = Vector2.ONE
	(_go.get_node("Art") as TextureRect).texture = MissionBalloon.GO_GREEN if green else MissionBalloon.GO_ORANGE
	var label := _go.get_node("Caption") as Label
	label.theme = HomeUi.theme(23, Color.WHITE, Color("2f6a08") if green else Color("8a3f00"), 3)
	label.text = caption if coin < 0 else str(coin)
	_coin.visible = coin >= 0
	label.position.x = 0.0
	if coin >= 0:
		var wide := HomeText.width_of(label.text, 23)
		var left := (158.0 - (29.0 + 8.0 + wide)) / 2.0
		_coin.position = Vector2(left, 11.0)
		label.position.x = 18.5
	_go.set_meta("green", green)


func _put() -> void:
	_text.modulate.a = 1.0
	_go.position.x = 91.0
	var acts: Array = content.get("acts", [])
	for socket: Button in _sockets:
		_rail.remove_child(socket)
		socket.queue_free()
	_sockets.clear()
	var wide := acts.size() * STEP - (STEP - PX)
	_slide = 0.0
	_slide_max = maxf(0.0, wide + LANE_PAD * 2.0 - LANE.size.x)
	for i in acts.size():
		var socket := _socket(acts[i], i)
		socket.position = Vector2(i * STEP + (LANE_PAD if _slide_max > 0.0 else (LANE.size.x - wide) / 2.0), 5.0)
		_sockets.append(socket)
	_place_rail()
	var bar: Array = content.get("bar", [])
	_bar.visible = not bar.is_empty() and acts.is_empty()
	if _bar.visible:
		_bar.places = int(bar[1])
		_bar.free = int(bar[1]) - int(bar[0])
		var whole := float(bar[0]) / float(bar[1])
		_anim.run(&"places", 450.0, func(p: float) -> void:
			_bar.parts = [["now", bar[2], whole * p]]
			_bar.queue_redraw(), [0.3, 1.2, 0.5, 1.0], 260.0)
	var arrows := bool(content.get("arrows", false))
	_prev.visible = arrows
	_next.visible = arrows
	_put_tag()
	current = 0
	if bool(content.get("fixed", false)) or acts.is_empty():
		_say(str(content.get("note", "")))
		_dress(str(content.get("btn", "")), bool(content.get("green", false)), int(content.get("coin", -1)))
	if not acts.is_empty() and not bool(content.get("fixed", false)):
		choose(int(content.get("start", 0)), false)


func _put_tag() -> void:
	var amount := int(content.get("count", 0))
	var count := str(amount) if amount > 1 else ""
	var full := str(content.name)
	var px := 17
	var wide := 0.0
	for candidate: int in [17, 16, 15, 14, 13]:
		px = candidate
		wide = HomeText.width_of(full, px)
		if wide + (0.0 if count == "" else 7.0 + HomeText.width_of(count, px)) <= 226.0:
			break
	var tall := 27.0
	if wide + (0.0 if count == "" else 7.0 + HomeText.width_of(count, px)) > 226.0:
		# Nome enorme de prato: duas linhas, com a etiqueta subindo o que cresceu.
		var plan := HomeText.fit(_tag_name, full, 204.0, [14, 13, 12] as Array[int], 2)
		px = int(plan.px)
		wide = float(plan.width)
		tall = 40.0
	else:
		HomeUi.resize(_tag_name, px)
		_tag_name.text = full
	HomeUi.resize(_tag_count, px)
	_tag_name.position = Vector2(13.0, 0.0)
	_tag_name.size = Vector2(ceilf(wide), tall)
	var x := 13.0 + _tag_name.size.x
	_tag_count.visible = count != ""
	if count != "":
		_tag_count.text = count
		_tag_count.position = Vector2(x + 7.0, 0.0)
		_tag_count.size = Vector2(ceilf(HomeText.width_of(count, px)), tall)
		x += 7.0 + _tag_count.size.x
	_tag.position.y = -15.0 - (tall - 27.0)
	_tag.size = Vector2(x + 13.0, tall)


func _socket(act: Dictionary, index: int) -> Button:
	var socket := _button(str(act.node), Rect2(0.0, 0.0, PX, PX), _rail)
	socket.mouse_filter = Control.MOUSE_FILTER_PASS
	socket.button_mask = 0  # o toque é da fileira (ela também rola); `pressed` fica para teclado e testes
	socket.tooltip_text = str(act.text)
	var art := MissionBalloon._picture(TextureRect.new(), socket, "Art")
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture = MissionBalloon.SLOT
	art.position = -Vector2.ONE * 2.0
	art.size = Vector2.ONE * (PX + 4.0)
	var icon := MissionBalloon._picture(TextureRect.new(), socket, "Icon")
	var inset := 5.0 if bool(act.get("face", false)) else 8.0
	MissionBalloon._show_art(icon, act.icon, Rect2(inset, inset, PX - inset * 2.0, PX - inset * 2.0))
	if str(act.get("pill", "")) != "":
		var short := bool(act.get("short", false))
		var pill := HomeUi.patch(socket, Rect2(), RED if short else Palette.WOOD_INK, 9)
		pill.name = "Pill"
		var wide := maxf(22.0, ceilf(HomeText.width_of(str(act.pill), 12)) + 12.0)
		pill.size = Vector2(wide, 17.0)
		pill.position = Vector2((PX - wide) / 2.0, PX - 11.0)
		HomeUi.text(pill, str(act.pill), Rect2(0.0, 0.0, wide, 17.0), 12, Palette.WOOD_CREAM, Palette.WOOD_INK, 0, "Count")
	socket.pressed.connect(choose.bind(index))
	return socket


# --- A fileira que rola -------------------------------------------------------------------------------------------

func _place_rail() -> void:
	_rail.position.x = -_slide


func _lane_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_lane.accept_event()
		_lane_press(event.position) if event.pressed else _lane_release(event.position)
	elif event is InputEventScreenDrag:
		_lane_move(event.position.x)
	elif event.device == InputEvent.DEVICE_ID_EMULATION:
		_lane.accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_lane.accept_event()
		_lane_press(event.position) if event.pressed else _lane_release(event.position)
	elif event is InputEventMouseMotion:
		_lane_move(event.position.x)


func _lane_press(at: Vector2) -> void:
	_drag_x = at.x
	_drag_from = _slide
	_dragged = false


func _lane_move(x: float) -> void:
	if _drag_x == INF:
		return
	var moved := x - _drag_x
	if absf(moved) > 6.0:
		_dragged = true
	if _dragged and _slide_max > 0.0:
		_anim.stop([get_instance_id(), ^"_slide"])
		_anim.stop(&"rail")
		_slide = clampf(_drag_from - moved, 0.0, _slide_max)
		_place_rail()


func _lane_release(at: Vector2) -> void:
	if _drag_x == INF:
		return
	_drag_x = INF
	if _dragged:
		return
	for i in _sockets.size():
		if Rect2(_rail.position + _sockets[i].position - Vector2(5.0, 5.0), Vector2(PX + 10.0, PX + 14.0)).has_point(at):
			Haptics.tap()
			choose(i)
			return


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_drag_x = INF
