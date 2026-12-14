extends SceneTree
## Capturas da etapa 03 do plano "Praça e mata": capítulo 12 (coleira -> Praça -> Nina), Missões, seletor de
## mundos antes e depois do passo 2 e a Praça aberta. Não é teste de regra.
## Rodar SEM --headless, uma resolução por vez:
##   godot --path game --resolution 360x780 -s res://tests/praca_story_shots.gd -- --out=praca_03

var state: Node
var main: Node
var worlds: Control
var folder := ""
var failures := 0


func _initialize() -> void:
	var out := "praca_03"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(120).timeout.connect(func() -> void:
		push_error("PRACA STORY SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("PRACA STORY SHOTS: " + message)


func shot(name: String) -> void:
	await pause(0.5)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])
	main.set("_chapter_done", 0)
	main.set("_announce_pending", false)


func _run() -> void:
	Motion.reduced = true
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	var db: Node = root.get_node("Database")
	state.get("growth").phase = "teething"
	for id: String in db.get("quests"):
		var quest: Dictionary = db.get("quests")[id]
		if quest.get("kind", "") == "main" and int(quest.get("chapter", 0)) <= 11:
			state.get("progress").claimed_quests[id] = true
	state.call("_mark_all_seen")
	state.call("_changed")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await pause(0.6)
	quiet()
	worlds = main.find_child("WorldsScreen", true, false)
	check(state.get("progress").call("current_main_quest") == "park_leash", "o capítulo 12 começa pela coleira")
	main.call("_on_tab_pressed", &"pet")
	await shot("a_tiro_coleira")
	main.call("_on_tab_pressed", &"tasks")
	await shot("b_missoes_coleira")
	# Seletor com os destinos trancados (Praça pelo Passear junto, Natureza pela trilha, Vila no capítulo 18).
	main.call("_on_tab_pressed", &"map")
	worlds.call("show_map")
	await shot("c_seletor_trancado")
	# Passo 2: o primeiro Passear junto até a Praça abre a Praça.
	var progress: Object = state.get("progress")
	progress.claimed_quests["park_leash"] = true
	state.call("_changed")
	await shot("d_seletor_praca_aberta")
	progress.claimed_quests["park_leash"] = true
	progress.claimed_quests["park_first_walk"] = true
	state.call("_changed")
	worlds.call("close_map")
	main.call("_on_world_requested", "park", "")
	await pause(1.2)
	quiet()
	await shot("e_praca_nina")
	main.call("_on_tab_pressed", &"tasks")
	await shot("f_missoes_nina")
	check(failures == 0, "sem falhas")
	print("PRACA STORY SHOTS: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)
