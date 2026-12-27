extends SceneTree
## Fotos e filme da caixa de passeios (`WalkBox`) na Praça. Não é teste de regra; acusa FAIL se algo sai da tela,
## se um botão tem menos de 44 px ou se um texto passa da caixa dele.
## xvfb-run godot --path game --resolution 360x780 --fixed-fps 60 -s res://tests/walk_box_shots.gd [-- --out=passeios_menu]
## Filme: acrescente -- --quadros=<pasta> (um JPG por quadro; as fotos saem também).

const LEASHED: Array[String] = ["park_loop", "flower_street", "forest_trail", "sunset_walk", "park_lookout"]

var main: Node
var state: Node
var events: Node
var folder := ""
var frames := ""
var frame := 0
var failures := 0


func _initialize() -> void:
	var out := "passeios_menu"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--quadros="):
			frames = arg.trim_prefix("--quadros=")
			DirAccess.make_dir_recursive_absolute(frames)
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(4000).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_jpg(folder.path_join("%dx%d_%s.jpg" % [image.get_width(), image.get_height(), label]), 0.93)
	measure(label)


func measure(label: String) -> void:
	var board := root.find_child("WalksBoard", true, false) as Control
	if board == null:
		return
	var area := root.get_visible_rect()
	for node: Node in board.find_children("*", "Button", true, false):
		var button := node as Button
		var box := button.get_global_rect()
		if not button.is_visible_in_tree():
			continue
		if not area.grow(0.5).encloses(box) or box.size.y < 43.5:
			failures += 1
			print("FAIL %s: %s em %s" % [label, button.name, box])
	for node: Node in board.find_children("*", "Label", true, false):
		var text := node as Label
		if text.is_visible_in_tree() and text.autowrap_mode == TextServer.AUTOWRAP_OFF and text.get_minimum_size().x > text.size.x + 1.0 and text.clip_text:
			failures += 1
			print("FAIL %s: texto cortado %s" % [label, text.text])


## Espera; no filme grava cada quadro.
func pause(seconds: float) -> void:
	if frames == "":
		# Sem filme não desenha enquanto espera: precisa de --fixed-fps 60 (e sai daqui se o jogo ganhar partículas de GPU).
		RenderingServer.render_loop_enabled = false
		for i in int(seconds * 60.0):
			await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 5:
			await RenderingServer.frame_post_draw
		return
	for i in int(roundf(seconds * 60.0)):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(frames.path_join("%05d.jpg" % frame), 0.9)
		frame += 1
		await process_frame


func tap(node_name: String) -> void:
	var node := main.find_child(node_name, true, false) as Control
	if node == null:
		failures += 1
		print("FAIL não achei ", node_name)
		return
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = node.get_global_rect().get_center()
		click.global_position = click.position
		click.pressed = down
		root.push_input(click, true)
		await pause(0.07)


func quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			(layer as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


## "start" = capítulo 12; "middle" = três caminhos e coragem no meio; "all" = tudo aberto.
func fresh(kind: String) -> void:
	events.sheet_close_requested.emit()
	state.call("reset")
	var progress: RefCounted = state.get("progress")
	progress.seen["intro"] = true
	state.get("growth").phase = "teething"
	for id: String in ["welcome", "lais_bed", "bloblo_meet", "main_2_order", "nina_meet", "nina_walk", "park_leash", "park_training", "park_tour", "park_first_walk"]:
		progress.claimed_quests[id] = true
	progress.stats["leash_training"] = 1
	if kind != "start":
		progress.claimed_quests["trail_fred_treat"] = true
	if kind == "all":
		progress.claimed_quests["lookout_walk"] = true
		state.call("dev_unlock_everything")
		progress.stats["walk"] = 30
		state.get("growth").phase = "adult"
		for route: String in LEASHED:
			progress.stats["leash_walk:" + route] = 3
			progress.stats["walk:" + route] = 1
			state.get("park").leash_best[route] = 2
			state.get("park").leash_level[route] = [7, 5, 3, 10, 2][LEASHED.find(route)]
			state.get("park").leash_record[route] = {"score": 1840, "combo": 14}
		state.call("dev_add_courage", 120)
		for friend: String in ["pipoca", "fred", "mel"]:
			progress.stats["friend_met:" + friend] = 1
			state.get("friend_state").friends[friend] = {"gifts": 6, "last_window": "", "claimed_hearts": 3, "best_at": 0.0, "last_visit": 0.0, "visit_pending": false, "visit_gift": {}, "duo_window": ""}
	else:
		state.call("dev_reset_courage")
		progress.stats["leash_walk:park_loop"] = 4 if kind == "middle" else 0
		progress.stats["walk"] = 6 if kind == "middle" else 0
		if kind == "middle":
			state.call("dev_add_courage", 20)
			state.get("park").leash_best["park_loop"] = 3
			state.get("park").leash_record["park_loop"] = {"score": 920, "combo": 9}
			state.get("park").leash_level["park_loop"] = 4
	state.call("dev_skip_leash_hints")
	state.get("dog").needs["energy"] = 100.0
	for row: Dictionary in root.get_node("Database").get("week_tutorials"):
		state.week.tutorial[str(row.id)] = {"done": true}
	state.call("_mark_all_seen")
	state.call("_changed")
	quiet()


func open() -> void:
	events.sheet_requested.emit("Passeios", load("res://scripts/ui/walks_ui.gd").call("build"))


func _run() -> void:
	state = root.get_node("GameState")
	events = root.get_node("Events")
	events.state_changed.disconnect(Callable(root.get_node("SaveManager"), "_schedule_save"))
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "teething"
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await pause(0.7)
	fresh("middle")
	events.world_requested.emit("park", "")
	await pause(4.0)
	quiet()
	await pause(0.8)
	await shot("a_praca")
	open()
	await pause(0.2)
	await shot("b_subindo")
	await pause(1.4)
	await shot("c_menu")
	await tap("Level_5")
	await pause(0.9)
	await shot("d_nivel")
	await tap("WalkCard_flower_street")
	await pause(1.6)
	await shot("e_flores")
	await tap("WalkCard_sunset_walk")
	await pause(1.4)
	await shot("f_fechado")
	await tap("WalkCard_hill_view")
	await pause(1.4)
	await shot("g_morro_fechado")
	fresh("start")
	await pause(0.4)
	open()
	await pause(1.5)
	await shot("h_comeco")
	fresh("all")
	await pause(0.4)
	open()
	await pause(1.6)
	await shot("i_tudo")
	for id: String in ["forest_trail", "sunset_walk", "park_lookout", "village_fair", "creek_walk", "bird_clearing", "hill_view"]:
		await tap("WalkCard_" + id)
		await pause(1.3)
		await shot("j_" + id)
	await tap("WalkCard_forest_trail")
	await pause(0.5)
	await tap("LeashBuddy")
	await pause(1.6)
	await shot("k_dupla")
	await tap("CloseBox")
	await pause(0.8)
	await shot("l_fechou")
	state.call("start_walk", "park_loop")
	open()
	await pause(1.4)
	await shot("m_passeando")
	await tap("CloseBox")
	await pause(0.6)
	main.call("show_screen", &"pet")
	await pause(0.8)
	state.call("cancel_walk")
	open()
	await pause(1.4)
	await shot("n_na_tela_do_tiro")
	print("walk_box_shots: %d falhas, %d quadros" % [failures, frame])
	quit(1 if failures > 0 else 0)
