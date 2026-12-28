extends SceneTree
## Filme do Sítio no jogo de verdade: plantar, regar e colher com o dedo (plantar, regar, colher) e um passeio pelo mapa inteiro
## (mapa), com o Tiro andando. As cenas vale1, vale2 e vale3 mostram o mapa inteiro com o campo da frente e o vale, a lagoa e os bichos de perto. NÃO é teste. Não grava o save pessoal.
## Rodar SEM --headless e com velocidade fixa (o movimento sai liso mesmo com o computador ocupado):
##   & $env:GODOT_BIN --path game --resolution 390x844 --fixed-fps 30 -s res://tests/farm_film.gd [-- --cena=plantar]
## Quadros em build/screenshots/horta_filme/<cena>/; depois `py -X utf8 -I tools/farm_film_gif.py` monta os GIFs.

const FOLDER := "res://../build/screenshots/horta_filme/"
## O passeio da cena "mapa": x, y e zoom da câmera, segundos da ida e segundos parado.
const WALK := [
	[740, 660, 1.0, 1.8, 2.2], [430, 480, 0.95, 2.0, 2.0], [780, 330, 0.95, 2.0, 1.2], [1240, 260, 1.0, 2.2, 2.0], [1490, 440, 1.0, 1.4, 2.0],
	[1270, 760, 1.05, 1.8, 2.0], [1850, 820, 0.95, 2.2, 2.0], [1560, 1130, 0.95, 1.8, 2.6], [1400, 960, 1.0, 1.4, 1.4],
	[440, 1110, 0.95, 2.8, 1.8], [950, 800, 0.0001, 2.4, 1.6],
]

var state: Node
var main: Control
var farm: Control
var only := ""
var _scene := ""
var _count := 0
var _finger: Finger
var _at := Vector2(200, 700)


## O dedo, para dar para entender o gesto no filme.
class Finger extends Control:
	var down := 0.0
	var shown := 0.0

	func _draw() -> void:
		var radius := lerpf(21.0, 17.0, down)
		draw_circle(Vector2(0, 2), radius + 2.0, Color(0.2, 0.08, 0.02, 0.22 * shown), true, -1.0, true)
		draw_circle(Vector2.ZERO, radius, Color(1, 1, 1, lerpf(0.35, 0.62, down) * shown), true, -1.0, true)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(1, 1, 1, 0.95 * shown), 2.5, true)


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--cena="):
			only = arg.trim_prefix("--cena=")
	_run.call_deferred()


func step(frames: int) -> void:
	for i in frames:
		await process_frame
		_finger.position = _at
		_finger.queue_redraw()
		if _scene == "":
			continue
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(ProjectSettings.globalize_path(FOLDER + _scene + "/q%04d.jpg" % _count), 0.96)
		_count += 1


func _begin(scene: String) -> void:
	var path := ProjectSettings.globalize_path(FOLDER + scene)
	DirAccess.make_dir_recursive_absolute(path)
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path + "/" + file)
	_scene = scene
	_count = 0


func _end() -> void:
	print("FARM FILM: %s, %d quadros" % [_scene, _count])
	_scene = ""


func _send(kind: String, at: Vector2, before: Vector2 = Vector2.ZERO) -> void:
	if kind == "motion":
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		motion.relative = at - before
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		return
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = kind == "press"
	button.button_mask = MOUSE_BUTTON_MASK_LEFT if button.pressed else 0
	button.position = at
	button.global_position = at
	root.push_input(button, true)


## Leva o dedo (no ar) até um ponto.
func glide(to: Vector2, frames: int) -> void:
	var from := _at
	for i in range(1, frames + 1):
		var t := float(i) / frames
		t = t * t * (3.0 - 2.0 * t)
		_finger.shown = minf(1.0, _finger.shown + 0.2)
		_at = from.lerp(to, t)
		await step(1)


func tap(to: Vector2, frames: int = 9) -> void:
	await glide(to, frames)
	_finger.down = 1.0
	_send("press", _at)
	await step(3)
	_send("release", _at)
	_finger.down = 0.0
	await step(1)


## Passa o dedo por vários pontos, apertado.
func sweep(points: Array[Vector2], frames_each: int) -> void:
	await glide(points[0], 9)
	_finger.down = 1.0
	_send("press", _at)
	await step(2)
	for k in range(1, points.size()):
		var from := points[k - 1]
		for i in range(1, frames_each + 1):
			var before := _at
			_at = from.lerp(points[k], float(i) / frames_each)
			_send("motion", _at, before)
			await step(1)
	_send("release", _at)
	_finger.down = 0.0


func hide_finger(frames: int) -> void:
	for i in frames:
		_finger.shown = maxf(0.0, _finger.shown - 0.12)
		await step(1)


func plot(index: int) -> Vector2:
	return farm.call("world_to_screen", farm.call("plot_center", index)) as Vector2


func box() -> Control:
	return load("res://scripts/ui/seed_box.gd").call("current") as Control


func card(crop: String) -> Vector2:
	return (box().call("card", crop) as Control).get_global_rect().get_center()


func node_center(node_name: String) -> Vector2:
	return (main.find_child(node_name, true, false) as Control).get_global_rect().get_center()


func _quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])
	# Os avisos do desbloqueio de teste não entram no filme.
	var notice: Node = main.get("_notice")
	(notice.get("_queue") as Array).clear()
	notice.call("finish_current")


