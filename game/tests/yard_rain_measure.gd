extends SceneTree
## Medida (não é teste): godot --headless --path game -s res://tests/yard_rain_measure.gd -- --levels=1,5 --games=30 --skills=medium,good
## Imprime por nível e perfil: pontos, % de 3 patinhas, entregas e torre média, e o que aconteceu.


func _initialize() -> void:
	var levels := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
	var skills := ["careful", "medium", "good", "greedy"]
	var games := 30
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--levels="):
			levels = Array(arg.substr(9).split(",")).map(func(s: String) -> int: return int(s))
		elif arg.begins_with("--skills="):
			skills = Array(arg.substr(9).split(","))
		elif arg.begins_with("--games="):
			games = int(arg.substr(8))
	var motor: GDScript = load("res://scripts/state/yard_rain.gd")
	var bot: GDScript = load("res://tests/helpers/yard_rain_bot.gd")
	for level: int in levels:
		var cuts: Array = motor.call("level_cfg", level).paws
		for skill: String in skills:
			var scores: Array = []
			var sum := {"deliveries": 0.0, "items": 0.0, "catches": 0.0, "topples": 0.0, "steals": 0.0, "full": 0.0, "wish": 0.0, "gold": 0.0, "save": 0.0, "throws": 0.0}
			var three := 0
			var two := 0
			for g in games:
				var plan: Dictionary = motor.call("plan", level, 1000 + g * 37 + level, {})
				var run: Object = bot.call("run_match", plan, skill, g)
				scores.append(run.score)
				three += 1 if run.score >= int(cuts[1]) else 0
				two += 1 if run.score >= int(cuts[0]) else 0
				sum.deliveries += run.deliveries
				sum.items += run.pot_items
				sum.catches += run.catches
				sum.topples += run.topples
				sum.steals += run.steals
				sum.full += run.fulls
				sum.wish += run.wishes_done
				sum.gold += run.golds
				sum.save += run.saves
				sum.throws += run._serial
			scores.sort()
			var mean := 0.0
			for s: int in scores:
				mean += s
			if "--scores" in OS.get_cmdline_user_args():
				print("SCORES %d %s %s" % [level, skill, str(scores)])
			print("MED level=%d skill=%s three=%d%% two=%d%% mean=%d p10=%d p35=%d p50=%d p60=%d p70=%d p80=%d p90=%d deliv=%.1f tower=%.1f pot=%.1f thrown=%.0f catch=%.0f topple=%.1f steal=%.1f full=%.1f wish=%.1f gold=%.1f save=%.1f" % [
					level, skill, roundi(100.0 * three / games), roundi(100.0 * two / games), roundi(mean / games),
					scores[games / 10], scores[games * 35 / 100], scores[games / 2], scores[games * 60 / 100], scores[games * 7 / 10], scores[games * 4 / 5], scores[games * 9 / 10],
					sum.deliveries / games, sum.items / maxf(1.0, sum.deliveries), sum.items / games, sum.throws / games, sum.catches / games,
					sum.topples / games, sum.steals / games, sum.full / games, sum.wish / games, sum.gold / games, sum.save / games])
	quit()
