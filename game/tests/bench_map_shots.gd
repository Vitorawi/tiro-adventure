extends "res://tests/farm_island_shots.gd"
## Capturas da bancada no Sítio: placa de compra, comprada e afastado. NÃO é teste. Rodar sem --headless.


func _run() -> void:
	folder = "res://../build/screenshots/bancada_mapa/"
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "bench_map_shots_descartavel.json"))
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.get("progress").seen["npc_intro:bloblo"] = true
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	_hide_modals()
	state.call("dev_unlock_everything")
	state.call("finish_fishing_tutorial")
	state.get("progress").owned.erase("workbench")
	state.set("coins", 5000)
	await _enter("farm")
	await _focus(_object_pos("workbench"), "a_placa")
	state.get("progress").owned["workbench"] = true
	root.get_node("Events").state_changed.emit()
	await create_timer(0.8).timeout
	await _focus(_object_pos("workbench"), "b_comprada")
	var view := _room()
	var there: Vector2 = view.call("world_to_screen", _object_pos("workbench"))
	view.call("scroll_by", there - Vector2(180, 400))
	await create_timer(0.6).timeout
	await _save("c_zoom_normal")
	print("toque na casa: ", view.call("_target_at", Vector2(1150, 850)))
	print("toque na bancada: ", view.call("_target_at", Vector2(1347, 590)))
	view.call("_on_object_tapped", "place:workbench", view.find_child("workbench", true, false))
	await _save("d_aberta")
	quit(0)
