extends SceneTree
## Capturas da banca nova (`MarketStall`): vender, comprar e a carroça, em repouso e no meio das animações. NÃO é teste da
## suíte, mas imprime FAIL e sai com código 1 se algo sair da tela, ficar por cima do HUD ou com alvo de toque pequeno.
## Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/market_stall_shots.gd -- --out=banca
##   --only=sell,buy,cart escolhe os casos; --video grava os quadros de um passeio pela banca (30 por segundo) em video/.
## Não grava o save pessoal.

var state: Node
var events: Node
var db: Node
var main: Control
var folder := "res://../build/screenshots/banca/"
var only: PackedStringArray = []
var video := false
var frame := 0
var failures := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
		elif arg == "--video":
			video = true
	_run.call_deferred()
	create_timer(280).timeout.connect(func() -> void: quit(1))


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", message)


func wants(name: String) -> bool:
	return only.is_empty() or name in only


func hide_modals() -> void:
	var week: Variant = state.get("week")
	for row: Dictionary in db.get("week_tutorials"):
		week.tutorial[str(row.id)] = {"done": true}
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	var talk := main.find_child("MissionTalk", true, false)
	if talk != null:
		talk.queue_free()


func stall() -> Control:
	return (load("res://scripts/ui/market_stall.gd") as Script).call("current") as Control


func find(node_name: String) -> Control:
	return stall().find_child(node_name, true, false) as Control if stall() != null else null


func shot(name: String, measure: bool = true) -> void:
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%dx%d_%s.png" % [image.get_width(), image.get_height(), name])
	print("[%s]" % name)
	if measure and stall() != null:
		_measure(name)


func _measure(name: String) -> void:
	var screen := root.get_visible_rect()
	var gap := 1.0
	for node_name: String in ["Plate", "SellSelected", "BuyItem", "Locked_BuyItem", "DeliverOrder", "Locked_DeliverOrder", "QuantityMax", "Minus", "Plus", "Speech", "SaleNote", "NoteMore", "NotebookTab_sell", "NotebookTab_buy", "NotebookTab_orders", "CloseButton"]:
		var node := find(node_name)
		if node == null or not node.is_visible_in_tree():
			continue
		var rect := node.get_global_rect()
		check(screen.grow(gap).encloses(rect), "%s: %s fora da tela %s" % [name, node_name, rect])
		if node is Button:
			check(rect.size.x >= 44.0 and rect.size.y >= 44.0, "%s: %s menor que 44 (%s)" % [name, node_name, rect.size])
	# Nada em cima de nada: placa, cartões da página, barra de baixo e balão não se cobrem.
	var plate := find("Plate").get_global_rect()
	var bar := find("CloseButton").get_global_rect()
	var cards: Array[Rect2] = []
	for card: Node in stall().find_children("*", "Button", true, false):
		if card.has_meta("locked") and (card as Control).is_visible_in_tree():
			var rect := (card as Control).get_global_rect()
			if screen.encloses(rect):
				cards.append(rect)
	for rect: Rect2 in cards:
		check(rect.position.y >= plate.end.y - 0.5, "%s: cartão por baixo da placa" % name)
		check(rect.end.y <= bar.position.y + 14.0, "%s: cartão entra na barra (%s x %s)" % [name, rect.end.y, bar.position.y])
	var paper := find("SaleNote")
	if paper != null:
		var rect := paper.get_global_rect()
		check(not rect.intersects(Rect2(screen.size.x - 204.0, 0, 204, 88)), "%s: notinha no HUD (%s)" % [name, rect])
		check(rect.end.y <= plate.position.y, "%s: notinha na placa" % name)
		check(rect.position.x >= find("Front").get_global_rect().end.x - 6.0, "%s: notinha na cesta" % name)
		check(find("Speech").modulate.a < 0.05, "%s: balão por baixo da notinha" % name)
		for button: Node in paper.find_children("Note*", "Button", true, false):
			check((button as Control).get_global_rect().size.x >= 44.0 and (button as Control).get_global_rect().size.y >= 44.0, "%s: %s menor que 44" % [name, button.name])
	var speech := find("Speech")
	if speech != null and speech.modulate.a > 0.5:
		check(not speech.get_global_rect().intersects(Rect2(screen.size.x - 204.0, 0, 204, 70)), "%s: balão no HUD" % name)
		check(speech.get_global_rect().end.y <= plate.position.y, "%s: balão na placa" % name)
	for label: Node in stall().find_children("*", "Label", true, false):
		var text := label as Label
		if not text.is_visible_in_tree() or text.text == "":
			continue
		var font_px := text.get_theme_font_size("font_size")
		check(font_px >= 12, "%s: '%s' com %d px" % [name, text.text, font_px])
		if not text.clip_text and text.autowrap_mode == TextServer.AUTOWRAP_OFF:
			var need := text.get_minimum_size()
			check(need.x <= text.size.x + 6.0, "%s: '%s' (%s) mais largo que o lugar: %.0f > %.0f" % [name, text.text, text.name, need.x, text.size.x])


