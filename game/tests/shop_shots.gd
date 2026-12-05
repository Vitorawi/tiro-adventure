extends SceneTree
## Capturas e MEDIDAS da banca com abas Vender · Comprar (Sítio e Feirante). NÃO é teste da suíte, mas imprime FAIL e sai
## com código 1 se a geometria sair torta. Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/shop_shots.gd -- --out=shop
## PNGs em build/screenshots/<out>/shop_<largura>x<altura>_<tela>.png. Não grava o save pessoal.

var state: Node
var main: Control
var sheet: Control
var folder := "res://../build/screenshots/shop/"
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


func _near(a: float, b: float, tolerance: float) -> bool:
	return absf(a - b) <= tolerance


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


## Estado base: o que vender na aba Vender e o que a banca/Feirante liberam.
func _setup(meet: bool, rods: Array[String], coins: int, chapter_open: bool) -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.get("progress").seen["ui:places_entered:farm"] = true
	if chapter_open:
		state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.get("inventory").call("from_dict", {})
	var db: Node = root.get_node("Database")
	var given := 0
	for id: String in db.get("items"):
		if int(db.get("items")[id].get("sell_price", 0)) > 0 and given < 6:
			state.get("inventory").call("add", id, 4 + given)
			given += 1
	if meet:
		state.get("progress").claimed_quests["bloblo_meet"] = true
	for rod in rods:
		state.call("give_rod", rod)
	state.set("coins", coins)
	await create_timer(1.0).timeout
	_hide_modals()


func _open(world: String, shot_name: String, tab: String, pack: String = "", plus: int = 0, buy_first: int = 0) -> void:
	var sell_ui: Script = load("res://scripts/ui/sell_ui.gd")
	sell_ui.set("open_tab", tab)
	sell_ui.set("open_pack", pack)
	var who: Dictionary = sell_ui.call("seller", world)
	var shop_id: String = root.get_node("Database").call("shop_of_place", world, str(who.place))
	var title := str(root.get_node("Database").call("shop", shop_id).get("name", who.title)) if shop_id != "" else str(who.title)
	root.get_node("Events").sheet_requested.emit(title, (load("res://scripts/ui/market_ui.gd") as Script).call("sell", world))
	await create_timer(1.0).timeout
	for i in plus:
		var button := root.find_child("Plus", true, false) as Button
		if button:
			button.pressed.emit()
			await create_timer(0.3).timeout
	for i in buy_first:
		var buy := root.find_child("BuyItem", true, false) as Button
		if buy:
			buy.pressed.emit()
			await create_timer(0.5).timeout
		_hide_modals()
	await create_timer(0.5).timeout
	_hide_modals()
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "shop_%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])
	_measure(shot_name, tab, shop_id != "" and not (root.find_child("NotebookTab_buy", true, false) == null))


func _measure(label: String, tab: String, with_tabs: bool) -> void:
	for fail: String in (load("res://tests/helpers/shop_v2_measure.gd") as Script).call("measure", root, label, "SellBoard"):
		failures += 1
		print("  FAIL: ", fail)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "shop_descartavel.json"))
	state = root.get_node("GameState")
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	sheet = main.find_child("Sheet", true, false)
	_hide_modals()
	var events: Node = root.get_node("Events")
	var none: Array[String] = []
	var bamboo: Array[String] = ["bamboo_rod"]
	var both: Array[String] = ["bamboo_rod", "reel_rod", "angler_rod"]

	await _setup(false, none, 300, false)
	await _open("farm", "a_sem_abas", "sell")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _setup(true, none, 300, false)
	await _open("farm", "b_com_abas_vender", "sell")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _open("farm", "c_comprar_1_pacote", "buy")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _setup(true, bamboo, 300, false)
	await _open("farm", "d_comprar_3_pacotes_bloqueio", "buy", "worm_pack", 2)
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _setup(true, bamboo, 3, false)
	await _open("farm", "e_sem_moedas", "buy", "worm_pack")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _setup(true, none, 300, false)
	await _open("farm", "f_limite_do_dia", "buy", "food_stall", 1, 1)
	await _open("farm", "f2_limite_esgotado", "buy", "food_stall", 0, 1)
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	await _setup(true, both, 300, true)
	await _open("village", "g_feirante_massa_e_isca", "buy", "dough_pack", 1)
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	# Pacote de nome longo na banca da vovó (Kit do mordedor = Argolinha de morder): texto e Comprar sem cortar.
	await _setup(true, none, 300, true)
	await _open("farm", "h_kit_mordedor", "buy", "week_teether")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout
	await _setup(true, none, 10, true)
	await _open("farm", "h2_kit_mordedor_sem_moedas", "buy", "week_teether")
	events.sheet_close_requested.emit()
	await create_timer(0.6).timeout

	print("SHOP SHOTS: ", "OK" if failures == 0 else "%d FAIL" % failures)
	quit(0 if failures == 0 else 1)
