extends SceneTree
## Medida (não é teste): godot --headless --path game -s res://tests/trick_play_measure.gd -- --levels=1,5,10 --profile=medio --runs=30
## `--mode=lesson` mede a Aula. Imprime por nível e perfil a % de patinhas e os percentis dos pontos.

const TRICKS := ["sit", "lie_down", "paw", "roll", "spin", "talk", "jump"]


func _initialize() -> void:
	var levels := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
	var profiles := ["lento", "medio", "bom"]
	var runs := 30
	var mode := "show"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--levels="):
			levels = Array(arg.substr(9).split(",")).map(func(s: String) -> int: return int(s))
		elif arg.begins_with("--profile="):
			profiles = Array(arg.substr(10).split(","))
		elif arg.begins_with("--runs="):
			runs = int(arg.substr(7))
		elif arg.begins_with("--mode="):
			mode = arg.substr(7)
	var motor: GDScript = load("res://scripts/state/trick_play.gd")
	var bot: GDScript = load("res://tests/helpers/trick_play_bot.gd")
	if mode == "lesson":
		for profile: String in profiles:
			var stars := [0, 0, 0, 0]
			var sum := 0.0
			for g in runs:
				var trick: String = TRICKS[g % TRICKS.size()]
				var sequence: Array = []
				for i in 10:
					sequence.append(trick if i < 3 or i % 2 == 0 else TRICKS[(g + i) % TRICKS.size()])
				var plan: Dictionary = motor.call("plan", "lesson", 1, 500 + g, {"trick": trick, "sequence": sequence, "fresh": true})
				var run: Object = bot.call("run", plan, profile, g)
				stars[motor.call("paws", plan, run)] += 1
				for value: int in run.results:
					sum += value
			print("AULA %s: 1*=%d%% 2*=%d%% 3*=%d%% soma média=%.1f" % [profile, roundi(100.0 * stars[1] / runs),
					roundi(100.0 * stars[2] / runs), roundi(100.0 * stars[3] / runs), sum / runs])
		quit()
		return
	for level: int in levels:
		var cuts: Array = motor.call("level_cfg", level).paws
		for profile: String in profiles:
			var scores: Array = []
			var got := [0, 0, 0]
			var hits := 0.0
			var missed := 0.0
			var chain := 0.0
			for g in runs:
				var plan: Dictionary = motor.call("plan", "show", level, 1000 + g * 37 + level, {"tricks": TRICKS})
				var run: Object = bot.call("run", plan, profile, g + level * 1000)
				scores.append(run.score)
				for i in 3:
					got[i] += 1 if run.score >= int(cuts[i]) else 0
				hits += run.counts.hits
				missed += run.counts.missed
				chain += run.counts.chain
			if "--scores" in OS.get_cmdline_user_args():
				print("SCORES %d %s %s" % [level, profile, str(scores)])
			scores.sort()
			var at := func(p: int) -> int: return scores[mini(runs - 1, runs * p / 100)]
			print("MED n=%d %s p1=%d%% p2=%d%% p3=%d%% p3q=%d p5=%d p10=%d p20=%d p35=%d p50=%d p60=%d p82=%d p85=%d hits=%.1f miss=%.1f chain=%.1f" % [
					level, profile, roundi(100.0 * got[0] / runs), roundi(100.0 * got[1] / runs), roundi(100.0 * got[2] / runs),
					at.call(3), at.call(5), at.call(10), at.call(20), at.call(35), at.call(50), at.call(60), at.call(82), at.call(85),
					hits / runs, missed / runs, chain / runs])
	quit()