func open(world: String, spot: String) -> void:
	(load("res://scripts/ui/places.gd") as Script).call("run", world, spot)


func cart() -> void:
	(load("res://scripts/ui/places.gd") as Script).call("open", "farm", "week_cart")


func press(node_name: String) -> void:
	var node := find(node_name) as Button
	check(node != null, "botão " + node_name)
	if node != null:
		node.pressed.emit()


func stock(items: Dictionary, coins: int) -> void:
	state.get("inventory").call("from_dict", items)
	state.set("coins", coins)
	state.call("_changed")


func close() -> void:
	if stall() != null:
		stall().call("close", true)
	await wait(0.1)


func _run() -> void:
	state = root.get_node("GameState")
	events = root.get_node("Events")
	db = root.get_node("Database")
	var saver := root.get_node("SaveManager")
	events.state_changed.disconnect(Callable(saver, "_schedule_save"))
	state.call("reset")
	state.get("progress").seen["intro"] = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(0.6)
	state.call("dev_set_phase", "puppy")
	state.call("dev_week_goto", 3)
	state.call("dev_content_day", 6)
	state.get("progress").claimed_quests["bloblo_meet"] = true
	state.call("_mark_all_seen")
	hide_modals()
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await wait(1.4)
	hide_modals()
	if video:
		await _video()
	else:
		await _photos()
	print("MARKET STALL SHOTS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures else 0)


func _photos() -> void:
	var sell_ui: Script = load("res://scripts/ui/sell_ui.gd")
	if wants("sell"):
		sell_ui.set("last_tab", "sell")
		stock({"carrot": 12, "potato": 5, "egg": 4, "strawberry": 7, "stone": 3, "wood": 9, "shiny_pebble": 1, "old_horseshoe": 2, "carrot_snack": 3}, 64)
		open("farm", "place:early_market")
		await wait(0.22)
		await shot("a1_abrindo", false)
		await wait(0.9)
		await shot("a2_vender")
		press("Sell_carrot")
		await wait(0.18)
		await shot("a3_voando", false)
		press("Sell_carrot")
		press("Sell_carrot")
		press("Sell_egg")
		await wait(0.8)
		await shot("a4_cesta")
		press("QuantityMax")
		press("Sell_potato")
		press("Sell_potato")
		await wait(1.0)
		await shot("a5_cheia")
		press("NoteOut_egg")
		await wait(0.1)
		await shot("a5b_tirando", false)
		await wait(0.7)
		await shot("a5c_tirou")
		for id: String in ["wood", "stone", "strawberry", "egg", "old_horseshoe"]:
			stall().call("_put", id, 2)
		await wait(1.0)
		await shot("a5d_muitos")
		press("NoteMore")
		await wait(0.6)
		await shot("a5e_pagina")
		press("SellSelected")
		await wait(0.42)
		await shot("a6_vendendo", false)
		await wait(0.35)
		await shot("a7_moedas", false)
		await wait(2.0)
		await shot("a8_depois")
		await close()
	if wants("empty"):
		stock({}, 3)
		sell_ui.set("last_tab", "sell")
		open("farm", "place:early_market")
		await wait(1.3)
		await shot("b1_vazio")
		await close()
	if wants("buy"):
		stock({"carrot": 12}, 64)
		sell_ui.set("last_tab", "buy")
		open("farm", "place:early_market")
		await wait(1.3)
		await shot("c1_comprar")
		press("Buy_week_oat")
		press("Plus")
		press("Plus")
		await wait(0.9)
		await shot("c2_aveia")
		press("BuyItem")
		await wait(0.45)
		await shot("c3_sacola", false)
		await wait(0.45)
		await shot("c4_levando", false)
		await wait(1.6)
		press("Buy_week_coop")
		await wait(0.9)
		await shot("c5_kit")
		stock({"carrot": 12}, 8)
		await wait(0.3)
		await shot("c6_faltam")
		stock({"carrot": 12}, 200)
		press("BuyItem")
		await wait(1.6)
		await shot("c7_pronto")
		await close()
	if wants("cart"):
		stock({"puppy_mash": 2, "carrot": 6}, 40)
		cart()
		await wait(1.4)
		await shot("d1_carroca")
		for card: Node in stall().find_children("Order_*", "Button", true, false):
			if not bool(card.get_meta("selected", false)):
				(card as Button).pressed.emit()
				await wait(0.8)
				await shot("d2_" + str(card.name))
		press("NotebookTab_buy")
		await wait(0.9)
		await shot("d3_comprar")
		await close()
	if wants("village"):
		state.call("dev_unlock_everything")
		state.call("_mark_all_seen")
		await wait(0.3)
		hide_modals()
		var many := {}
		for id: String in db.get("items"):
			if int(db.get("items")[id].get("sell_price", 0)) > 0 and not id.begins_with("dish_"):
				many[id] = 3 + many.size() % 9
		stock(many, 1240)
		state.call("give_rod", "bamboo_rod")
		state.get("progress").claimed_quests["merchant_meet"] = true
		sell_ui.set("last_tab", "sell")
		events.emit_signal("sheet_requested", "Vender", sell_ui.call("build", "village"))
		await wait(1.4)
		await shot("e1_vila")
		var pager := find("SellGrid")
		var pages: int = pager.call("pages")
		for i: int in [1, 5, pages - 1]:
			pager.call("turn", i, false)
			await wait(0.1)
			await shot("e2_pagina_%02d" % i)
		await wait(0.1)
		if find("NotebookTab_buy") != null:
			press("NotebookTab_buy")
			await wait(0.9)
			await shot("e3_vila_comprar")
		await close()


## Um passeio pela banca com um dedo à vista: vender, comprar e a carroça. Rode com `--fixed-fps 30 --resolution 480x1040`: cada
## quadro vira um JPG em `<out>/quadros`, sem pular nenhum. `--only=sell,buy` ou `--only=cart` escolhe a parte.
var _finger: Panel


func _record() -> void:
	var path := ProjectSettings.globalize_path(folder) + "quadros/"
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.frame_post_draw.connect(func() -> void:
		root.get_texture().get_image().save_jpg(path + "q%05d.jpg" % frame, 0.95)
		frame += 1)


func _tap(node_name: String, after: float = 0.35) -> void:
	var node := find(node_name)
	if node == null or not node.is_visible_in_tree():
		print("  (sem ", node_name, ")")
		return
	var to := node.get_global_rect().get_center()
	var far := _finger.position.distance_to(to - Vector2(17, 17))
	if far > 4.0:
		var move := create_tween()
		move.tween_property(_finger, "position", to - Vector2(17, 17), clampf(far / 900.0, 0.14, 0.4)).set_trans(Tween.TRANS_SINE)
		await move.finished
	_touch(to, true)
	_finger.scale = Vector2.ONE * 0.78
	await wait(0.09)
	_touch(to, false)
	var up := create_tween()
	up.tween_property(_finger, "scale", Vector2.ONE, 0.1)
	await wait(after)


func _touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * point
	event.pressed = down
	Input.parse_input_event(event)


func _swipe(from: Vector2, to: Vector2) -> void:
	var move := create_tween()
	move.tween_property(_finger, "position", from - Vector2(17, 17), 0.3).set_trans(Tween.TRANS_SINE)
	await move.finished
	_touch(from, true)
	for i in 9:
		await process_frame
		var event := InputEventScreenDrag.new()
		var point := from.lerp(to, (i + 1) / 9.0)
		event.position = root.get_final_transform() * point
		event.relative = root.get_final_transform().basis_xform((to - from) / 9.0)
		Input.parse_input_event(event)
		_finger.position = point - Vector2(17, 17)
	await process_frame
	_touch(to, false)
	await wait(0.7)


func _video() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 120
	root.add_child(layer)
	_finger = Panel.new()
	_finger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finger.size = Vector2(34, 34)
	_finger.pivot_offset = Vector2(17, 17)
	_finger.position = Vector2(300, 640)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.55)
	style.border_color = Color(0.25, 0.12, 0.05, 0.65)
	style.set_border_width_all(2)
	style.set_corner_radius_all(17)
	_finger.add_theme_stylebox_override("panel", style)
	layer.add_child(_finger)
	await wait(1.0)
	_record()
	if wants("sell"):
		load("res://scripts/ui/sell_ui.gd").set("last_tab", "sell")
		stock({"carrot": 6, "potato": 3, "egg": 4, "strawberry": 5, "stone": 3, "wood": 9, "old_horseshoe": 2, "shiny_pebble": 1, "carrot_snack": 3}, 24)
		await wait(0.3)
		open("farm", "place:early_market")
		await wait(1.8)
		for i in 3:
			await _tap("Sell_carrot", 0.12)
		await _tap("Sell_potato", 0.2)
		await _tap("Sell_potato", 0.2)
		await _tap("Sell_egg", 0.45)
		await _tap("QuantityMax", 1.1)
		await _tap("Sell_wood", 0.25)
		await _tap("Sell_wood", 0.9)
		await _tap("NoteMinus_carrot", 0.6)
		await _tap("NoteMinus_carrot", 0.9)
		await _tap("NoteOut_wood", 1.3)
		await _tap("SellSelected", 3.0)
		var view := find("SellGrid").get_global_rect().get_center()
		await _swipe(view + Vector2(100, 10), view + Vector2(-110, 10))
		await _tap("Sell_old_horseshoe", 0.25)
		await _tap("Sell_old_horseshoe", 0.7)
		await _tap("SellSelected", 2.4)
	if wants("buy"):
		await _tap("NotebookTab_buy", 1.1)
		await _tap("Buy_week_oat", 0.35)
		await _tap("Plus", 0.25)
		await _tap("Plus", 0.6)
		await _tap("BuyItem", 2.4)
		await _tap("Buy_week_coop", 1.0)
		await _tap("BuyItem", 2.4)
		await _tap("CloseButton", 1.0)
	if wants("cart"):
		for seed_value in range(1, 400):  # um dia em que sai a papinha
			state.get("growth").taste_seed = seed_value
			if state.call("cart_order_ids")[1] == "cart_papinha":
				break
		stock({"puppy_mash": 1, "carrot": 6}, 40)
		cart()
		await wait(1.9)
		var ids: Array = state.call("cart_order_ids")
		await _tap("Order_" + str(ids[0]), 0.9)
		await _tap("Order_" + str(ids[2]), 0.9)
		await _tap("Order_cart_papinha", 0.9)
		await _tap("DeliverOrder", 3.0)
		await _tap("NotebookTab_buy", 1.2)
		await _tap("Buy_cart_ball", 0.8)
		await _tap("BuyItem", 2.3)
		await _tap("CloseButton", 1.0)
