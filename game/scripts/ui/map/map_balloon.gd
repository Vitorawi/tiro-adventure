class_name MapBalloon
extends Control
## O balãozinho que diz como chegar num lugar trancado; com Ir quando já dá para ir.

signal go

const TALL := 78.0
const PX := 16

var world_id := ""
var clock := 0.0
var _born := 0.0
var _tip := 0.0
var _icon: TextureRect
var _words: Label
var _button: Button


func _init() -> void:
	name = "MapBalloon"
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible = false
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.size = Vector2(44, 44)
	_icon.position = Vector2(41, TALL / 2.0) - _icon.size / 2.0
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	_words = Label.new()
	_words.name = "WorldHint"
	_words.theme = HomeUi.theme(PX, MapArt.INK)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.clip_text = true  # sem isto a altura mínima do texto quebrado empurra as palavras para baixo
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.add_theme_constant_override("line_spacing", -1)
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_words)
	_button = Button.new()
	_button.name = "WorldGo"
	_button.text = "Ir"
	_button.theme = HomeUi.theme(21, Color.WHITE)
	_button.size = Vector2(66, 44)
	_button.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Palette.GO
		box.border_color = MapArt.EDGE
		box.set_border_width_all(2)
		box.border_width_bottom = 5
		box.set_corner_radius_all(16)
		_button.add_theme_stylebox_override(state, box)
	_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for part: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		_button.add_theme_color_override(part, Color.WHITE)
	_button.pressed.connect(func() -> void: go.emit())
	Motion.press(_button)
	add_child(_button)


## `at`: meio da clareira do lugar, na folha do mapa.
func open(id: String, at: Vector2, text: String, art: Texture2D, can_go: bool) -> void:
	world_id = id
	_born = clock
	_icon.texture = art
	_icon.texture_filter = UiKit.filter_for(art)
	_button.visible = can_go
	size = Vector2(274.0 if can_go else 236.0, TALL)
	position = Vector2(clampf(at.x - size.x / 2.0, 10.0, 350.0 - size.x), at.y + 65.0)
	_tip = clampf(at.x - position.x, 34.0, size.x - 34.0)
	_words.text = text
	_words.position = Vector2(76, 6)
	_words.size = Vector2(size.x - 76.0 - (84.0 if can_go else 12.0), TALL - 12.0)
	_button.position = Vector2(size.x - 78.0, (TALL - _button.size.y) / 2.0)
	pivot_offset = Vector2(_tip, -14.0)
	scale = Vector2.ONE * 0.001
	show()
	queue_redraw()


func close() -> void:
	hide()
	world_id = ""


func advance(now: float) -> void:
	clock = now
	if visible:
		scale = Vector2.ONE * maxf(1.0 if Motion.reduced else MapArt.spring(MapArt.part(clock - _born, 0.08, 0.38)), 0.001)


## O pedaço da folha que ele ocupa, com o bico.
func area() -> Rect2:
	return Rect2(position - Vector2(0, 14), size + Vector2(0, 14)) if visible else Rect2()


func _draw() -> void:
	MapArt.stretch(self, "balao", Rect2(-4.0, -4.0, size.x + 8.0, TALL + 8.0), 72.0)
	draw_texture_rect(MapArt.tex("balao_bico"), Rect2(_tip - 14.0, -15.0, 28.0, 18.0), false)
	draw_circle(Vector2(41, TALL / 2.0), 27.0, Color("f3dfbd"), true, -1.0, true)
