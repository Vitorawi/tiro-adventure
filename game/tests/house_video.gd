extends SceneTree
## Filme da Casa (NÃO é teste): o jogo de verdade gravado quadro a quadro, com o tempo travado em 60 por segundo.
## Rodar sem --headless:
##   godot --path game --resolution 720x1560 --fixed-fps 60 -s res://tests/house_video.gd -- --cena=comeco --quadros=<pasta>
## Cenas: comeco (filhote, tocar no fogão, cozinhar), completa (adulto, paredes, porta, vista de longe) e lais (a Laís
## anda em todas as direções, vira, para, acena e faz carinho no Tiro).
## Sem --quadros só roda a cena. Os JPG saem numerados, prontos para virar vídeo.

var state: Node
var main: Node
var scene := "comeco"
var finger: Node2D
var tap_at := Vector2.INF
var tap_age := 1.0
var folder := ""
var recording := false
var count := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--cena="):
			scene = arg.trim_prefix("--cena=")
		if arg.begins_with("--quadros="):
			folder = arg.trim_prefix("--quadros=")
			DirAccess.make_dir_recursive_absolute(folder)
	seed(7)
	RenderingServer.frame_post_draw.connect(_grab)
	_run.call_deferred()


func _grab() -> void:
	if not recording or folder == "":
		return
	root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [folder, count], 0.92)
	count += 1


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func quiet() -> void:
	main.set("_chapter_done", 0)
	main.set("_announce_pending", false)
	main.set("_modal_queue", [] as Array[Callable])
	main.set("_photo_queue", [] as Array[String])
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			node.hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	state._mark_all_seen()
	root.get_node("Events").sheet_close_requested.emit()
	var dev: Variant = main.find_child("DevButton", true, false)
	if dev is Control:
		(dev as Control).hide()


func room() -> Control:
	return main.find_child("World_house", true, false) as Control


func dog() -> Node2D:
	return room().get("_dog")


## Toque de verdade, com a marca do dedo na tela.
func tap(at: Vector2) -> void:
	tap_at = at
	tap_age = 0.0
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await wait(0.12)


func tap_object(id: String, up: float = 0.5) -> void:
	var sprite := room().find_child(id, true, false) as Sprite2D
	var spot := sprite.position - Vector2(0, sprite.texture.get_height() * sprite.scale.y * up)
	await tap(room().call("world_to_screen", spot))


func _build_finger() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	finger = Node2D.new()
	layer.add_child(finger)
	finger.draw.connect(func() -> void:
		if tap_at == Vector2.INF or tap_age > 0.6:
			return
		var t := tap_age / 0.6
		finger.draw_circle(tap_at, 17.0, Color(1, 1, 1, 0.75 * (1.0 - t)))
		finger.draw_arc(tap_at, 17.0 + 22.0 * t, 0.0, TAU, 48, Color(1, 1, 1, 0.9 * (1.0 - t)), 3.0, true))
	process_frame.connect(func() -> void:
		tap_age += root.get_process_delta_time()
		finger.queue_redraw()
		# Os atalhos DEV soltam avisos que ninguém veria jogando: fora do filme.
		for id: String in ["TopNotice", "MomentNotice"]:
			var notice := main.find_child(id, true, false) as CanvasItem if is_instance_valid(main) else null
			if notice != null:
				notice.modulate.a = 0.0)


func camera(center: Vector2, zoom: float, seconds: float) -> void:
	room().call("_tween_camera", center, zoom, seconds)
	await wait(seconds + 0.1)


func grant(ids: Array[String]) -> void:
	for id: String in ids:
		state.dev_grant_upgrade(id)


func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.reset()
	state.progress.seen["intro"] = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	_build_finger()
	await wait(0.6)
	quiet()
	main.call("_on_world_requested", "house", "")
	main.call("show_screen", &"map")
	await wait(0.8)
	quiet()
	if scene == "comeco":
		await _start_scene()
	elif scene == "lais":
		await _lais_scene()
	else:
		await _full_scene()
	recording = false
	print("FILME: %d quadros" % count)
	quit()


## Leva o Tiro a um ponto pela mesma porta das reações do jogo (ele comemora quando chega).
func walk_to(point: Vector2, seconds: float) -> void:
	dog().call("react_at", &"happy", point)
	await wait(seconds)


func lais() -> Node2D:
	return room().call("npc_node", "lais")


## A Laís vai até o Tiro e faz carinho.
func caress(seconds: float) -> void:
	for i in 20:
		if lais().call("go_caress"):
			break
		await wait(0.2)
	await wait(seconds)


## Centro de um controle da interface, pelo nome.
func tap_node(id: String) -> bool:
	var node := main.find_child(id, true, false) as Control
	if node == null or not node.is_visible_in_tree():
		print("FILME: sem ", id)
		return false
	await tap(node.get_global_rect().get_center())
	return true


