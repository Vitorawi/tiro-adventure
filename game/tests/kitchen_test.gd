extends SceneTree
## A cozinha nova do fogão (`KitchenPanel`) pelo jogo de verdade: varal de pedidos, cartão da receita, fila numerada, Inventar.
## Rodar: tools/test.ps1 -Level etapa -Exact -Tests kitchen_test. Com janela, `-- --shots [--out=pasta]` grava as telas.

var state: Node
var main: Control
var house: Control
var cook: Script
var failures := 0
var shots := false
var folder := "res://../build/screenshots/kitchen/"


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		shots = shots or arg == "--shots"
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	if not shots:
		root.size = Vector2i(360, 780)
	_run.call_deferred()
	create_timer(300).timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, message: String) -> void:
	print("ok: " if ok else "FALHOU: ", message)
	failures += int(not ok)


func panel() -> Control:
	return cook.call("current") as Control


func find(node_name: String) -> Control:
	return panel().find_child(node_name, true, false) as Control if panel() != null else null


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Toque de verdade no meio do nó.
func tap(node: Control, at: Vector2 = Vector2(-1, -1)) -> void:
	var xf := node.get_global_transform_with_canvas()
	await tap_point(xf * (node.size / 2.0 if at.x < 0.0 else at))


func tap_point(point: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.position = point
		event.global_position = point
		root.push_input(event, true)
		await process_frame


func drag(from: Vector2, to: Vector2, steps: int = 12) -> void:
	for i in steps:
		var point := from.lerp(to, i / float(steps - 1))
		var event: InputEvent
		if i == 0 or i == steps - 1:
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = i == 0
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if i == 0 else 0
		else:
			event = InputEventMouseMotion.new()
			event.button_mask = MOUSE_BUTTON_MASK_LEFT
		event.position = point
		event.global_position = point
		root.push_input(event, true)
		await process_frame


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])


func shot(shot_name: String, delay: float = 0.6) -> void:
	await wait(delay)
	_measure(shot_name)
	if not shots:
		return
	for hidden_name: String in ["Toast", "MomentNotice", "GoldNotice"]:
		var extra := main.find_child(hidden_name, true, false) as CanvasItem
		if extra: extra.hide()
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%s_%dx%d.png" % [shot_name, image.get_width(), image.get_height()])


## Dentro da tela, alvos de 44 px, texto de 12 px para cima e nada em cima de nada.
func _measure(label: String) -> void:
	var now := panel()
	if now == null:
		check(false, "[%s] cozinha aberta" % label)
		return
	var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	var bad: Array[String] = []
	for node: Node in now.find_children("*", "Button", true, false):
		var button := node as Button
		if not button.is_visible_in_tree() or button.size.x < 2.0:
			continue
		var xf := button.get_global_transform_with_canvas()
		var rect := Rect2(xf.origin, button.size * xf.get_scale())
		if button.get_parent().name == "Track":
			continue  # cartões das outras páginas
		if not screen.grow(4.0).encloses(rect):
			bad.append("fora: %s" % button.name)
		if minf(rect.size.x, rect.size.y) < 43.5 and not str(button.name).begins_with("PageDot"):
			bad.append("pequeno: %s %.0fx%.0f" % [button.name, rect.size.x, rect.size.y])
	for node: Node in now.find_children("*", "Label", true, false):
		var text := node as Label
		if text.text != "" and text.is_visible_in_tree() and text.get_theme_font_size("font_size") * text.get_global_transform_with_canvas().get_scale().x < 11.9:
			bad.append("letra: " + text.text)
	var recipe := find("Recipe")
	var queue := find("Queue")
	if recipe != null and queue != null:
		if recipe.position.y + recipe.size.y > queue.position.y:
			bad.append("cartão em cima da fila")
		if recipe.position.y < 96.0:
			bad.append("cartão em cima do varal (%.0f)" % recipe.position.y)
	check(bad.is_empty(), "[%s] medidas %s" % [label, bad])


