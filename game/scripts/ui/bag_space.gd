class_name BagSpace
extends Control
## A faixa do alto da Mochila (344×58): o lugar, quanto ainda cabe e a barra em que cada cor é uma coisa e cada bolinha clara
## é um lugar livre. Com presentes esperando, vira a faixa dourada "Chegaram N coisas!". Só mostra: a `BagPage` decide.

signal bigger   # Ampliar
signal store    # Guardar

const SIZE := Vector2(344.0, 58.0)
const TEXTS: Array[int] = [18, 17, 16, 15, 14]
const NUMBER := 22
const RED := Color("c8321c")
const GREEN := Color("3f8a12")
const DOTS_UP_TO := 60
const BEAT := 1.05


## A barra: a cama, um pedaço por coisa, as bolinhas dos lugares livres e o aro.
class Bar extends Control:
	var parts: Array = []   # [[item, cor, quanto (0 a 1)]]
	var places := 1
	var free := 0
	var picked := ""
	const EMPTY := Color("b48a5e")  # mais escura que ovo, leite e petisco: o vazio nunca parece cheio
	var _bed := UiKit.surface(EMPTY, 9)
	var _ring := UiKit.surface(Color.WHITE, 10)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ring.draw_center = false
		_ring.border_color = Color("6a3214")
		_ring.set_border_width_all(2)

	func _draw() -> void:
		draw_style_box(_bed, Rect2(Vector2.ZERO, size))
		draw_rect(Rect2(4.0, 0.0, size.x - 8.0, 3.0), Color(0.35, 0.16, 0.04, 0.2))
		var x := 0.0
		for i in parts.size():
			var wide := float(parts[i][2]) * size.x
			if wide <= 0.2:
				continue
			var tone: Color = parts[i][1]
			if picked != "" and picked != str(parts[i][0]):
				tone = tone.lerp(EMPTY, 0.72)
			var piece := StyleBoxFlat.new()
			piece.bg_color = tone
			piece.corner_detail = 5
			if x < 1.0:
				piece.corner_radius_top_left = 8
				piece.corner_radius_bottom_left = 8
			if x + wide > size.x - 1.0:
				piece.corner_radius_top_right = 8
				piece.corner_radius_bottom_right = 8
			draw_style_box(piece, Rect2(x, 0.0, minf(wide, size.x - x), size.y))
			var inside := Rect2(x + (4.0 if x < 1.0 else 0.0), 2.0, maxf(0.0, wide - (4.0 if x < 1.0 else 0.0)), 3.0)
			draw_rect(inside, Color(1.0, 1.0, 1.0, 0.36 if picked in ["", str(parts[i][0])] else 0.1))
			x += wide
			if wide > 3.0 and x < size.x - 2.0:
				draw_rect(Rect2(x - 1.5, 0.0, 1.5, size.y), Color(0.35, 0.16, 0.04, 0.35))
		if places <= BagSpace.DOTS_UP_TO and free > 0:
			var step := size.x / places
			var dot := minf(2.1, step * 0.3)
			for i in free:
				var at := size.x - (i + 0.5) * step
				if at - dot > x + 1.0:
					draw_circle(Vector2(at, size.y / 2.0), dot, Color(1.0, 0.98, 0.92, 0.95), true, -1.0, true)
		draw_style_box(_ring, Rect2(-2.0, -2.0, size.x + 4.0, size.y + 4.0))


var _anim := HomeAnim.new()
var _space := Control.new()
var _gift := Control.new()
var _gift_on := false
var _balloon: NinePatchRect
var _tint := Control.new()
var _icon: TextureRect
var _tag: Panel
var _tag_text: Label
var _inside := Control.new()
var _text: Label
var _number: Label
var _bar := Bar.new()
var _go: Button
var _gift_box: TextureRect
var _gift_text: Label
var _gift_go: Button
var _tone := Color.WHITE
var _state: Dictionary = {}
var _clock := 0.0


