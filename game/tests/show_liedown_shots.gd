extends SceneTree
## Capturas do show de truques parado no "Deita", com o guia da semana ativo (bug 8, 04/12/2026). NÃO é teste.
## Rodar SEM --headless: & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/show_liedown_shots.gd
## PNGs em build/screenshots/show_liedown/. Falha (código 1) se o guia escurecer o palco do show
## ou se a dica do gesto não estiver visível no Deita.

var state: Node
var main: Node
var db: Node
var failures := 0


func _initialize() -> void:
	create_timer(120).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", message)


func pause(seconds: float = 0.2) -> void:
	await create_timer(seconds).timeout


func shot(id: String) -> void:
	await pause(0.6)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/show_liedown")
	DirAccess.make_dir_recursive_absolute(folder)
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), id]))


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


func _lesson(id: String) -> void:
	state.call("start_trick_lesson", id)
	for i in 5:
		state.call("trick_lesson_step", id, "show", 1.0)
		state.call("trick_lesson_step", id, "mark", 1.0)
		state.call("trick_lesson_step", id, "reward", 0.1)


func _screen_touch(point: Vector2, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = point
	touch.pressed = pressed
	root.push_input(touch, true)


func _gesture(overlay: Node) -> void:
	var stage := overlay.find_child("LessonStage", true, false) as Control
	var path: PackedVector2Array = overlay.get("_path")
	var origin := stage.global_position
	var last := origin + path[0]
	_screen_touch(last, true)
	for i in range(1, path.size()):
		var point := origin + path[i]
		var drag := InputEventScreenDrag.new()
		drag.position = point
		drag.relative = point - last
		root.push_input(drag, true)
		last = point
	_screen_touch(last, false)
	await process_frame
	await process_frame


func _run() -> void:
	state = root.get_node("GameState")
	db = root.get_node("Database")
	var saver := root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.get("inventory").add("apple_biscuit", 12)
	var ids: Array = db.quests.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return int(db.quests[a].get("chapter", 99)) * 1000 + int(db.quests[a].get("order", 0)) < int(db.quests[b].get("chapter", 99)) * 1000 + int(db.quests[b].get("order", 0)))
	for id: String in ids:
		var quest: Dictionary = db.quests[id]
		if quest.get("kind", "") == "main" and id != "week_show" and int(quest.chapter) <= 10 and not (int(quest.chapter) == 10 and int(quest.order) >= int(db.quests.week_show.order)):
			state.call("dev_complete_quest", id)
	for lesson: Dictionary in db.week_tutorials:
		state.week.tutorial[str(lesson.id)] = {} if str(lesson.id) == "show" else {"done": true}
	state.call("dev_week_goto", 6)
	state.call("dev_week_hour", 12)
	for id: String in ["sit", "paw", "lie_down"]:
		_lesson(id)
	state.call("finish_fishing_tutorial")
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await pause(1.0)
	_hide_modals()
	main.call("_on_world_requested", "farm", "week_show")
	await pause(1.2)
	_hide_modals()
	for button: Node in main.find_children("ShowLength_3", "Button", true, false):
		if (button as Button).is_visible_in_tree():
			(button as Button).pressed.emit()
	await pause(0.6)
	var overlay := main.get_node_or_null("TrickShow")
	check(overlay != null, "show abriu")
	if overlay == null:
		quit(1)
		return
	await shot("01_senta")
	while str(overlay.get("trick_id")) != "lie_down":
		await _gesture(overlay)
		await pause(1.2)
	await pause(0.8)
	await shot("02_deita")
	var guide := main.find_child("WeekTutorial", true, false) as Control
	var dark := false
	if guide != null and guide.visible:
		for rect: Node in guide.find_children("Veil_*", "ColorRect", true, false):
			if (rect as ColorRect).is_visible_in_tree() and (rect as ColorRect).color.a > 0.05 and (rect as ColorRect).size.y > 4.0:
				dark = true
	check(not dark, "o guia não escurece o show")
	var hint: Label = overlay.get("_hint")
	check(hint != null and hint.is_visible_in_tree() and "devagar" in hint.text.to_lower(), "dica 'desça devagar' visível no Deita")
	print("SHOW LIEDOWN SHOTS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
