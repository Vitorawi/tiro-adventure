extends "res://tests/course_test.gd"
## Passeio de plataforma, Trilha do Bosque: 2ª metade dos trechos próprios, sozinhos, nos níveis em que aparecem.
##   godot --headless --path game -s res://tests/course_trail2_test.gd


func _run() -> void:
	_setup()
	_solve_checks(_chunks("forest_trail", 1, 2), LEVELS)
	_finish()
