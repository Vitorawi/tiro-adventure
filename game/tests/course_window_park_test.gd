extends "res://tests/course_test.gd"
## Passeio de plataforma: a janela humana, 2ª metade da praça, (um jogador simples, um pulo de cada vez, tem
## pelo menos 0,26 s no nível 1, 0,2 no 5 e 0,16 no 10 para tocar). Rua: `course_window_street_test`.
##   godot --headless --path game -s res://tests/course_window_park_test.gd


func _run() -> void:
	_setup()
	_window_checks(_chunks("park_loop", 1, 2))
	_finish()
