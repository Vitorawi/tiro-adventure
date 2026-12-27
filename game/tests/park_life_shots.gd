extends SceneTree
## Fotos e filme da Praça nova dentro do jogo (não é teste).
## xvfb-run godot --path game --resolution 390x844 --fixed-fps 30 -s res://tests/park_life_shots.gd -- [--movie] [--full] [--out=pasta]
## Sem `--movie` grava uma foto por cena; com `--movie`, todos os quadros em `<pasta>/filme/`. `--full` = tudo comprado e obras prontas.

const FPS := 30

var out := "res://../build/screenshots/praca_nova"
var movie := false
var count := 0
var main: Control
var room: Control


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("--out="):
			out = "res://../build/screenshots/" + arg.trim_prefix("--out=")
	movie = "--movie" in args
	out = ProjectSettings.globalize_path(out)
	DirAccess.make_dir_recursive_absolute(out + "/filme")
	root.get_node("SaveManager").set_process(false)
	var state := root.get_node("GameState")
	state.call("reset")
	state.call("dev_start_praca")
	var progress: RefCounted = state.get("progress")
	progress.seen["intro"] = true
	progress.stats["leash_training"] = 1
	for id: String in ["park_leash", "park_training", "park_tour", "park_meet_nina", "nina_meet", "park_first_walk", "nina_walk", "park_chest", "park_photo", "park_goal", "park_pipoca", "nina_pipoca", "park_duo", "park_treat"]:
		progress.claimed_quests[id] = true
	progress.stats["friend_met:pipoca"] = 1
	if "--full" in args:
		for id: String in root.get_node("Database").get("quests"):
			progress.claimed_quests[id] = true
		for id: String in ["petshop", "sewing_table"]:
			progress.owned[id] = true
		for id: String in ["park_bench", "park_picnic"]:
			var work: Dictionary = state.get("projects").entry(id)
			work.merge({"started": true, "completed": true, "completion_rewarded": true}, true)
			state.get("projects").projects[id] = work
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	RenderingServer.render_loop_enabled = false  # só anda o relógio (--fixed-fps); a tela volta em cada quadro gravado
	await _skip(20)
	main.call("_on_world_requested", "park", "")
	main.call("show_screen", &"map")
	await _skip(150)
	room = main.find_child("World_park", true, false)
	await _shoot("abertura", 4.0)
	await _drag(Vector2(120, 420), Vector2(300, 520), 0.9)
	await _shoot("trilha", 2.4)
	await _drag(Vector2(150, 330), Vector2(220, 640), 0.9)
	await _shoot("vale", 3.2)
	room.call("recenter")
	await _shoot("volta", 1.0)
	_tap_fountain()
	await _shoot("fonte", 3.0)
	room.call("_zoom_at", room.size / 2.0, float(room.call("_min_zoom")))
	await _shoot("longe", 1.6)
	print("PARK LIFE SHOTS: ", count, " quadros em ", out)
	quit()


func _skip(frames: int) -> void:
	for i in frames:
		await process_frame


func _shoot(id: String, seconds: float) -> void:
	var total := int(seconds * FPS)
	if not movie:
		await _skip(total)
	for i in (total if movie else 1):
		await _frame(id)


func _frame(id: String) -> void:
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	var path := "%s/filme/%05d.jpg" % [out, count] if movie else "%s/%02d_%s.jpg" % [out, count, id]
	root.get_texture().get_image().save_jpg(path, 0.92)
	count += 1


## Um dedo arrastando o mapa.
func _drag(from: Vector2, to: Vector2, seconds: float) -> void:
	var steps := int(seconds * FPS)
	_press(from, true)
	for i in steps:
		var move := InputEventMouseMotion.new()
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		move.position = from.lerp(to, smoothstep(0.0, 1.0, float(i + 1) / steps))
		move.relative = (to - from) / steps
		root.push_input(move, true)
		if movie:
			await _frame("arrasto")
		else:
			await process_frame
	_press(to, false)


func _press(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	root.push_input(event, true)


func _tap_fountain() -> void:
	var fountain: Node2D = room.get("_life").get("fountain")
	var at := fountain.get_global_transform_with_canvas() * Vector2(0, -60)
	_press(at, true)
	_press(at, false)
