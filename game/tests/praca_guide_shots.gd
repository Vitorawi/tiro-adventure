extends SceneTree
## Capturas do guia depois do Dentinhos (coleira, Praça, Nina) e do toque no cartão da Praça.
## Não é teste de regra. Rodar SEM --headless:
##   godot --path game --resolution 360x780 -s res://tests/praca_guide_shots.gd -- --out=praca_guia

const T0 := 1791957600.0

var state: Node
var main: Node
var folder := ""


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "praca_guia"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(200).timeout.connect(func() -> void:
		push_error("PRACA GUIA SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.set("test_time", T0)
	state.call("dev_start_teething")
	state.call("grow")
	state.call("claim_quest", "growth_3_teething")
	state.get("growth").ceremonies["teething"] = {"at": T0, "seen": true, "before": "puppy", "before_coat": 0.0, "delivered": {}, "summary": {}, "after_coat": 0.0}
	state.get("growth").pending_reveal = ""
	state.call("_mark_all_seen")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await pause(1.0)
	quiet()
	await pause(1.0)
	await shot("a_coleira_mochila")
	main.call("show_screen", &"bag")
	await pause(1.2)
	await shot("b_coleira_item")
	var tile := main.find_child("Item_first_leash", true, false) as Control
	if tile != null:
		print("tile ok")
	var events: Node = root.get_node("Events")
	events.sheet_requested.emit("Coleira", load("res://scripts/ui/sheet_builder.gd").call("item_detail", "first_leash"))
	await pause(1.2)
	await shot("c_coleira_dar")
	state.call("deliver_growth", "first_leash")
	state.call("claim_quest", "park_leash")
	events.sheet_close_requested.emit()
	main.call("show_screen", &"pet")
	await pause(1.5)
	quiet()
	await shot("d_ir_praca_mapa")
	main.call("show_screen", &"map")
	await pause(1.0)
	await shot("e_ir_praca_mapa_aberto")
	var world_screen := main.find_child("WorldsScreen", true, false)
	world_screen.call("show_map")
	await pause(1.2)
	await shot("f_cartao_praca")
	var card := main.find_child("WorldCard_park", true, false) as Button
	if card != null:
		card.locked_pressed.emit("park")
	await pause(1.5)
	await shot("g_toque_cartao_comeca_passeio")
	var walk: Node = load("res://scripts/ui/leash_walk.gd").call("running")
	if walk != null:
		walk.queue_free()
	await pause(0.3)
	state.get("park").leash_open = {}
	state.get("progress").stats["leash_walk:park_loop"] = 1
	state.call("claim_quest", "park_first_walk")
	state.call("_mark_all_seen")
	quiet()
	main.call("show_screen", &"pet")
	await pause(1.5)
	print("DBG unlocked=", state.call("quest_unlocked", "park_meet_nina"), " blocked=", main.call("notice_blocked"), " claimed=", state.get("progress").claimed_quests.has("park_first_walk"), " done=", state.get("week").tutorial.get("park_open", {}), " cur=", state.get("progress").call("current_main_quest"))
	await shot("h_praca_abriu")
	main.call("show_screen", &"map")
	await pause(0.8)
	world_screen.call("show_map")
	await pause(1.2)
	await shot("i_praca_aberta_cartao")
	main.call("_on_world_requested", "park", "")
	await pause(3.0)
	quiet()
	await shot("j_nina_na_praca")
	print("PRACA GUIA SHOTS: ok em ", folder)
	quit(0)
