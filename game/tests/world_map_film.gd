extends SceneTree
## Filme do mapa vivo, com o dedo à vista (não é teste; não grava o save).
##   godot --path game --write-movie /tmp/mapa.avi --fixed-fps 60 --resolution 540x1170 -s res://tests/world_map_film.gd
## Com `-- --cedo`, o começo do jogo (só Casa e Sítio, o resto embaixo das nuvens).

var main: Control
var state: Node
var worlds: Control
var map: Control
var finger: Finger


func _initialize() -> void:
	_run.call_deferred()


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func tap(at: Vector2) -> void:
	finger.at = at
	finger.down = true
	await wait(0.13)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = root.get_final_transform() * at
		event.global_position = event.position
		root.push_input(event)
		await wait(0.07)
	finger.down = false


func on(node: Control) -> Vector2:
	return node.get_global_rect().get_center()


func card(id: String) -> Control:
	return map.find_child("WorldCard_" + id, true, false)


func quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.call("dev_start_praca")
	var early := "--cedo" in OS.get_cmdline_user_args()
	if early:
		var claimed: Dictionary = state.get("progress").claimed_quests
		claimed.clear()
		var quests: Dictionary = root.get_node("Database").get("quests")
		for id: String in quests:
			if quests[id].get("kind", "") == "main" and int(quests[id].get("chapter", 99)) <= 2:
				claimed[id] = true
		claimed["bloblo_meet"] = true
	state.get("progress").seen["map:ready"] = true
	for id: String in ["house", "farm"]:
		state.get("progress").seen["map:" + id] = true
	for id: String in root.get_node("Database").get("npcs"):
		state.get("progress").seen["npc_intro:" + id] = true
	var plots: Array = state.get("plots")
	plots[0] = {"crop": "carrot", "planted_at": 1.0, "ready_at": 2.0}
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	finger = Finger.new()
	root.add_child(finger)
	await wait(0.3)
	quiet()
	worlds = main.find_child("WorldsScreen", true, false)
	map = worlds.get_node("%MapView")
	main.call("show_screen", &"map")
	worlds.call("enter", "house")
	(main.find_child("DevButton", true, false) as CanvasItem).modulate.a = 0.0
	await wait(2.4)
	await tap(on(worlds.get_node("%MapButton")))
	await wait(3.0)
	if not early:
		await tap(on(card("nature")))
		await wait(2.6)
	await tap(on(card("farm")))
	await wait(4.2)
	if not early:
		state.get("progress").claimed_quests["park_leash"] = true
		state.get("progress").stats["leash_training"] = 1
		state.call("_changed")
		quiet()
		await tap(on(worlds.get_node("%MapButton")))
		await wait(5.2)
		await tap(on(card("park")))
		await wait(4.0)
	else:
		await tap(on(worlds.get_node("%MapButton")))
		await wait(1.6)
		await tap(Vector2(root.get_visible_rect().size.x * 0.62, 260.0))
		await wait(2.4)
	quit()


class Finger extends CanvasLayer:
	var at := Vector2(-90, -90)
	var down := false
	var _glow := 0.0
	var _dot: Node2D

	func _ready() -> void:
		layer = 99
		_dot = Node2D.new()
		add_child(_dot)
		_dot.draw.connect(func() -> void:
			_dot.draw_circle(at, 21.0 + (1.0 - _glow) * 9.0, Color(1, 1, 1, 0.5 * _glow))
			_dot.draw_arc(at, 21.0 + (1.0 - _glow) * 9.0, 0.0, TAU, 40, Color(0.35, 0.2, 0.12, 0.6 * _glow), 2.0, true))

	func _process(delta: float) -> void:
		_glow = move_toward(_glow, 1.0 if down else 0.0, delta * (12.0 if down else 3.2))
		_dot.queue_redraw()