func _init() -> void:
	name = "BagSpace"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_anim)
	for layer: Control in [_space, _gift]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.size = SIZE
		layer.pivot_offset = SIZE / 2.0
		add_child(layer)
	_space.name = "Space"
	_gift.name = "PendingGifts"
	_gift.visible = false
	_balloon = _strip(_space, Color.WHITE)
	_tint.name = "Tint"
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.size = SIZE
	_tint.draw.connect(func() -> void:
		var side := UiKit.surface(_tone, 17)
		side.corner_radius_top_right = 26
		side.corner_radius_bottom_right = 26
		_tint.draw_style_box(side, Rect2(4.0, 4.0, 70.0, 49.0)))
	_space.add_child(_tint)
	_icon = MissionBalloon._picture(TextureRect.new(), _space, "DepotIcon")
	_icon.position = Vector2(10.0, -15.0)
	_icon.size = Vector2(58.0, 66.0)
	_icon.pivot_offset = Vector2(29.0, 66.0)
	_inside.name = "Inside"
	_inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_space.add_child(_inside)
	_text = HomeUi.text(_inside, "", Rect2(), 18, Palette.WOOD_INK, Palette.WOOD_INK, 0, "SpaceText")
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_number = HomeUi.text(_inside, "", Rect2(), NUMBER, GREEN, Palette.WOOD_INK, 0, "SpaceNumber")
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_bar.name = "SpaceBar"
	_inside.add_child(_bar)
	_go = _button(_space, "ExpandStorage", Rect2(248.0, 6.0, 89.0, 46.0), MissionBalloon.GO_ORANGE, "Ampliar", 17, Color("8a3f00"))
	_go.pressed.connect(func() -> void: bigger.emit())
	_tag = HomeUi.patch(_space, Rect2(12.0, 46.0, 60.0, 22.0), Palette.WOOD_INK, 11)
	_tag.name = "SpaceTag"
	_tag_text = HomeUi.text(_tag, "", Rect2(), 14, Palette.WOOD_CREAM, Palette.WOOD_INK, 0, "DepotName")
	_strip(_gift, Color(1.0, 0.89, 0.47))
	_gift_box = MissionBalloon._picture(TextureRect.new(), _gift, "GiftBox")
	_gift_box.texture = load("res://assets/sprites/ui/missions/gift.png")
	_gift_box.position = Vector2(10.0, -14.0)
	_gift_box.size = Vector2(62.0, 68.0)
	_gift_box.pivot_offset = Vector2(31.0, 68.0)
	_gift_text = HomeUi.text(_gift, "", Rect2(80.0, 3.0, 158.0, 49.0), 18, Palette.WOOD_INK, Palette.WOOD_INK, 0, "GiftsTitle")
	_gift_go = _button(_gift, "StoreGifts", Rect2(245.0, 6.0, 92.0, 46.0), MissionBalloon.GO_GREEN, "Guardar", 18, Color("2f6a08"))
	_gift_go.pressed.connect(func() -> void: store.emit())


static func _strip(host: Control, tone: Color) -> NinePatchRect:
	var art := NinePatchRect.new()
	art.name = "Balloon"
	art.texture = HomeUi.tex("nova_strip")
	for side: String in ["left", "right", "top", "bottom"]:
		art.set("patch_margin_" + side, SpeakerStrip.BALLOON_MARGIN)
	art.scale = Vector2.ONE / 3.0
	art.position = -Vector2.ONE * SpeakerStrip.BALLOON_PAD
	art.size = (SIZE + Vector2.ONE * SpeakerStrip.BALLOON_PAD * 2.0) * 3.0
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.self_modulate = tone
	host.add_child(art)
	return art


