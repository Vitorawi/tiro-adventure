extends SceneTree
## Filme curto da home no Dentinhos: cada animação ilustrada tocando na tela de verdade. NÃO é teste. Sem --headless:
##   godot --path game --resolution 360x780 -s res://tests/dentinhos_home_shots.gd -- [--clips=a,b] [--frames] [--wear=red_scarf,explorer_hat]
## PNGs em build/screenshots/dentinhos_home/ (um por clipe; com --frames, 12 por segundo para montar o vídeo).

var folder := "res://../build/screenshots/dentinhos_home/"
var clips: PackedStringArray = ["idle_breathe", "head_tilt", "close_eyes", "sad", "lick_paw", "sleep_loop"]
var film := false
var wear: PackedStringArray = []


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--clips="): clips = arg.trim_prefix("--clips=").split(",")
		if arg.begins_with("--wear="): wear = arg.trim_prefix("--wear=").split(",")
		if arg == "--frames": film = true
	_run.call_deferred()
	create_timer(170).timeout.connect(func() -> void: quit(1))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer: child.queue_free()
	saver.set("_save_path", str(load("res://scripts/util/build_info.gd").call("data_dir")) + "dentinhos_descartavel.json")
	var state: Node = root.get_node("GameState")
	state.call("reset")
	state.call("dev_start_praca")
	var main: Control = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		if main.get(member) is CanvasLayer: (main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	main.call("show_screen", &"pet")
	(main.find_child("PetScreen", true, false) as Node).set("preview_hour", 12)
	(main.get("_hud").get("dev_button") as Control).visible = false
	await create_timer(1.0).timeout
	print("fase ", state.get("growth").phase)
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var script: GDScript = load("res://scripts/ui/pet_animator.gd")
	var dog: Node = script.get("home")
	dog.set_process(false)
	for id: String in wear:
		state.get("progress").equipped[str(root.get_node("Database").get("collections")[id].slot)] = id
	var n := 0
	for clip: String in clips:
		dog.call("_play", StringName(clip), 1)
		var beats: int = dog.call("_beats", dog.get("_clip"))
		print(clip, " -> ", dog.get("_clip"), " quadros ", beats)
		for i: int in (range(beats) if film else [beats / 2]):
			dog.set("_frame", i)
			dog.call("_show")
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(path + ("f_%04d.png" % n if film else "%d_%s.png" % [root.size.x, clip]))
			n += 1
	quit()
