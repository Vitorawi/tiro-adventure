extends SceneTree
## A Mochila com TOQUE REAL (ScreenTouch pelo Input), inclusive depois de um "dedo fantasma": o iPhone às vezes solta o dedo
## com outro identificador, e a tela não pode ficar esperando esse dedo sair.

var failures := 0
var main: Control


func _initialize() -> void:
	_run.call_deferred()
	create_timer(60.0).timeout.connect(func() -> void:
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


func page() -> Control:
	return main.find_child("BagPage", true, false) as Control


func rest() -> void:
	for i in 3: await process_frame
	for i in 600:
		if bool(page().call("quiet")): break
		await process_frame


func tap(target: Control) -> void:
	if target == null:
		check(false, "alvo sumiu")
		return
	var point := target.get_global_rect().get_center()
	touch(point, true)
	for i in 4: await process_frame
	touch(point, false)
	await rest()


## O cartão leva ao lugar e só as coisas dele ficam à vista.
func go(id: String, tag: String) -> void:
	await tap(page().find_child("BagDepot_" + id, true, false) as Control)
	check(str(page().call("depot")) == id, "%s: %s na frente (%s)" % [tag, id, page().call("depot")])
	var shelf: Control = page().get("_shelves")[int(page().get("_page"))]
	check(shelf.visible and str(shelf.get("depot")) == id, "%s: a estante de %s à vista" % [tag, id])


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
	await rest()
	for id: String in ["silo", "fridge", "special", "warehouse"]:
		await go(id, "toque normal")
	await tap(page().find_child("Item_wood", true, false) as Control)
	check(str(page().call("selected")) == "wood", "tocar na madeira a traz para a frente")
	await tap(page().find_child("CloseButton", true, false) as Control)
	check(str(page().call("selected")) == "", "o X guarda")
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
	await rest()
	for id: String in ["fridge", "silo"]:
		await go(id, "dedo fantasma")
	await tap(page().find_child("Item_carrot", true, false) as Control)
	check(str(page().call("selected")) == "carrot", "dedo fantasma: a cenoura abre")
	main.queue_free()
	await process_frame
	print("BAG TOUCH TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
