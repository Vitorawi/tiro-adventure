class_name PenSpot
extends Node2D
## Um lugar do abrigo: ninho (atrás e na frente da galinha), ovos dentro dele, plaquinha de compra e os sinais por cima
## (tempo que falta, vontade de comer). A posição do nó é o chão do ninho. Só mostra: quem manda é o `PenYard`.

const DIR := "res://assets/sprites/ui/pen/"
const ART := 1.0 / 3.0
const NEST_AT := Vector2(-52.0, -35.0)
const EGG_AT: Array[Vector2] = [Vector2(-9, 1), Vector2(10, 2), Vector2(1, -5), Vector2(-1, 5)]
const SHOWN_EGGS := 4
const EGG := ART * 1.18

var index := 0
var side := 1.0  ## para onde fica o meio do quintal
var kind := ""  ## "" (nada), "nest" (ninho vazio), "home" (tem dona), "grow" (placa de ampliar)
var tag := Tag.new()
var thought := Thought.new()
var sign_board := Board.new()

var _back := Sprite2D.new()
var _front := Sprite2D.new()
var _nest := Node2D.new()
var _eggs: Array[Sprite2D] = []
var _egg_art: Texture2D
var _shown := 0
var _clock := 0.0
var _shake := 0.0


func setup(at_index: int, center: float) -> void:
	index = at_index
	name = "Spot_%d" % index
	side = 1.0 if position.x < center else -1.0
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Cada camada mora na sua linha do chão (a ordem é por Y); o desenho volta para o lugar certo pelo `offset`.
	_layer(_back, "nest", -15.0)
	for i in SHOWN_EGGS:
		var egg := Sprite2D.new()
		egg.visible = false
		add_child(egg)
		_eggs.append(egg)
	_layer(_front, "nest_front", 4.0)
	sign_board.position = Vector2(0.0, 36.0)
	add_child(sign_board)
	tag.z_index = 3
	add_child(tag)
	thought.z_index = 3
	add_child(thought)
	set_kind("")


func _layer(sprite: Sprite2D, file: String, line: float) -> void:
	sprite.name = file.to_pascal_case()
	sprite.texture = load(DIR + file + ".png")
	sprite.centered = false
	sprite.scale = Vector2.ONE * ART
	sprite.position = Vector2(0, line)
	sprite.offset = (NEST_AT - Vector2(0, line)) / ART
	add_child(sprite)


func set_kind(value: String) -> void:
	kind = value
	_back.visible = kind in ["nest", "home"]
	_front.visible = _back.visible
	if not _back.visible:
		put_eggs(null, 0)


## O ninho cai do céu (lugar novo).
func drop_in(delay: float = 0.0) -> void:
	if Motion.reduced:
		return
	for sprite: Sprite2D in [_back, _front]:
		var rest := sprite.offset
		sprite.modulate.a = 0.0
		sprite.offset = rest + Vector2(0, -90) / ART
		var tween := sprite.create_tween()
		tween.tween_interval(maxf(delay, 0.001))
		tween.tween_property(sprite, "modulate:a", 1.0, 0.1)
		tween.parallel().tween_property(sprite, "offset", rest, 0.34).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func shake() -> void:
	_shake = 1.0


# --- Ovos --------------------------------------------------------------------------------------