## Canteiros: "." vazio, "s" com sede, "r" pronto.
func _plots(open: int, layout: String, crops: Array) -> void:
	var plots: Array = state.get("plots")
	for i in plots.size():
		plots[i] = {"crop": "", "ready_at": 0.0}
	state.set("unlocked_plots", open)
	(state.get("inventory") as RefCounted).call("from_dict", {})
	for i in layout.length():
		if layout[i] == ".":
			continue
		if state.call("plant", i, str(crops[i % crops.size()])) != "":
			continue
		var data: Dictionary = state.get("plots")[i]
		var seconds := float(data.ready_at) - float(state.call("now"))
		var shift := seconds + 2.0 if layout[i] == "r" else seconds * 0.45
		data["ready_at"] = float(data.ready_at) - shift
		data["planted_at"] = float(data.planted_at) - shift
	state.call("_changed")
	_quiet()
	farm.call("recenter")
	await step(30)
	_quiet()


func _wants(scene: String) -> bool:
	return only == "" or only == scene


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	var progress: Object = state.get("progress")
	progress.seen["intro"] = true
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	_finger = Finger.new()
	_finger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_finger)
	await step(30)
	_quiet()
	state.call("dev_unlock_everything")
	state.call("_grant_upgrade", "farm")
	state.call("_mark_all_seen")
	progress.seen["npc_intro:bloblo"] = true
	state.set("coins", 500)
	var crops: Array = ["carrot", "potato", "zucchini", "pumpkin", "wheat", "strawberry", "corn", "watermelon", "corn"]
	for crop: String in crops:
		progress.unlocks["crop:" + crop] = true
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await step(75)
	farm = main.find_child("World_farm", true, false)

	if _wants("plantar"):
		await _plots(6, "......", crops)
		_at = Vector2(300, 640)
		_begin("plantar")
		await step(10)
		await tap(plot(0), 12)
		await step(20)
		await tap(card("carrot"), 10)
		await step(12)
		await tap(card("pumpkin"), 8)
		await step(12)
		var start := card("strawberry")
		await sweep([start, start - Vector2(150, 0)] as Array[Vector2], 7)
		await step(12)
		await tap(card("watermelon"), 8)
		await step(14)
		await tap(node_center("CloseBox"), 10)
		await hide_finger(46)
		_end()

	if _wants("regar"):
		await _plots(6, "ssssss", ["carrot", "potato", "strawberry", "zucchini", "pumpkin", "wheat"])
		_at = Vector2(300, 640)
		_begin("regar")
		await step(8)
		await sweep([plot(3), plot(2), plot(0), plot(1), plot(4), plot(5)] as Array[Vector2], 10)
		await hide_finger(48)
		_end()

	if _wants("colher"):
		await _plots(9, "rrrrrrrrr", crops)
		_at = Vector2(300, 640)
		_begin("colher")
		await step(8)
		await sweep([plot(3), plot(2), plot(0), plot(1), plot(5), plot(4), plot(6), plot(8), plot(7)] as Array[Vector2], 8)
		await hide_finger(110)
		_end()

	if _wants("mapa"):
		for id: String in ["chicken_white", "chicken_brown", "cow_white", "cow_brown"]:
			(state.get("animals") as Dictionary)[id] = 2
		await _plots(9, "rrsrssrs.", crops)
		_begin("mapa")
		await step(90)
		_at = Vector2(300, 640)
		await sweep([plot(0), plot(1), plot(3)] as Array[Vector2], 9)
		await hide_finger(50)
		for stop: Array in WALK:
			farm.call("_tween_camera", Vector2(stop[0], stop[1]), float(stop[2]), float(stop[3]))
			await step(int(stop[3] * 30.0) + int(stop[4] * 30.0))
		farm.call("recenter")
		await step(70)
		_end()

	if only.begins_with("vale"):
		for id: String in ["chicken_white", "chicken_brown", "chicken_black", "cow_white", "cow_spotted"]:
			(state.get("animals") as Dictionary)[id] = 2 if id == "chicken_white" else 1
		await _plots(9, "rrsrssrs.", crops)
		_begin(only)
		match only:
			"vale1":
				await step(40)
				await _look(990, 560, 0.0001, 3.0, 2.4)
				await _look(450, 1500, 0.72, 3.0, 1.6)
				await _look(1000, 1640, 0.72, 3.0, 0.6)
				await _look(1660, 1500, 0.85, 3.0, 2.2)
				await _look(1150, -650, 0.62, 4.0, 1.8)
				await _look(968, 905, 1.05, 3.0, 0.8)
			"vale2":
				await _look(1620, 1110, 1.35, 0.0, 4.5)
				await tap(_spot(Vector2(1690, 1000)), 8)
				await hide_finger(60)
				await _look(1440, 450, 1.7, 2.6, 0.8)
				await tap(_spot(Vector2(1395, 470)), 8)
				await hide_finger(110)
			"vale3":
				await _look(1180, 270, 1.6, 0.0, 1.2)
				await tap(_spot((((farm.get("_life") as Node).get("critters").get("herd").get("cows") as Array)[1] as Node2D).position - Vector2(0, 20)), 8)
				await hide_finger(60)
				await _look(1820, 830, 1.5, 2.2, 0.6)
				await tap(_spot(Vector2(1765, 795)), 8)
				await hide_finger(70)
				await _look(790, 1290, 1.7, 2.2, 1.8)
		_end()
	quit(0)


func _look(x: float, y: float, zoom: float, seconds: float, rest: float) -> void:
	farm.call("_tween_camera", Vector2(x, y), zoom, seconds)
	await step(int((seconds + rest) * 30.0))


func _spot(point: Vector2) -> Vector2:
	return farm.call("world_to_screen", point) as Vector2
