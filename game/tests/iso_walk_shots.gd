extends SceneTree
## Capturas dos bonecos dentro da Casa (NÃO é teste). Rodar sem --headless:
##   godot --path game --resolution 360x780 -s res://tests/iso_walk_shots.gd [-- --out=iso_casa]
## Saída: build/screenshots/<out>/ com folhas de contato recortadas da tela real (sala a 2×):
## walk_puppy/walk_adult (linhas: se, sw, ne, nw; 8 quadros de um ciclo), poses_puppy/poses_adult (sentado, de costas,
## deitado, farejando, chapéu+balão, caminha, sofá), lais (andando, acenando, carinho) e tela inteira.

const STEP := 1.0 / 60.0
var CROP := Vector2i(220, 220)

var state: Node
var main: Node
var view: Control
var dog: Node2D
var lais: Node2D
var out := "iso_casa"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(90, true, false, true).timeout.connect(func() -> void: quit(1))


func _folder() -> String:
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/%s/" % out)
	DirAccess.make_dir_recursive_absolute(folder)
	return folder


func _quiet() -> void:
	main.set("_chapter_done", 0)
	main.set("_announce_pending", false)
	main.set("_modal_queue", [] as Array[Callable])
	main.set("_photo_queue", [] as Array[String])
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	state.call("_mark_all_seen")
	root.get_node("Events").sheet_close_requested.emit()


## O mesmo personagem sem o "cérebro": fica onde a captura mandar.
func _quiet_actor(path: String) -> Node2D:
	var script := GDScript.new()
	script.source_code = "extends \"%s\"\n\nfunc _brain() -> void:\n\tpass\n" % path
	script.reload()
	return script.new()


func _replace() -> void:
	var world: Node2D = view.get("_world")
	var old: Node2D = view.get("_dog")
	var quiet := _quiet_actor("res://scenes/entities/dog_world/dog_world.gd")
	quiet.set("room", view)
	quiet.scale = old.scale
	quiet.set("sleep_point", old.get("sleep_point"))
	quiet.position = old.position
	old.free()
	world.add_child(quiet)
	view.set("_dog", quiet)
	dog = quiet
	quiet.get("_figure").set("auto_advance", false)
	var npcs: Array = view.get("_npcs")
	var before: Node2D = view.call("npc_node", "lais")
	var npc := _quiet_actor("res://scenes/entities/npc_world/npc_world.gd")
	npc.set("npc_id", "lais")
	npc.set("room", view)
	npc.scale = before.scale
	npc.position = before.position
	npc.set("home", before.get("home"))
	npcs[npcs.find(before)] = npc
	before.free()
	world.add_child(npc)
	lais = npc


var lift := 45.0  # quanto a janela sobe acima dos pés (a Laís é mais alta)


