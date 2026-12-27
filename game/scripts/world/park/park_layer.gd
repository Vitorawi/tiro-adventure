class_name ParkLayer
extends Node2D
## Camada desenhada na hora por quem manda nela (gotas, passarinhos, borboletas): chama `painter` a cada desenho.

var painter: Callable


static func make(paint: Callable, layer_name: String) -> ParkLayer:
	var layer := ParkLayer.new()
	layer.painter = paint
	layer.name = layer_name
	return layer


func _draw() -> void:
	painter.call(self)


## Desenha uma textura centrada, girada e achatada (o que está deitado na água ou no chão).
func stamp(texture: Texture2D, source: Rect2, at: Vector2, size: Vector2, turn: float, flat: float, color: Color) -> void:
	var axis_x := Vector2(cos(turn), sin(turn) * flat)
	var axis_y := Vector2(-sin(turn), cos(turn) * flat)
	draw_set_transform_matrix(Transform2D(axis_x, axis_y, at))
	draw_texture_rect_region(texture, Rect2(-size * 0.5, size), source, color)
