extends SceneTree
## Capturas e MEDIDAS da tela de venda "madeira ilustrada" (Sítio e Vila). NÃO é teste da suíte, mas imprime FAIL e sai
## com código 1 se a geometria sair torta. Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/sell_shots.gd -- --out=sell_wood
## PNGs em build/screenshots/<out>/sell_<largura>x<altura>_<tela>.png. Não grava o save pessoal.

var state: Node
var main: Control
var sheet: Control
var folder := "res://../build/screenshots/sell_wood/"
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


func _sellable() -> Array[String]:
	var ids: Array[String] = []
	for id: String in root.get_node("Database").get("items"):
		if int(root.get_node("Database").get("items")[id].get("sell_price", 0)) > 0:
			ids.append(id)
	return ids


func _stock(count: int, amount: int, long_name: bool) -> void:
	await _stock_now(count, amount, long_name)
	await create_timer(1.2).timeout
	_hide_modals()
	main.set("_modal_queue", [] as Array[Callable])


func _stock_now(count: int, amount: int, long_name: bool) -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.get("inventory").call("from_dict", {})
	var db: Node = root.get_node("Database")
	var ids := _sellable()
	if long_name:
		ids.sort_custom(func(a: String, b: String) -> bool: return str(db.call("item_name", a)).length() > str(db.call("item_name", b)).length())
	var given := 0
	for id in ids:
		if given >= count:
			break
		state.get("inventory").call("add", id, amount + given % 4)
		given += 1


func _open(world: String, shot_name: String, presses: int = 0, wait: float = 0.9) -> void:
	var who: Dictionary = (load("res://scripts/ui/sell_ui.gd") as Script).call("seller", world)
	root.get_node("Events").sheet_requested.emit(str(who.title), (load("res://scripts/ui/market_ui.gd") as Script).call("sell", world))
	await create_timer(wait).timeout
	for i in presses:
		var plus := root.find_child("Plus", true, false) as Button
		if plus:
			plus.pressed.emit()
			await create_timer(0.25).timeout
	await create_timer(0.5).timeout
	_hide_modals()
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "sell_%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])
	_measure(shot_name, str(who.npc))


func _near(a: float, b: float, tolerance: float) -> bool:
	return absf(a - b) <= tolerance


func _measure(label: String, npc_id: String) -> void:
	for fail: String in (load("res://tests/helpers/shop_v2_measure.gd") as Script).call("measure", root, label, "SellBoard"):
		failures += 1
		print("  FAIL: ", fail)


func npc_missing(npc_id: String) -> bool:
	return str(root.get_node("Database").get("npcs").get(npc_id, {}).get("portrait", "")) == ""


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "sell_descartavel.json"))
	state = root.get_node("GameState")
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	sheet = main.find_child("Sheet", true, false)
	_hide_modals()
	var events: Node = root.get_node("Events")

	await _stock(5, 4, false)
	await _open("farm", "a_sitio_poucos")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _stock(30, 12, false)
	await _open("village", "b_vila_muitos")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _stock(9, 6, true)
	await _open("village", "c_vila_nome_longo")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _stock(6, 9, false)
	await _open("farm", "d_sitio_quantidade_3", 2)
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _stock(1, 1, false)
	await _open("village", "e_vila_um_item")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _stock(0, 0, false)
	await _open("village", "f_vazio")

	print("SELL SHOTS: ", "OK" if failures == 0 else "%d FAIL" % failures)
	quit(0 if failures == 0 else 1)
