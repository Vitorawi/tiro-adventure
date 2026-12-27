extends "res://tests/leash_run_test.gd"
## A Trilha do Bosque na tela `LeashRun`: desenhos da mata, ninho, vento do toco, abelhão, tronco que cai, cogumelo,
## coruja, faixa de nível com a novidade e dicas de primeira vez com as palavras da mata.
##   godot --headless --path game -s res://tests/leash_run_trail_test.gd

const TRAIL := ["mata_saida", "mata_redes", "mata_ninhos", "mata_toco", "mata_abelhao", "mata_tronco_cai", "mata_copas", "mata_coruja", "mata_tres_cogumelos", "mata_toras", "mata_chegada"]


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	events = root.get_node("Events")
	db = root.get_node("Database")
	leash = load("res://scripts/ui/leash_walk.gd")
	course = load("res://scripts/state/leash_course.gd")
	bot = load("res://tests/helpers/course_bot.gd")
	events.toast_requested.connect(func(text: String) -> void: toasts.append(text))
	root.size = Vector2i(360, 780)
	await frames(2)
	_fresh()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(6)
	quiet()
	await _trail_race()
	print("LEASH RUN TRAIL: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _open_ids(route: String, ids: Array, level: int) -> Control:
	var plan: Dictionary = course.call("plan_from_ids", route, ids, level, {"seed": 7})
	plan["id"] = "test"
	plan["route"] = route
	var walk: Control = (load("res://scripts/ui/leash_run.gd") as GDScript).new()
	walk.set("route", route)
	walk.set("plan", plan)
	walk.set("manual", true)
	walk.name = "LeashWalk"
	main.add_child(walk)
	await frames(3)
	walk.set_process(false)
	return walk


func _close_walk(walk: Control) -> void:
	walk.set("finished", true)
	walk.call("_release_host")
	walk.queue_free()
	await frames(3)


func _trail_race() -> void:
	var walk := await _open_ids("forest_trail", TRAIL, 10)
	var world: Dictionary = walk.call("world_data")
	var view: Node = walk.get("_world")
	check(str(world.theme) == "forest_trail" and bool(view.get("_themed")), "tema da mata")
	for name: String in ["ground_mid", "soil", "flowers", "flower", "thorns", "log", "owl_0", "armadillo_1"]:
		check((view.call("tex", name) as Texture2D).resource_path.contains("/mata/"), "desenho da mata: " + name)
	check(walk.find_child("LevelBannerNews", true, false) == null or (walk.find_child("LevelBannerNews", true, false) as Label).text.begins_with("Novo"),
			"a faixa conta a novidade do percurso")
	var solved: Dictionary = bot.call("solve", walk.get("plan"), world, 14)
	var expected: RefCounted = solved.run
	var inputs: Array = solved.inputs
	var cursor := 0
	var run: RefCounted = walk.get("run")
	var seen := {}
	var worst := 0.0
	var guard := 0
	while guard < 9000 and str(walk.get("state")) == "walk":
		guard += 1
		var step := roundi(float(run.t) * 60.0)
		while cursor < inputs.size() and int(inputs[cursor].s) <= step:
			match str(inputs[cursor].a):
				"pj": walk.call("jump_press")
				"rj": walk.call("jump_release")
				"pd": walk.call("duck_press")
				"rd": walk.call("duck_release")
			cursor += 1
		var before := Time.get_ticks_usec()
		tick(walk)
		worst = maxf(worst, float(Time.get_ticks_usec() - before) / 1000.0)
		var hint := str(walk.call("hint_active"))
		if hint != "":
			seen["hint:" + hint] = true
			if hint == "spring":
				check(str(walk.call("_hint_text", hint)).begins_with("Cogumelo"), "a dica da mola fala do cogumelo")
		for ev: Dictionary in run.out:
			seen[str(ev.kind)] = true
		if run.in_wind:
			seen["glide"] = str(view.call("frame_name")) == "tiro_fly"
		if guard % 30 == 0:
			await frames(1)
	check(int(run.score) == int(expected.score) and int(run.hurts) == int(expected.hurts), "trilha nível 10: mesmo resultado do motor (%d / %d)" % [run.score, expected.score])
	for kind: String in ["bounce", "crack", "drop", "wind", "double"]:
		check(seen.has(kind), "a corrida passou por: " + kind)
	check(bool(seen.get("glide", false)), "no vento o Tiro plana com pose própria")
	for id: String in ["spring", "wind", "bee", "cracked"]:
		check(seen.has("hint:" + id), "dica de primeira vez: " + id)
	print("trilha nível 10: pior tick %.2f ms, tropeços %d, quedas %d" % [worst, run.hurts, run.splashes])
	await _close_walk(walk)
	await frames(4)
	for id: String in ["spring", "wind", "bee", "cracked"]:
		check(bool(state.call("leash_hint_seen", "course_" + id)), "dica gravada ao sair: " + id)
