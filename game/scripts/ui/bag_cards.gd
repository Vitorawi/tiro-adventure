class_name BagCards
extends Control
## Os cartões de baixo da Mochila, um por lugar: o próprio cartão é o medidor (a cor sobe conforme enche) e treme com o "!"
## quando lota. Tocar leva até o lugar.

signal picked(depot: String)

const HEIGHT := 80.0
const FRAME_PAD := 10.0 / 64.0


## Um cartão. O quadro de madeira é o mesmo dos cuidados da tela do Tiro.
class Card extends Button:
	var depot := ""
	var px := 58.0
	var level := 0.0
	var shown := 0.0
	var full := false
	var on := false
	var body := Control.new()
	var tank := Control.new()
	var art: TextureRect
	var alert: Panel
	var halo: TextureRect

	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		for style: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(style, StyleBoxEmpty.new())

	func build(id: String, side: float, wide: float) -> void:
		depot = id
		name = "BagDepot_" + id
		px = side
		size = Vector2(wide, BagCards.HEIGHT)
		body.name = "Body"
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.size = Vector2(px, px)
		body.position = Vector2((wide - px) / 2.0, 0.0)
		body.pivot_offset = body.size / 2.0
		add_child(body)
		halo = HomeUi.pic(body, "nova_care_halo", Rect2(-9.0, -9.0, px + 18.0, px + 18.0), "Halo")
		halo.modulate.a = 0.0
		tank.name = "Tank"
		tank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tank.position = Vector2.ONE * px * 0.1
		tank.size = Vector2.ONE * px * 0.8
		tank.clip_contents = true
		tank.draw.connect(_draw_tank)
		body.add_child(tank)
		var pad := px * BagCards.FRAME_PAD
		HomeUi.pic(body, "nova_care_frame", Rect2(-pad, -pad, px + pad * 2.0, px + pad * 2.0), "Frame")
		art = MissionBalloon._picture(TextureRect.new(), body, "Icon")
		art.texture = BagModel.depot_icon(id)
		art.position = Vector2(px * 0.19, px * 0.17)
		art.size = Vector2(px * 0.62, px * 0.64)
		art.pivot_offset = art.size * Vector2(0.5, 1.0)
		var dot := UiKit.surface(Color("e2452f"), 12)
		dot.border_color = Palette.WOOD_CREAM
		dot.set_border_width_all(2)
		alert = Panel.new()
		alert.name = "FullBadge"
		alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
		alert.add_theme_stylebox_override("panel", dot)
		alert.size = Vector2(24.0, 24.0)
		alert.pivot_offset = alert.size / 2.0
		alert.position = Vector2(px - 18.0, -7.0)
		body.add_child(alert)
		HomeUi.text(alert, "!", Rect2(0.0, -1.0, 24.0, 24.0), 16, Color.WHITE, Color.WHITE, 0, "Mark")
		alert.visible = false
		var label := HomeUi.text(self, BagModel.short_name(id), Rect2(-6.0, px + 5.0, wide + 12.0, 17.0), 13, Color.WHITE, Color("4a200a"), 4, "DepotName")
		label.clip_text = false

	func _draw_tank() -> void:
		var skin := BagModel.skin(depot)
		var bed := UiKit.surface(Color("f6e6c8"), 11)
		tank.draw_style_box(bed, Rect2(Vector2.ZERO, tank.size))
		if shown <= 0.0:
			return
		var top := tank.size.y * (1.0 - clampf(shown, 0.0, 1.0))
		var steps := 6
		for i in steps:  # a cor escurece para o fundo
			var from := lerpf(top, tank.size.y, float(i) / steps)
			tank.draw_rect(Rect2(0.0, from, tank.size.x, (tank.size.y - top) / steps + 0.6), (skin.high as Color).lerp(skin.low, float(i) / (steps - 1)))
		if shown < 0.98:
			tank.draw_rect(Rect2(0.0, top - 1.5, tank.size.x, 3.0), Color(1.0, 1.0, 1.0, 0.5))


var _anim := HomeAnim.new()
var _cards: Array[Card] = []
var _order: Array[String] = []
var _clock := 0.0


func _init() -> void:
	name = "BagCards"
	size = Vector2(360.0, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_anim)


