extends SceneTree
## Filme da cozinha do fogão (NÃO é teste): o jogo de verdade, quadro a quadro, com o tempo travado em 30 por segundo.
##   godot --path game --resolution 720x1474 --fixed-fps 30 -s res://tests/kitchen_film.gd -- --quadros=<pasta>
## Depois: quadros viram MP4 com `tools/quadros_video.py`.

var state: Node
var main: Control
var house: Control
var cook: Script
var folder := ""
var recording := false
var count := 0
var finger: Node2D
var spot := Vector2.INF
var age := 9.0
var holding := false


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--quadros="):
			folder = arg.trim_prefix("--quadros=")
			DirAccess.make_dir_recursive_absolute(folder)
	seed(11)
	RenderingServer.frame_post_draw.connect(func() -> void:
		if recording and folder != "":
			root.get_texture().get_image().save_jpg("%s/q_%05d.jpg" % [folder, count], 0.9)
			count += 1)
	_run.call_deferred()
	create_timer(90).timeout.connect(quit.bind(1))


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func panel() -> Control:
	return cook.call("current") as Control


func find(node_name: String) -> Control:
	return panel().find_child(node_name, true, false) as Control if panel() != null else null


func middle(node: Control) -> Vector2:
	return node.get_global_transform_with_canvas() * (node.size / 2.0)


func press(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func tap(node: Control) -> void:
	if node == null:
		print("FALTA um nó para tocar")
		return
	spot = middle(node)
	age = 0.0
	press(spot, true)
	await wait(0.1)
	press(spot, false)


func drag(from: Vector2, to: Vector2) -> void:
	holding = true
	spot = from
	age = 0.0
	press(from, true)
	for i in 16:
		await process_frame
		spot = from.lerp(to, ease((i + 1) / 16.0, -1.8))
		var event := InputEventMouseMotion.new()
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		event.position = spot
		event.global_position = spot
		root.push_input(event, true)
	press(to, false)
	holding = false
	age = 0.25


func _build_finger() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	finger = Node2D.new()
	layer.add_child(finger)
	finger.draw.connect(func() -> void:
		if spot == Vector2.INF or (age > 0.5 and not holding):
			return
		var t := 0.0 if holding else age / 0.5
		finger.draw_circle(spot, 15.0, Color(1, 1, 1, 0.7 * (1.0 - t)))
		finger.draw_arc(spot, 15.0 + 18.0 * t, 0.0, TAU, 48, Color(0.35, 0.17, 0.07, 0.8 * (1.0 - t)), 2.5, true))
	process_frame.connect(func() -> void:
		age += root.get_process_delta_time()
		finger.queue_redraw())


func _quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])
	state.call("_mark_all_seen")
	var dev := main.find_child("DevButton", true, false) as CanvasItem
	if dev != null:
		dev.hide()


func _run() -> void:
	cook = load("res://scripts/ui/cook_panel.gd")
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	state.call("dev_jump_to_chapter", 9)
	for id: String in ["stove", "stove_queue", "fridge", "fridge_2", "fridge_3"]:
		state.call("dev_grant_upgrade", id)
	state.get("inventory").call("from_dict", {})
	state.call("dev_give_ingredients", 3)
	state.set("coins", 900)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	_build_finger()
	await wait(1.0)
	_quiet()
	main.call("_on_world_requested", "house", "")
	main.call("show_screen", &"map")
	await wait(1.2)
	_quiet()
	house = main.find_child("World_house", true, false) as Control
	house.call("open_station_tray", "stove", "")
	await process_frame
	recording = true
	await wait(2.0)
	# 1. Um bilhete do varal escolhe o prato; Cozinhar põe na fila.
	for ticket: Control in (find("Orders").get("tickets") as Array).duplicate():
		if bool(ticket.get_meta("ready")):
			continue  # "Levar" sai da cozinha
		await tap(ticket)
		await wait(1.3)
		if find("QueueButton") != null and not bool(find("QueueButton").get_meta("locked")):
			break
		panel().call("_go_tab", false)
		await wait(0.5)
	await tap(find("QueueButton"))
	await wait(2.4)
	# 2. Outro prato espera na fila.
	for card: Control in panel().find_children("Dish_*", "Control", true, false):
		if card.is_visible_in_tree() and bool(card.get_meta("ok", false)) and not bool(card.get_meta("selected", false)):
			await tap(card)
			break
	await wait(1.2)
	await tap(find("QueueButton"))
	await wait(2.2)
	# 3. O que falta: o cartão conta e o botão leva até lá.
	state.get("inventory").call("from_dict", {"carrot": 1})
	panel().call("_select", "vegetable_soup")
	await wait(2.4)
	state.call("dev_give_ingredients", 3)
	# 4. Ficou pronto: Pegar.
	state.call("station", "stove").queue[0]["ready_at"] = float(state.call("now")) - 1.0
	panel().call("flush")
	await wait(1.3)
	await tap(find("Slot_0"))
	await wait(2.0)
	# 5. Inventar: puxar para a panela, prato novo.
	await tap(find("InventHalf"))
	await wait(1.4)
	await drag(middle(find("InvCell_carrot")), middle(find("Pot")))
	await wait(1.0)
	var second: Control = null
	for item: String in ["pumpkin", "potato", "corn"]:  # um que esteja nesta página
		var cell := find("InvCell_" + item)
		if cell != null and root.get_visible_rect().has_point(middle(cell)):
			second = cell
			break
	await drag(middle(second), middle(find("Pot")))
	await wait(1.6)
	await tap(find("InvQueueButton"))
	await wait(5.4)
	await tap(find("IdeaButton"))
	await wait(2.6)
	recording = false
	print("QUADROS ", count)
	quit(0)
