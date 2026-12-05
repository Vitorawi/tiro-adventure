extends SceneTree
## Capturas e MEDIDAS da tela de encomendas "madeira ilustrada" (vizinhos e banca). NÃO é teste da suíte, mas imprime FAIL e
## sai com código 1 se a geometria sair torta. Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/orders_shots.gd -- --out=orders_wood
## PNGs em build/screenshots/<out>/orders_<largura>x<altura>_<tela>.png. Não grava o save pessoal.

var state: Node
var main: Control
var sheet: Control
var folder := "res://../build/screenshots/orders_wood/"
var failures := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
	_run.call_deferred()
	create_timer(900).timeout.connect(func() -> void: quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", message)


func _hide_modals() -> void:
	if state != null:
		state.call("finish_fishing_tutorial")
	var guide := main.find_child("WeekTutorial", true, false) if main != null else null
	if guide != null and guide.get_parent() is CanvasLayer:
		(guide.get_parent() as CanvasLayer).hide()
	for tutorial_name: String in ["AnglerTutorial", "AlbumTutorial"]:
		var extra_tutorial := main.find_child(tutorial_name, true, false) if main != null else null
		if extra_tutorial is CanvasItem:
			(extra_tutorial as CanvasItem).hide()
			extra_tutorial.queue_free()
	# As lições da primeira semana ficam como feitas: o véu e a mãozinha não entram na captura.
	var week: Variant = state.get("week") if state != null else null
	if week != null:
		for row: Dictionary in root.get_node("Database").get("week_tutorials"):
			week.tutorial[str(row.id)] = {"done": true}
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])
	for hidden_name: String in ["Notice", "Toast", "MomentNotice"]:
		var extra := main.find_child(hidden_name, true, false) as CanvasItem
		if extra:
			extra.hide()


func _unlock() -> void:
	_unlock_now()
	await create_timer(1.2).timeout
	_hide_modals()


func _unlock_now() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.get("inventory").call("from_dict", {})
	state.get("progress").cooldowns.clear()


func _stock(items: Dictionary) -> void:
	state.get("inventory").call("from_dict", items)


func _open(shot_name: String, focus: String = "", channel: String = "neighbors", scroll_to: int = -1) -> void:
	root.get_node("Events").sheet_requested.emit("Encomendas", (load("res://scripts/ui/market_ui.gd") as Script).call("orders", focus, channel))
	await create_timer(1.0).timeout
	if scroll_to >= 0:
		var list := root.find_child("OrderScroll", true, false) as ScrollContainer
		if list:
			list.scroll_vertical = scroll_to
			await create_timer(0.3).timeout
	_hide_modals()
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "orders_%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])
	_measure(shot_name)


func _near(a: float, b: float, tolerance: float) -> bool:
	return absf(a - b) <= tolerance


func _text_fits(label: Label, box: Rect2, name_: String, label_name: String) -> void:
	if label == null:
		return
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	var width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var rect := label.get_global_rect()
	_check(rect.position.x >= box.position.x - 0.5 and rect.end.x <= box.end.x + 0.5, "[%s] %s fora da caixa %s (%s vs %s)" % [label_name, name_, label.text, rect, box])
	if not label.clip_text:
		_check(width <= rect.size.x + 0.5, "[%s] %s passa da sua caixa (%.1f > %.1f): %s" % [label_name, name_, width, rect.size.x, label.text])


func _measure(label: String) -> void:
	for fail: String in (load("res://tests/helpers/shop_v2_measure.gd") as Script).call("measure", root, label, ("ContractBoard" if root.find_child("ContractBoard", true, false) != null else "OrderBoard")):
		failures += 1
		print("  FAIL: ", fail)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "orders_descartavel.json"))
	state = root.get_node("GameState")
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	sheet = main.find_child("Sheet", true, false)
	_hide_modals()
	var events: Node = root.get_node("Events")
	var market := load("res://scripts/ui/market_ui.gd") as Script

	# a: poucos pedidos (início do jogo, ainda sem tudo liberado)
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("_mark_all_seen")
	await create_timer(0.6).timeout
	_hide_modals()
	print("pedidos neighbors no começo: ", market.call("order_ids", "neighbors"))
	await _open("a_poucos")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _unlock()
	print("pedidos neighbors liberados: ", market.call("order_ids", "neighbors"))
	await _open("b_muitos")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _unlock()
	_stock({"carrot": 4})
	await _open("c_pronto_escolhido", "vegetables")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _unlock()
	await _open("d_faltando_escolhido", "soup_order")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _unlock()
	state.get("progress").cooldowns["order:vegetables"] = float(state.call("now")) + 4500.0
	await _open("e_recarga", "vegetables")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _unlock()
	for quest in ["main_6_commerce", "main_2_order", "merchant_variety"]:
		state.get("progress").claimed_quests.erase(quest)
	state.get("progress").stats["order:vegetables"] = 0
	state.get("progress").stats["order:snacks"] = 0
	state.call("_changed")
	await create_timer(0.4).timeout
	await _open("f_missao", "vegetables")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _unlock()
	var orders: Dictionary = root.get_node("Database").get("progression").orders
	var old_name: String = orders["vegetables"]["name"]
	orders["vegetables"]["name"] = "Cesta de legumes fresquinhos da vovó Bloblo"
	await _open("g_nome_longo", "vegetables")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout
	orders["vegetables"]["name"] = old_name

	await _unlock()
	_stock({"plank": 4, "brick": 4})
	await _open("h_contratos_pronto", "building_order", "contracts")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _unlock()
	await _open("i_contratos", "", "contracts")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _unlock()
	state.get("progress").owned.erase("stall_3")
	state.get("progress").owned.erase("stall_2")
	state.get("progress").stats["contracts"] = 3
	state.call("_changed")
	await create_timer(0.4).timeout
	await _open("m_banca_nivel_1", "", "contracts")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _unlock()
	await _open("j_muitos_rolados", "", "neighbors", 9999)
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _unlock()
	_stock({"fabric": 4, "treat_box": 4, "strawberry_pop": 4})
	await _open("k_festival", "festival_contract", "contracts")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	state.call("reset")
	state.get("progress").seen["intro"] = true
	await _open("l_vazio", "", "contracts")

	print("ORDERS SHOTS: ", "OK" if failures == 0 else "%d FAIL" % failures)
	quit(0 if failures == 0 else 1)
