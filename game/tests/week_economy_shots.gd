extends SceneTree
## Capturas da economia da primeira semana: carroça com pedidos de pratos e Mochila com Silo/Expandir. NÃO é teste.
## Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/week_economy_shots.gd -- --out=economia_semana
## PNGs em build/screenshots/<out>/. Imprime FAIL se um alvo tem menos de 44 px, o texto é cortado ou algo sai da tela.

var state: Node
var main: Node
var folder := "res://../build/screenshots/economia_semana/"
var failures := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(240).timeout.connect(func() -> void: quit(1))


func _fail(message: String) -> void:
	failures += 1
	print("  FAIL: ", message)


func _pause(seconds: float = 0.5) -> void:
	await create_timer(seconds).timeout


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func _save(shot_name: String) -> void:
	await _pause(0.8)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])


## Semente do Tiro em que os pedidos de hoje trazem o modelo.
func _show_orders(wanted: Array) -> void:
	for seed_value in range(1, 600):
		state.get("growth").taste_seed = seed_value
		var ids: Array = state.call("cart_order_ids")
		var ok := true
		for id: String in wanted:
			if id not in ids:
				ok = false
		if ok:
			return


func _dish_for(line: Dictionary, stars: int) -> String:
	var rules: Object = load("res://scripts/state/dish_rules.gd")
	for combo: Dictionary in rules.call("combinations", 11):
		var item: String = rules.call("make_id", str(combo.type), combo.ingredients, stars)
		if int(state.call("cart_line_stars", line, item)) > 0:
			return item
	return ""


func _audit(shot_name: String) -> void:
	var screen := root.get_visible_rect().size
	var sheet := main.get_node("Sheet") as Control
	var panel := sheet.get_node("%Panel") as Control
	for node: Node in panel.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.size.x <= 0.0 or control.size.y <= 0.0:
			continue
		var rect := control.get_global_rect()
		var exempt := String(control.name).begins_with("Frame") or String(control.name).begins_with("Wood") or control is NinePatchRect
		if not exempt and (rect.end.x > screen.x + 0.5 or rect.position.x < -0.5):
			_fail("%s: %s sai dos lados (%s)" % [shot_name, control.name, rect])
		if control is BaseButton and String(control.name) in ["DeliverOrder", "ExpandStorage", "NotebookTab_silo", "NotebookTab_fridge", "CloseButton"] and control.size.y < 43.5:
			_fail("%s: alvo %s pequeno (%s)" % [shot_name, control.name, control.size])
		if control is Label and (control as Label).clip_text and control.get_minimum_size().y > control.size.y + 1.0:
			_fail("%s: texto cortado em %s" % [shot_name, control.name])
	for card: Node in panel.find_children("Order_*", "", true, false):
		var greens := 0
		for button: Node in card.find_children("DeliverOrder", "", true, false):
			greens += 1
		if greens > 1:
			_fail("%s: mais de um verde no pedido %s" % [shot_name, card.name])


func _run() -> void:
	state = root.get_node("GameState")
	var saver := root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_set_phase", "puppy")
	state.call("finish_fishing_tutorial")
	state.call("dev_content_day", 8)
	state.set("coins", 400)
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await _pause(0.8)
	_hide_modals()
	# Pedidos: comum de 3 estrelas pronto, comum com 2 estrelas pronto, especial por fazer.
	_show_orders(["cart_papinha_pumpkin", "cart_soup_egg", "cart_special_soups"])
	var catalog: Dictionary = root.get_node("Database").get("progression").cart_catalog
	var ids: Array = state.call("cart_order_ids")
	var stars := [3, 2, 0]
	for index in ids.size():
		if int(stars[index]) == 0:
			var first: Dictionary = catalog[ids[index]].dishes[0]
			state.get("inventory").add(_dish_for(first, 1), 1)  # o especial pede dois: só um à mão
			continue
		for line: Dictionary in catalog[ids[index]].dishes:
			state.get("inventory").add(_dish_for(line, int(stars[index])), int(line.count))
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await _pause(1.0)
	_hide_modals()
	load("res://scripts/ui/places.gd").call("open", "farm", "week_cart")
	await _pause(0.8)
	await _save("carroca_topo")
	_audit("carroca_topo")
	var board := main.find_child("CartBoard", true, false)
	if board == null:
		_fail("a folha da carroça não abriu")
	else:
		var scroll := board.get_parent()
		while scroll != null and not scroll is ScrollContainer:
			scroll = scroll.get_parent()
		if scroll is ScrollContainer:
			var area := scroll as ScrollContainer
			area.scroll_vertical = int(area.get_v_scroll_bar().max_value)
			await _pause(0.4)
			await _save("carroca_fim")
	Events_close()
	await _pause(0.4)
	# Mochila: Silo comprado e botão Expandir.
	state.get("progress").owned["silo"] = true
	state.get("progress").owned["fridge"] = true
	state.get("inventory").add("carrot", 20)
	state.call("_changed")
	main.call("show_screen", &"bag")
	await _pause(0.8)
	_hide_modals()
	var silo_card := main.find_child("NotebookTab_silo", true, false) as Control
	if silo_card == null:
		_fail("a Mochila não mostra o filtro do Silo")
	else:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		for pressed: bool in [true, false]:
			click.pressed = pressed
			click.position = silo_card.get_global_rect().get_center()
			click.global_position = click.position
			root.push_input(click, true)
		await _pause(0.6)
		var expand := main.find_child("ExpandStorage", true, false) as Control
		if expand == null:
			_fail("a Mochila não mostra Expandir para o Silo")
		elif expand.size.y < 43.5:
			_fail("Expandir menor que 44 px: %s" % expand.size)
		await _save("mochila_silo")
	print("ECONOMIA SEMANA CAPTURAS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func Events_close() -> void:
	root.get_node("Events").sheet_close_requested.emit()
