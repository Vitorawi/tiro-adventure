extends SceneTree
## Medida (não é teste): patinhas do percurso por nível para um jogador bom e um médio (robô com erro de tempo), para
## calibrar `paws` em leash_course.json. COURSE_PLANS = planos por nível (6),
## COURSE_ROUTE = caminho (park_loop), COURSE_LEVELS = níveis.
##   godot --headless --path game -s res://tests/course_measure.gd

const PLAYERS := [["bom", 0.04, 0.02], ["médio", 0.08, 0.08]]  # [nome, erro de tempo (s), esquecimento]
const ROUNDS := 25


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var course: GDScript = load("res://scripts/state/leash_course.gd")
	var bot: GDScript = load("res://tests/helpers/course_bot.gd")
	var db := root.get_node("Database")
	var cost := float(OS.get_environment("COURSE_COST")) if OS.get_environment("COURSE_COST") != "" else 14.0  # evita pulos à toa: toques frágeis
	var levels: Array = Array(OS.get_environment("COURSE_LEVELS").split_floats(",", false)) if OS.get_environment("COURSE_LEVELS") != "" else [1, 5, 10]
	var plans := int(OS.get_environment("COURSE_PLANS")) if OS.get_environment("COURSE_PLANS") != "" else 6
	var route := OS.get_environment("COURSE_ROUTE") if OS.get_environment("COURSE_ROUTE") != "" else "park_loop"
	var block: Dictionary = db.get("walks").walks[route].leash
	var friend := str(block.get("friend", ""))
	for level: int in levels:
		var fractions := {"bom": [], "médio": []}
		var ideal := 0.0
		var idle_top := 0.0
		for n in plans:
			var plan: Dictionary = course.call("plan", route, block, 1000 + n * 31, level, {}, friend, {}, 5 + n)
			var world: Dictionary = course.call("world", plan)
			var res: Dictionary = bot.call("solve", plan, world, 24, cost)
			var par := float(course.call("par", plan))
			var idle: Object = bot.call("replay", plan, [], world)
			idle_top = maxf(idle_top, float(idle.score) / par)
			ideal += float(res.run.score) / par / float(plans)
			var rng := RandomNumberGenerator.new()
			rng.seed = level * 100 + n
			for player: Array in PLAYERS:
				for i in ROUNDS:
					var run: Object = bot.call("play", plan, res.inputs, player[1], player[2], rng, world)
					(fractions[player[0]] as Array).append(float(run.score) / par)
		var thresholds: Array = course.call("paw_thresholds", {"route": route, "level": level})
		print("%s L%d parado: no máximo %.2f" % [route, level, idle_top])
		for player: Array in PLAYERS:
			var list: Array = fractions[player[0]]
			list.sort()
			var two := list.filter(func(f: float) -> bool: return f >= float(thresholds[0])).size()
			var three := list.filter(func(f: float) -> bool: return f >= float(thresholds[1])).size()
			var q := func(p: float) -> float: return list[clampi(int(p * list.size()), 0, list.size() - 1)]
			print("%s L%d %s: 3p %d%% 2p+ %d%% (cortes %s) | p10 %.3f p25 %.3f p33 %.3f p37 %.3f p45 %.3f p55 %.3f p62 %.3f p67 %.3f p75 %.3f p85 %.3f | perfeito %.2f" % [route, level, player[0],
					100 * three / list.size(), 100 * two / list.size(), thresholds, q.call(0.1), q.call(0.25), q.call(0.33), q.call(0.37), q.call(0.45), q.call(0.55), q.call(0.625), q.call(0.67), q.call(0.75), q.call(0.85), ideal])
	quit()
