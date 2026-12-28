class_name FarmHen
extends FarmActor
## Galinha montada em peças (corpo, cabeça, asa e pés), a mesma do quintal do galinheiro: bica, corre e bate a asa.

const SIZE := 0.44
const HIP := Vector2(-2, 30)
const NECK := Vector2(-26, 60)
const WING := Vector2(-9, 49)
const FEET := [Vector2(-29, 33.5), Vector2(-8, 33)]

var color := "white"
var peck := 0.0
var flap := 0.0
var happy := false


func show_hen(lift: float, pecking: float, flapping: float, cheer: bool) -> void:
	high = lift
	peck = pecking
	flap = flapping
	happy = cheer
	settle()
	queue_redraw()


func _draw() -> void:
	draw_shade()
	var walking := speed > 6.0
	var stride := sin(walked / 5.2) if walking else 0.0
	var bob := absf(cos(walked / 5.2)) * 1.6 if walking else 0.0
	var body := 0.42 * peck + 0.025 * stride
	for index: int in 2:
		var knee: Vector2 = FEET[index] + Vector2(14, -3)
		_part("leg", knee, FEET[index], knee, (stride if index else -stride) * 0.55 + (0.5 if high > 2.0 else 0.0), 0.0)
	_part("body", HIP, Vector2(-43.2, 91), HIP, body, bob)
	var neck := HIP + (NECK - HIP).rotated(body)
	_part("head_happy" if happy else "head", NECK, Vector2(-51.5, 110.9), neck + Vector2(-7.0 * peck - (3.0 * sin(walked / 2.6) if walking else 0.0), -9.0 * peck), 0.62 * peck, bob)
	_part("wing", WING, Vector2(-14.4, 60), HIP + (WING - HIP).rotated(body), body - flap, bob)
	draw_set_transform(Vector2.ZERO)


## `pivot` = o ponto da peça que não anda e `corner` = o canto do desenho, nas medidas da galinha (y para cima).
func _part(id: String, pivot: Vector2, corner: Vector2, at: Vector2, turn: float, bob: float) -> void:
	var source := _life.region("g_%s_%s" % [color, id])
	var from := Vector2(corner.x - pivot.x, pivot.y - corner.y) * SIZE * 0.5
	draw_set_transform(Vector2(at.x * SIZE * side, -at.y * SIZE - bob) * 0.5 - Vector2(0, high), -turn * signf(side), Vector2(side, 1.0))
	draw_texture_rect_region(_life.atlas, Rect2(from, source.size / FarmLife.SHARP), source)
