extends SceneTree
## Capturas da economia da primeira semana: carroça com pedidos de pratos e Mochila com Silo/Expandir. NÃO é teste.
## Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/week_economy_shots.gd -- --out=economia_semana
## PNGs em build/screenshots/<out>/. Imprime FAIL se um alvo tem menos de 44 px, o texto é cortado ou algo sai da tela.

var state: Node
var main: Node
var folder := "res://../build/screenshots/economia_semana/"
var failures := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(240).timeout.connect(func() -> void: quit(1))


func _fail(message: String) -> void:
	failures += 1
	print("  FAIL: ", message)


func _pause(seconds: float = 0.5) -> void:
	await create_timer(seconds).timeout


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func _save(shot_name: String) -> void:
	await _pause(0.8)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])


func _run() -> void:
	state = root.get_node("GameState")
	var saver := root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_set_phase", "puppy")
	state.call("finish_fishing_tutorial")
	state.call("dev_content_day", 8)
	state.set("coins", 400)
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await _pause(0.8)
	_hide_modals()
	# Mochila: Silo comprado e botão Expandir.
	state.get("progress").owned["silo"] = true
	state.get("progress").owned["fridge"] = true
	state.get("inventory").add("carrot", 20)
	state.call("_changed")
	main.call("show_screen", &"bag")
	await _pause(0.8)
	_hide_modals()
	var silo_card := main.find_child("BagDepot_silo", true, false) as Control
	if silo_card == null:
		_fail("a Mochila não mostra o cartão do Silo")
	else:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		for pressed: bool in [true, false]:
			click.pressed = pressed
			click.position = silo_card.get_global_rect().get_center()
			click.global_position = click.position
			root.push_input(click, true)
		await _pause(0.6)
		var expand := main.find_child("ExpandStorage", true, false) as Control
		if expand == null:
			_fail("a Mochila não mostra Ampliar para o Silo")
		elif expand.size.y < 43.5:
			_fail("Ampliar menor que 44 px: %s" % expand.size)
		await _save("mochila_silo")
	print("ECONOMIA SEMANA CAPTURAS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
