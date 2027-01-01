extends SceneTree
## Joga a primeira caixa do Feirante na tela de verdade, só obedecendo ao tutorial (toca e puxa onde ele aponta).
## Falha se o guia ficar mudo sem a caixa fechar. Serve de teste (--headless) e de filme (--write-movie / --fixed-fps).
## godot --path game --resolution 360x780 -s res://tests/box_tutorial_film.gd -- [--out=<pasta>] [--dishes=3] [--film] (filme: com --write-movie, no ritmo de gente e com a bolinha do dedo)

var state: Node
var db: Node
var main: Control
var guide: Node
var out := ""
var dishes := 3
var heard: Array[String] = []
var shots := 0
var film := false
var dot: Panel


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg.begins_with("--dishes="): dishes = int(arg.trim_prefix("--dishes="))
		if arg == "--film": film = true
	_run.call_deferred()


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func board() -> Control:
	return main.find_child("BoxBoard", true, false) as Control


func finger(at: Vector2, down: bool) -> void:
	if not film: return
	if dot == null:
		dot = Panel.new()
		var skin := StyleBoxFlat.new()
		skin.bg_color = Color(1, 1, 1, 0.55)
		skin.border_color = Color(0.3, 0.16, 0.05, 0.6)
		skin.set_border_width_all(2)
		skin.set_corner_radius_all(18)
		dot.add_theme_stylebox_override("panel", skin)
		dot.size = Vector2(36, 36)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var layer := CanvasLayer.new()
		layer.layer = 100
		layer.add_child(dot)
		root.add_child(layer)
	dot.position = at - Vector2(18, 18)
	dot.visible = down


func mouse(at: Vector2, pressed: bool) -> void:
	finger(at, pressed)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func tap(at: Vector2) -> void:
	mouse(at, true)
	await wait(0.16 if film else 0.06)
	mouse(at, false)


func drag(from: Vector2, to: Vector2) -> void:
	mouse(from, true)
	for i in 24:
		await process_frame
		var event := InputEventMouseMotion.new()
		event.position = from.lerp(to, smoothstep(0.0, 1.0, (i + 1) / 24.0))
		event.global_position = event.position
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(event, true)
		finger(event.position, true)
	mouse(to, false)


func shot(id: String) -> void:
	if out == "" or DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame
	shots += 1
	var path := ProjectSettings.globalize_path("res://../build/screenshots/%s/%02d_%s.png" % [out, shots, id])
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	root.get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false


func _claim_before(quest: String) -> void:
	var quests: Dictionary = db.quests
	var aim: Dictionary = quests[quest]
	for id: String in quests:
		if quests[id].get("kind") == "main" and int(quests[id].chapter) * 1000 + int(quests[id].order) < int(aim.chapter) * 1000 + int(aim.order):
			state.progress.claimed_quests[id] = true


## Pratos que fecham a caixa da vez, prontos na geladeira.
func _cook(many: int) -> void:
	var rules: GDScript = load("res://scripts/state/box_rules.gd")
	var order: Dictionary = state.call("_box_order")
	var inside: Dictionary = state.call("box_view").inside
	var made := 0
	for dish: Dictionary in rules.call("plan", order, {}, {}, state.week.box.get("seen", {}), int(state.week.box.order.day)):
		if made >= many: break
		if inside.has(dish.t): continue
		var item: String = load("res://scripts/state/dish_rules.gd").call("make_id", dish.t, dish.it, 1)
		if state.inventory.count(item) > 0: continue
		db.call("ensure_dish", item)
		state.inventory.add(item, 1)
		made += 1
	root.get_node("Events").state_changed.emit()


func _run() -> void:
	state = root.get_node("GameState")
	db = root.get_node("Database")
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	load("res://scripts/ui/home_pace.gd").set("enabled", false)
	root.size = Vector2i(360, 780)
	state.call("reset")
	state.progress.seen["intro"] = true
	state.call("dev_set_phase", "puppy")
	_claim_before("week_cart_order")
	for lesson: Dictionary in db.week_tutorials:
		if not lesson.get("box", false):
			state.week.tutorial[lesson.id] = {"done": true}
	state.week.tutorial["arrival"] = {"done": true}
	state.coins = 60
	for item: String in ["carrot", "potato", "pumpkin"]:
		state.inventory.add(item, 5)
	# A conversa de apresentação é do passo anterior (cart_meet).
	state.progress.stats["talk:merchant"] = 1
	state.progress.seen["npc_intro:merchant"] = true
	state.call("_mark_all_seen")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	if out != "": RenderingServer.render_loop_enabled = false
	await wait(0.6)
	for modal: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(modal) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	guide = main.find_child("WeekTutorial", true, false)
	guide.set("_resume_pending", false)
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await wait(1.6)
	load("res://scripts/ui/places.gd").call("open", "farm", "week_cart")
	_cook(dishes)
	await wait(0.3)
	if board() == null:
		return _end("a caixa não abriu")
	var closed_at := -1.0
	var clock := 0.0
	var quiet := 0.0
	var last := ""
	while clock < 90.0:
		await wait(0.2)
		clock += 0.2
		var id := str(guide.get("active")) if guide.visible else ""
		var step := int(guide.get("step"))
		var key := "%s/%d" % [id, step]
		var now: Dictionary = board().call("guide_state")
		if int(state.progress.stat("box_closed")) > 0 and closed_at < 0.0:
			closed_at = clock
		if closed_at > 0.0 and str(now.phase) == "fill" and clock - closed_at > 12.0:
			break
		if id == "":
			quiet += 0.2
			if str(now.phase) == "result" and quiet > 1.6:
				await shot("resultado")
				await tap(board().call("tutorial_rect", "@box_next").get_center())
				quiet = 0.0
			elif str(now.phase) == "fill" and closed_at > 0.0 and quiet > 4.0:
				break
			elif quiet > 6.0 and closed_at < 0.0:
				return _end("guia mudo com a caixa em %s" % now)
			continue
		quiet = 0.0
		if key == last:
			continue
		last = key
		var lesson: Dictionary = {}
		for one: Dictionary in db.week_tutorials:
			if one.id == id: lesson = one
		var stage: Dictionary = lesson.steps[step]
		heard.append("%5.1f  %s/%d  %s  %s" % [clock, id, step, stage.target, stage.say])
		await wait(1.9 if film else 1.1)
		clock += 1.9 if film else 1.1
		var said := str(board().get("_said"))
		if said != str(stage.say) and key == "%s/%d" % [guide.get("active"), guide.get("step")]:
			heard.append("       !! no balão: " + said)
		await shot("%s_%d" % [id, step])
		if "%s/%d" % [guide.get("active"), guide.get("step")] != key:
			continue
		var spot: Rect2 = board().call("tutorial_rect", str(stage.target))
		if stage.get("advance", "") == "tap":
			await wait(0.3 if film else 0.8)
			await tap(Vector2(180, 120))
		elif stage.get("gesture", "") == "box":
			await drag(spot.get_center(), (board().call("tutorial_rect", "@box_slots") as Rect2).get_center())
			last = ""
		elif stage.target == "@box_invent":
			_cook(1)  # até a cozinha responder "inv_box": o prato aparece pronto
			last = ""
		else:
			await tap(spot.get_center())
	_end("" if int(state.progress.stat("box_closed")) > 0 else "a caixa não fechou")


func _end(problem: String) -> void:
	print("\n".join(heard))
	print("FIM: caixas %d, estrelas %s %s" % [int(state.progress.stat("box_closed")), state.call("box_stars"), problem])
	if problem != "": push_error("BOX FILM: " + problem)
	quit(0 if problem == "" else 1)
