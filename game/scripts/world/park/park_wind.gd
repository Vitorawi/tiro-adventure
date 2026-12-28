class_name ParkWind
extends RefCounted
## O vento da Praça: uma brisa que nunca para e, a cada poucos segundos, uma rajada que atravessa a tela da esquerda
## para a direita. A conta é a mesma de `park_wind.gdshaderinc`: o que balança no desenho e o que voa andam juntos.

const EVERY := Vector2(5.5, 9.0)
const STRENGTH := Vector2(0.5, 1.05)

var time := 0.0
var calm := 1.0
## De onde a rajada parte (a borda esquerda do que está na tela, em unidades do desenho).
var from_x := -700.0
var gusts: Array[Vector2] = [Vector2(-1, 0), Vector2(-1, 0), Vector2(-1, 0)]  # começo, força
var _next := 2.5
var _turn := 0
var _materials: Array[ShaderMaterial] = []


func follow(material: ShaderMaterial) -> void:
	_materials.append(material)


func advance(delta: float) -> void:
	time += delta
	calm = 0.35 if Motion.reduced else 1.0
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(EVERY.x, EVERY.y)
		if not Motion.reduced:
			blow(randf_range(STRENGTH.x, STRENGTH.y))


func blow(strength: float) -> void:
	gusts[_turn] = Vector2(time - (from_x + 700.0) / 430.0, strength)
	_turn = (_turn + 1) % gusts.size()


## Força da rajada num ponto (x em unidades do desenho: -1200 à esquerda, 1200 à direita).
func gust(x: float) -> float:
	var total := 0.0
	for one: Vector2 in gusts:
		var late := time - one.x - (x + 700.0) / 430.0
		total += one.y * (exp(late * 3.2) if late < 0.0 else exp(-late * 0.95))
	return total


func at(x: float) -> float:
	return calm * (0.34 + 0.2 * sin(time * 0.7 - x * 0.006) + 0.14 * sin(time * 1.7 - x * 0.013 + 1.0) + gust(x))


## Manda os números para todos os desenhos que balançam. `view` = canto da sala na tela e zoom.
func paint(view: Vector3) -> void:
	var ages := PackedVector2Array()
	for one: Vector2 in gusts:
		ages.append(Vector2(time - one.x, one.y))
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter(&"clock", time)
		material.set_shader_parameter(&"gusts", ages)
		material.set_shader_parameter(&"calm", calm)
		material.set_shader_parameter(&"room_view", Vector4(view.x, view.y, view.z, 0.0))
