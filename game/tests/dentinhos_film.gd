extends "res://tests/quest_clarity_shots.gd"
## Filme do que mudou do começo até o Dentinhos: o pedido na faixa, o Ir e o lugar em que ele chega. NÃO é teste.
## xvfb-run -a godot --path game --resolution 540x1170 --fixed-fps 30 -s res://tests/dentinhos_film.gd -- /tmp/quadros

const SCENES := [
	["week_fetch", "Missão nova, chegar à fase 3", 4.5],
	["week_gate", "Juntar estrelas e abrir o portão", 4.0],
	["week_reeds", "A lagoa também dá estrelas", 6.0],
	["week_fish_well", "Pescar bem também é missão", 5.0],
	["week_den", "Estrelas abrem a Toca", 5.0],
	["growth", "Estrelas também fazem o Tiro crescer", 5.0],
]

var frames := ""
var count := 0
var recording := false
var finger: Panel


func _run() -> void:
	await process_frame
	state = root.get_node("GameState")
	db = root.get_node("Database")
	frames = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(frames)
	_overlay()
	RenderingServer.frame_post_draw.connect(_grab)
	for scene: Array in SCENES:
		await _scene(scene[0], scene[1], scene[2])
	print("quadros ", count)
	quit()


func _overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	finger = Panel.new()
	var dot := StyleBoxFlat.new()
	dot.bg_color = Color(1, 1, 1, 0.55)
	dot.border_color = Color(0.29, 0.17, 0.1, 0.7)
	dot.set_border_width_all(2)
	dot.set_corner_radius_all(20)
	finger.add_theme_stylebox_override("panel", dot)
	finger.size = Vector2(36, 36)
	finger.pivot_offset = finger.size / 2
	finger.visible = false
	finger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(finger)


func _grab() -> void:
	if not recording:
		return
	root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [frames, count], 0.93)
	count += 1


func _scene(id: String, text: String, seconds: float) -> void:
	recording = false
	var quest := "growth_3_teething" if id == "growth" else id
	state.reset()
	state.progress.seen["intro"] = true
	var before := ""
	for chapter in range(1, int(db.quests[quest].chapter) + 1):
		for other: String in state.progress.main_quests(chapter):
			if other == quest:
				break
			before = other
	state.dev_set_phase("puppy")
	state._dev_complete_quest(before)
	state.take_prizes()
	state.news.clear()
	if id == "week_gate":
		_do(db.quests[id].goals[0])
	if id == "week_reeds":
		state.finish_fishing_tutorial()
		state.inventory.from_dict({"bait_worm": 9})
		state.fishing.stars["fish_lambari"] = [1, 1, 0]
	if id == "week_cart_special":
		var dish: String = load("res://scripts/state/dish_rules.gd").call("make_id", "petisco", ["ovo", "banana"], 1)
		state.inventory.from_dict({dish: 1})
		state.progress.stats["cart_delivery"] = 9
		state.week.merchant = {"hearts": 20, "asks": [{"kind": "ing", "key": "batata"}, {"kind": "group", "key": "doce"}],
			"known": ["cenoura", "batata", "banana"], "closed": {"client": "nina", "items": ["ovo", "banana"], "open": [],
			"misses": ["cenoura"], "tries": 1, "hints": ["ovo"]}}
	state.dev_week_hour(9)
	for need: String in state.dog.needs:
		state.dog.needs[need] = 95.0
	if main != null:
		main.free()
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(3.0).timeout
	recording = true
	print("cena %d|%s" % [count, text])
	await create_timer(1.6).timeout
	var go := main.find_child("StepGo", true, false) as Control
	if id == "growth":
		go = main.find_child("HudAvatar", true, false) as Control
	print(id, " ativo=", state.progress.current_main_quest(), " botao=", go)
	if go != null:
		await _press(go.get_global_rect().get_center())
	await create_timer(seconds).timeout
	if id == "week_gate":
		await _tap_node("Gate_0", 5.0)
	elif id == "week_cart_special":
		await _tap_node("Dish_dish_petisco_ovo+banana_1", 1.2)
		await _tap_node("DeliverOrder", 9.0)


func _press(point: Vector2) -> void:
	finger.position = point - finger.size / 2
	finger.scale = Vector2.ONE * 1.5
	finger.visible = true
	create_tween().tween_property(finger, "scale", Vector2.ONE, 0.25)
	await create_timer(0.35).timeout
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		event.global_position = point
		root.push_input(event, true)
		await create_timer(0.08).timeout
	finger.visible = false


func _tap_node(name: String, seconds: float) -> void:
	var node := main.find_child(name, true, false) as Control
	if node == null:
		print("sem ", name)
		return
	await _press(node.get_global_rect().get_center())
	await create_timer(seconds).timeout
