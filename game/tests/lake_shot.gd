extends "res://tests/lake_map_film.gd"
## Fotos soltas da pesca com estrelas: cartão do peixe, almanaque dele e a placa do tamanho na briga.

func _grab() -> void:
	pass


func _snap(shot: String) -> void:
	await process_frame
	root.get_texture().get_image().save_jpg(out.path_join(shot + ".jpg"), 0.92)


func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	var main: Control = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(0.2)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	state.call("finish_fishing_tutorial")
	for one: String in ["bar", "stars", "map", "grow", "fish", "rare", "rod"]:  # as aulas são do lake_lessons_test
		state.call("learn_lake", "t_" + one)
	state.call("dev_give_rod", "bamboo_rod")
	state.get("inventory").call("from_dict", {"bait_worm": 40})
	state.get("fishing").stars["fish_lambari"] = [1, 1, 0, 1, 1]
	state.get("fishing").records["fish_lambari"] = {"count": 3, "best_cm": 11.0, "best_q": 0.7}
	var maker: GDScript = load("res://scripts/ui/lake_game.gd")
	maker.call("open", main)
	await _wait(1.6)
	game = maker.get("current")
	map = game.get("map")
	await _wait(2.4)
	await _tap("fish:fish_lambari")
	await _wait(1.2)
	await _snap("cartao")
	await _tap("more")
	await _wait(1.5)
	print("almanaque ", load("res://scripts/ui/fish_almanac.gd").call("current"))
	await _snap("almanaque")
	load("res://scripts/ui/fish_almanac.gd").call("close")
	await _wait(1.0)
	await _tap("go")
	await _wait(0.5)
	var run: Object = game.get("run")
	print("alvo ", game.get("target"))
	quit()
