extends SceneTree
## Fotos e quadros do menu de brincar (`PlayBox`) no Sítio e na aba do Tiro. Não é teste de regra.
## xvfb-run godot --path game --resolution 360x780 -s res://tests/play_box_shots.gd [-- --all] (todas abertas)

var main: Node
var state: Node
var folder := ""


func _initialize() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)  # a conversa da Laís tem teste próprio (path_guide_test)
	folder = ProjectSettings.globalize_path("res://../build/screenshots/menu_brincar")
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(150).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_jpg(folder.path_join("%dx%d_%s.jpg" % [image.get_width(), image.get_height(), label]), 0.92)


func tap(node: Control) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = node.get_global_rect().get_center()
		click.global_position = click.position
		click.pressed = down
		root.push_input(click, true)
		await process_frame


func clear() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer: layer.hide()


## A escolha antes da partida: caixa, troca, uma trancada e o Jogar.
func start_box(label: String, skin: String) -> void:
	await shot(label + "_a")
	var tile := main.find_child(skin, true, false) as Control
	if tile != null:
		tap(tile)
		await create_timer(0.5).timeout
		await shot(label + "_b")
	tap(main.find_child("Skin_galaxy", true, false) if label.begins_with("5") else main.find_child("YardStart", true, false).get("_tiles").values()[7])
	await create_timer(0.5).timeout
	await shot(label + "_c")
	tap(main.find_child("StartPlay", true, false))
	for i in 4:
		await create_timer(0.14).timeout
		await shot("%s_d%d" % [label, i])
	var game: Variant = load("res://scripts/ui/yard_play.gd").get("current")
	if is_instance_valid(game):
		game.call("cancel")
	await create_timer(0.6).timeout


func _run() -> void:
	state = root.get_node("GameState")
	root.get_node("Events").state_changed.disconnect(Callable(root.get_node("SaveManager"), "_schedule_save"))
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "puppy"
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.7).timeout
	state.call("dev_week_goto", 6)
	state.call("dev_content_day", 10)
	for lesson: Dictionary in root.get_node("Database").week_tutorials:
		state.week.tutorial[str(lesson.id)] = {"done": true}
	state.call("_mark_all_seen")
	state.call("dev_week_hour", 10)
	for mark: String in ["yard_ball_tutorial", "yard_rain_tutorial", "npc_intro:bloblo"]:
		state.get("progress").seen[mark] = true
	state.call("dev_ball_ready", 5)
	state.call("dev_rain_ready", 5)
	if "--all" in OS.get_cmdline_user_args():
		state.call("dev_content_day", 16)
		state.get("progress").stats["produce:milk"] = 1
		state.get("progress").seen["x"] = true
		state.call("dev_set_phase", "teething")
		state.get("inventory").call("add", "stick_chew", 1)
		state.call("deliver_growth", "stick_chew")
	clear()
	root.get_node("Events").world_requested.emit("farm", "")
	await create_timer(2.5).timeout
	clear()
	await shot("0_sitio")
	load("res://scripts/ui/yard_play.gd").call("open")
	for i in 4:
		await create_timer(0.12).timeout
		await shot("1_abrindo_%d" % i)
	for i in 6:
		await create_timer(0.55).timeout
		await shot("2_menu_%d" % i)
	if not "--all" in OS.get_cmdline_user_args():
		tap(main.find_child("YardRun", true, false))
		await create_timer(0.15).timeout
		await shot("3_trancada")
	await create_timer(0.5).timeout
	tap(main.find_child("YardBall", true, false))
	for i in 7:
		await create_timer(0.09).timeout
		await shot("4_cresce_%d" % i)
	await create_timer(1.0).timeout
	await start_box("5_bolinha", "Skin_tennis")
	await create_timer(0.6).timeout
	await shot("6_voltou")
	load("res://scripts/ui/yard_play.gd").call("open")
	await create_timer(1.2).timeout
	tap(main.find_child("YardCatch", true, false))
	await create_timer(3.0).timeout
	await start_box("6_chuva", "Skin_bucket")
	main.call("show_screen", &"pet")
	await create_timer(0.8).timeout
	load("res://scripts/ui/yard_play.gd").call("open")
	await create_timer(1.2).timeout
	await shot("7_na_tela_do_tiro")
	tap(main.find_child("CloseBox", true, false))
	await create_timer(0.6).timeout
	await shot("8_fechou")
	quit(0)
