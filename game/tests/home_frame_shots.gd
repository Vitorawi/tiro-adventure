extends SceneTree
## Capturas do quadro da parede da Home (a foto escolhida no Álbum). NÃO é teste.
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/home_frame_shots.gd
## PNGs em build/screenshots/home_frame/<tela>_<nome>.png. Não grava o save pessoal.

var state: Node
var main: Node


func _initialize() -> void:
	_run.call_deferred()


func shot(shot_name: String, wait: float = 0.7) -> void:
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://../build/screenshots/home_frame/")
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.reset()
	state.progress.seen["intro"] = true
	for id: Variant in root.get_node("Database").quests:
		var entry: Dictionary = root.get_node("Database").quests[id]
		if str(entry.get("kind", "")) == "main" and int(entry.get("chapter", 99)) <= 6: state.progress.claimed_quests[str(id)] = true
	state.growth.phase = "puppy"
	state.call("_mark_all_seen")
	state.coins = 1280
	state.finish_album_tutorial()
	state.finish_album_stars()
	state.dev_take_photo("h_arrival", 3)
	state.dev_take_photo("h_week_group", 2)
	state.dev_take_photo("s_golden_fish", 4)
	state.call("_changed")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.2).timeout
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]: (main.get(member) as CanvasLayer).hide()
	if is_instance_valid(main.get("_intro")): (main.get("_intro") as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])
	main.find_child("PetScreen", true, false).set("preview_hour", 12)
	main.call("show_screen", &"pet")
	await shot("1_sem_escolha", 1.0)
	state.feature_photo("h_week_group")
	await shot("2_almoco")
	quit()