## Primeiro prato da lista que dá para fazer agora.
func first_dish() -> String:
	var db := root.get_node("Database")
	for id: String in db.recipes:
		if str(db.recipes[id].get("station", "")) != "stove" or bool(db.recipes[id].get("hidden", false)):
			continue
		var node := main.find_child("Dish_" + id, true, false) as Control
		if node != null and state.cook_many_error(id, 1) == "" and node.get_global_rect().get_center().y < 500.0:
			return id
	return ""


func _start_scene() -> void:
	grant(["dog_bed", "stove", "fridge"])
	state.growth.phase = "puppy"
	state.dev_give_ingredients()
	state.call("_changed")
	await wait(0.4)
	quiet()
	recording = true
	await wait(0.5)
	await walk_to(Vector2(600, 600), 3.4)
	await walk_to(Vector2(420, 640), 3.4)
	await caress(7.0)
	await tap_object("stove", 0.45)
	await wait(1.2)
	var dish := first_dish()
	print("FILME: prato ", dish)
	if dish != "":
		await tap_node("Dish_" + dish)
		await wait(0.7)
		await tap_node("QueueButton")
		await wait(0.9)
	await tap_node("CloseButton")
	await wait(0.4)
	quiet()
	await walk_to(Vector2(560, 520), 3.0)
	await wait(1.5)


## A Laís anda até o ponto pelo caminho do jogo e para um instante.
func lais_to(point: Vector2, seconds: float) -> void:
	await lais().call("_go_to", room().call("nearest_floor_point", point))
	await wait(seconds)


func _lais_scene() -> void:
	grant(["dog_bed", "stove", "fridge"])
	state.growth.phase = "puppy"
	state.call("_changed")
	await wait(0.4)
	quiet()
	lais().set("_caressing", true)  # o passeio sozinho dela espera
	lais().call("_go_to", lais().position)
	lais().position = room().call("nearest_floor_point", Vector2(560, 470))
	var near := float(room().get("_zoom")) * 1.5
	recording = true
	await wait(0.6)
	await lais_to(Vector2(590, 610), 0.6)
	await lais_to(Vector2(380, 660), 0.5)
	await lais_to(Vector2(340, 500), 0.8)
	await lais_to(Vector2(560, 480), 0.0)
	await lais_to(Vector2(470, 690), 0.9)
	camera(Vector2(470, 545), near, 1.0)
	await lais_to(Vector2(480, 500), 0.8)
	await lais_to(Vector2(560, 590), 0.0)
	await lais_to(Vector2(400, 620), 0.6)
	lais().call("_start_gesture", "wave", 1.2)
	await wait(1.6)
	dog().call("react_at", &"happy", room().call("nearest_floor_point", Vector2(500, 600)))
	await wait(4.0)
	lais().set("_caressing", false)
	lais().set("_caress_rest", 0.0)
	await caress(6.0)


## Parede de lembranças cheia: três fotos, a moldura e as lembranças entregues.
func memories() -> void:
	var db := root.get_node("Database")
	for id: String in ["h_arrival", "f_bath", "h_growth_puppy", "h_first_trick"]:
		state.dev_take_photo(id, 2)
	for i in 45:
		var id := str(db.album.photos[i].id)
		if not state.album.has_photo(id):
			state.album.photos[id] = {"at": 0.0, "seen": true, "rarity": 1}
	var given := {}
	for entry: Dictionary in db.house.shelf:
		given[str(entry.id)] = 1
	state.growth.delivered = {"teething": given}
	for id: String in ["h_arrival", "f_bath", "h_growth_puppy"]:
		state.hang_photo(id)
	state.set_main_photo("h_first_trick")
	state.call("_changed")


func _full_scene() -> void:
	state.dev_unlock_everything()
	state.growth.phase = "adult"
	await wait(0.2)
	memories()
	var db := root.get_node("Database")
	var queued := {}
	for id: String in db.recipes:
		var station := str(db.recipes[id].get("station", ""))
		if station in ["stove", "blender"] and not queued.has(station) and not bool(db.recipes[id].get("hidden", false)):
			queued[station] = true
			state.station(station).enqueue(id, 600.0, state.now())
	state.call("_changed")
	await wait(1.6)
	quiet()
	recording = true
	await walk_to(Vector2(590, 590), 3.6)
	await camera(Vector2(790, 450), float(room().get("_zoom")), 1.1)
	await wait(2.2)
	await camera(Vector2(235, 450), float(room().get("_zoom")), 1.6)
	await wait(1.8)
	await camera(Vector2(500, 430), 0.45, 1.2)
	dog().call("react_at", &"happy", Vector2(450, 610))
	await wait(4.2)
	room().call("recenter")
	state.dog.needs["energy"] = 10.0
	state.dog.commit(state.now())
	state.dog.needs["energy"] = 10.0
	state.set_sleeping(true)
	await wait(6.5)
