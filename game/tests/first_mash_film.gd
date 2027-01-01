extends SceneTree
## Filme do fim da primeira papinha (montar, a orelhinha, Dar ao Tiro), jogado pelo robô. NÃO é teste.
##   xvfb-run godot --path game --resolution 360x780 --fixed-fps 30 --write-movie x.avi -s res://tests/first_mash_film.gd
const Bot := preload("res://tests/helpers/cook_play_bot.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var state := root.get_node("GameState")
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.call("dev_week_goto", 1)
	state.call("dev_week_hour", 19)
	(state.get("week").get("tutorial") as Dictionary)["arrival"] = {"done": true}
	for id: String in ["carrot", "potato"]:
		state.get("inventory").call("add", id, 4)
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate() as Control
	root.add_child(main)
	for i in 4: await process_frame
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	var spec := {"name": "Papinha da vovó", "output": "", "items": ["carrot", "potato"], "mastery_key": "recipe:puppy_mash",
		"check": func() -> String: return "", "cook": func(stars: int, both: bool) -> String: return state.call("cook_many", "puppy_mash", 1, stars, both)}
	(load("res://scripts/ui/cook_together.gd") as GDScript).call("open", main, spec)
	for i in 4: await process_frame
	var game := (load("res://scripts/ui/cook_together.gd") as GDScript).call("current") as Control
	game.set("manual", true)
	var run: RefCounted = game.get("run")
	var brain: RefCounted = Bot.brain(2, 5)
	while int(run.get("stage")) < 2:  # passa depressa até a última etapa
		brain.call("tick", run, 1.0 / 60.0)
		game.call("advance", 1.0 / 60.0)
	print("FILM START ", Engine.get_frames_drawn())
	var idle := 0.0
	while str(game.get("phase")) != "done":
		# Espera a mãozinha mostrar o gesto antes de cada coisa nova.
		var kind := str(run.get("pstep"))
		idle = idle + 1.0 / 30.0
		if kind == "drop" and not (run.get("seen") as Dictionary).has("drop") and idle < 9.0 and bool(run.call("ready_to_drop")):
			game.call("advance", 1.0 / 30.0)
		else:
			for i in 2:
				brain.call("tick", run, 1.0 / 60.0)
				game.call("advance", 1.0 / 60.0)
			if kind != "drop": idle = 5.5
		await process_frame
	for i in 110: await process_frame
	var give := game.find_child("GiveToTiro", true, false) as Button
	give.pressed.emit()
	for i in 90: await process_frame
	quit()
