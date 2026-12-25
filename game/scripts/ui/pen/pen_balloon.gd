class_name PenBalloon
extends Control
## O balão de baixo do abrigo: um nome, uma linha curta e UM botão. Serve para comprar animal (setas trocam a variedade, que
## está em carne e osso no ninho) e para avisar que a ração acabou. Só mostra: quem decide é a `PenScreen`.

signal action
signal turned(direction: int)
signal closed

const SIZE := Vector2(344.0, 124.0)
const GO := Vector2(166.0, 52.0)
const ROW_Y := 58.0

var _anim: HomeAnim
var _title: Label
var _dots := Control.new()
var _go: Button
var _go_art: TextureRect
var _go_text: Label
var _go_icon: TextureRect
var _locked: Button
var _prev: Button
var _next: Button
var _count := 1
var _at := 0


func setup(anim: HomeAnim) -> void:
	_anim = anim
	name = "PenBalloon"
	size = SIZE
	pivot_offset = Vector2(SIZE.x / 2.0, SIZE.y)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var back := NinePatchRect.new()
	back.name = "Art"
	back.texture = load(FarmFx.UI + "balloon.png")
	for part: String in ["left", "right", "top", "bottom"]:
		back.set("patch_margin_" + part, 84)
	back.scale = Vector2.ONE / 3.0
	back.position = Vector2(-8, -8)
	back.size = (SIZE + Vector2(16, 16)) * 3.0
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	_title = HomeUi.text(self, "", Rect2(44, 8, SIZE.x - 88, 30), 21, Palette.WOOD_INK, Palette.WOOD_INK, 0, "Title")
	_dots.name = "Dots"
	_dots.position = Vector2(0, 45)
	_dots.size = Vector2(SIZE.x, 8)
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_dots)
	add_child(_dots)
	_go = _button("PenBuy", Rect2(Vector2((SIZE.x - GO.x) / 2.0, ROW_Y), GO))
	_go_art = _picture(_go, "res://assets/sprites/ui/home/mission_claim.png", Rect2(Vector2.ZERO, GO))
	_go_icon = _picture(_go, "res://assets/sprites/ui/missions/coin.png", Rect2(0, 0, 27, 27))
	_go_icon.name = "Icon"
	_go_text = HomeUi.text(_go, "", Rect2(Vector2.ZERO, GO), 23, Color.WHITE, Color("1f5b0e"), 4, "Caption")
	_go.pressed.connect(func() -> void: action.emit())
	_prev = _arrow("PenPrev", 10.0, true)
	_prev.pressed.connect(func() -> void: turned.emit(-1))
	_next = _arrow("PenNext", SIZE.x - 58.0, false)
	_next.pressed.connect(func() -> void: turned.emit(1))
	var close := _button("PenClose", Rect2(SIZE.x - 40.0, -10.0, 46.0, 46.0))
	_picture(close, FarmFx.UI + "close.png", Rect2(6, 4, 34, 34))
	close.pressed.connect(func() -> void: closed.emit())
	visible = false


