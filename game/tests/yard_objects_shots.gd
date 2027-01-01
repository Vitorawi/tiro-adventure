extends SceneTree
## Capturas do quintal ligado a objetos: menu no capítulo 10 (duas abertas, duas trancadas), depois do graveto, depois do leite,
## o Pega no ar! com o graveto voando e o Para crescer do Aventureiro. Não é teste de regra: mede e grava PNGs.
## Rodar sem --headless: godot --path game --resolution 360x780 -s res://tests/yard_objects_shots.gd

var main: Node
var state: Node
var failures := 0
var folder := ""


func _initialize() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)  # a conversa da Laís tem teste próprio (path_guide_test)
	folder = ProjectSettings.globalize_path("res://../build/screenshots/quintal_objetos")
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(120).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok: return
	failures += 1
	push_error("QUINTAL OBJETOS SHOTS: " + label)


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer: layer.hide()


## Abre o menu do quintal, mede (texto >= 12 px, alvos >= 44, dentro da tela, motivo inteiro) e fotografa.
func menu(name: String, locked: Array) -> void:
	_hide_modals()
	load("res://scripts/ui/places.gd").call("open", "farm", "week_yard")
	await create_timer(0.7).timeout
	var card := main.find_child("PlayBox", true, false) as Control
	check(card != null, name + ": menu aberto")
	var screen := Rect2(Vector2.ZERO, Vector2(root.size))
	for id: String in ["YardBall", "YardCatch", "YardRun", "YardAir"]:
		var button := main.find_child(id, true, false) as Button
		check(button != null, name + ": " + id)
		if button == null: continue
		check(screen.encloses(button.get_global_rect()) and button.size.x >= 44.0 and button.size.y >= 44.0, "%s: %s dentro da tela e >= 44 (%s)" % [name, id, button.get_global_rect()])
		var hint := button.find_child("Hint", true, false) as Label
		var is_locked: bool = id in locked
		check(hint != null and (hint.text != "Continue a História") == is_locked or not is_locked, "%s: %s com o texto certo" % [name, id])
		if hint != null:
			check(hint.get_theme_font_size("font_size") >= 12, "%s: %s fonte >= 12" % [name, id])
			var font := hint.get_theme_font("font")
			var size := font.get_multiline_string_size(hint.text, HORIZONTAL_ALIGNMENT_CENTER, hint.size.x, hint.get_theme_font_size("font_size"))
			check(size.y <= hint.size.y + 1.0, "%s: %s texto sem corte (%s em %s)" % [name, id, size, hint.size])
		check(button.get_meta("reason", "") != "" == is_locked, "%s: %s trancado só quando deve" % [name, id])
	await shot(name)
	root.get_node("Events").sheet_close_requested.emit()
	await create_timer(0.4).timeout


func _run() -> void:
	state = root.get_node("GameState")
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
	state.get("week").play["best"] = 12
	state.get("week").play["rain_v"] = 1
	state.get("week").play["best_catch"] = 30
	main.call("show_screen", &"worlds")
	await create_timer(0.4).timeout

	await menu("a_cap10_duas_trancadas", ["YardRun", "YardAir"])

	# Depois do graveto dado ao Tiro: o Pega no ar! abre.
	state.call("dev_content_day", 15)
	state.call("dev_set_phase", "teething")
	state.get("inventory").call("add", "stick_chew", 1)
	check(str(state.call("deliver_growth", "stick_chew")) == "", "dá o graveto")
	await menu("b_depois_do_graveto", ["YardRun"])

	# Depois do primeiro leite: a Corrida abre.
	state.get("progress").stats["produce:milk"] = 1
	state.call("_changed")
	await menu("c_depois_do_leite", [])

	# Pega no ar! com o graveto voando (a vovó só joga graveto, para ver o ícone).
	var rules: Dictionary = state.call("yard_arcade_rules", "air")
	var original: Dictionary = (rules.items as Dictionary).duplicate()
	rules.items = {"stick": 2}
	rules.throw_every = [0.8, 0.8]
	load("res://scripts/ui/places.gd").call("open", "farm", "week_yard")
	await create_timer(0.6).timeout
	var air_card := main.find_child("YardAir", true, false) as Button
	check(air_card != null and not air_card.get_meta("reason", "") != "", "Pega no ar! aberto no menu")
	air_card.pressed.emit()
	await create_timer(1.6).timeout
	for i in 4:
		await create_timer(0.35).timeout
		await shot("d_pega_no_ar_graveto_%d" % i)
	var yard: Variant = load("res://scripts/ui/yard_play.gd").get("current")
	check(yard != null and is_instance_valid(yard), "partida aberta")
	if yard != null and is_instance_valid(yard):
		yard.call("cancel")
	rules.items = original
	await create_timer(0.5).timeout

	# Para crescer: o Aventureiro pede a Corrida (e ela sai dos Dentinhos).
	_hide_modals()
	main.call("show_screen", &"pet")
	await create_timer(0.4).timeout
	load("res://scripts/ui/growth_ui.gd").call("open")
	await create_timer(0.8).timeout
	var panel := main.find_child("GrowthPanel", true, false)
	check(panel != null and panel.find_child("GrowthReq_run", true, false) != null, "quadradinho da Corrida no Para crescer do Aventureiro")
	await shot("e_para_crescer_aventureiro")
	var run_row := panel.find_child("GrowthReq_run", true, false) as Control if panel != null else null
	if run_row != null:
		(main.find_child("FrameScroll", true, false) as ScrollContainer).ensure_control_visible(run_row)
		await create_timer(0.3).timeout
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = run_row.get_global_rect().get_center()
		click.pressed = true
		root.push_input(click, true)
		click = click.duplicate()
		click.pressed = false
		root.push_input(click, true)
		await create_timer(0.5).timeout
		await shot("f_para_crescer_corrida_explica")
	print("QUINTAL OBJETOS SHOTS: %s" % ("PASS" if failures == 0 else "%d FALHAS" % failures))
	quit(1 if failures > 0 else 0)
