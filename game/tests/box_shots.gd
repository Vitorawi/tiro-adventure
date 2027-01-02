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
	state.call("dev_grant_upgrade", "stove")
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
	if "nivel" in only:  # o marcador do alto e o balãozinho dele
		for k in [1, 3, 9, 10]:
			state.call("_dev_box", "box_level", k) if k > 1 else null
			board().set("_level_now", state.call("box_view"))
			board().call("_build_level")
			await tap(node("LevelChip").get_global_rect().get_center())
			await wait(0.5)
			print("aberto ", node("LevelCard").visible, " ", node("LevelCard").get_global_rect())
			await shot("n_nivel_%d" % k)
			await tap(Vector2(345, 335))
			await wait(0.5)
			print("fechou ", not node("LevelCard").visible)
	if "comprar" in only:
		await tap(node("NotebookTab_buy").get_global_rect().get_center())
		await wait(1.2)
		await shot("c1_comprar")
		print("fase ", board().call("guide_state") if board() != null else "sem caixa")
		var first := node("BuyGrid").find_child("Buy_*", true, false) as Control
		await tap(first.get_global_rect().get_center())
		await wait(1.0)
		await shot("c2_escolhido")
		await tap(node("NotebookTab_box").get_global_rect().get_center())
		await wait(1.2)
		await shot("c3_volta")
		quit()
		return
	if "cozinha" in only:
		await _kitchen()
		quit()
		return
	if "casa" in only:  # a cozinha aberta pela Casa: o bilhete da caixa no varal, e o toque num prato dele
		load("res://scripts/ui/market_stall.gd").call("close_current", true)
		await wait(0.5)
		var places: GDScript = load("res://scripts/ui/places.gd")
		places.call("go", {"world": "house", "place": "recipe:puppy_mash"})
		await wait(3.5)
		await shot("h1_cozinhar")
		var panel := kitchen()
		var note: Rect2 = panel.get("_rail").call("box_rect")
		print("bilhete ", note)
		await tap(Vector2(note.end.x - 34, note.position.y + 34))
		await wait(1.2)
		print("objetivo ", panel.get("goal"))
		await shot("h2_tocou")
		await tap(note.get_center() + Vector2(0, 20))
		await wait(1.0)
		print("objetivo ", panel.get("goal"), " from_box ", panel.get("from_box"))
		quit()
		return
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


func kitchen() -> Control:
	return main.find_child("CookPanel", true, false) as Control if main.find_child("CookPanel", true, false) != null else load("res://scripts/ui/cook_panel.gd").call("current")


## O prato de que o bilhete fala.
func _type(panel: Control) -> String:
	return str(panel.get("goal")).trim_prefix("box:")


## Nenhum bilhete à vista pode estar cortado na beirada da tela.
func _whole(rail: Control) -> void:
	for ticket: Control in rail.call("_shown_ids"):
		var area := ticket.get_global_rect()
		if area.position.x < 0.0 or area.end.x > root.get_visible_rect().size.x:
			print("FAIL bilhete cortado: ", ticket.name, " ", area)


## Da caixa ao Inventar de sempre e de volta: o bilhete largo no alto, cozinhar, os três prontos, levar.
func _kitchen() -> void:
	await tap_rect("@box_invent")
	await wait(1.6)
	var panel := kitchen()
	print("cozinha ", panel != null, " objetivo ", panel.get("goal"), " bilhetes ", (panel.get("orders") as Array).map(func(o: Dictionary) -> String: return o.id))
	await shot("k1_panela_vazia")
	var rail: Control = panel.get("_rail")
	for turned: Array in [["NextOrders", "k1b_outros_pedidos"], ["PrevOrders", ""]]:  # a setinha mostra os outros bilhetes
		var arrow := rail.find_child(turned[0], true, false) as Control
		if arrow == null or not arrow.visible: continue
		await tap(arrow.get_global_rect().get_center())
		await wait(0.5)
		_whole(rail)
		if turned[1] != "": await shot(turned[1])
	var left: Dictionary = state.call("box_left", _type(panel))
	for id: String in panel.call("_pantry"):  # um que não cabe
		if not left.has(id) and int(panel.call("left_of", id)) > 0:
			panel.call("put", id)
			break
	await wait(1.0)
	await shot("k2_nao_cabe")
	panel.call("take_out", panel.get("_pot").bites[0])
	await wait(0.6)
	for round_index in 3:
		var type := _type(panel)
		if type == "": break
		if (panel.call("tutorial_rect", "inv_order") as Rect2).size == Vector2.ZERO: print("SEM inv_order")
		var order: Dictionary = state.call("_box_order")
		var inside := {}
		var made: Dictionary = state.call("box_made")
		for other: String in made: inside[other] = made[other].it
		var plan: Array = load("res://scripts/state/box_rules.gd").call("plan", order, inside, {}, state.week.box.get("seen", {}), int(order.day))
		var dish: Dictionary = plan.filter(func(d: Dictionary) -> bool: return d.t == type)[0]
		for i in dish.it.size():
			panel.call("put", dish.it[i])
			await wait(0.8)
			if round_index == 0 and i == 0: await shot("k3_um")
		await wait(0.5)
		if round_index == 0: await shot("k4_cabe")
		var button: Control = panel.get("_card").main_button
		await tap(button.get_global_rect().get_center())
		await wait(1.3)
		if round_index == 0: await shot("k5_novo")
		await wait(3.6)
		print("prato ", dish, " depois: objetivo ", panel.get("goal"), " feito ", (state.call("box_made") as Dictionary).keys())
		if round_index == 0: await shot("k6_proximo")
		for entry: Dictionary in state.call("station", "stove").queue: entry.ready_at = 0.0
		await wait(1.0)
		if round_index == 0: await shot("k6b_pronto_no_fogo")
		print("inv_take ", panel.call("tutorial_rect", "inv_take"))
		panel.call("_collect")
		await wait(1.4)
	await wait(0.6)
	await shot("k7_tres_prontos")
	var back: Rect2 = panel.call("tutorial_rect", "inv_back")
	print("inv_back ", back)
	await tap(back.get_center())
	await wait(1.6)
	print("voltou ", board() != null and board().is_visible_in_tree(), " ", board().call("guide_state"), " prateleira ", (state.call("box_shelf") as Array).map(func(d: Dictionary) -> Array: return [d.item, d.barred]))
	await shot("k9_de_volta")