func _button(node_name: String, rect: Rect2) -> Button:
	var button := Button.new()
	button.name = node_name
	button.focus_mode = Control.FOCUS_NONE
	button.position = rect.position
	button.size = rect.size
	button.pivot_offset = rect.size / 2.0
	for style: String in ["normal", "hover", "disabled", "focus", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	Motion.press(button)
	add_child(button)
	return button


func _picture(host: Control, path: String, rect: Rect2) -> TextureRect:
	var result := TextureRect.new()
	result.texture = load(path)
	result.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	result.stretch_mode = TextureRect.STRETCH_SCALE if rect.size.x > 100.0 else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.position = rect.position
	result.size = rect.size
	host.add_child(result)
	return result


func _arrow(node_name: String, x: float, mirrored: bool) -> Button:
	var button := _button(node_name, Rect2(x, ROW_Y + 2.0, 48.0, 48.0))
	_picture(button, "res://assets/sprites/ui/cook_v2/cv_arrow.png", Rect2(1, 1, 46, 46)).flip_h = mirrored
	return button


func _draw_dots() -> void:
	if _count < 2:
		return
	var from := SIZE.x / 2.0 - (_count - 1) * 8.0
	for i in _count:
		_dots.draw_circle(Vector2(from + i * 16.0, 4.0), 4.6 if i == _at else 3.4, Color("e8912d") if i == _at else Color("dcbf92"), true, -1.0, true)


## {title, at, count, price (int) | text, tone: "buy" | "go"}; ainda não dá: {reason (frase curta), have, need, reason_icon}
func put(data: Dictionary) -> void:
	_title.text = str(data.get("title", ""))
	_count = int(data.get("count", 1))
	_at = int(data.get("at", 0))
	_dots.queue_redraw()
	_prev.visible = _count > 1
	_next.visible = _count > 1
	if _locked != null:
		_locked.queue_free()
		_locked = null
	var reason := str(data.get("reason", ""))
	_go.visible = reason == ""
	set_meta("reason", reason)
	if reason != "":
		_locked = _button("Locked_PenBuy", Rect2((SIZE.x - 208.0) / 2.0, ROW_Y + 3.0, 208.0, 46.0))
		_locked.set_meta("reason", reason)
		_locked.pressed.connect(nudge)
		var bar := Missing.new()
		bar.size = _locked.size
		bar.words = reason
		bar.icon = data.get("reason_icon")
		bar.part = clampf(float(data.get("have", 0)) / maxf(1.0, float(data.get("need", 1))), 0.0, 1.0)
		_locked.add_child(bar)
		return
	var price := int(data.get("price", -1))
	_go_text.text = str(price) if price >= 0 else str(data.get("text", ""))
	_go_icon.visible = price >= 0
	_go_art.texture = load("res://assets/sprites/ui/home/" + ("mission_claim.png" if str(data.get("tone", "buy")) == "buy" else "mission_go.png"))
	_go_text.add_theme_color_override("font_outline_color", Color("1f5b0e") if str(data.get("tone", "buy")) == "buy" else Color("8a3f00"))
	if price >= 0:
		var width := (load(HomeUi.FONT) as Font).get_string_size(_go_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		var from := (GO.x - width - 33.0) / 2.0
		_go_icon.position = Vector2(from, 11.0)
		_go_text.position.x = from + 33.0
		_go_text.size.x = width + 2.0
	else:
		_go_text.position.x = 0.0
		_go_text.size.x = GO.x


func enter(rest: Vector2) -> void:
	position = rest
	visible = true
	_anim.run(self, 340, func(p: float) -> void:
		position.y = rest.y + float(HomeAnim.keys([0.0, 0.62, 1.0], [70.0, -6.0, 0.0], p))
		scale = Vector2.ONE * float(HomeAnim.keys([0.0, 0.62, 1.0], [0.86, 1.02, 1.0], p))
		modulate.a = minf(1.0, p * 3.0))


func leave() -> void:
	if not visible:
		return
	var from := position
	_anim.run(self, 190, func(p: float) -> void:
		position.y = from.y + 60.0 * p
		modulate.a = 1.0 - p, HomeAnim.EASE_IN, 0.0, func() -> void:
		visible = false
		position = from)


## Trocou a variedade: as palavras dão um pulinho.
func hop(direction: int) -> void:
	_anim.run(_title, 220, func(p: float) -> void:
		_title.position.x = 44.0 + direction * 26.0 * (1.0 - p)
		_title.modulate.a = p)


func nudge() -> void:
	Motion.shake(self)


## Ainda não dá para levar: quanto falta, enchendo.
class Missing extends Control:
	var words := ""
	var icon: Texture2D
	var part := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var box := Rect2(Vector2(0, 3), size - Vector2(0, 6))
		_pill(box, Color("ecd6ae"), Color("9a6233"), 3)
		if part > 0.0:
			var inner := box.grow(-3.0)
			inner.size.x = maxf(inner.size.y, inner.size.x * part)
			_pill(inner, Color("f8c457"), Color.TRANSPARENT, 0)
		var font := load(HomeUi.FONT) as Font
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var tall := 27.0
		var pic := Vector2.ZERO
		if icon != null:
			pic = icon.get_size() * tall / icon.get_size().y
		var from := (size.x - wide - (pic.x + 7.0 if icon != null else 0.0)) / 2.0
		if icon != null:
			draw_texture_rect(icon, Rect2(Vector2(from, (size.y - pic.y) / 2.0), pic), false)
			from += pic.x + 7.0
		draw_string(font, Vector2(from, size.y / 2.0 + font.get_ascent(18) - font.get_height(18) / 2.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Palette.WOOD_INK)

	func _pill(box: Rect2, fill: Color, edge: Color, wide: int) -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = edge
		style.set_border_width_all(wide)
		style.set_corner_radius_all(int(box.size.y / 2.0))
		style.anti_aliasing_size = 0.7
		draw_style_box(style, box)
