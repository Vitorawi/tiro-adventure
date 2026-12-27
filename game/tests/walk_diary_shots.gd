extends "res://tests/walk_box_shots.gd"
## Fotos e filme do Diário de passeios, dentro da caixa de passeios. Não é teste de regra; mede como o `walk_box_shots`.
## xvfb-run godot --path game --resolution 360x780 --fixed-fps 60 -s res://tests/walk_diary_shots.gd [-- --out=passeios_diario]
## Filme: acrescente -- --quadros=<pasta>.


## Quem já passeou um tanto: alguns achados, um raro e outros a caminho.
func travelled() -> void:
	fresh("all")
	var progress: RefCounted = state.get("progress")
	for item: String in ["stick", "acorn", "leaf", "pretty_leaf", "wildflower", "feather", "ribbon", "clover", "shell"]:
		progress.stats["walk_item:" + item] = 2
	for piece: String in ["plaid_bow", "flower_clip", "sponge_hat", "sponge_uniform", "bow_tie", "sailor_scarf", "explorer_backpack", "star_glasses", "glow_collar"]:
		progress.collection.erase(piece)
	progress.collection["flower_clip"] = true
	progress.collection["sponge_hat"] = true
	var pity: Dictionary = state.get("walk_state").pity
	for route: String in ["park_loop", "village_fair", "creek_walk", "bird_clearing", "hill_view", "sunset_walk"]:
		pity[route] = 4
		progress.stats["walk:" + route] = 4
	pity["legendary"] = 18
	state.call("_changed")
	quiet()


func swipe(from: Vector2, to: Vector2) -> void:
	for i in 14:
		var spot := from.lerp(to, clampf((i - 1) / 11.0, 0.0, 1.0))
		var event: InputEventMouse
		if i == 0 or i == 13:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = i == 0
			event = click
		else:
			var motion := InputEventMouseMotion.new()
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			event = motion
		event.position = spot
		event.global_position = spot
		root.push_input(event, true)
		await pause(1.0 / 60.0)


func _run() -> void:
	state = root.get_node("GameState")
	events = root.get_node("Events")
	events.state_changed.disconnect(Callable(root.get_node("SaveManager"), "_schedule_save"))
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "teething"
	var film := frames
	frames = ""
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await pause(0.5)
	if film == "":
		fresh("middle")
	else:
		travelled()
	events.world_requested.emit("park", "")
	await pause(4.0)
	quiet()
	open()
	await pause(1.2)
	if film == "":
		await tap("WalkDiaryButton")
		await pause(0.35)
		await shot("a_abrindo")
		await pause(1.8)
		await shot("b_comeco")
		await tap("WalkCard_creek_walk")
		await pause(1.2)
		await shot("c_fechado")
		travelled()
		await pause(0.4)
		open()
		await pause(0.8)
	frames = film
	await pause(0.8)
	await shot("d_menu")
	await tap("WalkDiaryButton")
	await pause(2.6)
	await shot("e_diario")
	await tap("WalkCard_flower_street")
	await pause(0.18)
	await shot("f_virando")
	await pause(1.8)
	await shot("g_raro_achado")
	await tap("Rare_flower_clip")
	await pause(0.5)
	await shot("h_nome")
	await pause(0.8)
	var wide := root.get_visible_rect().size
	var book := (main.find_child("DiaryBook", true, false) as Control).get_global_rect()
	await swipe(Vector2(book.end.x - 40.0, book.position.y + 60.0), Vector2(60.0, book.position.y + 66.0))
	await pause(1.6)
	await shot("i_dedo")
	for id: String in (["village_fair", "sunset_walk", "creek_walk", "bird_clearing", "hill_view", "park_lookout"] if film == "" else ["village_fair", "bird_clearing"]):
		await tap("WalkCard_" + id)
		await pause(1.6)
		await shot("j_" + id)
	await tap("DiaryLegend")
	await pause(2.2)
	await shot("k_lendario")
	await tap("DiaryBack")
	await pause(1.0)
	await shot("l_volta")
	if film == "":
		state.get("progress").stats["walk_item:pebble_heart"] = 1
		state.get("progress").seen.erase("diary:stick")
		state.call("_changed")
		await pause(0.3)
		await shot("m_flor_no_botao")
		await tap("WalkDiaryButton")
		await pause(1.5)
		await tap("WalkCard_bird_clearing")
		await pause(1.2)
		await shot("n_flor_no_cartao")
	print("WALK DIARY SHOTS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures, " ", wide)
	quit(0 if failures == 0 else 1)
