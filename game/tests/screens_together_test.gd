extends SceneTree
## As telas grandes umas por cima das outras: abre cada uma a partir de cada outra, por onde o jogo abre de verdade. A que
## chega fica à vista e por cima; trocar de aba fecha tudo e devolve a casca (HUD, abas e faixa) como estava.
## Tela grande nova: uma linha em `_screens()`. Parte do trabalho: -- --part=1/3 (de cada três telas de partida, a primeira).

const UI := "res://scripts/ui/"

var state: Node
var events: Node
var main: Control
var screens: Dictionary
var failures := 0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(200.0).timeout.connect(func() -> void:
		push_error("SCREENS TOGETHER: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("SCREENS TOGETHER: " + message)


func ui(file: String) -> GDScript:
	return load(UI + file + ".gd")


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func until(ok: Callable, limit: float = 2.5) -> bool:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < end:
		if bool(ok.call()):
			return true
		await process_frame
	return bool(ok.call())


## nome: [aba e mundo de onde ela abre, como abre, quem está aberta agora]
func _screens() -> Dictionary:
	var sheet := func(title: String, file: String, method: String, arg: String) -> Callable:
		return func() -> void: events.sheet_requested.emit(title, ui(file).call(method, arg))
	var now := func(file: String) -> Callable:
		return func() -> Control: return ui(file).call("current") as Control
	# O pomar também é uma `PlayBox`, mas deixa o alto e as abas à vista: conta como outra tela.
	var kind := func(orchard: bool) -> Callable:
		return func() -> Control:
			var box := ui("play_box").call("current") as Control
			return box if box != null and (box.get("kind") == "orchard") == orchard else null
	return {
		"Crescimento": ["pet", func() -> void: ui("growth_ui").call("open"), now.call("growth_page")],
		"Dia e noite": ["pet", func() -> void: ui("meal_ui").call("open_today"), now.call("day_page")],
		"Caderninho": ["pet", func() -> void: ui("pet_notebook").call("open"), now.call("notebook/notebook_screen")],
		"Álbum": ["pet", func() -> void: ui("album_screen").call("open"), now.call("album_book")],
		"Livro de receitas": ["pet", func() -> void: ui("recipe_book_ui").call("open"), now.call("recipe_book_panel")],
		"Mochila por cima": ["farm", sheet.call("Silo", "sheet_builder", "inventory_view", "silo"), func() -> Control: return ui("bag_page").call("overlay") as Control],
		"compra": ["farm", sheet.call("Silo", "progression_ui", "purchase", "silo_2"), now.call("buy_balloon")],
		"banca": ["farm", func() -> void: ui("places").call("run", "farm", "market:sell"), now.call("market_stall")],
		"galinheiro": ["farm", func() -> void: _station("farm", "chicken_coop"), now.call("pen/pen_screen")],
		"brincar": ["farm", func() -> void: ui("play_box").call("open"), kind.call(false)],
		"pomar": ["farm", func() -> void: ui("play_box").call("open", "orchard"), kind.call(true)],
		"passeios": ["farm", func() -> void: events.sheet_requested.emit("Passeios", ui("walks_ui").call("build")), now.call("walk_box")],
		"conversa": ["farm", func() -> void: ui("places").call("open_npc", "bloblo"), now.call("mission_talk")],
		"fogão": ["house", func() -> void: _station("house", "stove"), now.call("cook_panel")],
	}


func _station(world: String, id: String) -> void:
	var room := main.find_child("World_" + world, true, false)
	room.call("open_station_tray", id, "", false, room.call("station_sprite", id))


func shown(id: String) -> bool:
	var node := (screens[id][2] as Callable).call() as Control
	return node != null and is_instance_valid(node) and not node.is_queued_for_deletion() and node.is_visible_in_tree()


func open(id: String) -> void:
	var place := str(screens[id][0])
	if place != "pet":
		events.world_requested.emit(place, "")
		await until(func() -> bool:
			var worlds := main.find_child("WorldsScreen", true, false)
			return worlds.get("current_world") == place and not bool(worlds.call("is_traveling")))
	(screens[id][1] as Callable).call()
	await until(shown.bind(id))


## Quem cobre quem: o z de cada uma somado até a casca e, no empate, a ordem na árvore.
func above(over: Control, under: Control) -> bool:
	var z := [0, 0]
	for i in 2:
		var node: Node = [over, under][i]
		while node != null and node != main:
			if node is CanvasItem:
				z[i] += (node as CanvasItem).z_index
				if not (node as CanvasItem).z_as_relative:
					break
			node = node.get_parent()
	return z[0] > z[1] if z[0] != z[1] else over.is_greater_than(under)


func tap_tab(id: StringName) -> void:
	var at := ((main.get("_tabs") as Dictionary)[id] as Control).get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await process_frame


## A banca, o Álbum, o Caderninho, o Livro de receitas, a cozinha, a caixa de brincar e a de passeios cobrem a barra de abas: saem pelo botão deles. Nas outras, o dedo vai a Missões e volta ao Tiro.
func clean(after: String) -> void:
	for own: Array in [["banca", "CloseButton"], ["Álbum", "CloseAlbum"], ["Caderninho", "Tab_sair"], ["Livro de receitas", "CloseButton"], ["fogão", "CloseButton"], ["brincar", "CloseBox"], ["passeios", "CloseBox"], ["Mochila por cima", "CloseButton"], ["Crescimento", "CloseButton"], ["Dia e noite", "CloseButton"]]:
		var over := (screens[own[0]][2] as Callable).call() as Control
		while over != null and over.find_child(own[1], true, false) == null:  # a barra das páginas mora no `FramePanel`
			over = over.get_parent() as Control
		if over != null:
			(over.find_child(own[1], true, false) as Button).pressed.emit()
			await until(func() -> bool: return not shown(own[0]))
	for id: StringName in [&"tasks", &"pet"]:
		for i in 2:  # com uma tela por cima, o primeiro toque pode só fechá-la
			if main.get("_current_screen") != id:
				await tap_tab(id)
		check(main.get("_current_screen") == id, "%s: a aba %s não atendeu" % [after, id])
	await until(func() -> bool:
		return screens.keys().all(func(id: String) -> bool: return not shown(id)) and (main.get("_hud_blockers") as Dictionary).is_empty() \
			and (main.get("_tab_blockers") as Dictionary).is_empty() and (main.get("_row2_blockers") as Dictionary).is_empty())
	for id: String in screens:
		check(not shown(id), "%s: %s ficou aberta depois de trocar de aba" % [after, id])
	for member: String in ["_hud_blockers", "_tab_blockers", "_row2_blockers"]:
		check((main.get(member) as Dictionary).is_empty(), "%s: a casca ficou presa (%s %s)" % [after, member, main.get(member)])
	check((main.get("_hud") as Control).is_visible_in_tree(), "%s: o alto da tela sumiu" % after)


func _setup() -> void:
	root.size = Vector2i(360, 780)
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	state.call("reset")
	state.call("dev_content_day", 8)
	state.get("growth").phase = "puppy"
	for id: String in ["farm", "chicken_coop", "stove", "silo", "fridge"]:
		state.call("_grant_upgrade", id)
	state.get("progress").seen["intro"] = true
	for npc: String in ["bloblo", "merchant", "lais"]:
		state.get("progress").seen["npc_intro:" + npc] = true
	state.get("inventory").call("add", "carrot", 5)
	state.set("coins", 200)
	for lesson: Dictionary in root.get_node("Database").get("week_tutorials"):
		state.get("week").tutorial[str(lesson.id)] = {"done": true}
	state.get("week").tutorial["arrival"] = {"done": true}
	state.get("week").food_lesson = true
	state.call("dev_take_photo", "h_arrival", 1)
	state.call("finish_album_tutorial")
	state.call("finish_album_stars")
	state.call("_mark_all_seen")
	Motion.reduced = true
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await wait(0.4)
	(main.get("_modal_queue") as Array).clear()
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		(main.get(member) as CanvasLayer).hide()


## Da Mochila direto para a banca: o Vender já chega com a coisa na cesta.
func _sell_from_bag() -> void:
	main.call("show_screen", &"bag")
	var bag := main.find_child("BagScreen", true, false)
	bag.call("show_item", "carrot")
	await wait(0.4)
	var sell := bag.find_child("SellItem", true, false) as Button
	check(sell != null, "a Mochila oferece Vender")
	if sell == null:
		return
	sell.pressed.emit()
	await wait(0.2)
	(bag.find_child("BagGo", true, false) as Button).pressed.emit()
	check(await until(shown.bind("banca")), "o Vender da Mochila abre a banca")
	var stall := (screens["banca"][2] as Callable).call() as Control
	check(stall != null and await until(func() -> bool: return stall.find_child("Line_carrot", true, false) != null), "a cenoura já está na cesta")
	await clean("Mochila → Vender")


func _run() -> void:
	var began := Time.get_ticks_msec()
	await _setup()
	screens = _screens()
	var part := [1, 1]
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			part = Array(arg.trim_prefix("--part=").split("/")).map(func(n: String) -> int: return int(n))
	await clean("no começo")
	for i in screens.size():
		if i % int(part[1]) != int(part[0]) - 1:
			continue
		var first: String = screens.keys()[i]
		for second: String in screens:
			var title := second if first == second else "%s → %s" % [first, second]
			await open(first)
			check(shown(first), "%s não abriu" % first)
			if first != second:
				await open(second)
				check(shown(second), "%s: a segunda não apareceu" % title)
				if shown(second) and shown(first):
					check(above((screens[second][2] as Callable).call(), (screens[first][2] as Callable).call()), "%s: a primeira ficou por cima" % title)
			await clean(title)
	if int(part[0]) == 1:
		await _sell_from_bag()
	print("SCREENS TOGETHER TEST: %s (%d falhas, %.1f s)" % ["PASS" if failures == 0 else "FAIL", failures, (Time.get_ticks_msec() - began) / 1000.0])
	main.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures > 0 else 0)