static func _button(host: Control, node_name: String, rect: Rect2, art: Texture2D, caption: String, px: int, edge: Color) -> Button:
	var button := BagUi.plain_button(func() -> void: pass)
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2.ZERO
	button.position = rect.position
	button.size = rect.size
	button.pivot_offset = rect.size / 2.0
	var picture := MissionBalloon._picture(TextureRect.new(), button, "Art")
	picture.texture = art
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.size = rect.size
	HomeUi.text(button, caption, Rect2(0.0, -1.0, rect.size.x, rect.size.y), px, Color.WHITE, edge, 3, "Caption")
	host.add_child(button)
	return button


# --- O que a tela pede -----------------------------------------------------------------------------------------

## {depot, used, places, items: [[id, quantidade]], picked: "" ou item, can_grow, can_pay, waiting: coisas que não couberam}.
func set_space(state: Dictionary, animate: bool = true) -> void:
	if state == _state:
		return
	var before := _state
	_state = state.duplicate(true)
	var depot := str(state.depot)
	var other := str(before.get("depot", "")) != depot
	var limited := int(state.places) > 0
	var places := int(state.places)
	var used := int(state.used)
	var left := places - used
	var full := limited and left <= 0
	var tight := limited and not full and left <= places * 0.15
	var picked := str(state.picked)
	_go.visible = bool(state.can_grow) and picked == ""
	var pays := bool(state.get("can_pay", false))  # verde: já dá para pagar
	(_go.get_node("Art") as TextureRect).texture = MissionBalloon.GO_GREEN if pays else MissionBalloon.GO_ORANGE
	(_go.get_node("Caption") as Label).add_theme_color_override("font_outline_color", Color("2f6a08") if pays else Color("8a3f00"))
	(_go.get_node("Caption") as Label).text = "Ampliar" if bool(state.get("built", true)) else "Construir"
	HomeUi.resize(_go.get_node("Caption") as Label, 17 if bool(state.get("built", true)) else 15)
	_inside.position = Vector2(84.0, 3.0)
	_inside.size = Vector2((SIZE.x - 101.0 if _go.visible else SIZE.x - 14.0) - 84.0, 49.0)
	_balloon.self_modulate = Color(1.0, 0.86, 0.79) if full and picked == "" else Color.WHITE
	_tone = BagModel.skin(depot).tint
	_tint.queue_redraw()
	var words := ""
	var number := ""
	var tail := ""
	if picked != "":
		var amount := 0
		for pair: Array in state.items:
			if str(pair[0]) == picked:
				amount = int(pair[1])
		if amount <= 0:
			words = "Você ainda não tem"
		elif limited:
			words = "Ocupa "
			number = str(amount)
			tail = " de %d lugares" % places
		else:
			words = "Você tem "
			number = str(amount)
	elif not limited:
		words = "Aqui sempre cabe mais"
	elif full:
		words = "Lotado!"
		if int(state.waiting) > 0:
			words = "Lotado! %d esperando" % int(state.waiting)
	else:
		words = "Só cabem mais " if tight else ("Cabem mais " if left > 1 else "Cabe mais ")
		number = str(left)
	_say(words, number, tail, RED if full and picked == "" else Palette.WOOD_INK, RED if tight and picked == "" else GREEN, not limited)
	_bar.visible = limited
	_bar.position = Vector2(2.0, 27.0)
	_bar.size = Vector2(_inside.size.x - 4.0, 17.0)
	_bar.picked = picked
	_fill(state, animate and not other and not before.is_empty())
	if other:
		_icon.texture = BagModel.depot_icon(depot)
		_tag_text.text = BagModel.depot_name(depot)
		var wide := ceilf(HomeText.width_of(_tag_text.text, 14)) + 22.0
		_tag.size = Vector2(wide, 22.0)
		_tag.pivot_offset = _tag.size / 2.0
		_tag_text.size = _tag.size
		if animate and not before.is_empty():
			_arrive()
	elif animate and not before.is_empty() and (before.used != state.used or before.places != state.places or before.picked != state.picked):
		_anim.run(&"words", 180.0, func(p: float) -> void:
			for label: Label in [_text, _number]:
				label.modulate.a = p
			_text.position.y = float(_text.get_meta("y")) + 7.0 * (1.0 - p))
	_wake()


