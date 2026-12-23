extends SceneTree
## Medida (não é teste): godot --headless --path game -s res://tests/yard_ball_measure.gd -- --levels=1,2 --games=24 --skills=good,medium


func _initialize() -> void:
	var levels := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
	var skills := ["perfect", "good", "medium", "bad"]
	var games := 24
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--levels="):
			levels = Array(arg.substr(9).split(",")).map(func(s: String) -> int: return int(s))
		elif arg.begins_with("--skills="):
			skills = Array(arg.substr(9).split(","))
		elif arg.begins_with("--games="):
			games = int(arg.substr(8))
	var motor: GDScript = load("res://scripts/state/yard_ball.gd")
	var bot: GDScript = load("res://tests/helpers/yard_ball_bot.gd")
	for level: int in levels:
		for skill: String in skills:
			var scores: Array = []
			var sum := {"throws": 0.0, "hits": 0.0, "bounce": 0.0, "score": 0.0, "empty": 0.0, "stars": 0.0, "wish": 0.0, "combo": 0.0, "catch": 0.0, "dang": 0.0, "lost": 0.0}
			var rows := {1: [0.0, 0], 2: [0.0, 0], 3: [0.0, 0]}
			var trip := 0.0
			var lanes := [0.0, 0.0, 0.0]
			var bonus := 0.0
			var worst := 0.0
			for g in games:
				var plan: Dictionary = motor.call("plan", level, 1000 + g * 37 + level, {})
				var run: Object = bot.call("run_match", plan, skill, g)
				scores.append(run.score)
				for i in 3:
					lanes[i] += run.row_hits[i]
				bonus += run.bonus_hits
				sum.throws += run.throws
				sum.hits += run.hits
				sum.bounce += run.bounce_points
				sum.score += run.score
				sum.empty += run.empty_total
				sum.stars += run.stars
				sum.wish += run.wishes_done
				sum.combo += run.max_combo
				sum.catch += run.catches
				sum.dang += run.dangered
				sum.lost += run.lost_seconds
				trip = maxf(trip, run.max_trip)
				for row: int in run.trip_times:
					rows[row][0] += run.trip_times[row][0]
					rows[row][1] += run.trip_times[row][1]
				worst = maxf(worst, run.max_empty)
			scores.sort()
			print("MED level=%d skill=%s dang=%.1f%% lost=%.1f throws=%.1f empty_max=%.2f empty_avg=%.1f hit=%.0f%% bounce=%.0f%% stars=%.2f wishes=%.2f combo=%.1f catch=%.1f t1=%.2f t2=%.2f t3=%.2f tmax=%.2f p10=%d p30=%d p35=%d p50=%d p65=%d p70=%d p80=%d p90=%d" % [
					level, skill, 100.0 * sum.dang / maxf(1.0, sum.throws), sum.lost / games, sum.throws / games, worst, sum.empty / games, 100.0 * sum.hits / maxf(1.0, sum.throws),
					100.0 * sum.bounce / maxf(1.0, sum.score), sum.stars / games, sum.wish / games, sum.combo / games, sum.catch / games, rows[1][0] / maxf(1, rows[1][1]), rows[2][0] / maxf(1, rows[2][1]), rows[3][0] / maxf(1, rows[3][1]), trip,
					scores[games / 10], scores[games * 3 / 10], scores[games * 35 / 100], scores[games / 2], scores[games * 65 / 100], scores[games * 7 / 10], scores[games * 4 / 5], scores[games * 9 / 10]])
			var total: float = maxf(1.0, lanes[0] + lanes[1] + lanes[2])
			print("ROWS level=%d skill=%s near=%d mid=%d far=%d bonus=%.1f" % [level, skill, roundi(100 * lanes[0] / total), roundi(100 * lanes[1] / total), roundi(100 * lanes[2] / total), bonus / games])
			print("SCORES level=%d skill=%s %s" % [level, skill, str(scores)])
	quit()
