extends SceneTree
## Fotos do menu de truques (palco do Sítio) e do da Nina (Praça), nas `PlayBox`, e da escolha da fantasia. Não é teste.
## xvfb-run godot --path game --resolution 360x780 -s res://tests/trick_box_shots.gd [-- --closed] (com cartões trancados)

var main: Node
var state: Node
var folder := ""


func _initialize() -> void:
	folder = ProjectSettings.globalize_path("res://../build/screenshots/menu_truques")
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(170).timeout.connect(func() -> void: quit(1))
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


func _run() -> void:
	var closed := "--closed" in OS.get_cmdline_user_args()
	state = root.get_node("GameState")
	root.get_node("Events").state_changed.disconnect(Callable(root.get_node("SaveManager"), "_schedule_save"))
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = (OS.get_environment("SHOT_PHASE") if OS.has_environment("SHOT_PHASE") else "puppy")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.7).timeout
	state.call("dev_week_goto", 6)
	state.call("dev_start_praca")
	if closed:
		state.call("dev_content_day", 8)
	else:
		state.call("dev_content_day", 14)
	for lesson: Dictionary in root.get_node("Database").week_tutorials:
		state.week.tutorial[str(lesson.id)] = {"done": true}
	state.call("dev_week_hour", 10)
	for mark: String in ["npc_intro:bloblo", "npc_intro:nina"]:
		state.get("progress").seen[mark] = true
	state.get("progress").stats["trick:sit"] = 20
	state.get("progress").stats["leash_training"] = 1
	state.get("progress").stats["leash_walk:to_park"] = 1
	if not closed:
		state.get("progress").claimed_quests["park_training"] = true
		state.call("dev_add_courage", 60)
		state.get("progress").stats["trick:paw"] = 9
		state.get("progress").stats["trick:lie_down"] = 3
		state.get("progress").tricks["talk"] = true
		state.get("inventory").call("add", "apple_biscuit", 3)
	for quest: String in ["nina_meet", "nina_walk", "nina_pipoca", "park_pipoca", "park_meet_nina"]:
		state.get("progress").claimed_quests[quest] = true
	state.call("_mark_all_seen")
	clear()
	root.get_node("Events").world_requested.emit("farm", "")
	await create_timer(2.5).timeout
	clear()
	await shot("0_sitio")
	load("res://scripts/ui/trick_ui.gd").call("open")
	for i in 3:
		await create_timer(0.13).timeout
		await shot("1_abrindo_%d" % i)
	for i in 6:
		await create_timer(0.6).timeout
		await shot("2_palco_%d" % i)
	var show := main.find_child("OpenTrickShow", true, false) as Control
	tap(show)
	if not closed:
		for i in 3:
			await create_timer(0.12).timeout
			await shot("3_cresce_%d" % i)
		await create_timer(3.0).timeout
		await shot("4_fantasia_a")
		var game := main.find_child("TrickShow", true, false)
		if game != null:
			tap(game.find_child("YardStart", true, false).get("_tiles").values()[7])
			await create_timer(0.4).timeout
			await shot("4_fantasia_b")
			tap(main.find_child("StartPlay", true, false))
			for i in 3:
				await create_timer(0.25).timeout
				await shot("5_comeca_%d" % i)
			game.call("cancel")
			await create_timer(1.0).timeout
			await shot("6_voltou")
	else:
		await create_timer(0.3).timeout
		await shot("3_trancado")
	load("res://scripts/ui/play_box.gd").call("close_current", true)
	root.get_node("Events").world_requested.emit("park", "")
	await create_timer(3.0).timeout
	clear()
	load("res://scripts/ui/trick_ui.gd").call("open_nina")
	for i in 7:
		await create_timer(0.5).timeout
		await shot("7_nina_%d" % i)
	tap(main.find_child("Train_roll", true, false) if not closed else main.find_child("Train_spin", true, false))
	for i in 3:
		await create_timer(0.25).timeout
		await shot("8_nina_toque_%d" % i)
	quit(0)
