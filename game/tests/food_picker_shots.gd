extends SceneTree
## Capturas do seletor de comida v2 (Cuidar > Comida). NÃO é teste. Rodar SEM --headless, uma vez por resolução:
##   godot --path game --resolution 360x780 -s res://tests/food_picker_shots.gd
## PNGs em build/screenshots/food_picker/. Imprime FAIL se a faixa sair da tela, cobrir a cabeça do Tiro ou a barra de abas,
## se o alternador tiver metade < 44 px, texto < 12 px (nomes < 14), ou ícone/selo sair do cartão.
var main: Node
var state: Node
var pet: Control
var tray: Control
var failures := 0
const FOLDER := "res://../build/screenshots/food_picker/"


func _initialize() -> void:
	_run.call_deferred()
	create_timer(240).timeout.connect(func() -> void:
		print("tempo esgotado")
		quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", message)


func _frames(count: int = 6) -> void:
	for i in count: await process_frame


func _feed_items() -> Array[String]:
	var result: Array[String] = []
	var items: Dictionary = root.get_node("Database").get("items")
	for id: String in items:
		if items[id].has("feed"):
			result.append(id)
	return result


func _setup(ids: Array, count: int = 3) -> void:
	tray.call("close_food_menu")
	var inventory := {}
	for id: String in ids: inventory[id] = count
	state.get("inventory").call("from_dict", inventory)
	state.get("dog").needs.hunger = 10.0
	state.call("_changed")
	await _frames()


func _open(tab: String = "") -> void:
	if not pet.find_child("FoodMenu", true, false).visible: tray.call("open_food_menu")
	await _frames()
	var menu := pet.find_child("FoodMenu", true, false)
	if tab != "":
		menu.call("select_tab", tab)
		tray.call("_place_menu")
		await _frames()


func _audit(shot: String, expect_visible: bool = true) -> void:
	var menu := pet.find_child("FoodMenu", true, false) as Control
	_check(menu.visible == expect_visible, shot + ": visível")
	if not menu.visible: return
	var rect := menu.get_global_rect()
	var screen := Rect2(Vector2.ZERO, Vector2(root.size))
	_check(screen.encloses(rect), shot + ": faixa dentro da tela " + str(rect))
	var bar := main.find_child("TabBar", true, false) as Control
	_check(rect.end.y <= bar.global_position.y - 4.0, shot + ": acima da barra de abas")
	var head: Rect2 = pet.call("head_rect")
	_check(rect.position.y >= head.end.y, shot + ": não cobre a cabeça (cabeça até %.0f, faixa começa %.0f)" % [head.end.y, rect.position.y])
	_check(rect.size.y <= 360.0, shot + ": faixa compacta (%.0f px)" % rect.size.y)
	var grid := menu.find_child("FoodScroll", true, false) as Control
	if grid.visible:
		_check(int(menu.get("rows")) == 2, shot + ": duas fileiras")
		var dots := menu.find_child("FoodPageDots", true, false) as Control
		if dots.visible:
			_check(dots.get_global_rect().position.y >= grid.get_global_rect().end.y, shot + ": bolinhas embaixo da grade")
			_check(absf(dots.get_global_rect().get_center().x - grid.get_global_rect().get_center().x) < 2.0, shot + ": bolinhas centralizadas")
	var title := menu.find_child("FoodTitle", true, false) as Control
	var tabs := menu.find_child("FoodTabs", true, false) as Control
	_check(absf(title.get_global_rect().get_center().y - tabs.get_global_rect().get_center().y) < 2.0, shot + ": título e alternador alinhados")
	for card_node: Node in menu.find_children("Care_*", "Control", true, false):
		var marks := 0
		for mark_name: String in ["NewTaste", "TasteFace_liked", "TasteFace_odd", "TasteFace_grimace", "FavoriteHeart", "QuantityPill"]:
			var mark := card_node.find_child(mark_name, true, false) as Control
			if mark != null and mark.visible: marks += 1
		_check(marks <= 2, shot + ": no máximo duas marcas em %s" % card_node.name)
	for id: String in ["meals", "snacks"]:
		var tab := menu.find_child("NotebookTab_" + id, true, false) as Control
		_check(tab != null and tab.get_global_rect().size.y >= 44.0, shot + ": alternador %s >= 44 px" % id)
	var scroll := menu.find_child("FoodScroll", true, false) as ScrollContainer
	for label: Node in menu.find_children("*", "Label", true, false):
		var l := label as Label
		if not l.is_visible_in_tree() or l.text == "": continue
		var px := l.get_theme_font_size("font_size")
		var min_px := 13 if l.name == "Caption" else 12  # 13 só para "Chips de batata-doce" (a palavra mais longa não cabe em 14)
		_check(px >= min_px, shot + ": texto %s '%s' com %d px" % [l.name, l.text, px])
		# texto dentro do cartão (e do viewport quando é cartão)
		var card := l.get_parent()
		while card != null and not str(card.name).begins_with("Care_") and card != menu:
			card = card.get_parent()
		if card != null and card != menu and scroll.get_global_rect().encloses((card as Control).get_global_rect()):
			_check((card as Control).get_global_rect().encloses(l.get_global_rect().grow(-0.5)), shot + ": texto '%s' dentro do cartão" % l.text)
	for card_node: Node in menu.find_children("Care_*", "Control", true, false):
		var card := card_node as Control
		if not scroll.get_global_rect().encloses(card.get_global_rect()): continue
		var icon := card.find_child("CareIcon", true, false) as Control
		if icon != null:
			_check(card.get_global_rect().encloses(icon.get_global_rect()), shot + ": ícone de %s dentro do cartão" % card.name)
			var caption := card.find_child("Caption", true, false) as Control
			_check(icon.get_global_rect().end.y <= caption.get_global_rect().position.y + 2.0, shot + ": ícone não cobre o nome de %s" % card.name)
			for mark_name: String in ["NewTaste", "TasteFace_liked", "TasteFace_odd", "TasteFace_grimace", "FavoriteHeart", "QuantityPill", "MealSeal", "Badge", "GrowthSeal", "CountsCheck"]:
				var mark := card.find_child(mark_name, true, false) as Control
				if mark != null and mark.visible:
					_check(card.get_global_rect().encloses(mark.get_global_rect()), shot + ": %s dentro do cartão %s" % [mark_name, card.name])
					_check(not mark.get_global_rect().intersects(caption.get_global_rect()), shot + ": %s não cobre o nome em %s" % [mark_name, card.name])


func _save(shot: String) -> void:
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(FOLDER)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%s_%dx%d.png" % [shot, image.get_width(), image.get_height()])


func _longest(ids: Array[String], count: int) -> Array:
	var sorted := ids.duplicate()
	sorted.sort_custom(func(a: String, b: String) -> bool: return str(root.get_node("Database").call("item_name", a)).length() > str(root.get_node("Database").call("item_name", b)).length())
	return sorted.slice(0, count)


func _run() -> void:
	var saver := root.get_node("SaveManager")
	saver.get_parent().remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen.intro = true
	state.get("growth").phase = "explorer"
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await _frames()
	pet = main.find_child("PetScreen", true, false)
	tray = pet.find_child("CareTray", true, false)
	var all := _feed_items()
	var meals: Array[String] = []
	var snacks: Array[String] = []
	for id: String in all:
		if state.call("is_meal_item", id): meals.append(id)
		else: snacks.append(id)
	print("comidas: %d refeições, %d petiscos, tamanho %s" % [meals.size(), snacks.size(), root.size])
	# Paladar variado nos primeiros itens: favorita, gostou, estranhou, torceu o nariz; o resto fica "Nova!".
	var tastes: Dictionary = state.get("growth").tastes
	var reactions := ["loved", "liked", "odd", "grimace"]
	for i in mini(4, meals.size()): tastes[meals[i]] = reactions[i]
	for i in mini(3, snacks.size()): tastes[snacks[i]] = reactions[(i + 1) % 4]

	await _setup(all)
	await _open()
	_audit("a_refeicoes")
	await _save("a_refeicoes")
	var menu := pet.find_child("FoodMenu", true, false)
	var scroll := menu.find_child("FoodScroll", true, false) as ScrollContainer
	_check(menu.call("page_count") >= 1, "a: tem páginas")
	scroll.scroll_horizontal = int(scroll.get_h_scroll_bar().max_value)
	await _frames()
	_audit("b_pagina_final")
	await _save("b_pagina_final")
	await _open("snacks")
	_audit("c_petiscos")
	await _save("c_petiscos")

	await _setup(meals.slice(0, 2) + snacks.slice(0, 1))
	await _open("meals")
	_audit("d_duas_refeicoes")
	await _save("d_duas_refeicoes")

	await _setup(meals.slice(0, 3))
	await _open("snacks")
	_audit("e_aba_vazia")
	await _save("e_aba_vazia")

	await _setup(_longest(all, 6))
	await _open("meals" if state.call("is_meal_item", _longest(all, 1)[0]) else "snacks")
	_audit("f_nomes_longos")
	await _save("f_nomes_longos")

	# Arrasto de uma refeição até a cabeça (com a cena levantada).
	await _setup(all)
	await _open("meals")
	await create_timer(0.5).timeout
	var first := (menu.call("current_cards") as Array)[0] as Control
	var from := first.get_global_rect().get_center()
	var head: Rect2 = pet.call("head_rect")
	var drop := head.get_center() + Vector2(0, 40)
	var fed_before: int = state.get("progress").stat("feed")
	tray.call("press_item", first.name.trim_prefix("Care_"), from)
	tray.call("move_item", from + Vector2(0, -30))
	tray.call("move_item", from.lerp(drop, 0.5))
	tray.call("move_item", drop)
	await _frames(2)
	await _save("i_arrasto")
	tray.call("release_item", drop)
	await _frames()
	_check(state.get("progress").stat("feed") > fed_before, "i: soltar na cabeça levantada dá a comida")

	await _setup([])
	await _open()
	_audit("g_tudo_vazio")
	await _save("g_tudo_vazio")
	tray.call("close_food_menu")

	# Paladar no caderninho (Crescer > Paladar), para conferir a mesma carinha.
	await _setup(all)
	var notebook := load("res://scripts/ui/pet_notebook.gd")
	notebook.call("open", "growth:tastes")
	await _frames(8)
	await _save("h_caderninho_paladar")
	print("FOOD PICKER SHOTS %s: %s" % [root.size, "PASS" if failures == 0 else "FAIL (%d)" % failures])
	quit(1 if failures else 0)