func _say(words: String, number: String, tail: String, tone: Color, count_tone: Color, alone: bool) -> void:
	var room := _inside.size.x
	var px := TEXTS[0]
	for candidate: int in TEXTS:
		px = candidate
		if HomeText.width_of(words + tail, px) + (0.0 if number == "" else HomeText.width_of(number, px + 4)) <= room:
			break
	var y := 11.0 if alone else 0.0
	for label: Label in [_text, _number]:
		label.modulate.a = 1.0
	_text.theme = HomeUi.theme(px, tone)
	_number.theme = HomeUi.theme(px + 4, count_tone)
	_number.visible = number != ""
	var first := ceilf(HomeText.width_of(words, px))
	_text.text = words
	_text.position = Vector2(0.0, y)
	_text.size = Vector2(room, 27.0)
	_text.set_meta("y", y)
	_number.text = number
	_number.position = Vector2(first, y - 0.5)
	_number.size = Vector2(ceilf(HomeText.width_of(number, px + 4)), 27.0)
	var after := _inside.get_node_or_null("SpaceTail") as Label
	if after == null:
		after = HomeUi.text(_inside, "", Rect2(), px, tone, Palette.WOOD_INK, 0, "SpaceTail")
		after.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	after.visible = tail != ""
	after.theme = HomeUi.theme(px, tone)
	after.text = tail
	after.position = Vector2(first + _number.size.x, y)
	after.size = Vector2(room, 27.0)


## Os pedaços crescem ou encolhem até o tamanho novo.
func _fill(state: Dictionary, animate: bool) -> void:
	var places := maxi(int(state.places), int(state.used))
	var target := {}
	for pair: Array in state.items:
		target[str(pair[0])] = float(pair[1]) / maxf(1.0, places)
	var old := {}
	for piece: Array in _bar.parts:
		old[str(piece[0])] = float(piece[2])
	var order: Array[String] = []
	order.assign((state.items as Array).map(func(pair: Array) -> String: return str(pair[0])))
	for id: String in old:
		if id not in order:
			order.append(id)
	_bar.places = maxi(1, places)
	_bar.free = maxi(0, int(state.places) - int(state.used))
	var tones := {}
	for id: String in order:
		tones[id] = BagModel.color(id)
	var put := func(p: float) -> void:
		_bar.parts = order.map(func(id: String) -> Array:
			return [id, tones[id], lerpf(float(old.get(id, 0.0)) if animate else float(target.get(id, 0.0)), float(target.get(id, 0.0)), p)]) \
			.filter(func(piece: Array) -> bool: return float(piece[2]) > 0.0)
		_bar.queue_redraw()
	if animate:
		_anim.run(&"bar", 450.0, put, [0.3, 1.2, 0.5, 1.0])
	else:
		_anim.stop(&"bar")
		put.call(1.0)


## Outro lugar: o desenho sobe de dentro da faixa e o texto entra.
func _arrive() -> void:
	_anim.run(&"icon", 300.0, func(p: float) -> void:
		var at := [0.0, 0.6, 1.0]
		_icon.position.y = -15.0 + float(HomeAnim.keys(at, [34.0, -5.0, 0.0], p))
		_icon.scale = Vector2.ONE * float(HomeAnim.keys(at, [0.7, 1.06, 1.0], p))
		_icon.modulate.a = float(HomeAnim.keys(at, [0.0, 1.0, 1.0], p)))
	_anim.run(&"inside", 220.0, func(p: float) -> void:
		_inside.position.y = 3.0 + 12.0 * (1.0 - p)
		_inside.modulate.a = p)
	_anim.run(&"tag", 240.0, func(p: float) -> void:
		_tag.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.6, 1.08, 1.0], p)))


