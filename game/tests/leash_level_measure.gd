extends SceneTree
## Mede os níveis do Passear junto com o bot probabilístico (não é teste de regra): imprime P(3 patinhas) e % de acertos por nível.
##   godot --headless --path game -s res://tests/leash_level_measure.gd [-- --n=150]

func _initialize() -> void:
	var db: Node = root.get_node("Database")
	var rules: Dictionary = db.get("leash")
	var bot: GDScript = load("res://tests/helpers/leash_bot.gd")
	var n := 150
	var max_level := 10
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--n="):
			n = int(arg.trim_prefix("--n="))
		if arg.begins_with("--max="):
			max_level = int(arg.trim_prefix("--max="))
	var profiles := {"bom": [0.035, 0.02], "medio": [0.055, 0.06]}
	var routes := ["park_loop", "flower_street", "forest_trail"]
	for name: String in profiles:
		var line := name + ":"
		var fractions := ""
		for level in range(1, max_level + 1):
			var wins := 0
			var total := 0
			var frac := 0.0
			for route: String in routes:
				var leash: Dictionary = db.get("walks").walks[route].leash
				for seed in n / routes.size():
					var rng := RandomNumberGenerator.new()
					rng.seed = seed * 31 + level
					var plan: Dictionary = LeashRules.plan(leash, rules, seed + 1000 * level, {}, false, {}, false, route, 6, level)
					var res: Dictionary = bot.call("play", plan, rules, float(profiles[name][0]), float(profiles[name][1]), rng)
					total += 1
					frac += float(res.fraction)
					if int(res.paws) >= 3:
						wins += 1
			line += " L%d=%d%%" % [level, roundi(100.0 * wins / total)]
			fractions += " %.2f" % (frac / total)
		print(line)
		print("  fração média:", fractions)
	quit(0)
