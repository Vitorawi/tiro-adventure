extends "res://tests/yard_ball_test.gd"
## Parte da Bolinha no GameState: replay, partidas salvas e progresso.


func _parts() -> Array[Callable]:
	return [_determinism, _game_state, _progression]
