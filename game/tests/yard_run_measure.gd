extends SceneTree
## Medida (não é teste): godot --headless --path game -s res://tests/yard_run_measure.gd -- --levels=1,2 --games=40
## Por nível e perfil: o que a fase conta, as estrelas, batidas e quem chega ao fim.


func _initialize() -> void:
	var levels := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
	var skills := ["careful", "medium", "good", "perfect"]
	var games := 40
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--levels="):
			levels = Array(arg.substr(9).split(",")).map(func(s: String) -> int: return int(s))
		elif arg.begins_with("--skills="):
			skills = Array(arg.substr(9).split(","))
		elif arg.begins_with("--games="):
			games = int(arg.substr(8))
	var motor: GDScript = load("res://scripts/state/yard_run.gd")
	var bot: GDScript = load("res://tests/helpers/yard_run_bot.gd")
	for level: int in levels:
		for skill: String in skills:
			var values: Array = []
			var stars := [0, 0, 0, 0]
			var hits := 0
			var home := 0
			var passed := 0
			for g in games:
				var run: Object = bot.call("run_match", motor.call("plan", level, 1000 + g * 37 + level), skill, g)
				values.append(run.value())
				stars[motor.call("paws_of", run)] += 1
				hits += run.hits
				passed += run.passed
				home += 1 if run.dist >= run.total else 0
				if skill == "perfect" and run.hits > 0 and "--why" in OS.get_cmdline_user_args():
					print("BATEU nível %d semente %d em %d de %d" % [level, 1000 + g * 37 + level, run.hits, run.total])
			values.sort()
			print("N%d %-8s p10=%d p30=%d p50=%d p70=%d p90=%d estrelas=%s batidas=%.1f passou=%.0f chegou=%d%%" % [level, skill,
					values[games / 10], values[games * 3 / 10], values[games / 2], values[games * 7 / 10], values[games * 9 / 10],
					str(stars), float(hits) / games, float(passed) / games, 100 * home / games])
	quit()
