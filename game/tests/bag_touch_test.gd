extends SceneTree
## Filtros da Mochila com TOQUE REAL (ScreenTouch pelo Input), inclusive depois de um "dedo fantasma": o iPhone às vezes
## solta o dedo com outro identificador, e a lista (`SheetBuilder.LiveBox`) esperava esse dedo sair para sempre.

var failures := 0
var main: Control


func _initialize() -> void:
	_run.call_deferred()
	create_timer(40.0).timeout.connect(func() -> void:
		push_error("BAG TOUCH: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("BAG TOUCH: " + message)


func touch(point: Vector2, down: bool, index: int = 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = root.get_final_transform() * point
	event.pressed = down
	Input.parse_input_event(event)


func tab(id: String) -> Control:
	return main.find_child("BagScreen", true, false).find_child("NotebookTab_" + id, true, false) as Control


## Toca na bolinha e confere o que a pessoa VÊ: a bolinha marcada e só a seção escolhida na lista.
func tap(id: String, tag: String) -> void:
	var node := tab(id)
	check(node != null, "%s: bolinha %s existe" % [tag, id])
	if node == null:
		return
	var point := node.get_global_rect().position + Vector2(node.size.x / 2.0, 22.0)
	touch(point, true)
	for i in 4: await process_frame
	touch(point, false)
	await create_timer(0.45).timeout
	check(tab(id) != null and bool(tab(id).get_meta("selected", false)), "%s: %s fica marcada" % [tag, id])
	var list := main.find_child("InventoryList", true, false)
	for section: String in ["fridge", "silo", "warehouse", "special"]:
		var shown := list.find_child("Section_" + section, true, false) != null
		check(shown == (id == "all" or id == section), "%s: em %s, seção %s %s" % [tag, id, section, "à vista" if shown else "sumida"])


func _run() -> void:
	root.size = Vector2i(360, 780)
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	var state := root.get_node("GameState")
	state.call("reset")
	state.call("dev_unlock_everything")
	state.get("progress").seen["intro"] = true
	state.call("_mark_all_seen")
	state.get("inventory").call("from_dict", {"carrot": 4, "carrot_snack": 3, "wood": 2, "dog_food": 3})
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	Motion.reduced = true
	await create_timer(0.8).timeout
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		if main.get(member) is CanvasLayer:
			(main.get(member) as CanvasLayer).hide()
	main.call("show_screen", &"bag")
	await create_timer(0.4).timeout
	for id: String in ["silo", "fridge", "special", "all"]:
		await tap(id, "toque normal")
	# iPhone: desceu com o número 7 e soltou com o 8, com a Mochila escondida (no mapa, num minijogo...).
	main.call("show_screen", &"pet")
	await process_frame
	touch(Vector2(180, 300), true, 7)
	await process_frame
	touch(Vector2(180, 300), false, 8)
	await process_frame
	# O mouse emulado solta junto com o dedo de verdade.
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	Input.parse_input_event(up)
	await process_frame
	main.call("show_screen", &"bag")
	await create_timer(0.4).timeout
	for id: String in ["warehouse", "silo", "all"]:
		await tap(id, "dedo fantasma")
	main.queue_free()
	await process_frame
	print("BAG TOUCH TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
