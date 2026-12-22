extends SceneTree
## Medida (não é teste): patinhas do percurso por nível para um jogador bom e um médio (robô com erro de tempo), para
## calibrar `paws` em leash_course.json. COURSE_PLANS = planos por nível (6).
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
	var thresholds: Array = db.get("leash_course").paws
	var block: Dictionary = db.get("walks").walks.park_loop.leash
	for level: int in levels:
		var fractions := {"bom": [], "médio": []}
		var ideal := 0.0
		var idle_top := 0.0
		for n in plans:
			var plan: Dictionary = course.call("plan", "park_loop", block, 1000 + n * 31, level, {}, "pipoca", {}, 5)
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
		print("  parado L%d: no máximo %.2f" % [level, idle_top])
		for player: Array in PLAYERS:
			var list: Array = fractions[player[0]]
			list.sort()
			var two := list.filter(func(f: float) -> bool: return f >= float(thresholds[0])).size()
			var three := list.filter(func(f: float) -> bool: return f >= float(thresholds[1])).size()
			var table: PackedStringArray = []
			for cut: float in [0.3, 0.35, 0.4, 0.42, 0.45, 0.5, 0.65, 0.7]:
				table.append("%.2f=%d%%" % [cut, 100 * list.filter(func(f: float) -> bool: return f >= cut).size() / list.size()])
			print("  passa de: ", " ".join(table))
			var q := func(p: float) -> float: return list[clampi(int(p * list.size()), 0, list.size() - 1)]
			print("L%d %s: 1p %d%% 2p %d%% 3p %d%% | fração p15 %.2f p35 %.2f p50 %.2f p80 %.2f | robô perfeito %.2f" % [level, player[0],
					100 - 100 * two / list.size(), 100 * (two - three) / list.size(), 100 * three / list.size(), q.call(0.15), q.call(0.35), q.call(0.5), q.call(0.8), ideal])
	quit()
