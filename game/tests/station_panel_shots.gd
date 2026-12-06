extends "res://tests/cook_panel_shots.gd"
## Capturas do painel v2 nas estações de fazer coisas (bancada, liquidificador, moinho, queijaria, costura, ateliê), com as
## mesmas medidas do fogão. NÃO é teste. Rodar SEM --headless, por resolução:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/station_panel_shots.gd -- --out=station_panel
## PNGs em build/screenshots/<out>/cook_<largura>x<altura>_<tela>.png.

var station := "workbench"


func _fresh() -> void:
	super()
	state.call("finish_fishing_tutorial")
	for npc: String in root.get_node("Database").get("npcs"):
		state.get("progress").seen["npc_intro:" + npc] = true


func _open_station(id: String, world: String, focus: String = "") -> void:
	station = id
	main.call("_on_world_requested", world, "")
	main.call("show_screen", &"map")
	await create_timer(1.0).timeout
	_hide_modals()
	house = main.find_child("World_" + world, true, false) as Control
	for attempt in 4:
		house.call("close_tray")
		house.call("open_station_tray", id, focus)
		await create_timer(0.6).timeout
		_hide_modals()
		if panel() != null:
			return


## Medidas de respiro das estações de fazer coisas (além das do fogão): cartões a >= 12 px do creme, tábua a >= 14 px do creme e a >= 12 da
## base, e ingredientes/botões a >= 10 px da borda da tábua, sem um encostar no outro.
func _measure(label: String) -> void:
	super(label)
	var current := panel()
	if current == null:
		return
	var cream: Rect2 = (load("res://tests/helpers/shop_v2_measure.gd") as Script).call("cream_rect", root)
	for node in current.find_children("Dish_*", "Control", true, false):
		var card := node as Control
		var visible_box := grect(card)
		var list := current.find_child("DishList", true, false) as Control
		if list == null or not list.get_global_rect().intersects(visible_box):
			continue
		_check(visible_box.position.x - cream.position.x >= 11.5 and cream.end.x - visible_box.end.x >= 11.5, "[%s] cartão %s a menos de 12 px do creme (%.1f / %.1f)" % [label, card.name, visible_box.position.x - cream.position.x, cream.end.x - visible_box.end.x])
	for top_name: String in ["QueueLabel", "Shelf", "CatScroll", "CatArrow"]:
		var top_item := current.find_child(top_name, true, false) as Control
		if top_item != null and top_item.is_visible_in_tree():
			var top_box := grect(top_item)
			_check(top_box.position.x - cream.position.x >= 11.5 and cream.end.x - top_box.end.x >= 11.5, "[%s] %s a menos de 12 px do creme (%.1f / %.1f)" % [label, top_name, top_box.position.x - cream.position.x, cream.end.x - top_box.end.x])
	var plank := current.find_child("Plank", true, false) as Control
	if plank == null:
		return
	var plank_rect := grect(plank)
	_check(plank_rect.position.x - cream.position.x >= 13.5 and cream.end.x - plank_rect.end.x >= 13.5, "[%s] tábua a menos de 14 px do creme (%.1f / %.1f)" % [label, plank_rect.position.x - cream.position.x, cream.end.x - plank_rect.end.x])
	_check(cream.end.y - plank_rect.end.y >= 11.5, "[%s] tábua a menos de 12 px da base do creme (%.1f)" % [label, cream.end.y - plank_rect.end.y])
	var list_node := current.find_child("DishList", true, false) as Control
	if list_node != null:
		_check(grect(list_node).end.y <= plank_rect.position.y - 5.5, "[%s] a lista encosta na tábua (%.1f px)" % [label, plank_rect.position.y - grect(list_node).end.y])
	var content: Array[Control] = []
	for node_name: String in ["QueueButton", "MakeAllButton", "Hint"]:
		var item := current.find_child(node_name, true, false) as Control
		if item != null and item.is_visible_in_tree():
			content.append(item)
	for node in current.find_children("Ingredient_*", "Control", true, false):
		if (node as Control).is_visible_in_tree():
			content.append(node as Control)
	var left_edge := 100000.0
	var right_edge := 0.0
	for item in content:
		var box := grect(item)
		if item.name == "Hint":
			continue
		for margin_name: Array in [["esq", box.position.x - plank_rect.position.x], ["dir", plank_rect.end.x - box.end.x], ["cima", box.position.y - plank_rect.position.y], ["baixo", plank_rect.end.y - box.end.y]]:
			_check(float(margin_name[1]) >= 9.5, "[%s] %s a menos de 10 px da borda da tábua (%s %.1f)" % [label, item.name, margin_name[0], float(margin_name[1])])
		if str(item.name).begins_with("Ingredient_"):
			right_edge = maxf(right_edge, box.end.x)
		else:
			left_edge = minf(left_edge, box.position.x)
	if right_edge > 0.0 and left_edge < 100000.0:
		_check(left_edge - right_edge >= 5.5, "[%s] ingredientes encostam nos botões (%.1f px)" % [label, left_edge - right_edge])


func _run() -> void:
	cook = load("res://scripts/ui/cook_panel.gd")
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "station_panel_descartavel.json"))
	state = root.get_node("GameState")
	Motion.reduced = false
	_fresh()
	state.call("finish_fishing_tutorial")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	_hide_modals()

	# (a) bancada sem escolha; fila com pronto e fazendo.
	_fresh()
	state.call("finish_fishing_tutorial")
	_add("wood", 12)
	_add("stone", 6)
	state.call("cook_many", "plank", 2)
	state.call("station", "workbench").queue[0]["ready_at"] = float(state.call("now")) - 5.0
	await _open_station("workbench", "farm")
	await shot("a_bancada")
	panel().call("_select_dish", "plank")
	await shot("b_bancada_tabua")
	panel().call("_select_dish", "braided_toy")
	await shot("c_bancada_falta")
	panel().call("_select_category", "keepsake")
	await shot("d_bancada_para_o_tiro", 0.4)
	panel().call("_toggle_filter", "can")
	await shot("e_bancada_da_pra_fazer", 0.4)

	# (f) liquidificador, moinho, queijaria, costura e ateliê.
	_add("strawberry", 6)
	await _open_station("blender", "house", "strawberry_juice")
	await shot("f_liquidificador")
	_add("wheat", 6)
	await _open_station("mill", "farm", "flour")
	await shot("g_moinho")
	# (k) logo depois de tocar Fazer: fala "feito", animação da cena e o ícone voando para a fila.
	panel().call("_select_dish", "flour")
	await create_timer(0.3).timeout
	panel().call("_queue_selected")
	await create_timer(0.22).timeout
	await shot("k_moinho_fazendo", 0.0)
	await _open_station("dairy", "farm")
	await shot("h_queijaria")
	await _open_station("sewing", "park")
	await shot("i_costura")
	await _open_station("atelier", "village")
	await shot("j_atelie")

	panel().call("close", true)
	print("STATION PANEL SHOTS: ", "PASS" if failures == 0 else "FALHOU (%d)" % failures)
	quit(0 if failures == 0 else 1)
