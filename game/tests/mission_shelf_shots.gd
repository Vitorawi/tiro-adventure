extends "res://tests/mission_page_shots.gd"
## Fotos e filme da prateleira de pedidos. Uso (janela de verdade):
## godot --path game --resolution 720x1560 --fixed-fps 30 -s res://tests/mission_shelf_shots.gd -- --out=prateleira [--movie]


func _targets() -> void:
	pass


func _real() -> void:
	state.reset()
	state.dev_jump_to_chapter(15)
	state.dev_set_phase("teething")
	state.news.clear()
	state.take_prizes()
	for entry: Dictionary in load("res://scripts/ui/quest_board.gd").call("requests"):
		state.mark_seen(["talk:" + str(entry.key)] as Array[String])
	# Um pouco andado, para ver as barrinhas.
	for entry: Dictionary in load("res://scripts/ui/quest_board.gd").call("of", "bloblo"):
		var goal: Dictionary = entry.steps[entry.now].goal
		if int(entry.steps[entry.now].need) > 3 and str(goal.get("type", "")) == "stat":
			state._count(str(goal.key), int(entry.steps[entry.now].need * 0.6))
	state.take_prizes()
	state._changed()
	await _open()
	await _wait(14.0)  # os avisos do alto passam
	state.take_prizes()
	state._changed()
	main.call("show_screen", &"pet")
	await frames()
	await _open()
	var movie := "--movie" in OS.get_cmdline_user_args()
	var shelf: Control = page.get("shelf")
	await _step(movie, "a_abriu", 1.6)
	for at: int in [3, 5, 1]:
		await _tap(shelf.find_child("Cards", true, false).get_child(at))
		await _step(movie, "b_cartao_%d" % at, 1.3)
	if not movie:
		state._count("fish:fish_carp")  # um pedido pronto na prateleira
		state._changed()
		await _step(movie, "d_pronto", 2.0)
		# Muitos pedidos: a fila anda com o dedo.
		var many: Array[Dictionary] = []
		for i in 9:
			many.append({"key": "x%d" % i, "icon": load("res://scripts/ui/quest_art.gd").call("item", ["carrot", "egg", "plank"][i % 3]), "level": i / 9.0, "ready": i == 0, "story": i == 1})
		shelf.call("set_requests", many, "x0")
		await _step(movie, "e_muitos", 1.0)
		shelf.call("set_requests", many, "x7")
		await _step(movie, "e_muitos_fim", 1.0)
		return
	for npc: String in ["nina", "guide", "bloblo"]:
		await _tap(page.get("_faces").call("tile", npc))
		await _step(movie, "c_" + npc, 1.5)


var _count := 0


func _wait(seconds: float) -> void:
	RenderingServer.render_loop_enabled = false  # só com --fixed-fps
	await frames(int(seconds * 30.0))
	RenderingServer.render_loop_enabled = true


func _step(movie: bool, shot_name: String, seconds: float) -> void:
	if not movie:
		await _wait(seconds)
		await _shot(shot_name)
		return
	for i in int(seconds * 30.0):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(folder + "f_%04d.jpg" % _count, 0.92)
		_count += 1


## Toque de verdade, pela janela.
func _tap(target: Control) -> void:
	var at := target.get_global_transform_with_canvas() * (target.size / 2.0)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await process_frame
