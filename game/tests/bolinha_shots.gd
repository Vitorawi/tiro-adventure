extends SceneTree
## Capturas da Bolinha no quintal com a arte nova (Scenario). Não é teste de regra: mede o que cabe na tela e grava PNGs.
## Rodar sem --headless: godot --path game --resolution 360x780 -s res://tests/bolinha_shots.gd -- --out=bolinha_v2

var state: Node
var main: Node
var failures := 0
var folder := ""


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "bolinha_v2"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(90).timeout.connect(func() -> void:
		push_error("BOLINHA SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok: return
	failures += 1
	push_error("BOLINHA SHOTS: " + label)


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func touch(point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)


func drag(from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = to
	event.relative = to - from
	root.push_input(event, true)


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer: layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


func open_ball() -> Node:
	var old := main.get_node_or_null("YardPlay")
	if old != null: old.call("cancel")
	await process_frame
	_hide_modals()
	load("res://scripts/ui/yard_play.gd").call("start", "ball")
	await pause(0.3)
	return main.get_node_or_null("YardPlay")


func aim_vector(target_id: String) -> Vector2:
	var rules: Dictionary = state.call("yard_rules")
	for target: Dictionary in rules.targets:
		if target.id == target_id:
			return (Vector2(target.at[0], target.at[1]) - Vector2(0.5, 0.82)) * float(rules.launch.drag) / float(rules.launch.range)
	return Vector2.ZERO


func screen_aim(game: Node, aim: Vector2) -> Array:
	var stage := game.find_child("YardStage", true, false) as Control
	var origin := stage.get_global_rect().position + (game.call("_origin") as Vector2)
	return [origin, origin - aim * stage.size]


## Medidas: botões ≥ 44 px, textos ≥ 12 px, tudo dentro da tela, Sair/Pula! acima da barra de abas.
func measure(game: Node, label: String) -> void:
	var screen := Rect2(Vector2.ZERO, Vector2(root.size))
	for node: Node in game.find_children("*", "Button", true, false):
		var button := node as Button
		if not button.is_visible_in_tree(): continue
		var rect := button.get_global_rect()
		check(rect.size.x >= 44.0 and rect.size.y >= 44.0, "%s: %s menor que 44 (%s)" % [label, button.name, rect.size])
		check(screen.encloses(rect), "%s: %s fora da tela" % [label, button.name])
		check(rect.end.y <= float(root.size.y) - float(root.size.x) * 311.0 / 1080.0 + 1.0, "%s: %s sobre as abas" % [label, button.name])
	for node: Node in game.find_children("*", "Label", true, false):
		var text := node as Label
		if not text.is_visible_in_tree() or text.text == "": continue
		var px := text.get_theme_font_size("font_size")
		check(px >= 12, "%s: %s com %d px" % [label, text.name, px])
		var width := text.get_theme_font("font").get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if text.autowrap_mode == TextServer.AUTOWRAP_OFF:
			check(width <= text.size.x + 2.0, "%s: %s cortado (%d > %d)" % [label, text.name, width, text.size.x])
		check(screen.encloses(text.get_global_rect()), "%s: %s fora da tela" % [label, text.name])


func _run() -> void:
	state = root.get_node("GameState")
	var events := root.get_node("Events")
	var saver := root.get_node("SaveManager")
	events.state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer: child.queue_free()
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("finish_fishing_tutorial")
	state.get("growth").phase = "puppy"
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await pause(0.7)
	state.call("dev_week_goto", 6)
	state.call("dev_content_day", 10)
	for kind: String in ["ball", "name", "fetch", "rope", "squeak", "lake", "hide"]:
		state.call("yard_rules").days[kind] = 10
		(state.call("yard_rules").opens as Dictionary).erase(kind)
	for lesson: Dictionary in root.get_node("Database").week_tutorials:
		state.week.tutorial[str(lesson.id)] = {"done": true}
	state.call("_mark_all_seen")
	state.call("dev_week_hour", 10)
	main.call("show_screen", &"worlds")
	await pause(0.4)

	var game := await open_ball()
	check(game != null, "a Bolinha abriu")
	if game == null:
		quit(1)
		return
	var variant: Dictionary = game.get("round_data").variant
	variant.lake = false
	variant.squeak = false
	game.call("_begin")
	await pause(0.9)
	measure(game, "inicio")
	await shot("01_inicio")
	# Mira no balde: o dedo puxa e a trilha dourada mostra o caminho.
	var points := screen_aim(game, aim_vector("bucket"))
	touch(points[0], true)
	drag(points[0], points[1])
	await pause(0.15)
	await shot("02_mira")
	touch(points[1], false)
	await pause(0.3)
	await shot("03_correndo")
	var deadline := Time.get_ticks_msec() + 2000
	while (game.get_node_or_null("YardJump") as Control) != null and not (game.find_child("YardJump", true, false) as Control).visible and Time.get_ticks_msec() < deadline:
		await process_frame
	await pause(0.12)
	measure(game, "pula")
	await shot("04_pula")
	game.call("_jump_now")
	await pause(0.5)
	await shot("05_volta")
	# Galinha: ela bate as asas e o Tiro late.
	await pause(1.0)
	points = screen_aim(game, aim_vector("hen"))
	touch(points[0], true)
	drag(points[0], points[1])
	await process_frame
	touch(points[1], false)
	while not game.get("landing").is_empty():
		await process_frame
	await pause(0.25)
	await shot("06_galinha")
	await pause(1.4)
	points = screen_aim(game, aim_vector("mud"))
	touch(points[0], true)
	drag(points[0], points[1])
	await process_frame
	touch(points[1], false)
	while not game.get("landing").is_empty():
		await process_frame
	await pause(0.3)
	await shot("07_lama")
	await pause(1.6)
	for i in 2:
		points = screen_aim(game, aim_vector("arch"))
		touch(points[0], true)
		drag(points[0], points[1])
		await process_frame
		touch(points[1], false)
		while not game.get("landing").is_empty():
			await process_frame
		await pause(0.9)
	await pause(0.5)
	measure(game, "fim")
	await shot("08_fim")
	# Lagoa com a ponte e a bolinha que apita.
	game = await open_ball()
	variant = game.get("round_data").variant
	variant.lake = true
	variant.squeak = true
	game.call("_begin")
	await pause(0.6)
	measure(game, "lagoa")
	await shot("09_lagoa")
	print("BOLINHA SHOTS: %s" % ("PASS" if failures == 0 else "%d FALHAS" % failures))
	quit(1 if failures > 0 else 0)