func put_eggs(texture: Texture2D, n: int, pop: bool = false) -> void:
	_egg_art = texture
	_shown = mini(n, SHOWN_EGGS)
	for i in SHOWN_EGGS:
		var egg := _eggs[i]
		egg.visible = i < _shown
		if not egg.visible:
			continue
		egg.texture = texture
		egg.scale = Vector2.ONE * EGG
		egg.position = Vector2(EGG_AT[i].x, -3.0 + i * 0.4)
		egg.offset = Vector2(0, (EGG_AT[i].y - 9.0 - egg.position.y) / EGG)
		egg.rotation = [-0.18, 0.2, 0.02, -0.05][i]
		if pop and not Motion.reduced:
			var full := egg.scale
			egg.scale = Vector2.ZERO
			var tween := egg.create_tween()
			tween.tween_interval(0.001 + i * 0.09)
			tween.tween_property(egg, "scale", full, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func egg_texture() -> Texture2D:
	return _egg_art


func has_eggs() -> bool:
	return _shown > 0


## Onde o ovo está (espaço do pai).
func egg_point() -> Vector2:
	return position + Vector2(0, -8)


func hit(point: Vector2) -> bool:
	var at := (point - position) / scale.x
	match kind:
		"grow":
			return Rect2(-52, -48, 104, 90).has_point(at)
		"nest":
			return Rect2(-60, -46, 120, 98).has_point(at)
	return Rect2(-56, -42, 112, 86).has_point(at)


func _process(delta: float) -> void:
	_clock += delta
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 2.4)
		var sway := sin(_shake * 34.0) * 5.0 * _shake
		_back.position.x = sway
		_front.position.x = sway
	# Ovo pronto balança de tempos em tempos: chama o dedo.
	for i in _shown:
		var beat := fmod(_clock + i * 0.17, 1.7)
		var wobble := sin(beat * 26.0) * 0.13 * (1.0 - beat / 0.42) if beat < 0.42 and not Motion.reduced else 0.0
		_eggs[i].rotation = [-0.18, 0.2, 0.02, -0.05][i] + wobble


# --- Sinais ------------------------------------------------------------------------------------

