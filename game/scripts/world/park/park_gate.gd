class_name ParkGate
extends Node2D
## O portão da Praça: duas folhas de ferro que abrem para dentro quando o Tiro chega perto ou quando se toca nele.
## Cada folha é uma mola: abre, passa um pouco do ponto e assenta.

const HINGES := [Vector2(499, 872), Vector2(661, 872)]
const WIDTH := 80.0
const HEIGHT := 112.0
const CENTER := Vector2(580, 872)
const CLOSED := 0.2
const OPEN := 1.28

var _life: ParkLife
var _source := Rect2()
var _leaves: Array[ParkLayer] = []
var _angles := PackedFloat32Array([0.22, 0.22])
var _speeds := PackedFloat32Array([0.0, 0.0])
var _held := 0.0


func setup(life: ParkLife) -> void:
	_life = life
	_source = life.region("folha")
	y_sort_enabled = true
	for index: int in 2:
		var leaf := ParkLayer.make(_draw_leaf.bind(index), "Leaf%d" % index)
		_leaves.append(leaf)
		add_child(leaf)


func open_for(seconds: float) -> void:
	_held = seconds


func advance(delta: float, dog: Vector2) -> void:
	_held = maxf(0.0, _held - delta)
	var target := OPEN if _held > 0.0 or dog.distance_to(CENTER) < 150.0 else CLOSED
	for index: int in 2:
		var before := _angles[index]
		var left := delta
		while left > 0.0:
			var step := minf(left, 0.02)
			left -= step
			_speeds[index] += ((target - _angles[index]) * 15.0 - _speeds[index] * 2.7) * step
			_angles[index] += _speeds[index] * step
			if _angles[index] > 1.45:
				_angles[index] = 1.45
				_speeds[index] *= -0.35
			elif _angles[index] < 0.02:
				_angles[index] = 0.02
				_speeds[index] *= -0.4
		if absf(before - _angles[index]) > 0.0005 or _life.wind.time < 1.0:
			_leaves[index].position = ParkLife.to_room(_spot(index, 0.5, 0.0))
			_leaves[index].queue_redraw()


func _spot(index: int, along: float, up: float) -> Vector3:
	var side := 1.0 if index == 0 else -1.0
	var hinge: Vector2 = HINGES[index]
	return Vector3(hinge.x + side * cos(_angles[index]) * along * WIDTH, up, hinge.y - sin(_angles[index]) * along * WIDTH)


func _draw_leaf(leaf: ParkLayer, index: int) -> void:
	var top := ParkLife.to_room(_spot(index, 0.0, HEIGHT + 5.0))
	var across := ParkLife.to_room(_spot(index, 1.0, HEIGHT + 5.0)) - top
	var down := ParkLife.to_room(_spot(index, 0.0, 5.0)) - top
	leaf.draw_set_transform_matrix(Transform2D(across / _source.size.x, down / _source.size.y, top - leaf.position))
	leaf.draw_texture_rect_region(_life.atlas, Rect2(Vector2.ZERO, _source.size), _source, Color(0.98, 0.98, 0.98))
