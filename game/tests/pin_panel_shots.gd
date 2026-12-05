extends SceneTree
## Captura: alfinete do "Ir" ativo com a loja de animais e o Crescimento abertos (o alfinete não pode ficar por cima do painel).
## Rodar SEM --headless: -s res://tests/pin_panel_shots.gd. Saída em build/screenshots/pin_panel/.
func _initialize() -> void:
	_run.call_deferred()
	create_timer(120).timeout.connect(func() -> void: quit(1))

func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://../build/screenshots/pin_panel/")
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir + name_ + ".png")

func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	var state: Node = root.get_node("GameState")
	state.reset()
	state.dev_unlock_everything()
	state._mark_all_seen()
	state.progress.seen.intro = true
	state.finish_fishing_tutorial()
	var main: Control = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await create_timer(1.0).timeout
	var room: Control = main.find_child("World_farm", true, false)
	print("point_at: ", room.call("point_at", "place:chicken_coop", 30.0))
	await create_timer(1.2).timeout
	root.get_node("Events").sheet_requested.emit("Comprar animais", (load("res://scripts/ui/animal_shop_ui.gd") as Script).call("build", "chicken_coop"))
	await create_timer(1.0).timeout
	await _shot("a_animais")
	root.get_node("Events").sheet_close_requested.emit()
	await create_timer(0.5).timeout
	room.call("point_at", "place:chicken_coop", 30.0)
	await create_timer(1.2).timeout
	(load("res://scripts/ui/growth_ui.gd") as Script).call("open")
	await create_timer(1.0).timeout
	await _shot("b_crescimento")
	quit(0)
