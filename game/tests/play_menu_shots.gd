extends SceneTree
## Capturas dos menus ilustrados do quintal, do Caderno de truques e do Show. Não é teste de regra: mede e grava PNGs.
## Rodar sem --headless: godot --path game --resolution 360x780 -s res://tests/play_menu_shots.gd

var main: Node
var failures := 0
var folder := ""


func _initialize() -> void:
	folder = ProjectSettings.globalize_path("res://../build/screenshots/play_menu")
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(90).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok: return
	failures += 1
	push_error("PLAY MENU SHOTS: " + label)


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func measure(label: String) -> void:
	var sheet := (main.find_child("PurchaseCard", true, false) if main.find_child("PurchaseCard", true, false) != null else main.get_node("Sheet")) as Control
	var screen := Rect2(Vector2.ZERO, Vector2(root.size))
	for node: Node in sheet.find_children("*", "Button", true, false):
		var button := node as Button
		if not button.is_visible_in_tree(): continue
		var rect := button.get_global_rect()
		check(rect.size.y >= 44.0 and rect.size.x >= 44.0, "%s: %s menor que 44 (%s)" % [label, button.name, rect.size])
		check(screen.encloses(rect), "%s: %s fora da tela" % [label, button.name])
	for node: Node in sheet.find_children("*", "Label", true, false):
		var text := node as Label
		if not text.is_visible_in_tree() or text.text == "": continue
		check(text.get_theme_font_size("font_size") >= 12, "%s: %s com fonte pequena" % [label, text.name])


func _run() -> void:
	var state := root.get_node("GameState")
	var events := root.get_node("Events")
	var saver := root.get_node("SaveManager")
	events.state_changed.disconnect(Callable(saver, "_schedule_save"))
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
	state.get("progress").stats["trick:sit"] = 9
	state.get("progress").tricks["sit"] = true
	state.get("week").play["best"] = 27
	state.get("inventory").add("apple_biscuit", 3)
	main.call("show_screen", &"worlds")
	await create_timer(0.4).timeout
	for case: Array in [["week_yard", "quintal"], ["week_training", "truques"], ["week_show", "show"]]:
		for member: String in ["_celebration", "_welcome", "_walk_result"]:
			var layer: Variant = main.get(member)
			if layer is CanvasLayer: layer.hide()
		load("res://scripts/ui/places.gd").call("open", "farm", str(case[0]))
		await create_timer(0.6).timeout
		measure(str(case[1]))
		await shot(str(case[1]))
		events.sheet_close_requested.emit()
		await create_timer(0.4).timeout
	print("PLAY MENU SHOTS: %s" % ("PASS" if failures == 0 else "%d FALHAS" % failures))
	quit(1 if failures > 0 else 0)
