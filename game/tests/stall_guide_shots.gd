extends "res://tests/tutorial_fix_shots.gd"
## Fotos do guia dentro das telas cheias (banca, carroça, cozinha, bancada, passeios...). NÃO é teste.
## Na banca e na carroça a frase vai no balão de quem vende, sem balãozinho solto. Uma tela: `-- --only=cart`.
## Rodar SEM --headless, como o tutorial_fix_shots. PNGs em build/screenshots/stall_guide/.

const OUT := "res://../build/screenshots/stall_guide/"
## [lição, passo da história que a abre, mundo, lugar, toques antes da foto]
const PLACES := [
	["market", "week_market", "farm", "early_market", []],
	["plots", "week_plots", "farm", "early_market", ["NotebookTab_buy"]],
	["cart", "week_cart_order", "farm", "week_cart", []],
	["coop", "week_coop", "farm", "shop:week_coop", []],
	["invent", "week_invent", "house", "stove", ["InventHalf"], ["stove"]],
	["wood_order", "cart_crate", "farm", "week_cart", []],
	["plank_make", "build_planks", "farm", "workbench", ["Dish_cut_sticks"], ["workbench"]],  # com outra coisa escolhida, a vovó diz qual é
	["walk_choice", "park_first_walk", "park", "walk", []],
	["milk_dish", "farm_milk_porridge", "house", "stove", ["InventHalf"], ["stove"]],
]


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/helpers/week_story_clock.gd"))
	var only := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=")
	for entry: Array in PLACES:
		if only == "" or only == entry[0]:
			await _place(entry)
	print("STALL GUIDE SHOTS: ", "OK" if failures == 0 else "FALHAS %d" % failures)
	quit(0 if failures == 0 else 1)


func _place(entry: Array) -> void:
	if main != null:
		main.queue_free()
		await _wait(0.3)
	state.call("set_clock", 1792411200.0)
	state.call("reset")
	state.call("_count", "arrival_box")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	state.progress.seen["intro"] = true
	state.progress.seen["npc_intro:merchant"] = true
	state.call("finish_fishing_tutorial")
	state.call("finish_album_tutorial")
	_until(entry[1])
	if int(db.quests[entry[1]].chapter) >= 12:
		state.call("dev_start_praca")
		_until(entry[1])
	state.week.tutorial[entry[0]] = {}
	state.week.tutorial["arrival"] = {"done": true}
	for upgrade: String in entry[5] if entry.size() > 5 else []:
		state.progress.owned[upgrade] = true
	state.progress.seen["npc_intro:bloblo"] = true
	state.set("coins", 400)
	state.inventory.add("wood", 6)
	state.inventory.add("carrot", 8)
	if entry[0] == "milk_dish":
		state.inventory.add("milk", 3)
		state.inventory.add("oat", 3)
	if entry[0] == "cart":
		state.inventory.counts.clear()  # sem prato pronto: a lição explica o que fazer
	if entry[0] == "wood_order":
		state.inventory.add("crate", 1)
		state.call("_count", "produce:crate")
	state.take_prizes(state.prizes_waiting().map(func(prize: Dictionary) -> String: return str(prize.id)))
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await _wait(1.5)
	_clear_modals()
	root.get_node("Events").world_requested.emit(entry[2], entry[3])
	await _wait(2.2)
	_clear_modals()
	for node_name: String in entry[4]:
		await _press(node_name)
	await _wait(0.8)
	var guide := _guide()
	var hint := _node("WeekTutorialHint")
	print("  %s: %s, balãozinho %s" % [entry[0], guide, hint.get_global_rect() if hint != null else "não"])
	_check(guide[0] == entry[0], "%s: a lição está à vista (%s)" % [entry[0], guide])
	if _node("SellBoard") != null or _node("CartBoard") != null:
		_check(hint == null, entry[0] + ": nada solto por cima da banca")
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT) + "%d_%s.png" % [root.size.x, entry[0]])
