extends SceneTree
## Filme da oficina (NÃO é teste): o jogo de verdade, quadro a quadro, com o tempo travado em 30 por segundo.
##   godot --path game --resolution 480x1040 --fixed-fps 30 -s res://tests/workshop_film.gd -- --quadros=<pasta>
## Depois: quadros viram MP4 com `tools/quadros_video.py`.

var state: Node
var main: Control
var farm: Control
var hurry := 0.0  # segundos do jogo por quadro enquanto a mesa trabalha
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
	RenderingServer.render_loop_enabled = false  # só desenha o que grava (precisa de --fixed-fps)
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
		if hurry > 0.0 and panel() != null:
			for entry: Dictionary in state.call("station", "workbench").queue:
				entry.ready_at = float(entry.ready_at) - hurry
			for slot: Control in panel().get("_bench").get("slots"):
				var info: Dictionary = slot.get("info")
				if info.has("ready_at"):
					info.ready_at = float(info.ready_at) - hurry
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
	state.call("dev_start_praca")
	for chapter in [12, 13, 14]:
		for id: String in state.get("progress").call("main_quests", chapter):
			state.call("_dev_complete_quest", id)
	for id: String in ["main_4_bench", "build_planks", "main_4_materials", "build_chew"]:
		state.call("_dev_complete_quest", id)
	for id: String in ["workbench", "warehouse"]:
		state.call("dev_grant_upgrade", id)
	state.get("inventory").call("from_dict", {})
	for item: String in ["wood", "plank", "stone", "stick"]:
		state.get("inventory").call("add", item, {"wood": 7, "plank": 1, "stone": 4, "stick": 1}[item])
	state.set("coins", 420)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	_build_finger()
	await wait(1.0)
	_quiet()
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await wait(6.0)
	_quiet()
	farm = main.find_child("World_farm", true, false) as Control
	RenderingServer.render_loop_enabled = true
	await wait(0.2)
	recording = true
	await wait(0.4)
	farm.call("open_station_tray", "workbench", "crate")
	await wait(1.9)
	await tap(find("QueueButton"))
	await wait(1.3)
	await tap(find("QueueButton"))
	await wait(1.6)
	hurry = 1.45
	while state.call("station", "workbench").queue.any(func(entry: Dictionary) -> bool: return float(entry.ready_at) > state.call("now")):
		await process_frame
	hurry = 0.0
	await wait(1.1)
	await tap(find("Slot_0"))
	await wait(1.5)
	await tap(find("QueueButton"))
	await wait(1.0)
	hurry = 7.0
	while state.call("station", "workbench").queue.any(func(entry: Dictionary) -> bool: return float(entry.ready_at) > state.call("now")):
		await process_frame
	hurry = 0.0
	await wait(1.0)
	await tap(find("Slot_0"))
	await wait(1.6)
	var pager: Control = panel().get("_pager")
	pager.call("show_id", "birdhouse")
	await wait(0.6)
	await tap(pager.call("card", "birdhouse"))
	await wait(1.4)
	recording = false
	print("quadros: ", count)
	quit()
