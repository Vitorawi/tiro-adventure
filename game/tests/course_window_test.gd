extends "res://tests/course_test.gd"
## Passeio de plataforma: trechos no nível 10 e a janela humana de cada pulo obrigatório (um jogador simples, um pulo de
## cada vez, tem pelo menos 0,24 s no nível 1, 0,2 no 5 e 0,16 no 10 para tocar).
##   godot --headless --path game -s res://tests/course_window_test.gd


func _run() -> void:
	_setup()
	_solve_checks([LEVELS[2]])
	var lines: PackedStringArray = []
	for chunk: Dictionary in db.get("leash_course").chunks:
		var id := str(chunk.id)
		var mins: PackedStringArray = []
		for entry: Array in LEVELS:
			var plan := _plan(id, int(entry[0]), float(entry[1]))
			var window := _windows(plan, course.call("world", plan), float(entry[2]))
			var label := "%s L%d" % [id, entry[0]]
			check(bool(window.ok), "%s: existe um jeito simples de passar (passo %s)" % [label, window.get("at", "")])
			if bool(window.ok):
				check(float(window.min) >= float(entry[2]) - 0.001, "%s: janela de %.2f s (pede %.2f)" % [label, window.min, entry[2]])
				mins.append("-" if float(window.min) > 8.0 else "%.2f" % window.min)
		lines.append("%s %s" % [id, "/".join(mins)])
	print("Janelas mínimas (s) L1/L5/L10: ", "; ".join(lines))
	_finish()
