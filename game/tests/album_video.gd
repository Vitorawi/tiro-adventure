extends SceneTree
## Filme do Álbum para mostrar no celular (NÃO é teste). SEM --headless:
##   & $env:GODOT_BIN --path game --resolution 540x1170 --disable-vsync --fixed-fps 30 -s res://tests/album_video.gd -- --cena=melhorar --quadros=<pasta>
## Depois: py -X utf8 tools/quadros_video.py <pasta> <saida.mp4> 30
## Cenas: melhorar (a estrela, o trevo e o quadro da Home) e aula (a primeira foto, do começo ao fim). Não grava o save pessoal.

var state: Node
var main: Node
var scene := "melhorar"
var folder := ""
var recording := false
var count := 0
var finger: Node2D
var touch := Vector2.INF
var touch_age := 1.0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--cena="): scene = arg.trim_prefix("--cena=")
		if arg.begins_with("--quadros="): folder = arg.trim_prefix("--quadros=")
	DirAccess.make_dir_recursive_absolute(folder)
	seed(7)
	RenderingServer.frame_post_draw.connect(func() -> void:
		if not recording: return
		root.get_texture().get_image().save_jpg("%s/q_%05d.jpg" % [folder, count], 0.9)
		count += 1)
	_run.call_deferred()


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func send(event: InputEventMouse, at: Vector2) -> void:
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func press(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	touch = at
	touch_age = 0.0
	send(event, at)


func drag(from: Vector2, to: Vector2, seconds: float) -> void:
	var steps := int(seconds * 30.0)
	for i in steps:
		var event := InputEventMouseMotion.new()
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		touch = from.lerp(to, float(i + 1) / steps)
		touch_age = 0.0
		send(event, touch)
		await process_frame


func node(id: String) -> Control:
	return main.find_child(id, true, false) as Control


## Espera o nó aparecer (e, na aula, a Laís pedir por ele) e toca nele.
func tap(id: String, asked := false, before := 0.5) -> void:
	for i in 400:
		var found := node(id)
		if found != null and found.is_visible_in_tree() and (not asked or str((book().get("card") as Object).get("_need")) == id): break
		await process_frame
	await pause(before)
	var target := node(id)
	if target == null:
		print("SEM NÓ: ", id)
		return
	var at := target.get_global_rect().get_center()
	press(at, true)
	await pause(0.1)
	press(at, false)


func book() -> Control:
	return node("AlbumScreen")


func until_panel() -> void:
	for i in 500:
		var card: Object = book().get("card")
		if str(card.get("mode")) == "card" and not card.get("busy") and not card.get("lesson"): return
		await process_frame


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.reset()
	state.progress.seen["intro"] = true
	for id: Variant in root.get_node("Database").quests:
		var entry: Dictionary = root.get_node("Database").quests[id]
		if str(entry.get("kind", "")) == "main" and int(entry.get("chapter", 99)) <= 6: state.progress.claimed_quests[str(id)] = true
	state.growth.phase = "puppy"
	state.call("_mark_all_seen")
	state.coins = 240
	if scene == "melhorar":
		state.finish_album_tutorial()
		state.finish_album_stars()
		state.dev_take_photo("h_growth_puppy", 2)
		state.dev_take_photo("f_bath", 1)
		state.dev_take_photo("h_arrival", 1)
		state.feature_photo("h_growth_puppy")
		state.inventory.add("wood", 4)
		state.inventory.add("stone", 3)
	else:
		for id: String in ["h_arrival", "f_bath"]: state.dev_seal_photo(id)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await pause(1.0)
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]: (main.get(member) as CanvasLayer).hide()
	if is_instance_valid(main.get("_intro")): (main.get("_intro") as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])
	var dev := node("DevButton")
	if dev != null: dev.hide()
	node("PetScreen").set("preview_hour", 12)
	main.call("show_screen", &"pet")
	_build_finger()
	await pause(1.0)
	recording = true
	if scene == "melhorar": await _improve()
	else: await _lesson()
	recording = false
	print("QUADROS ", count)
	quit()


func _improve() -> void:
	await pause(0.8)
	await tap("AlbumButton")
	await pause(0.9)
	if node("AlbumTab_first_days") != null and node("AlbumTab_first_days").is_visible_in_tree(): await tap("AlbumTab_first_days")
	await pause(1.0)
	var spot: Rect2 = book().call("_spot", "h_arrival")
	press(spot.get_center(), true)
	await pause(0.1)
	press(spot.get_center(), false)
	await tap("UpgradeButton", false, 1.5)
	await pause(0.5)
	await until_panel()
	state.album.pity_rare = 10  # no filme a Sorte sobe
	await tap("LuckButton", false, 1.2)
	await pause(0.5)
	await until_panel()
	await tap("HomeButton", false, 0.9)
	await pause(1.4)
	await tap("CloseCard")
	await tap("CloseAlbum", false, 0.9)
	await pause(2.4)


func _lesson() -> void:
	await tap("AlbumButton", false, 0.8)
	await pause(2.2)
	var spot: Rect2 = book().call("_spot", "h_arrival")
	press(spot.get_center(), true)
	await pause(0.1)
	press(spot.get_center(), false)
	await pause(3.4)
	var big := node("Film").get_global_rect() if node("Film") != null else Rect2(root.get_visible_rect().size * 0.15, root.get_visible_rect().size * Vector2(0.7, 0.3))
	var left := big.position + big.size * Vector2(0.1, 0.18)
	press(left, true)
	for row in 5:
		var y := big.position.y + big.size.y * (0.18 + row * 0.17)
		var a := Vector2(big.position.x + big.size.x * (0.1 if row % 2 == 0 else 0.9), y)
		var b := Vector2(big.position.x + big.size.x * (0.9 if row % 2 == 0 else 0.1), y)
		await drag(a, b, 0.34)
	press(touch, false)
	await tap("Star_4", true, 1.4)
	await tap("UpgradeButton", true, 1.8)
	await tap("LuckButton", true, 1.8)
	for i in 600:
		if state.album_tutorial_done(): break
		await process_frame
	await pause(1.6)


func _build_finger() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	finger = Node2D.new()
	layer.add_child(finger)
	finger.draw.connect(func() -> void:
		if touch == Vector2.INF or touch_age > 0.5: return
		var t := touch_age / 0.5
		finger.draw_circle(touch, 16.0, Color(1, 1, 1, 0.75 * (1.0 - t)))
		finger.draw_arc(touch, 16.0 + 20.0 * t, 0.0, TAU, 48, Color(0.35, 0.16, 0.04, 0.7 * (1.0 - t)), 2.5, true))
	process_frame.connect(func() -> void:
		touch_age += root.get_process_delta_time()
		finger.queue_redraw())
