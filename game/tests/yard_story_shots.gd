extends SceneTree
## Fotos do quintal na história (`-- ` nada): o pedido na faixa, na aba Missões e o Para crescer com as estrelas.
## xvfb-run -a godot --path game --resolution 360x780 -s res://tests/yard_story_shots.gd

var state: Node
var main: Node


func _initialize() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)  # a conversa da Laís tem teste próprio (path_guide_test)
	_run.call_deferred()
	create_timer(100).timeout.connect(func() -> void: quit(1))


func _run() -> void:
	await process_frame
	state = root.get_node("GameState")
	state.reset()
	state.progress.seen["intro"] = true
	state.dev_set_phase("puppy")
	state._dev_complete_quest("week_bath")
	state.take_prizes()
	state.news.clear()
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	await _look("fase3")
	state._dev_path("path_stage", 5)
	state._changed()
	state._dev_complete_quest("week_down")
	state.take_prizes()
	state.news.clear()
	state._changed()
	await _look("portao")
	load("res://scripts/ui/growth_ui.gd").call("open", "stars")
	await _shot("crescer")
	quit()


func _look(id: String) -> void:
	print(id, " = ", state.progress.current_main_quest())
	main.call("show_screen", &"pet")
	await _shot(id + "_faixa")
	main.call("show_screen", &"tasks")
	await _shot(id + "_missoes")
	main.call("show_screen", &"pet")


func _shot(name: String) -> void:
	await create_timer(6.0).timeout
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/quintal_historia/")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder + name + ".png")
