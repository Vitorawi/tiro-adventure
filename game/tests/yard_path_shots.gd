extends SceneTree
## Fotos do Caminho do quintal (`YardPath`). Não é teste de regra.
## xvfb-run godot --fixed-fps 60 --path game --resolution 360x780 -s res://tests/yard_path_shots.gd [-- --movie]

var main: Node
var state: Node
var folder := ""
var movie := false
var frame := 0


func _initialize() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)  # a conversa da Laís tem teste próprio (path_guide_test)
	movie = "--movie" in OS.get_cmdline_user_args()
	folder = ProjectSettings.globalize_path("res://../build/screenshots/caminho_quintal")
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(400).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_jpg(folder.path_join("%dx%d_%s.jpg" % [image.get_width(), image.get_height(), label]), 0.92)


## Espera `seconds`; com --movie grava um quadro a cada 1/30 s. Só desenha o que vai ser guardado: rode com --fixed-fps 60.
func roll(seconds: float, label: String = "") -> void:
	var steps := int(ceil(seconds * 30.0))
	for i in steps:
		var keep := movie or i >= steps - 3
		RenderingServer.render_loop_enabled = false
		await process_frame
		RenderingServer.render_loop_enabled = keep
		await process_frame
		if movie:
			root.get_texture().get_image().save_jpg(folder.path_join("f_%04d.jpg" % frame), 0.92)
			frame += 1
	if label != "" and not movie:
		await shot(label)
	RenderingServer.render_loop_enabled = false


func tap(node: Control) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = node.get_global_rect().get_center()
		click.global_position = click.position
		click.pressed = down
		root.push_input(click, true)
		await process_frame


## Arrasta o caminho com o dedo.
func drag(by: float) -> void:
	var at := Vector2(root.get_visible_rect().size.x * 0.2, 560.0 if by < 0.0 else 250.0)
	for i in 14:
		var event: InputEventMouse = InputEventMouseMotion.new() if i > 0 and i < 13 else InputEventMouseButton.new()
		if event is InputEventMouseButton:
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = i == 0
		else:
			event.relative = Vector2(0, by / 12.0)
			event.button_mask = MOUSE_BUTTON_MASK_LEFT
			at.y += by / 12.0
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await roll(1.0 / 30.0)


func clear() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer: layer.hide()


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
	# Quatro fases feitas (7 estrelas): falta uma para a primeira porteira.
	state.week.play["ball_level"] = 3
	state.week.play["rain_level"] = 2
	state.week.play["path_stars"] = {"ball:1": 3, "catch:1": 2, "ball:2": 2}
	clear()
	root.get_node("Events").world_requested.emit("farm", "")
	await create_timer(7.0).timeout  # o aviso da comidinha já passou
	clear()
	load("res://scripts/ui/yard_play.gd").call("menu")
	await roll(1.6, "1_caminho")
	await drag(-330.0)
	await roll(1.2, "1b_comeco")
	await drag(330.0)
	await roll(0.7)
	await tap(main.find_child("Stage_3", true, false))
	await roll(0.8, "2_balao")
	load("res://scripts/ui/play_box.gd").call("current").call("_close_balloon")
	await roll(0.4)
	await tap(main.find_child("Stage_4", true, false))
	await roll(0.8, "3_trancada")
	load("res://scripts/ui/play_box.gd").call("current").call("_close_balloon")
	await roll(0.4)
	await tap(main.find_child("Gate_0", true, false))
	await roll(0.8, "4_porteira_falta")
	# Como se tivesse jogado a fase 4 e ganho 3 estrelas.
	var box: Variant = load("res://scripts/ui/play_box.gd").call("current")
	load("res://scripts/ui/yard_path.gd").set("_went", {"index": 3, "stars": 0, "here": 3, "total": 7})
	state.week.play["path_stars"]["catch:2"] = 3
	state.week.play["rain_level"] = 3
	box.call("close", true)
	await process_frame
	load("res://scripts/ui/yard_play.gd").call("menu")
	await roll(3.6, "5_voltou")
	await tap(main.find_child("Gate_0", true, false))
	await roll(2.6, "6_porteira_abriu")
	await tap(main.find_child("ProgressTab", true, false))
	await roll(1.2, "7_progresso")
	await tap(main.find_child("Game_show", true, false))
	await roll(1.0, "7b_fantasias")
	await tap(main.find_child("Won_crown", true, false))
	await roll(0.8)
	await tap(main.find_child("PathTab", true, false))
	await roll(0.6)
	await tap(main.find_child("Stage_4", true, false))
	await roll(0.7, "8_jogar")
	await tap(main.find_child("StagePlay", true, false))
	await roll(1.6, "9_brincadeira")
	quit(0)
