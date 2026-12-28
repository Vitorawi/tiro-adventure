extends "res://tests/course_test.gd"
## Passeio de plataforma: a janela humana de cada pulo obrigatório da Trilha do Bosque (ver `course_window_test`).
##   godot --headless --path game -s res://tests/course_window_trail_test.gd


func _run() -> void:
	_setup()
	_window_checks(_chunks("forest_trail", 0, 1))
	_finish()
