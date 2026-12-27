class_name InkPic
extends TextureRect
## Um desenho do Caderno do Tiro: a lápis na folha (ainda não conhece) ou colorido (já conhece). `part` 0 = lápis, 1 = cor.
## Colorido, não paga nada: fica a textura comum. O desenho é sempre o do próprio jogo; o lápis é feito pelo shader.

const SHADER := preload("res://assets/shaders/notebook_ink.gdshader")
const BRUSH := "res://assets/sprites/ui/notebook/ink.png"

var part := 1.0:
	set(value):
		part = clampf(value, 0.0, 1.0)
		_apply()
var turn := 0:
	set(value):
		turn = value
		_apply()
var faint := 1.0:
	set(value):
		faint = value
		_apply()

var marks: Texture2D:  # pedaços já coloridos num desenho a lápis (branco = pintado)
	set(value):
		marks = value
		_apply()

var cols := 1  # quadros lado a lado na textura (fita de animação)
var window := Rect2()  # pedaço à vista, em UV: as beiradas somem no papel (cena da página)
var soft := Vector2(0.03, 0.05)


func _init(host: Node = null, art: Texture2D = null, box: Rect2 = Rect2(), value: float = 1.0, node_name: String = "Picture") -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	position = box.position
	size = box.size
	pivot_offset = box.size / 2.0
	name = node_name
	if host != null:
		host.add_child(self)
	dress(art, value)


func dress(art: Texture2D, value: float) -> void:
	texture = art
	if art != null:
		texture_filter = UiKit.filter_for(art)
	part = value


func _apply() -> void:
	if part >= 0.999 and not window.has_area():
		material = null
		return
	var ink := material as ShaderMaterial
	if ink == null:
		ink = ShaderMaterial.new()
		ink.shader = SHADER
		ink.set_shader_parameter("brush", KitchenFx.art(BRUSH))
		material = ink
	ink.set_shader_parameter("part", part)
	ink.set_shader_parameter("turn", float(turn))
	ink.set_shader_parameter("faint", faint)
	ink.set_shader_parameter("cols", float(cols))
	ink.set_shader_parameter("marked", marks != null)
	if marks != null:
		ink.set_shader_parameter("marks", marks)
	ink.set_shader_parameter("solid", window.has_area())
	if window.has_area():
		ink.set_shader_parameter("window", Vector4(window.position.x, window.position.y, window.end.x, window.end.y))
		ink.set_shader_parameter("soft", soft)


## Mostra só um pedaço, com a beirada esfumada.
func crop(seen: Rect2, fade: Vector2) -> void:
	window = seen
	soft = fade
	_apply()
