extends "res://tests/station_panel_shots.gd"
## Capturas da etapa 07 do plano "Praça e mata": curral com a vaca, Inventar com leite (e a nota de um só), a página "Do
## curral" do Livro, a bandeja do Bolota com o favorito, o petisco dado e a carroça com pedido de leite; também a bancada
## com "Para vender" inteiro e a vara sem "Fazer ×N". NÃO é teste de regra. Rodar SEM --headless, uma resolução por vez:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/praca_milk_shots.gd -- --out=praca_07
## PNGs em build/screenshots/<out>/cook_<largura>x<altura>_<tela>.png.


func _chapter_sixteen() -> void:
	_fresh()
	var progress: RefCounted = state.get("progress")
	state.call("dev_content_day", 16)
	for chapter in range(1, 16):
		for id: String in progress.main_quests(chapter):
			progress.claimed_quests[id] = true
	for id: String in ["main_4_bench", "main_4_materials", "build_planks", "build_chew", "cart_crate", "farm_cow_barn", "farm_first_cow", "farm_milk"]:
		progress.claimed_quests[id] = true
	progress.stats["courage"] = 60
	for level in [1, 2, 3]:
		progress.stats["courage_level:%d" % level] = 1
	state.call("give_rod", "bamboo_rod")
	state.call("dev_fish_xp", 100)
	state.call("_mark_all_seen")
	state.set("coins", 5000)


func _measure(label: String) -> void:
	# O Inventar mantém a lista de Pratos escondida por baixo (a medida do fogão a acusaria sem razão): só mede a bancada.
	if panel() == null or label.begins_with("b_") or label.begins_with("c_"):
		return
	super(label)


func _plain(shot_name: String, wait: float = 0.5) -> void:
	await create_timer(wait).timeout
	_hide_modals()
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "cook_%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])


func _enter(world: String) -> Control:
	main.call("_on_world_requested", world, "")
	main.call("show_screen", &"map")
	await create_timer(0.9).timeout
	_hide_modals()
	var room := main.find_child("World_" + world, true, false) as Control
	room.call("_animate_objects")
	room.call("recenter")
	await create_timer(0.4).timeout
	return room


func _view() -> Control:
	return main.find_child("InventView", true, false) as Control


func _run() -> void:
	cook = load("res://scripts/ui/cook_panel.gd")
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "praca_07_descartavel.json"))
	state = root.get_node("GameState")
	Motion.reduced = false
	_chapter_sixteen()
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	_hide_modals()

	# (a) curral com a vaca.
	_chapter_sixteen()
	state.get("progress").owned["cow_barn"] = true
	state.set("animals", {"cow_white": 1})
	_add("wheat", 12)
	var farm := await _enter("farm")
	farm.call("close_tray")
	farm.call("open_station_tray", "cow_barn")
	await create_timer(1.0).timeout
	_hide_modals()
	await _plain("a_curral_com_a_vaca")
	farm.call("close_tray")

	# (b) Inventar: mingau com aveia, banana e leite.
	_chapter_sixteen()
	for item: String in ["oat", "banana", "milk", "rice", "apple", "potato", "pumpkin"]:
		_add(item, 3)
	await _open_station("stove", "house")
	panel().call("_set_mode", true)
	await create_timer(0.3).timeout
	_view().call("choose_type", "mingau")
	_view().call("set_slot", 0, "oat")
	_view().call("set_slot", 1, "banana")
	_view().call("set_slot", 2, "milk")
	await shot("b_inventar_mingau_com_leite", 0.5)

	# (c) janelinha de um segundo espaço com um leite já no prato: leite apagado com a nota.
	_view().call("set_slot", 2, "")
	_view().call("choose_type", "papinha")
	_view().call("set_slot", 0, "potato")
	_view().call("set_slot", 1, "milk")
	_view().call("open_picker", 2)
	await shot("c_so_um_leite_por_prato", 0.5)
	_view().call("close_picker")
	# (c2) o cartão grande forçado a dois leites.
	_view().call("set_slot", 2, "milk") if false else null
	var forced: Dictionary = state.call("dish_preview", "papinha", ["potato", "milk", "milk"])
	print("  prévia forçada: ", forced.state, " / ", forced.reason)
	_check(str(forced.state) == "blocked" and str(forced.reason) == "Só um leite por prato", "[c2] bloqueio de dois leites")
	panel().call("close", true)
	await create_timer(0.4).timeout

	# (d) bancada com "Para vender" inteiro e a vara sem "Fazer ×N".
	_chapter_sixteen()
	for pair: Array in [["wood", 12], ["stone", 6], ["plank", 8], ["stick", 8], ["brick", 4], ["fishing_line", 1]]:
		_add(str(pair[0]), int(pair[1]))
	state.get("progress").claimed_quests["cart_crate"] = true
	await _open_station("workbench", "farm")
	await shot("d_bancada_para_vender")
	panel().call("_select_category", "tool")
	panel().call("_select_dish", "reel_rod")
	await shot("e_vara_so_fazer", 0.4)
	_check(panel().find_child("MakeAllButton", true, false) == null, "[e] item único sem Fazer ×N")
	panel().call("close", true)
	await create_timer(0.5).timeout

	# (f) livro: página Do curral.
	state.call("dev_content_day", 16)
	load("res://scripts/ui/recipe_book_ui.gd").call("open", "")
	await create_timer(0.8).timeout
	var grid := main.find_child("BookGrid", true, false)
	if grid != null and grid.get("scroll") != null:
		grid.get("scroll").call("move_to", 100000.0)
	await _plain("f_livro_do_curral")
	(root.get_node("Events") as Node).emit_signal("sheet_close_requested")
	load("res://scripts/ui/recipe_book_ui.gd").call("close_current")
	await create_timer(0.4).timeout

	# (g) bandeja do Bolota com o favorito e (h) depois de dar o picolé.
	_chapter_sixteen()
	state.get("progress").claimed_quests["farm_milk_porridge"] = true
	state.get("progress").claimed_quests["farm_big_fish"] = true
	state.get("progress").claimed_quests["lais_fish_stew"] = true
	state.get("friend_state").visitor = "bolota"
	state.get("friend_state").visitor_window = state.call("friend_window")
	_add("dish_petisco_banana+leite_2", 1)
	await _enter("park")
	main.call("_on_world_requested", "park", "friend:bolota")
	await create_timer(1.3).timeout
	_hide_modals()
	await _plain("g_bandeja_do_bolota")
	state.call("give_friend", "bolota")
	await create_timer(0.8).timeout
	await _plain("h_picole_dado")
	var room := main.find_child("World_park", true, false) as Control
	if room != null:
		room.call("close_tray")

	# (i) carroça com o pedido de mingau cremoso de leite.
	_chapter_sixteen()
	_add("dish_mingau_aveia+banana+leite_2", 1)
	_add("dish_petisco_banana+leite_1", 2)
	for day in 40:
		if "cart_milk_porridge" in state.call("cart_order_ids"):
			break
		state.get("week").clock_offset += 86400.0
	await _enter("farm")
	load("res://scripts/ui/places.gd").call("open", "farm", "week_cart")
	await create_timer(0.9).timeout
	var order := main.find_child("Order_cart_milk_porridge", true, false)
	if order == null:
		order = main.find_child("Order_cart_milk_treats", true, false)
	if order == null:
		_check(false, "[i] sem pedido de leite na carroça: " + str(state.call("cart_order_ids")))
	await _plain("i_carroca_pedido_de_leite")

	print("PRACA MILK SHOTS: ", "PASS" if failures == 0 else "FALHOU (%d)" % failures)
	quit(0 if failures == 0 else 1)
