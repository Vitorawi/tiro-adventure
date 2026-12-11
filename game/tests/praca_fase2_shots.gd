extends SceneTree
## Capturas da revisão da fase 2 (parte A, capítulos 12 a 14): cada etapa com a lição/mão, Missões e o menu de passeios.
## Não é teste de regra. Rodar SEM --headless:
##   godot --path game --resolution 360x780 -s res://tests/praca_fase2_shots.gd -- --out=fase2_a

const T0 := 1791957600.0

var state: Node
var main: Node
var folder := ""


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "fase2_a"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(280).timeout.connect(func() -> void:
		push_error("FASE2 SHOTS: tempo excedido")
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


func rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").needs["hunger"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func advance(seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)


func walk(route: String) -> void:
	rest()
	var plan: Dictionary = state.call("start_leash_walk", route)
	if plan.has("error"):
		return
	advance(55.0)
	state.call("leash_walk_finish", str(plan.id), {"elapsed": 55.0, "green_ratio": 0.9, "sniffed": [], "held": [], "calmed": [], "greeted": []})


func screen(id: StringName, name: String) -> void:
	root.get_node("Events").sheet_close_requested.emit()
	main.call("show_screen", id)
	await pause(1.2)
	quiet()
	await shot(name)


func menu(route: String, name: String) -> void:
	var panel := (load("res://scripts/ui/walks_ui.gd") as GDScript).call("trail_panel" if route == "forest_trail" else "build") as Control
	var events: Node = root.get_node("Events")
	events.sheet_requested.emit("Passeios", panel)
	await pause(6.0)
	await shot(name)
	var accept := main.find_child("TutorialAccept", true, false) as Button
	if accept != null and accept.is_visible_in_tree():
		accept.pressed.emit()
		await pause(1.0)
		await shot(name + "_depois_do_entendi")
	events.sheet_close_requested.emit()
	await pause(0.5)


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
	await shot("a1_cap12_inicio_tiro")
	await screen(&"tasks", "a2_cap12_missoes")
	await menu("to_park", "a3_cap12_menu_antes_coleira")
	main.call("show_screen", &"pet")
	state.call("deliver_growth", "first_leash")
	await pause(1.5)
	quiet()
	await shot("b1_cap12_ir_praca_pilula")
	await screen(&"tasks", "b2_cap12_missoes_praca")
	await menu("to_park", "b3_cap12_menu_junto_obrigatorio")
	state.call("skip_leash_walk", str((state.call("start_leash_walk", "to_park") as Dictionary).id))
	state.call("_mark_all_seen")
	main.call("show_screen", &"pet")
	await pause(1.5)
	quiet()
	await shot("c1_cap12_praca_aberta")
	main.call("_on_world_requested", "park", "")
	await pause(3.0)
	quiet()
	await shot("c2_cap12_nina_na_praca")
	state.call("talk_to", "nina")
	await pause(1.5)
	quiet()
	await shot("c3_cap12_depois_da_nina")
	await screen(&"tasks", "c4_cap13_missoes")
	main.call("_on_world_requested", "park", "friend:pipoca")
	await pause(2.5)
	quiet()
	await shot("d1_cap13_pipoca_a_caminho")
	var room: Node = null
	for node: Node in root.find_children("*", "Control", true, false):
		if node.get_script() != null and str(node.get("world_id")) == "park" and node.get("_npcs") != null:
			room = node
	if room != null:
		for npc: Node2D in room.get("_npcs"):
			if str(npc.get("friend_id")) == "pipoca":
				room.call("_handle_tap", npc.position - Vector2(0, 10))
	await pause(1.2)
	quiet()
	await shot("d2_cap13_pipoca_timida_com_mao")
	state.call("calm_friend")
	await pause(0.8)
	quiet()
	await shot("d2b_cap13_depois_do_carinho_bandeja_livre")
	state.call("duo_finish", "pipoca", 3, {})
	await pause(1.5)
	quiet()
	await shot("d3_cap13_fala_mao_na_nina")
	state.call("learn_trick", "talk")
	state.call("_mark_all_seen")
	await pause(1.0)
	quiet()
	await shot("d4_cap13_aviso_dourado_truque")
	root.get_node("Events").sheet_close_requested.emit()
	await menu("flower_street", "e1_cap13_menu_flores")
	await screen(&"tasks", "e2_cap13_missoes_flores")
	rest()
	state.call("start_walk", "flower_street")
	advance(float(root.get_node("Database").get("walks").walks.flower_street.seconds) + 1.0)
	state.call("return_due_walk", false)
	state.call("_mark_all_seen")
	quiet()
	main.call("show_screen", &"pet")
	await pause(1.5)
	quiet()
	await pause(1.0)
	print("DBG hidden=", main.call("_row2_hidden"), " card=", main.call("_card_open"), " sheet=", main.get_node("Sheet").call("is_open"), " travel=", main.find_child("WorldsScreen", true, false).call("is_traveling"), " map=", main.find_child("WorldsScreen", true, false).call("is_map_open"), " cur=", main.get("_current_screen"), " ready=", state.call("world_ready_counts"), " tray=", load("res://scripts/ui/action_tray.gd").get("current"), " blockers=", main.get("_row2_blockers"), " step=", main.get("_hud").next_step.visible, " mod=", main.get("_hud").next_step.modulate, " rect=", main.get("_hud").next_step.get_global_rect(), " par=", main.get("_hud").next_step.get_parent().visible, " row2vis=", main.get("_hud").row2.visible, " a=", main.get("_hud").row2.modulate.a, " shown=", main.get("_hud").row2_shown(), " reduced=", load("res://scripts/ui/motion.gd").get("reduced"))
	await shot("f1_cap14_inicio")
	await screen(&"tasks", "f2_cap14_missoes_fred")
	state.call("greet_friend", "fred")
	state.call("talk_to", "guide")
	await pause(1.0)
	await menu("forest_trail", "g1_cap14_menu_trilha_junto")
	await screen(&"tasks", "g2_cap14_missoes_trilha")
	walk("forest_trail")
	state.call("_mark_all_seen")
	await pause(1.0)
	await screen(&"tasks", "h1_cap14_missoes_madeira")
	await menu("park_loop", "h2_menu_sem_passo")
	print("FASE2 SHOTS: ok em ", folder)
	quit(0)
