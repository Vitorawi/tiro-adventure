extends SceneTree
## Medida (não é teste): pontos de gente devagar, comum e boa em cada fase do caminho do quintal.
## godot --headless --path game -s res://tests/yard_path_measure.gd -- --stage=1 --games=30 --out=/tmp/fase1.json
## A conta de partidas e tempo até cada marca sai de tools/yard_path_report.py, com os arquivos desta medida.

const PEOPLE := [["devagar", "bad", "careful"], ["comum", "medium", "medium"], ["boa", "good", "good"]]


func _initialize() -> void:
	var stage := 1
	var games := 30
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			stage = int(arg.substr(8))
		elif arg.begins_with("--games="):
			games = int(arg.substr(8))
		elif arg.begins_with("--out="):
			out = arg.substr(6)
	var index := stage - 1
	var motor: Script = load("res://scripts/state/yard_ball.gd" if index % 2 == 0 else "res://scripts/state/yard_rain.gd")
	var bot: Script = load("res://tests/helpers/yard_ball_bot.gd" if index % 2 == 0 else "res://tests/helpers/yard_rain_bot.gd")
	var level := index / 2 + 1
	var result := {"stage": stage, "people": {}}
	for profile: Array in PEOPLE:
		var scores: Array[int] = []
		var seconds := 0.0
		var stars := [0, 0, 0]
		for i in games:
			var plan: Dictionary = motor.call("plan", level, 1000 + i * 977, {})
			var run: Object = bot.call("run_match", plan, profile[1 + index % 2], i * 100 + stage)
			scores.append(int(run.call("value")))
			stars[int(motor.call("paws_of", run)) - 1] += 1
			seconds += float(run.get("time"))
		scores.sort()
		result.people[profile[0]] = {"scores": scores, "stars": stars, "seconds": seconds / games}
		print("fase %d %s: %s %s" % [stage, profile[0], stars, scores])
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify(result))
	quit()
