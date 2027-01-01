extends SceneTree
## Fotos e filme da caixa do Feirante, no jogo de verdade e com toque de verdade. Não é teste.
## godot --path game --resolution 360x780 -s res://tests/box_shots.gd -- --out=<pasta> [--only=abre,encaixa,...] [--level=3]

var state: Node
var db: Node
var main: Control
var out := "box"
var only: PackedStringArray = []
var level := 1


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=").split(",")
		if arg.begins_with("--level="): level = int(arg.trim_prefix("--level="))
	_run()


func wants(part: String) -> bool:
	return only.is_empty() or part in only


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func node(id: String) -> Control:
	return main.find_child(id, true, false) as Control


func board() -> Control:
	return node("BoxBoard")


func press(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)


func tap(at: Vector2) -> void:
	press(at, true)
	await wait(0.06)
	press(at, false)
	await wait(0.05)


func tap_rect(id: String) -> void:
	var area: Rect2 = board().call("tutorial_rect", id)
	if area.size == Vector2.ZERO:
		print("SEM ALVO ", id, " fase ", board().call("guide_state"))
		return
	await tap(area.get_center())


func shot(id: String) -> void:
	RenderingServer.render_loop_enabled = true  # só desenha o que vira foto (precisa de --fixed-fps)
	for i in 4: await process_frame
	var path := "res://../build/screenshots/%s/%s.png" % [out, id]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	RenderingServer.render_loop_enabled = false


## Três pratos que fecham a caixa da vez, prontos na geladeira (um por lugar).
func cook_all(stars: int = 1) -> Array[String]:
	var made: Array[String] = []
	var order: Dictionary = state.call("_box_order")
	var rules: GDScript = load("res://scripts/state/box_rules.gd")
	var plan: Variant = rules.call("plan", order, {}, {}, state.week.box.get("seen", {}), int(state.week.box.order.day))
	for dish: Dictionary in plan:
		var item: String = load("res://scripts/state/dish_rules.gd").call("make_id", dish.t, dish.it, stars)
		db.call("ensure_dish", item)
		state.inventory.add(item, 1)
		made.append(item)
	root.get_node("Events").state_changed.emit()
	return made


func _run() -> void:
	await process_frame
	state = root.get_node("GameState")
	db = root.get_node("Database")
	var saver := root.get_node("SaveManager")
	var events := root.get_node("Events")
	for c: Dictionary in events.state_changed.get_connections():
		if (c.callable as Callable).get_method() == &"_schedule_save":
			events.state_changed.disconnect(c.callable)
	state.call("reset")
	state.progress.seen["intro"] = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	RenderingServer.render_loop_enabled = false
	await wait(0.6)
	state.call("dev_set_phase", "puppy")
	state.call("dev_jump_to_chapter", 4)
	state.coins = 140
	if level > 1:
		state.call("_dev_box", "box_level", level)
	main.call("_mark_all_seen") if main.has_method("_mark_all_seen") else null
	for item: String in ["carrot", "potato", "pumpkin", "oat", "egg"]:
		state.inventory.add(item, 6)
	for modal: String in ["_celebration", "_welcome", "_walk_result"]:
		var modal_node: Variant = main.get(modal)
		if modal_node is CanvasItem or modal_node is CanvasLayer: modal_node.visible = false
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await wait(1.4)
	load("res://scripts/ui/places.gd").call("open", "farm", "week_cart")
	await wait(0.15)
	if board() == null:
		print("FAIL sem caixa: ", main.get_children().map(func(n: Node) -> String: return n.name))
		quit(1)
		return
	await wait(1.6)
	print("fase ", board().call("guide_state"))
	if wants("abre"): await shot("1_abre")
	var dishes := cook_all()
	await wait(0.7)
	if wants("pronto"): await shot("2_pratos_prontos")
	for i in 3:
		await tap_rect("@box_ready")
		await wait(0.2)
		if i == 0 and wants("voa"): await shot("3_voa")
		await wait(0.9)
		print("pôs ", i, " ", board().call("guide_state"), " dentro ", (state.call("box_view").inside as Dictionary).keys())
		if i == 0 and wants("um"): await shot("4_um_dentro")
	await wait(0.6)
	if wants("cheia"): await shot("5_cheia")
	await tap_rect("@box_close")
	for i in 6:
		await wait(0.45)
		if wants("fecha"): await shot("6_fecha_%d" % i)
	for i in 30:
		await wait(0.2)
		if str(board().call("guide_state").phase) in ["gift", "result"]: break
	await wait(0.5)
	print("fase ", board().call("guide_state"))
	if str(board().call("guide_state").phase) == "gift":
		if wants("presente"): await shot("7_presente")
		await tap_rect("@box_gift")
		await wait(1.0)
		if wants("presente"): await shot("8_presente_aberto")
		await wait(1.6)
	if wants("fim"): await shot("9_resultado")
	await tap_rect("@box_next")
	await wait(1.8)
	print("fase ", board().call("guide_state"), " estrelas ", state.call("box_stars"))
	if wants("outra"): await shot("10_outra_caixa")
	quit(0)
