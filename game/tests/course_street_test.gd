extends "res://tests/course_test.gd"
## Passeio de plataforma, Rua das Flores: 1ª metade dos trechos próprios, sozinhos, nos níveis em que aparecem.
##   godot --headless --path game -s res://tests/course_street_test.gd


func _run() -> void:
	_setup()
	_solve_checks(_chunks("flower_street", 0, 2), LEVELS)
	_finish()
