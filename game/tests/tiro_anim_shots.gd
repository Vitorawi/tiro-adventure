extends SceneTree
## Sequência de quadros do Tiro nos quatro minigames (ciclos de animação). Grava PNGs a ~20 fps em
## build/screenshots/<out>/<modo>/; `tools/tiro_anim_gif.py` junta em GIFs. Não é teste de regra.
## Rodar sem --headless: godot --path game --resolution 360x780 -s res://tests/tiro_anim_shots.gd -- --out=tiro_anim

var state: Node
var main: Node
var failures := 0
var folder := ""


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "tiro_anim"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(120).timeout.connect(func() -> void:
		push_error("TIRO ANIM SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok: return
	failures += 1
	push_error("TIRO ANIM SHOTS: " + label)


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


func open_mode(mode: String) -> Node:
	var old := main.get_node_or_null("YardPlay")
	if old != null: old.call("cancel")
	await process_frame
	_hide_modals()
	load("res://scripts/ui/yard_play.gd").call("start", mode)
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


func stage_point(game: Node, frac: Vector2) -> Vector2:
	var stage := game.find_child("YardStage", true, false) as Control
	return stage.get_global_rect().position + frac * stage.size


func swipe(game: Node, dx: float) -> void:
	var at := stage_point(game, Vector2(0.5, 0.6))
	touch(at, true)
	drag(at, at + Vector2(dx, 0))
	await process_frame
	touch(at + Vector2(dx, 0), false)
	await process_frame


func record(mode: String, count: int, each: Callable) -> void:
	DirAccess.make_dir_recursive_absolute(folder.path_join(mode))
	for i in count:
		each.call(i)
		await pause(0.05)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png(folder.path_join("%s/f_%03d.png" % [mode, i]))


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
	for lesson: Dictionary in root.get_node("Database").week_tutorials:
		state.week.tutorial[str(lesson.id)] = {"done": true}
	state.call("_mark_all_seen")
	state.call("dev_week_hour", 10)
	main.call("show_screen", &"worlds")
	await pause(0.4)
	var rules: Dictionary = state.call("yard_rules")
	rules.catch.seconds = 60
	rules.run.seconds = 60
	rules.air.seconds = 60

	var game := await open_mode("catch")
	await pause(0.6)
	await record("catch", 40, func(i: int) -> void:
		game.set("_target_x", 0.2 if (i / 12) % 2 == 0 else 0.8))

	game = await open_mode("run")
	await pause(0.6)
	await record("run", 40, func(i: int) -> void:
		if i == 8: game.set("_lane", 0)
		if i == 18: game.set("_lane", 2)
		if i == 28: game.set("_jump_at", game.get("_arc_t")))

	game = await open_mode("air")
	await pause(0.6)
	await record("air", 36, func(i: int) -> void:
		if i == 4 or i == 22: game.call("_air_jump"))

	game = await open_mode("ball")
	await pause(0.6)
	game.set("_pose_until", 99999.0)
	game.set("_pose", "run")
	game.set("_face_left", true)
	game.call("_move_dog", Vector2(0.25, 0.45), 1.0)
	await record("ball", 24, func(_i: int) -> void: pass)
	game.set("_pose", "carry")
	game.set("_face_left", false)
	await record("ball_carry", 20, func(i: int) -> void:
		game.set("_dog_at", Vector2(0.25, 0.45).lerp(Vector2(0.7, 0.7), i / 19.0)))
	game.call("cancel")
	await pause(0.3)

	# Aula do Tiro: cada truque tocando seus quadros (filhote).
	state.get("inventory").add("apple_biscuit", 20)
	var ui: Script = load("res://scripts/ui/trick_ui.gd")
	ui.call("start_lesson", "sit")
	await pause(0.6)
	var lesson := main.get_node_or_null("TrickLesson")
	check(lesson != null, "aula abriu")
	if lesson != null:
		lesson.find_child("LessonTrack", true, false).set_process(false)
		for id: String in ["sit", "paw", "lie_down", "roll", "spin", "talk", "jump"]:
			lesson.set("_card_id", id)
			lesson.call("_play_pose")
			await record("trick_" + id, 22, func(_i: int) -> void: pass)
		lesson.set("_puzzled_until", lesson.get("_clock") + 0.8)
		await record("trick_errou", 10, func(_i: int) -> void: pass)
	quit(failures)
