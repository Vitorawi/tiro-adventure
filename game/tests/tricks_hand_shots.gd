extends SceneTree
## Capturas do treino da Nina na primeira vez: o 1º cartão parado no anel e a mãozinha desenhando o gesto.
## Rodar sem --headless, com --resolution 360x780. Saída: build/screenshots/tricks_hand/.
func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	var dir := ProjectSettings.globalize_path("res://../build/screenshots/tricks_hand/")
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir + name + ".png")


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	var state: Node = root.get_node("GameState")
	state.call("reset")
	state.call("dev_set_phase", OS.get_environment("SHOT_PHASE") if OS.has_environment("SHOT_PHASE") else "adult")
	for q in ["nina_pipoca", "main_2_order", "park_leash", "park_first_walk"]:
		state.get("progress").claimed_quests[q] = true
	state.get("progress").stats["leash_walk:park_loop"] = 1
	state.call("dev_add_courage", 100)
	var bg := ColorRect.new()
	bg.color = Color(0.45, 0.32, 0.2)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	for id: String in ["talk", "jump", "roll"]:
		var training: Control = load("res://scenes/ui/trick_training/trick_training.tscn").instantiate()
		training.set("trick_id", id)
		training.set_anchors_preset(Control.PRESET_FULL_RECT)
		training.offset_top = 80
		training.offset_bottom = -80
		bg.add_child(training)
		await process_frame
		var track: Node = training.find_child("TrickTrack", true, false)
		for i in 400:
			track.call("tick", 0.05)
			if track.get("held"):
				break
		for t in [0.5, 1.2]:
			track.set("_hand_t", t)
			track.call("tick", 0.0)
			await _shot("%s_mao_%d" % [id, int(t * 10)])
		training.call("_on_card", 1, 2, id)
		for i in 3:
			await create_timer(0.16).timeout
			await _shot("%s_faz_%d" % [id, i])
		training.queue_free()
		await process_frame
	quit(0)
