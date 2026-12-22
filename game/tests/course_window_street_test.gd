extends "res://tests/course_test.gd"
## Passeio de plataforma: a janela humana de cada pulo obrigatório da Rua das Flores (ver `course_window_test`).
##   godot --headless --path game -s res://tests/course_window_street_test.gd


func _run() -> void:
	_setup()
	_window_checks(_chunks("flower_street", 0, 1))
	_finish()
