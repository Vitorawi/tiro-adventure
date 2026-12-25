extends SceneTree
## Medida da pesca (não é teste), pelos robôs do laboratório: quanto cada peixe é pego, quanto dura e por que escapa.
## godot --headless --path game -s res://tests/lake_measure.gd -- --bot=vitor --zona=raso|meio|fundo|lenda [--n=12] [--diff=1] [--ajuda=glow] [--peixe=fish_pacu]
## Uma linha por peixe: % pego, três patinhas, segundos na lagoa e na briga (mediana), nós perdidos e o motivo de cada fuga.

const LakeBot := preload("res://tests/helpers/lake_bot.gd")


func _initialize() -> void:
	var opts := {"bot": "vitor", "zona": "raso", "n": "12", "diff": "1", "ajuda": "", "peixe": ""}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=")
		if parts.size() == 2:
			opts[parts[0]] = parts[1]
	var motor: GDScript = load("res://scripts/state/lake_fishing.gd")
	var catalog: Dictionary = motor.call("catalog")
	var ids: Array = catalog.legends.keys() if opts.zona == "lenda" else catalog.fish.keys().filter(func(id: String) -> bool: return str(catalog.fish[id].zone) == opts.zona)
	if opts.peixe != "":
		ids = [opts.peixe]
	for id: String in ids:
		var caught := 0
		var gold := 0
		var knots := 0
		var lake: Array = []
		var fight: Array = []
		var why := {}
		var rounds := int(opts.n)
		for n in rounds:
			var run: Object = motor.call("new_run", motor.call("trial_plan", id, 100 + n, float(opts.diff), str(opts.ajuda)))
			var player: Object = LakeBot.new(str(opts.bot))
			while not run.finished() and run.steps < 60 * 200:
				player.think(run)
				run.step()
				run.lake.events.clear()
				if run.duel != null:
					run.duel.events.clear()
			if run.duel == null:
				why["não fisgou"] = int(why.get("não fisgou", 0)) + 1
				continue
			var out: Dictionary = run.result()
			caught += int(out.caught)
			gold += int(out.caught and int(out.paws) == 3)
			knots += int(out.knots_lost)
			lake.append(run.lake.time)
			fight.append(run.duel.time)
			if not out.caught:
				why[str(out.why)] = int(why.get(str(out.why), 0)) + 1
		lake.sort()
		fight.sort()
		print("%-18s %3d%%  3 patinhas %3d%%  lagoa %4.0f s  briga %4.0f s  nós %.1f  %s" % [id, roundi(100.0 * caught / rounds), roundi(100.0 * gold / rounds),
				lake[lake.size() / 2] if not lake.is_empty() else 0.0, fight[fight.size() / 2] if not fight.is_empty() else 0.0, float(knots) / rounds, str(why) if not why.is_empty() else ""])
	quit()