## Pílula marrom com o ovinho enchendo e o tempo que falta.
class Tag extends Node2D:
	const H := 28.0
	var text := ""
	var part := 0.0
	var many := 0  ## pronto com sobra: ×N
	var _egg: Texture2D
	var _grow := 0.0
	var _on := false

	func _init() -> void:
		visible = false
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func show_time(value: String, fraction: float, egg: Texture2D) -> void:
		_on = true
		visible = true
		if value != text or absf(fraction - part) > 0.004 or egg != _egg or many != 0:
			text = value
			part = clampf(fraction, 0.0, 1.0)
			_egg = egg
			many = 0
			queue_redraw()

	func show_count(n: int) -> void:
		_on = true
		visible = true
		if many != n:
			many = n
			text = "×%d" % n
			queue_redraw()

	func clear() -> void:
		_on = false

	func _process(delta: float) -> void:
		if not visible:
			return
		_grow = 1.0 if Motion.reduced and _on else move_toward(_grow, 1.0 if _on else 0.0, delta * 5.0)
		var u := 1.0 - _grow
		scale = Vector2.ONE * maxf(0.001, 1.0 - u * u * u + sin(_grow * PI) * 0.12)
		if _grow <= 0.0 and not _on:
			visible = false

	func _draw() -> void:
		var font := load(HomeUi.FONT) as Font
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var icon := 0.0 if many > 0 else 22.0
		var wide := width + icon + 20.0
		var style := StyleBoxFlat.new()
		style.bg_color = FarmFx.INK
		style.border_color = FarmFx.CREAM
		style.set_border_width_all(2)
		style.set_corner_radius_all(14)
		style.anti_aliasing_size = 0.6
		draw_style_box(style, Rect2(-wide / 2.0, -H / 2.0, wide, H))
		if icon > 0.0 and _egg != null:
			# apagado por baixo, cheio de baixo para cima
			var box := Rect2(-wide / 2.0 + 9.0, -9.5, 14.0, 19.0)
			draw_texture_rect(_egg, box, false, Color(0.62, 0.42, 0.28, 0.75))
			var natural := _egg.get_size()
			var cut := 1.0 - part
			draw_texture_rect_region(_egg, Rect2(box.position + Vector2(0, box.size.y * cut), Vector2(box.size.x, box.size.y * part)),
				Rect2(0, natural.y * cut, natural.x, natural.y * part))
		draw_string(font, Vector2(-wide / 2.0 + 9.0 + icon, font.get_ascent(15) - font.get_height(15) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, FarmFx.CREAM)


## O pensamento da galinha com fome: uma nuvenzinha com a ração.
class Thought extends Node2D:
	var icon: Texture2D
	var _on := false
	var _grow := 0.0
	var _clock := randf() * 4.0
	var _wait := 0.0
	var _dir := 1.0

	func _init() -> void:
		visible = false
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func ask(texture: Texture2D, delay: float, towards: float) -> void:
		if not _on:
			_wait = delay
		_on = true
		visible = true
		if icon != texture or _dir != towards:
			icon = texture
			_dir = towards
			queue_redraw()

	func clear() -> void:
		_on = false

	func asking() -> bool:
		return _on

	func _process(delta: float) -> void:
		if not visible:
			return
		_clock += delta
		_wait = maxf(0.0, _wait - delta)
		_grow = move_toward(_grow, 1.0 if _on and _wait <= 0.0 else 0.0, delta * 5.5)
		var u := 1.0 - _grow
		scale = Vector2.ONE * maxf(0.001, 1.0 - u * u * u + sin(_grow * PI) * 0.16)
		rotation = 0.0 if Motion.reduced else sin(_clock * 2.2) * 0.045
		if _grow <= 0.0 and not _on:
			visible = false

	func _draw() -> void:
		var ink := Color("6b3a1c")
		for dot: Array in [[Vector2(-_dir * 18.0, 13.0), 4.6], [Vector2(-_dir * 25.0, 19.0), 2.8]]:
			draw_circle(dot[0], float(dot[1]) + 1.7, ink, true, -1.0, true)
			draw_circle(dot[0], float(dot[1]), Color.WHITE, true, -1.0, true)
		draw_circle(Vector2.ZERO, 20.0, ink, true, -1.0, true)
		draw_circle(Vector2.ZERO, 18.0, Color("fffdf6"), true, -1.0, true)
		if icon != null:
			var natural := icon.get_size()
			var fit := 27.0 / maxf(natural.x, natural.y)
			draw_texture_rect(icon, Rect2(-natural * fit / 2.0, natural * fit), false)


## Placa de madeira fincada no chão: preço do próximo animal ou "Ampliar".
class Board extends Node2D:
	const WIDE := 88.0
	var price := ""
	var caption := ""
	var _art: Texture2D
	var _coin: Texture2D
	var _swing := 0.0
	var _swing_v := 0.0
	var _in := 0.0
	var _on := false

	func _init() -> void:
		visible = false
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_art = load(DIR + "sign.png")
		_coin = load("res://assets/sprites/ui/missions/coin.png")

	func put(new_price: String, new_caption: String = "") -> void:
		_on = true
		visible = true
		if new_price != price or new_caption != caption:
			price = new_price
			caption = new_caption
			queue_redraw()

	func clear(at_once: bool = false) -> void:
		_on = false
		if at_once or Motion.reduced:
			_in = 0.0
			visible = false

	func shown() -> bool:
		return _on

	func bump() -> void:
		_swing_v += 5.0

	func _process(delta: float) -> void:
		if not visible:
			return
		_in = 1.0 if Motion.reduced and _on else move_toward(_in, 1.0 if _on else 0.0, delta * 3.6)
		_swing_v += (-_swing * 150.0 - _swing_v * 7.0) * delta
		_swing += _swing_v * delta
		var u := 1.0 - _in
		scale = Vector2(1.0 - u * 0.3, maxf(0.001, 1.0 - u * u + sin(_in * PI) * 0.1))
		rotation = _swing * 0.35
		if _in <= 0.0 and not _on:
			visible = false

	func _draw() -> void:
		var natural := _art.get_size()
		var tall := WIDE * natural.y / natural.x
		draw_texture_rect(_art, Rect2(-WIDE / 2.0, -tall, WIDE, tall), false)
		var font := load(HomeUi.FONT) as Font
		var middle := -tall + tall * 0.335
		if caption != "":
			var w := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			_plate(middle, w)
			draw_string(font, Vector2(-w / 2.0, middle + font.get_ascent(16) - font.get_height(16) / 2.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, FarmFx.INK)
			return
		var text_w := font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		var wide := text_w + 25.0
		_plate(middle, wide)
		draw_texture_rect(_coin, Rect2(-wide / 2.0, middle - 11.0, 22, 22), false)
		draw_string(font, Vector2(-wide / 2.0 + 25.0, middle + font.get_ascent(21) - font.get_height(21) / 2.0), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, FarmFx.INK)

	## O papelzinho claro pregado na placa: o preço lê de longe.
	func _plate(middle: float, wide: float) -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("fff3d6")
		style.border_color = Color("a8672f")
		style.set_border_width_all(1)
		style.set_corner_radius_all(9)
		style.anti_aliasing_size = 0.6
		draw_style_box(style, Rect2(-wide / 2.0 - 7.0, middle - 14.0, wide + 14.0, 28.0))
