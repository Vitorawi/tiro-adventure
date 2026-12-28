class_name FarmThing
extends Node2D
## Peça do Sítio que se mexe inteira em volta de um ponto: balanço, cadeira, sino, hélice, barquinho. A origem é o
## lugar dela no chão (para a ordem de quem está na frente) e quem gira, sobe ou estica é a `joint`.

var kind := ""
var phase := 0.0
var joint := ParkPiece.new()
var home := Vector2.ZERO
var facing := 1.0
var _touched := 9.0
var _box := Rect2()


## `pivot` = o ponto que fica parado, contado a partir do chão.
func setup(life: RoomLife, one: Array, pivot: Vector2) -> void:
	kind = str(one[0])
	home = Vector2(one[1], one[2])
	position = home
	phase = home.x * 0.013 + home.y * 0.021
	_box = Rect2(one[3], one[4], one[5], one[6])
	joint.setup(life.atlas, life.region(one[0]), Rect2(_box.position - pivot, _box.size), 1.0, 0.0, false, int(one[7]) != 0)
	joint.position = pivot
	add_child(joint)


func react() -> void:
	_touched = 0.0


## O quanto o toque ainda mexe nela: começa em 1 e vai sumindo.
func stirred(delta: float) -> float:
	_touched += delta
	return exp(-_touched * 1.5) if _touched < 4.0 else 0.0


## Segundos desde o último toque.
func since() -> float:
	return _touched


func touched(point: Vector2) -> bool:
	return is_visible_in_tree() and _box.grow(5.0).has_point(point - position)