## A barra dá um pulo (acabou de crescer).
func cheer() -> void:
	_bar.pivot_offset = _bar.size / 2.0
	_anim.run(&"cheer", 420.0, func(p: float) -> void:
		_bar.scale = HomeAnim.keys([0.0, 0.4, 1.0], [Vector2.ONE, Vector2(1.06, 1.3), Vector2.ONE], p))


## Faltou algo: a faixa treme de leve.
func nudge() -> void:
	_anim.run(&"nudge", 260.0, func(p: float) -> void:
		_go.position.x = 248.0 + float(HomeAnim.keys([0.0, 0.25, 0.5, 0.75, 1.0], [0.0, -5.0, 5.0, -3.0, 0.0], p)))


## Presentes esperando: a faixa dourada no lugar da outra. 0 = nada esperando.
func set_gifts(total: int, animate: bool = true) -> void:
	var on := total > 0
	if on:  # saindo, a frase fica como estava
		_gift_text.text = "Chegou 1 coisa!" if total == 1 else "Chegaram %d coisas!" % total
	if on == _gift_on:
		return
	_gift_on = on
	_wake.call_deferred()
	if not animate or Motion.reduced:
		_anim.stop(&"gift")
		_anim.stop(&"space")
		for layer: Control in [_space, _gift]:
			layer.visible = (layer == _gift) == on
			layer.modulate.a = 1.0
			layer.scale = Vector2.ONE
		return
	# Uma sai, depois a outra entra, no mesmo lugar: nunca as duas, nem por cima das moedas.
	var out := _space if on else _gift
	var into := _gift if on else _space
	into.visible = true
	into.modulate.a = 0.0
	_anim.run(&"space", 150.0, func(p: float) -> void:
		out.scale = Vector2.ONE * lerpf(1.0, 0.94, p)
		out.modulate.a = 1.0 - p, HomeAnim.EASE_OUT, 0.0, func() -> void:
			out.visible = false
			out.scale = Vector2.ONE)
	_anim.run(&"gift", 380.0, func(p: float) -> void:
		into.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.86, 1.04, 1.0], p))
		into.modulate.a = minf(1.0, p * 3.0), HomeAnim.EASE_OUT, 150.0)


## De onde as coisas saem voando ao guardar (na tela).
func gift_point() -> Vector2:
	return _gift_box.get_global_rect().get_center()


func gift_jump() -> void:
	_anim.run(&"box", 300.0, func(p: float) -> void: _gift_box.scale = BagCell.squash(p))


func _wake() -> void:
	var full := int(_state.get("places", 0)) > 0 and int(_state.get("places", 0)) - int(_state.get("used", 0)) <= int(_state.get("places", 0)) * 0.15
	set_process(is_visible_in_tree() and not Motion.reduced and (_gift.visible or (full and _go.visible)))
	if not is_processing():
		_go.scale = Vector2.ONE


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _go != null:
		_wake()


## Lotado, o Ampliar chama; com presentes, a caixinha balança e o Guardar chama.
func _process(delta: float) -> void:
	_clock += delta
	var p := fmod(_clock, BEAT) / BEAT
	var beat := Vector2.ONE * float(HomeAnim.keys([0.0, 0.5, 1.0], [1.0, 1.07, 1.0], p, HomeAnim.EASE_IN_OUT))
	if _gift.visible:
		if not _gift_go.button_pressed:
			_gift_go.scale = beat
		if not _anim.busy(&"box"):
			var turn := fmod(_clock, 1.5) / 1.5
			_gift_box.rotation_degrees = float(HomeAnim.keys([0.0, 0.5, 0.58, 0.66, 0.74, 0.82, 1.0], [0.0, 0.0, -6.0, 6.0, -4.0, 3.0, 0.0], turn))
	elif _go.visible and not _go.button_pressed:
		_go.scale = beat
