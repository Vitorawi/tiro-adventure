extends "res://tests/course_test.gd"
## Passeio de plataforma: a 2ª metade dos trechos da praça nos níveis em que aparecem (a 1ª está no `course_test`).
##   godot --headless --path game -s res://tests/course_park_test.gd


func _run() -> void:
	_setup()
	_solve_checks(_chunks("park_loop", 1, 2), LEVELS)
	_finish()