func _add(items: Dictionary) -> void:
	for item: String in items:
		state.get("inventory").call("add", item, int(items[item]))


func _fresh(day: int = 11) -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("dev_week_goto", day)
	state.call("_mark_all_seen")
	state.set("coins", 5000)
	for id: String in state.get("stations"):
		state.get("stations")[id].queue.clear()
	state.get("inventory").call("from_dict", {})


func _open(focus: String = "") -> void:
	for attempt in 5:
		cook.call("close_current", true)
		_hide_modals()
		house.call("open_station_tray", "stove", focus)
		await wait(0.8)
		_hide_modals()
		if panel() != null:
			return


func _button_text() -> String:
	var card := find("Recipe")
	return str((card.get("main_button") as Button).get_meta("caption", "")) if card != null and (card.get("main_button") as Button).visible else ""


func _run() -> void:
	cook = load("res://scripts/ui/cook_panel.gd")
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", str(load("res://scripts/util/build_info.gd").call("data_dir")) + "kitchen_descartavel.json")
	state = root.get_node("GameState")
	_fresh()
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(1.2)
	_hide_modals()
	main.call("_on_world_requested", "house", "")
	main.call("show_screen", &"map")
	await wait(0.8)
	_hide_modals()
	house = main.find_child("World_house", true, false) as Control
	await _scenarios()
	print(str(get_script().resource_path).get_file().get_basename() + ": %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(int(failures > 0))


func _scenarios() -> void:
	await _dishes()
	await _queue()
	await _invent()
	await _story()


func _dishes() -> void:
	_fresh()
	_add({"carrot": 12, "potato": 6})
	await _open("puppy_mash")
	check(panel() != null and panel().get_script().resource_path.ends_with("kitchen_panel.gd"), "o fogão abre a cozinha nova")
	check(str(panel().get("selected")) == "puppy_mash", "o Ir da receita já escolhe o prato")
	await shot("a_prato", 0.9)
	var units := find("Ingredients").get_children()
	check(not units.is_empty() and units.all(func(unit: Node) -> bool: return unit.has_meta("ok")), "o cartão mostra um quadradinho por ingrediente")
	_fresh()
	_add({"carrot": 1})
	await _open("vegetable_soup")
	await shot("b_falta", 0.9)
	check(_button_text().begins_with("Ir "), "faltando: o botão diz aonde ir (%s)" % _button_text())
	check(find("Ingredients").get_children().any(func(unit: Node) -> bool: return not unit.get_meta("ok")), "o que falta fica marcado")


## Para onde a história está: o começo de verdade (um prato só) e capítulos com vários pedidos no varal.
func _story() -> void:
	_begin()
	for id: String in state.get("progress").call("main_quests", 1):
		if id == "first_kitchen":
			break
		state.call("_dev_complete_quest", id)
	state.call("dev_grant_upgrade", "stove")
	_add({"carrot": 3, "potato": 2})
	state.call("_mark_all_seen")
	await _open()
	await shot("l_comeco", 0.9)
	check(_tickets().size() >= 1, "no começo a missão está no varal %s" % [_tickets()])
	check(find("InventHalf") == null, "Inventar só aparece quando abre")
	check(find("TogetherButton") != null, "o primeiro prato é feito junto")
	for chapter: int in [4, 9, 12]:
		_begin()
		state.call("dev_jump_to_chapter", chapter - 1)
		state.call("dev_grant_upgrade", "stove")
		state.call("dev_give_ingredients", 3)
		state.call("_mark_all_seen")
		await _open()
		print("  capítulo %d: %s" % [chapter, _tickets()])
		await shot("m_capitulo_%02d" % chapter, 0.9)
		check(not _tickets().is_empty(), "capítulo %d tem pedido no varal" % chapter)
		for id: String in _tickets():
			panel().call("pick_order", id)
			await wait(0.35)
			if panel() == null:
				await _open()
				continue
			var name_now := str((find("DetailName") as Label).text).replace("\n", " ")
			print("    %s -> %s | %s" % [id, "inventar" if bool(panel().get("invent_mode")) else "cozinhar", name_now])
			check(str(panel().get("goal")) == id or panel().call("said") != "", "%s responde ao toque" % id)
			if bool(panel().get("invent_mode")):
				panel().call("_go_tab", false)
	await shot("n_ultimo")


func _begin() -> void:
	cook.call("close_current", true)
	state.call("reset")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")


func _tickets() -> Array:
	return (find("Orders").get("tickets") as Array).map(func(ticket: Control) -> String: return str(ticket.get_meta("order")))


func _queue() -> void:
	_fresh()
	_add({"carrot": 40, "potato": 20})
	await _open("carrot_snack")
	var room := int(state.call("station_slots", "stove"))
	await tap(find("QueueButton"))
	await wait(1.6)
	check(state.call("station", "stove").queue.size() == 1, "Cozinhar põe na fila")
	check(str(find("Slot_0").get_meta("state")) == "busy", "o primeiro lugar fica no fogo")
	await tap(find("QueueButton"))
	await wait(1.6)
	check(str(find("Slot_1").get_meta("state")) == "queued", "o segundo espera")
	await shot("c_fila")
	while state.call("station", "stove").queue.size() < room:
		state.call("cook_many", "carrot_snack", 1)
	panel().call("flush")
	await shot("d_cheia", 0.3)
	check(_button_text() == "Fila cheia", "cheia e nada pronto: espera (%s)" % _button_text())
	state.call("station", "stove").queue[0]["ready_at"] = float(state.call("now")) - 1.0
	panel().call("flush")
	await shot("e_pronto", 0.4)
	check(_button_text() == "Pegar", "com um pronto, o botão é Pegar (%s)" % _button_text())
	var before := int(state.get("inventory").call("count", "carrot_snack"))
	await tap(find("Slot_0"))
	await wait(0.3)
	check(int(state.get("inventory").call("count", "carrot_snack")) > before, "tocar no pronto guarda")
	check(str(find("Slot_0").get_meta("state")) == "busy", "a fila anda para a frente")
	await shot("f_andou")


func _invent() -> void:
	_fresh()
	state.call("dev_give_ingredients", 6)
	await _open("invent")
	await shot("g_inventar", 0.9)
	check(bool(panel().get("invent_mode")), "o foco invent abre o Inventar")
	await tap(find("InvCell_carrot"))
	await wait(0.7)
	check((panel().get("picks") as Array) == ["cenoura"], "tocar joga na panela %s" % [panel().get("picks")])
	var cell := find("InvCell_potato")
	var from := cell.get_global_transform_with_canvas() * (cell.size / 2.0)
	var pot := find("Pot")
	await drag(from, pot.get_global_transform_with_canvas() * (pot.size / 2.0), 90)  # devagarinho, de 3 em 3 pixels
	await wait(0.7)
	check((panel().get("picks") as Array).size() == 2, "puxar para a panela também %s" % [panel().get("picks")])
	await shot("h_dois")
	var made := int(state.call("station", "stove").queue.size())
	await tap(find("InvQueueButton"))
	await shot("i_novo", 1.6)
	check(find("NewDish") != null, "prato novo é revelado")
	await wait(3.6)
	check(state.call("station", "stove").queue.size() == made + 1, "o prato novo entra na fila")
	await shot("j_depois", 0.2)
	await tap(find("IdeaButton"))
	await wait(1.6)
	check((panel().get("picks") as Array).size() >= 2, "Me dá uma ideia! enche a panela")
	await shot("k_ideia")
	await tap(find("CloseButton"))
	await wait(0.6)
	check(panel() == null, "Sair fecha")
	check(not bool(main.call("hud_hidden")), "o HUD volta")
