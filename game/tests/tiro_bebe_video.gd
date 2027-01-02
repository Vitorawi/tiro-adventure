extends SceneTree
## Filme do Tiro bebê quadro a quadro (NÃO é teste): o jogo de verdade gravado com o tempo travado em 60 por segundo.
## Rodar sem --headless:
##   godot --path game --resolution 720x1560 --fixed-fps 60 -s res://tests/tiro_bebe_video.gd -- --cena=casa --quadros=<pasta>
## Cenas: casa (anda em todas as direções, vira, abana o rabo, fareja, senta, ganha carinho da Laís e dorme) e
## sitio (anda pelo Sítio, fareja a horta, cava um montinho e senta perto da lagoa).
## Sem --quadros só roda a cena. Os JPG saem numerados, prontos para virar vídeo.

var state: Node
var main: Node
var scene := "casa"
var folder := ""
var recording := false
var count := 0
var world := "house"
var follow := false
var eye := Vector2.ZERO
var eye_zoom := 1.0
var eye_lift := Vector2(0.0, -24.0)


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--cena="):
			scene = arg.trim_prefix("--cena=")
		if arg.begins_with("--quadros="):
			folder = arg.trim_prefix("--quadros=")
			DirAccess.make_dir_recursive_absolute(folder)
	seed(11)
	RenderingServer.frame_post_draw.connect(_grab)
	process_frame.connect(_frame)
	_run.call_deferred()


func _grab() -> void:
	if not recording or folder == "":
		return
	root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [folder, count], 0.92)
	count += 1


## A câmera acompanha o Tiro de perto, sem tranco.
func _frame() -> void:
	if not is_instance_valid(main):
		return
	for id: String in ["TopNotice", "MomentNotice"]:
		var notice := main.find_child(id, true, false) as CanvasItem
		if notice != null:
			notice.modulate.a = 0.0
	if not follow or room() == null or dog() == null:
		return
	# O balão do pedido fica fora do filme: ele taparia o que se quer ver.
	var balloon: Variant = dog().get("_balloon")
	if balloon is CanvasItem:
		(balloon as CanvasItem).modulate.a = 0.0
	eye = eye.lerp(dog().position + eye_lift, 0.06)
	room().call("_set_camera", eye, eye_zoom)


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
	return main.find_child("World_" + world, true, false) as Control


func dog() -> Node2D:
	return room().get("_dog")


func figure() -> Node2D:
	return dog().get("_figure")


func look(zoom_factor: float) -> void:
	eye = dog().position + eye_lift
	eye_zoom = float(room().get("_zoom")) * zoom_factor
	follow = true


## Leva o Tiro a um ponto pela mesma porta das reações do jogo e espera ele chegar e reagir.
func go(kind: StringName, point: Vector2, seconds: float) -> void:
	dog().call("react_at", kind, point)
	await wait(seconds)


func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.reset()
	state.progress.seen["intro"] = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(0.6)
	quiet()
	if scene == "sitio":
		await _farm_scene()
	else:
		await _house_scene()
	recording = false
	print("FILME: %d quadros" % count)
	quit()


func _open(world_id: String) -> void:
	world = world_id
	main.call("_on_world_requested", world_id, "")
	main.call("show_screen", &"map")
	await wait(1.6)
	quiet()


func _house_scene() -> void:
	for id: String in ["dog_bed", "stove", "fridge"]:
		state.dev_grant_upgrade(id)
	state.growth.phase = "puppy"
	state.call("_changed")
	await _open("house")
	var lais: Node2D = room().call("npc_node", "lais")
	if lais != null:
		lais.set("_caressing", true)  # o passeio sozinho dela espera
		lais.call("_go_to", lais.position)
		lais.position = room().call("nearest_floor_point", Vector2(330, 520))
	dog().position = room().call("nearest_floor_point", Vector2(500, 600))
	await wait(0.5)
	look(2.0)
	await go(&"happy", dog().position, 0.8)
	recording = true
	await wait(1.6)
	figure().set("_wag_in", 0.3)
	await wait(3.2)
	await go(&"sniff", Vector2(640, 610), 9.5)
	await go(&"dig", Vector2(420, 660), 6.0)
	figure().set("_wag_in", 0.3)
	await wait(2.2)
	await go(&"happy", Vector2(560, 500), 5.2)
	if lais != null:
		lais.set("_caressing", false)
		lais.set("_caress_rest", 0.0)
		for i in 20:
			if lais.call("go_caress"):
				break
			await wait(0.2)
		await wait(7.0)
	state.dog.needs["energy"] = 10.0
	state.dog.commit(state.now())
	state.dog.needs["energy"] = 10.0
	state.set_sleeping(true)
	await wait(7.5)


func _farm_scene() -> void:
	state.dev_unlock_everything()
	state.growth.phase = "puppy"
	state.call("_changed")
	await _open("farm")
	dog().position = room().call("nearest_floor_point", Vector2(1164, 972))
	await wait(0.5)
	look(1.9)
	await go(&"happy", dog().position, 0.8)
	recording = true
	await wait(1.6)
	figure().set("_wag_in", 0.3)
	await wait(3.0)
	await go(&"garden", Vector2(1300, 1010), 7.0)
	await go(&"dig", Vector2(1412, 892), 6.0)
	await go(&"dig", Vector2(1148, 600), 8.5)
	await go(&"bench", Vector2(1108, 1200), 11.0)
	await go(&"happy", Vector2(980, 1040), 5.5)
