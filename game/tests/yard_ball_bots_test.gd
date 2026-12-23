extends "res://tests/yard_ball_test.gd"
## Parte da Bolinha com o robô: metralhadora, perigos, leitura e invariantes.


func _parts() -> Array[Callable]:
	return [_spam, _dangers, _reading, _invariants]
