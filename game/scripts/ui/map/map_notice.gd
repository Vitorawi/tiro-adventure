class_name MapNotice
extends Button
## O aviso em cima de um lugar: verde com o desenho do que já dá para pegar, ou o rosto de quem tem missão.
## O ponto zero é o meio do balão; tocar nele é tocar no lugar.

const ROUND := preload("res://assets/shaders/map_round.gdshader")
const STEP := 31.0  # de um desenho ao outro
const PX := 13

var world_id := ""
var calls := false     # o pedido da vez mora aqui: pula mais alto e brilha
var width := 50.0
var _file := ""
var _word := ""
var _gold := false
var _items: Array[TextureRect] = []


func setup(id: String, news: Dictionary) -> void:
	world_id = id
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state: String in ["normal", "hover", "disabled", "focus", "pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_gold = news.has("npc")
	if _gold:
		name = "Call"
		_file = "aviso_chama"
		_word = news.text
		calls = news.now
		var face := _picture(news.art, Vector2.ZERO, Vector2(45, 45), "WorldStatus_" + str(news.kind))
		var paint := ShaderMaterial.new()
		paint.shader = ROUND
		face.material = paint
	else:
		name = "Ready"
		var count: int = news.items.size()
		_file = "aviso_pronto_%d" % count
		_word = news.verb
		width = 44.0 + (count - 1) * STEP
		for i in count:
			_items.append(_picture(news.items[i].art, Vector2((i - (count - 1) / 2.0) * STEP, 0.0), Vector2(33, 32), "WorldStatus_" + str(news.items[i].kind)))
	size = Vector2(width, 64.0)
	add_child(Mark.make(self))


func center() -> Vector2:
	return Vector2(width / 2.0, 22.0)


## `at`: meio do balão na folha do mapa.
func place(at: Vector2, grow: float, time: float, phase: float) -> void:
	var hop := maxf(0.0, sin(time * 3.1 + phase)) * (6.0 if calls else 3.5)
	pivot_offset = center() + Vector2(0.0, 40.0)
	scale = Vector2.ONE * maxf(grow, 0.001)
	position = at - center() - Vector2(0.0, hop)
	for i in _items.size():
		_items[i].position.y = center().y - 16.0 - maxf(0.0, sin(time * 3.1 + phase - 0.5 - i * 0.7)) * 2.0


func _picture(art: Texture2D, at: Vector2, box: Vector2, node_name: String) -> TextureRect:
	var picture := TextureRect.new()
	picture.name = node_name
	picture.texture = art
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = UiKit.filter_for(art)
	picture.size = box
	picture.position = center() + at - box / 2.0
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	return picture




func _draw() -> void:
	if calls:
		MapArt.glow(self, center(), Vector2(47, 47), Color(1.0, 0.886, 0.47, 0.85))
	var art := MapArt.tex(_file)
	var box := art.get_size() / 3.0
	draw_texture_rect(art, Rect2(center() - Vector2(box.x / 2.0, 34.0 if _gold else 28.0), box), false)


## O que fica por cima dos desenhos: a palavra e o selinho.
class Mark extends Node2D:
	var _notice: MapNotice

	static func make(notice: MapNotice) -> Mark:
		var mark := Mark.new()
		mark._notice = notice
		mark.position = notice.center()
		return mark

	func _draw() -> void:
		var gold := _notice._gold
		var wide := MapArt.wide_of(_notice._word, PX) + 14.0
		var box := Rect2(-wide / 2.0, 18.0, wide, 17.0)
		var pill := StyleBoxFlat.new()
		pill.bg_color = Palette.HONEY if gold else Palette.GO
		pill.border_color = MapArt.EDGE
		pill.set_border_width_all(2)
		pill.set_corner_radius_all(9)
		pill.anti_aliasing = true
		draw_style_box(pill, box.grow(1.5))
		MapArt.write(self, _notice._word, box.get_center(), PX, MapArt.INK if gold else Color.WHITE)
		MapArt.seal(self, Vector2(_notice.width / 2.0 - (5.0 if gold else 4.0), -17.0), 8.5 if gold else 8.0, not gold)