## `depots`: na ordem; `at`: o da frente.
func set_depots(depots: Array[String], at: String) -> void:
	if depots != _order:
		_order = depots.duplicate()
		for card: Card in _cards:
			remove_child(card)
			card.queue_free()
		_cards.clear()
		var many := depots.size() > 4
		var step := 68.0 if many else 78.0
		for i in depots.size():
			var card := Card.new()
			card.build(depots[i], 54.0 if many else 58.0, step)
			card.position = Vector2(180.0 - step * (depots.size() - 1) / 2.0 + i * step - step / 2.0, 0.0)
			card.pressed.connect(func() -> void:
				Haptics.tap()
				_jelly(card.art)
				picked.emit(card.depot))
			add_child(card)
			_cards.append(card)
		refresh(false)
	for card: Card in _cards:
		var on := card.depot == at
		if on == card.on:
			continue
		card.on = on
		_anim.to(card.body, ^"position:y", -5.0 if on else 0.0, 260.0, [0.3, 1.7, 0.5, 1.0])
		_anim.to(card.body, ^"scale", Vector2.ONE * (1.07 if on else 1.0), 260.0, [0.3, 1.7, 0.5, 1.0])
		_anim.to(card.halo, ^"modulate:a", 1.0 if on else 0.0, 200.0)
	_wake()


## O nível de cada cartão.
func refresh(animate: bool = true) -> void:
	for card: Card in _cards:
		(card.get_node("DepotName") as Label).text = BagModel.short_name(card.depot)  # o cesto vira silo
		var limited := BagModel.limited(card.depot)
		var places := GameState.storage_capacity(card.depot) if limited else 0
		var used := GameState.storage_used(card.depot) if limited else 0
		var level := clampf(float(used) / maxf(1.0, places), 0.0, 1.0) if limited else 0.34
		var full := limited and used >= places
		if full != card.full:
			card.full = full
			card.alert.visible = full
			if full and animate:
				_anim.run(card.alert, 300.0, func(p: float) -> void:
					card.alert.scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.6, 1.0], [0.0, 1.25, 1.0], p)))
		if absf(level - card.level) > 0.001 or not animate:
			card.level = level
			if animate:
				_anim.to(card, ^"shown", level, 500.0, [0.3, 1.25, 0.5, 1.0])
				_anim.run([card, "water"], 500.0, func(_p: float) -> void: card.tank.queue_redraw(), HomeAnim.LINEAR)
			else:
				card.shown = level
				card.tank.queue_redraw()
	_wake()


## O que voa para um lugar cai aqui (ponto na tela).
func point(depot: String) -> Vector2:
	for card: Card in _cards:
		if card.depot == depot:
			return card.body.get_global_rect().get_center()
	return get_global_rect().get_center()


## Chegou uma coisa: o cartão amassa e volta.
func gulp(depot: String) -> void:
	for card: Card in _cards:
		if card.depot == depot:
			_jelly(card.body, card.body.scale.x)


func _jelly(node: Control, base: float = 1.0) -> void:
	_anim.run([node, "jelly"], 340.0, func(p: float) -> void:
		if is_instance_valid(node):
			node.scale = (HomeAnim.keys([0.0, 0.3, 0.6, 1.0], [Vector2.ONE, Vector2(1.2, 0.84), Vector2(0.92, 1.12), Vector2.ONE], p) as Vector2) * base)


func enter() -> void:
	for i in _cards.size():
		var card := _cards[i]
		var x := card.position.x
		_anim.run(card, 320.0, func(p: float) -> void:
			if is_instance_valid(card):
				card.position = Vector2(x, float(HomeAnim.keys([0.0, 0.7, 1.0], [70.0, -6.0, 0.0], p)))
				card.modulate.a = float(HomeAnim.keys([0.0, 0.7, 1.0], [0.0, 1.0, 1.0], p)), HomeAnim.EASE_OUT, 60.0 + i * 26.0)


func _wake() -> void:
	set_process(is_visible_in_tree() and not Motion.reduced and _cards.any(func(card: Card) -> bool: return card.full and not card.on))


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_wake()


## O lotado treme de vez em quando.
func _process(delta: float) -> void:
	_clock += delta
	var turn := fmod(_clock, 2.4) / 2.4
	for card: Card in _cards:
		card.body.rotation_degrees = float(HomeAnim.keys([0.0, 0.7, 0.74, 0.8, 0.86, 0.92, 1.0], [0.0, 0.0, -5.0, 5.0, -3.0, 2.0, 0.0], turn)) if card.full and not card.on else 0.0
