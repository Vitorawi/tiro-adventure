extends SceneTree
## Capturas da Aula do Tiro por gestos, do show e do treino com a Nina em build/screenshots/trick_gesture/.
## Rode sem --headless: godot --path game --resolution 360x780 -s res://tests/trick_gesture_shots.gd
## Falha se botão < 44 px, texto < 12 px ou algo fora da tela.

var state: Node
var main: Node
var failures := 0
var samples: Script


func _initialize() -> void:
	create_timer(120).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("TRICK GESTURE SHOTS: " + message)


func pause(seconds: float = 0.2) -> void:
	await create_timer(seconds).timeout


func shot(name: String, audit_node: Node = null) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/trick_gesture")
	DirAccess.make_dir_recursive_absolute(folder)
	check(image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name])) == OK, "captura " + name)
	if audit_node != null:
		_audit(audit_node, name)


func _audit(node: Node, label: String) -> void:
	var view := Rect2(Vector2.ZERO, Vector2(root.get_visible_rect().size))
	for child: Node in node.find_children("*", "Control", true, false):
		var control := child as Control
		if not control.is_visible_in_tree() or control.size.x < 1.0:
			continue
		if _inside(control, node, "LessonResult") or _inside(control, node, "ShowResult"):
			continue
		var rect := control.get_global_rect()
		if control.name.begins_with("Veil") or control is ColorRect or control.name in ["LessonBackground", "LessonTrack", "GesturePop"]:
			continue
		if rect.position.x < -2.0 or rect.position.y < -2.0 or rect.end.x > view.size.x + 2.0 or rect.end.y > view.size.y + 2.0:
			check(false, "%s: %s fora da tela %s" % [label, control.name, str(rect)])
		if control is Button and (control as Button).text != "" and rect.size.y < 43.5:
			check(false, "%s: botão %s com %d px de altura" % [label, control.name, int(rect.size.y)])
		if control is Label and (control as Label).text != "" and control.get_theme_font_size("font_size") < 12:
			check(false, "%s: texto %s com fonte %d" % [label, control.name, control.get_theme_font_size("font_size")])
		if control.name.begins_with("Lesson") or control.name.begins_with("Show") or control.name.begins_with("Meal"):
			var tab_top := view.size.y - roundf(view.size.x * 311.0 / 1080.0)
			if rect.end.y > tab_top + 2.0 and control.name != "LessonBackground":
				check(false, "%s: %s sob a barra de abas" % [label, control.name])


func _run() -> void:
	state = root.get_node("GameState")
	samples = load("res://tests/helpers/gesture_samples.gd")
	var events := root.get_node("Events")
	var saver := root.get_node("SaveManager")
	events.state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.get("inventory").add("apple_biscuit", 20)
	state.call("dev_week_goto", 6)
	state.call("dev_content_day", 10)
	state.call("dev_week_hour", 12)
	state.get("progress").tricks["sit"] = true
	state.get("progress").tricks["paw"] = true
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await pause(0.8)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])
	var ui: Script = load("res://scripts/ui/trick_ui.gd")

	# --- Aula (lie_down, com sit e paw já aprendidos: cartões misturados)
	ui.call("start_lesson", "lie_down")
	await pause(0.5)
	var lesson := main.get_node_or_null("TrickLesson")
	check(lesson != null, "aula abriu")
	if lesson == null:
		quit(1)
		return
	var track := lesson.find_child("LessonTrack", true, false)
	_run_to(track, 0, 1.2)
	await pause(0.2)
	await shot("1_aula_cartao_chegando", lesson)
	_run_to(track, 0, 0.1)
	_draw(track, 0)
	await pause(0.1)
	_run_to(track, 1, 0.1)
	_draw(track, 1)
	await pause(0.25)
	await shot("2_aula_perfeito_combo", lesson)
	_run_to(track, 2, 0.1)
	_draw(track, 2, true)
	await pause(0.25)
	await shot("3_aula_erro", lesson)
	for i in range(3, 10):
		_run_to(track, i, 0.1)
		_draw(track, i)
	for i in 30:
		track.call("tick", 0.1)
	await pause(1.0)
	await shot("4_aula_resultado", lesson)
	var done := lesson.find_child("LessonDone", true, false) as Button
	if done != null:
		done.pressed.emit()
	await pause(0.5)

	# --- Show
	state.call("dev_week_goto", 7)
	state.call("dev_content_day", 10)
	state.get("progress").tricks["lie_down"] = true
	load("res://scripts/ui/trick_lesson.gd").call("open_show", main, 5)
	await pause(0.5)
	var show := main.get_node_or_null("TrickShow")
	check(show != null, "show abriu")
	if show != null:
		var show_track := show.find_child("LessonTrack", true, false)
		_run_to(show_track, 0, 0.9)
		await pause(0.2)
		await shot("5_show", show)
		show.call("cancel")
		await pause(0.4)

	# --- Treino com a Nina
	state.get("progress").claimed_quests["nina_pipoca"] = true
	state.get("progress").claimed_quests["main_2_order"] = true
	state.get("progress").claimed_quests["park_leash"] = true
	state.get("progress").claimed_quests["park_first_walk"] = true
	state.get("progress").stats["leash_walk:park_loop"] = 1
	state.get("growth").phase = "adult"
	ui.call("start", "talk")
	await pause(0.8)
	var training := main.find_child("TrickTraining", true, false)
	check(training != null, "treino abriu")
	if training != null:
		var t := training.find_child("TrickTrack", true, false)
		_run_to(t, 0, 0.8)
		await pause(0.2)
		await shot("6_treino", training)

	print("TRICK GESTURE SHOTS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _run_to(track: Node, index: int, before: float) -> void:
	var card: Dictionary = track.call("cards")[index]
	var guard := 0
	while float(card.arrive) - float(track.get("time")) > before and guard < 600:
		track.call("tick", 0.05)
		guard += 1


func _draw(track: Node, index: int, wrong: bool = false) -> void:
	var card: Dictionary = track.call("cards")[index]
	var kind := str(card.gesture)
	if wrong:
		kind = "up" if kind != "up" else "down"
	var now := float(track.get("time"))
	var step := 0.0
	var origin := Vector2(180, 380)
	for points: PackedVector2Array in samples.call("strokes", kind, origin):
		track.call("draw_stroke", points, now - 0.3 + step, now - 0.05 + step)
		step += 0.15


func _inside(control: Node, stop: Node, group: String) -> bool:
	var at := control
	while at != null and at != stop.get_parent():
		if at.name == group:
			return true
		at = at.get_parent()
	return false