func _crop(at: Vector2) -> Image:
	view.call("_set_camera", at + Vector2(0, -lift), 2.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var center := Vector2i(view.call("world_to_screen", at + Vector2(0, -lift)))
	var cell := Image.create(CROP.x, CROP.y, false, image.get_format())
	cell.blit_rect(image, Rect2i(center - CROP / 2, CROP), Vector2i.ZERO)
	return cell


func _sheet(id: String, rows: Array) -> void:
	var columns := 0
	for row: Array in rows:
		columns = maxi(columns, row.size())
	var first: Image = rows[0][0]
	var sheet := Image.create(columns * (CROP.x + 4), rows.size() * (CROP.y + 4), false, first.get_format())
	sheet.fill(Color.BLACK)
	for y in rows.size():
		for x in (rows[y] as Array).size():
			sheet.blit_rect(rows[y][x], Rect2i(Vector2i.ZERO, CROP), Vector2i(x * (CROP.x + 4), y * (CROP.y + 4)))
	sheet.save_png(_folder() + id + ".png")


func _frames(actor: Node2D, frames: int) -> void:
	var figure: Node2D = actor.get("_figure")
	for i in frames:
		actor.call("_process", STEP)
		figure.call("advance", STEP)


## 8 quadros de um ciclo do passo, andando na direção `way` e passando pelo meio da sala.
func _walk_row(actor: Node2D, way: Vector2) -> Array:
	var figure: Node2D = actor.get("_figure")
	var mover: WalkMover = actor.get("mover")
	var squash: float = view.call("floor_squash")
	var step := Vector2(way.x, way.y * squash).normalized()
	var from := Vector2(500, 590) - step * 90.0
	mover.halt()
	actor.position = from
	mover.position = from
	mover.start(PackedVector2Array([from, from + step * 400.0]), 55.0, squash)
	_frames(actor, 75)
	var stride: float = figure.call("stride") * actor.scale.x
	var cells: Array = []
	var every := maxi(1, roundi(stride / 55.0 / 8.0 / STEP))
	for i in 8:
		_frames(actor, every)
		cells.append(await _crop(actor.position))
	mover.halt()
	return cells


func _hold(actor: Node2D, action: String, at: Vector2, facing: String = "se") -> Image:
	var mover: WalkMover = actor.get("mover")
	mover.halt()
	mover.face(facing)
	actor.position = at
	actor.set("_facing", mover.cardinal_facing)
	actor.call("_play", action, mover.cardinal_facing)
	for i in 80:
		actor.get("_figure").call("advance", STEP)
		actor.call("_process", STEP)
	return await _crop(at)


func _points(id: String) -> Vector2:
	var point: Array = (view.get("_room") as Dictionary).points[id]
	return Vector2(point[0], point[1])


func _run() -> void:
	seed(5)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen.intro = true
	state.call("dev_unlock_everything")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	_quiet()
	main.call("_on_world_requested", "house", "")
	main.call("show_screen", &"map")
	await create_timer(0.8).timeout
	_quiet()
	view = main.find_child("World_house", true, false) as Control
	_replace()
	await create_timer(0.3).timeout

	var free_spot := Vector2(500, 590)
	for phase: String in ["puppy", "adult"]:
		state.call("dev_set_phase", phase)
		await create_timer(0.5).timeout
		_quiet()
		lais.position = Vector2(170, 620)
		var rows: Array = []
		for way: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			rows.append(await _walk_row(dog, way))
		_sheet("walk_" + phase, rows)
		var poses: Array = []
		for entry: Array in [["idle", "se"], ["sit", "se"], ["sit", "ne"], ["lie", "se"], ["sniff", "sw"]]:
			poses.append(await _hold(dog, entry[0], free_spot, entry[1]))
		var more: Array = []
		var album: RefCounted = state.get("album")
		album.set("party_from", float(state.call("now")) - 10.0)
		album.set("party_until", float(state.call("now")) + 3600.0)
		for side: String in ["se", "sw"]:
			for action: String in ["idle", "sit", "lie"]:
				await _hold(dog, action, free_spot, side)
				(dog.get("_party_hat") as CanvasItem).visible = true
				for i in 40:
					dog.call("_follow_crown", STEP)
				dog.call("_seat_hat")
				var balloon: Node2D = dog.get("_balloon")
				balloon.visible = true
				load("res://scripts/ui/ui_kit.gd").call("fit_sprite", dog.get("_balloon_icon"), load("res://assets/sprites/ui/icons/need_happiness.png"), 19.2)
				more.append(await _crop(free_spot))
				balloon.visible = false
		album.set("party_from", 0.0)
		(dog.get("_party_hat") as CanvasItem).visible = false
		var beds: Array = []
		for spot: Array in [["bed_sleep", 1], ["sleep", 1]]:
			dog.call("_set_on_sofa", true)
			state.get("dog").sleeping = true
			beds.append(await _hold(dog, "sleep", _points(spot[0])))
			state.get("dog").sleeping = false
			dog.call("_set_on_sofa", false)
		# latido, cavada e o pulinho (corpo no ar, sombra no chão), no auge de cada um
		var moves: Array = []
		var figure: Node2D = dog.get("_figure")
		for entry: Array in [["idle", "bark", 0.17], ["sniff", "dig", 0.3]]:
			await _hold(dog, entry[0], free_spot)
			moves.append(await _crop(free_spot))
			figure.call("react", entry[1])
			_frames(dog, int(entry[2] / STEP))
			moves.append(await _crop(free_spot))
		await _hold(dog, "idle", free_spot)
		figure.call("set_lift", 16.0)
		figure.call("advance", 0.0)
		moves.append(await _crop(free_spot))
		figure.call("set_lift", 0.0)
		_sheet("poses_" + phase, [poses, more, beds, moves])

	var laura: Array = []
	lift = 62.0
	CROP = Vector2i(220, 280)
	for way: Vector2 in [Vector2(1, 1), Vector2(-1, -1)]:
		dog.position = Vector2(800, 560)
		laura.append(await _walk_row(lais, way))
	var gestures: Array = []
	gestures.append(await _hold(lais, "idle", free_spot))
	lais.call("_start_gesture", "wave", 5.0)
	_frames(lais, 40)
	gestures.append(await _crop(free_spot))
	lais.set("_gesture", "")
	dog.position = free_spot + Vector2(50, 6)
	lais.position = free_spot
	await _hold(dog, "sit", dog.position, "sw")
	lais.call("_start_gesture", "crouch", 5.0)
	lais.call("face_point", dog.position)
	_frames(lais, 40)
	gestures.append(await _crop(free_spot + Vector2(25, 0)))
	laura.append(gestures)
	_sheet("lais", laura)
	lift = 45.0
	CROP = Vector2i(220, 220)

	dog.position = Vector2(520, 640)
	lais.set("_gesture", "")
	await _hold(dog, "idle", Vector2(520, 640))
	await _hold(lais, "idle", Vector2(420, 540))
	view.call("recenter")
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder() + "tela.png")
	quit()
