class_name SketchPic
extends TextureRect
## Desenho que nasce a lápis e ganha cor de baixo para cima (`sketch.gdshader`). `part` 0 = só lápis, 1 = pronto.
## `ease_to` anda macio até o valor; com Menos animação troca na hora.

const SHADER := preload("res://assets/shaders/sketch.gdshader")
const RATE := 7.0

var part := 1.0:
	set(value):
		part = clampf(value, 0.0, 1.0)
		_apply()

var _goal := -1.0


func _init(host: Control = null, box: Rect2 = Rect2(), node_name: String = "Picture") -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = box.position
	size = box.size
	name = node_name
	set_process(false)
	if host != null:
		host.add_child(self)


func dress(art: Texture2D, value: float, soft: bool = false) -> void:
	var changed := texture != art
	texture = art
	texture_filter = UiKit.filter_for(art) if art != null else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if soft and not changed:
		ease_to(value)
	else:
		_goal = -1.0
		set_process(false)
		part = value


func ease_to(value: float) -> void:
	if Motion.reduced or not is_inside_tree():
		part = value
		return
	_goal = clampf(value, 0.0, 1.0)
	set_process(true)


func _process(delta: float) -> void:
	part = _goal + (part - _goal) * exp(-RATE * delta)
	if absf(part - _goal) < 0.004:
		part = _goal
		set_process(false)


func _apply() -> void:
	# Pronto não paga o desenho a lápis: fica a textura comum.
	if part >= 0.999:
		material = null
		return
	if material == null:
		var fresh := ShaderMaterial.new()
		fresh.shader = SHADER
		material = fresh
	(material as ShaderMaterial).set_shader_parameter("part", part)
	(material as ShaderMaterial).set_shader_parameter("light", 0.45 if texture != null and UiKit.is_pixel(texture) else 0.0)
