class_name MapIris
extends Control
## A roda de nuvens que abre e fecha o mapa: a sala encolhe para dentro do lugar dela (e cresce de volta na volta).

var amount := 0.0  # 0 = sala na tela toda, 1 = só o mapa
var spot := Vector2.ZERO  # onde a sala mora no mapa, em pontos da tela
var _window: ColorRect
var _paint: ShaderMaterial
var _ring: Ring


func _init() -> void:
	name = "MapIris"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_window = ColorRect.new()
	_window.set_anchors_preset(Control.PRESET_FULL_RECT)
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint = ShaderMaterial.new()
	_paint.shader = load("res://assets/shaders/map_iris.gdshader")
	_window.material = _paint
	add_child(_window)
	_ring = Ring.new()
	_ring.iris = self
	add_child(_ring)


static func eased(o: float) -> float:
	return MapArt.travel(o)


func hole() -> Vector2:
	return (size / 2.0).lerp(spot, eased(amount))


func radius() -> float:
	var e := eased(amount)
	return lerpf(size.length() / 2.0 + 90.0, 30.0, MapArt.leave(e) * 0.55 + e * 0.45)


func veil() -> float:
	return 1.0 - MapArt.part(amount, 0.8, 1.0)


func set_amount(value: float) -> void:
	amount = value
	visible = value < 1.0
	_paint.set_shader_parameter("area", size)
	_paint.set_shader_parameter("hole", hole())
	_paint.set_shader_parameter("radius", radius())
	_paint.set_shader_parameter("zoom", lerpf(1.0, 0.22, eased(value)))
	_paint.set_shader_parameter("alpha", veil())
	_ring.queue_redraw()


class Ring extends Node2D:
	var iris: MapIris

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		var middle := iris.hole()
		var wide := iris.radius()
		var turn := 0.7 * MapIris.eased(iris.amount)
		var fade := MapArt.part(iris.amount, 0.0, 0.14) * iris.veil()
		for i in 16:
			var a := i / 16.0 * TAU + turn
			var across := (wide * 0.62 + 22.0) * (1.0 + 0.25 * MapArt.seeded(i))
			MapArt.stamp(self, "nuvem_%d" % (i % 5), middle + Vector2(cos(a), sin(a)) * wide, across, Color(1, 1, 1, fade))
