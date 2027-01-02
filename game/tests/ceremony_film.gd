extends SceneTree
## Filme da cerimônia de crescimento para o Vitor ver no celular. NÃO é teste da suíte.
##   godot --path game --resolution 720x1560 --fixed-fps 60 -s res://tests/ceremony_film.gd -- --out=cerimonia [--phase=puppy] [--every=1] [--seconds=16] [--skip=2.0]
## Quadros em build/screenshots/<out>/f%05d.jpg. `--every=N` grava um quadro a cada N; `--skip=S` toca na tela aos S segundos.

var folder := "res://../build/screenshots/cerimonia/"
var phase := "puppy"
var every := 1
var seconds := 16.0
var skip := -1.0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
		if arg.begins_with("--phase="): phase = arg.trim_prefix("--phase=")
		if arg.begins_with("--every="): every = int(arg.trim_prefix("--every="))
		if arg.begins_with("--seconds="): seconds = float(arg.trim_prefix("--seconds="))
		if arg.begins_with("--skip="): skip = float(arg.trim_prefix("--skip="))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	var state: Node = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("_mark_all_seen")
	var phases: Array = root.get_node("Database").get("growth").phases
	for i in range(1, phases.size()):
		if str(phases[i].id) == phase: state.call("dev_set_phase", str(phases[i - 1].id))
	state.call("dev_complete_growth_reqs")
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	for i in 60: await process_frame
	for member: String in ["_celebration", "_welcome", "_walk_result"]: main.get(member).hide()
	main.set("_modal_queue", [] as Array[Callable])
	state.call("grow")
	main.set("_modal_queue", [] as Array[Callable])
	main.get("_growth_ceremony").call("open", phase)
	for i in int(seconds * 60.0):
		# Só desenha o quadro que vai ser gravado (exige --fixed-fps; tirar daqui se o jogo ganhar partículas de GPU).
		var wanted := i % every == 0
		RenderingServer.render_loop_enabled = wanted
		if wanted: await RenderingServer.frame_post_draw
		else: await process_frame
		if i == int(skip * 60.0):
			var touch := InputEventMouseButton.new()
			touch.button_index = MOUSE_BUTTON_LEFT
			touch.pressed = true
			touch.position = Vector2(180, 400)
			root.push_input(touch, true)
		if wanted:
			root.get_texture().get_image().save_jpg(ProjectSettings.globalize_path(folder) + "f%05d.jpg" % (i / every), 0.92)
	quit(0)
