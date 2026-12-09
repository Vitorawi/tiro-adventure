extends "res://tests/leash_shots.gd"
## Capturas da etapa 08 do plano "Praça e mata": bicicleta e acalmar, mirante, passeio em dupla (escolha e Mel ao lado),
## Para crescer do Aventureiro com o grupo Passeios, ajuda da coragem, cerimônia do Aventureiro, Prado aberto, Caverna
## trancada e a Vila no capítulo 18. NÃO é teste de regra. Rodar SEM --headless, uma resolução por vez:
##   godot --path game --resolution 360x780 -s res://tests/praca_explorer_shots.gd -- --out=praca_08
## PNGs em build/screenshots/<out>/<largura>x<altura>_<nome>.png.


func fresh() -> void:
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	var progress: RefCounted = state.get("progress")
	progress.seen["intro"] = true
	state.get("growth").phase = "teething"
	for chapter in range(1, 17):
		for id: String in progress.main_quests(chapter):
			progress.claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk", "nina_pipoca", "nina_trick", "nina_routes", "guide_meet"]:
		progress.claimed_quests[id] = true
	for upgrade in ["stove", "chicken_coop", "cow_barn", "farm", "workbench", "warehouse", "forest_open"]:
		progress.owned[upgrade] = true
	progress.stats["walk"] = 10
	state.call("dev_content_day", 17)
	state.call("dev_add_courage", 48)
	state.call("_mark_all_seen")
	rest()


func hearts(id: String, gifts: int) -> void:
	var friend_state: RefCounted = state.get("friend_state")
	var entry: Dictionary = friend_state.call("entry", id).duplicate(true)
	entry["gifts"] = gifts
	friend_state.get("friends")[id] = entry


func open_with(route: String, buddy: String = "") -> Control:
	rest()
	quiet()
	leash.call("open", main, route, {"manual": true, "buddy": buddy})
	await pause(0.25)
	return game()


func growth_panel(name: String, scroll: int = 0) -> void:
	main.call("show_screen", &"pet")
	await frames(2)
	quiet()
	load("res://scripts/ui/growth_ui.gd").call("open")
	await pause(0.7)
	await shot(name)
	var box := main.find_child("FrameScroll", true, false) as ScrollContainer
	if scroll > 0 and box != null:
		box.scroll_vertical = scroll
		await pause(0.4)
		await shot(name + "_rolado")
	root.get_node("Events").emit_signal("sheet_close_requested")
	await pause(0.4)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	leash = load("res://scripts/ui/leash_walk.gd")
	fresh()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await pause(0.8)
	quiet()
	# (a) bicicleta: aviso e acalmando.
	var walk := await open_with("sunset_walk")
	if walk != null:
		drive(walk, func() -> bool:
			for i in (walk.get("_events") as Array).size():
				if (walk.get("_warned") as Dictionary).has(i) and not (walk.get("_resolved") as Dictionary).has(i):
					return true
			return false, 90.0)
		await pause(0.1)
		await shot("a_bicicleta_aviso")
		if held:
			release()
		drive(walk, func() -> bool: return str(walk.get("state")) == "frozen", 12.0, false)
		for i in 20:
			tick(walk, 1.0 / 30.0)
		var rect := walk.call("tiro_rect") as Rect2
		press(rect.get_center())
		for i in 20:
			tick(walk, 1.0 / 30.0)
		await pause(0.1)
		await shot("a2_acalmando")
		release()
		await finish_game()
	# (b) mirante: o susto do gato.
	fresh()
	state.call("dev_leash_ready", "park_lookout")
	walk = await open_with("park_lookout")
	if walk != null:
		drive(walk, func() -> bool: return float(walk.get("progress")) > 0.5, 90.0)
		await pause(0.1)
		await shot("b_mirante")
		await finish_game()
	# (c) painel com a escolha do parceiro.
	fresh()
	hearts("mel", 1)
	hearts("pipoca", 1)
	hearts("fred", 1)
	await panel()
	await shot("c_painel_sem_escolha")
	load("res://scripts/ui/walks_ui.gd").call("choose_buddy", "mel")
	await pause(0.5)
	await shot("c2_painel_mel_escolhida")
	await close_sheet()
	# (d) Mel andando junto.
	walk = await open_with("park_loop", "mel")
	if walk != null:
		drive(walk, func() -> bool: return float(walk.get("progress")) > 0.15, 30.0)
		await pause(0.1)
		await shot("d_mel_junto")
		await finish_game()
	load("res://scripts/ui/walks_ui.gd").call("choose_buddy", "")
	# (e) Para crescer: meio e pronto.
	fresh()
	state.call("dev_add_courage", 22)
	state.get("progress").stats["leash_walk"] = 5
	state.get("progress").stats["routes"] = 2
	hearts("pipoca", 1)
	hearts("fred", 3)
	state.call("_changed")
	await growth_panel("e_crescer_passeios_meio", 560)
	var help: Script = load("res://scripts/ui/task_help.gd")
	help.call("open", "growth_req", "courage")
	await pause(0.6)
	await shot("e2_ajuda_coragem")
	root.get_node("Events").emit_signal("sheet_close_requested")
	await pause(0.4)
	state.call("dev_complete_growth_reqs")
	await growth_panel("f_crescer_pronto", 560)
	# (g) cerimônia.
	state.call("grow")
	await pause(0.3)
	main.get("_growth_ceremony").call("open", "explorer")
	await pause(5.5)
	await shot("g_cerimonia_aventureiro")
	main.get("_growth_ceremony").hide()
	quiet()
	# (h) Prado aberto e Caverna trancada.
	state.call("dev_add_courage", 45)
	state.call("_sync_auto_grants")
	main.call("show_screen", &"map")
	await pause(0.5)
	main.call("_on_world_requested", "nature", "")
	await pause(1.2)
	quiet()
	await shot("h_natureza_prado_aberto")
	var help2: Script = load("res://scripts/ui/task_help.gd")
	help2.call("open", "quest", "guide_open_cave")
	await pause(0.6)
	await shot("i_caverna_trancada_motivo")
	root.get_node("Events").emit_signal("sheet_close_requested")
	await pause(0.4)
	# (j) Vila aberta no capítulo 18.
	main.call("_on_world_requested", "village", "")
	await pause(1.2)
	quiet()
	await shot("j_vila")
	print("PRACA EXPLORER SHOTS: ok em ", folder)
	quit(0)
