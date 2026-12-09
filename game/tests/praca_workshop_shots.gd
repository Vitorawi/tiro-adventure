extends "res://tests/station_panel_shots.gd"
## Capturas da etapa 06 do plano "Praça e mata": bancada com as quatro bolinhas, a vara de molinete, a carroça com o
## pedido de madeira, o prato de peixe grande na cozinha e a página "Da lagoa funda" do Livro. NÃO é teste de regra.
## Rodar SEM --headless, uma resolução por vez:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/praca_workshop_shots.gd -- --out=praca_06
## PNGs em build/screenshots/<out>/cook_<largura>x<altura>_<tela>.png.


func _chapter_fifteen() -> void:
	_fresh()
	var progress: RefCounted = state.get("progress")
	state.call("dev_content_day", 15)
	for chapter in range(1, 15):  # o salto de capítulo reescreve as missões recebidas: marcar depois dele
		for id: String in progress.main_quests(chapter):
			progress.claimed_quests[id] = true
	for id: String in ["main_4_bench", "main_4_materials", "build_planks", "build_chew"]:
		progress.claimed_quests[id] = true
	state.call("dev_give_rod", "bamboo_rod") if state.has_method("dev_give_rod") else state.call("give_rod", "bamboo_rod")
	state.call("dev_fish_xp", 100)
	state.call("_mark_all_seen")
	state.set("coins", 5000)


## As capturas da carroça e do Livro não têm painel de estação: sem medidas do fogão para elas.
func _measure(label: String) -> void:
	if panel() == null:
		return
	super(label)


func _run() -> void:
	cook = load("res://scripts/ui/cook_panel.gd")
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "praca_06_descartavel.json"))
	state = root.get_node("GameState")
	Motion.reduced = false
	_chapter_fifteen()
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout
	_hide_modals()

	# (a) bancada: bolinhas Materiais / Para vender / Para o Tiro / Ferramentas.
	_chapter_fifteen()
	_add("wood", 12)
	_add("stone", 6)
	_add("plank", 8)
	_add("stick", 8)
	_add("brick", 4)
	_add("fishing_line", 1)
	state.get("progress").claimed_quests["cart_crate"] = true
	await _open_station("workbench", "farm")
	await shot("a_bancada")
	panel().call("_select_category", "sell")
	await shot("b_bancada_para_vender", 0.4)
	panel().call("_select_dish", "crate")
	await shot("c_bancada_caixote", 0.4)
	panel().call("_select_category", "tool")
	panel().call("_select_dish", "reel_rod")
	await shot("d_bancada_vara_de_molinete", 0.4)
	panel().call("close", true)
	await create_timer(0.5).timeout

	# (e) carroça com o pedido de madeira.
	_add("crate", 1)
	state.get("progress").claimed_quests.erase("cart_crate")
	main.call("show_screen", &"map")
	main.call("_on_world_requested", "farm", "")
	await create_timer(1.0).timeout
	load("res://scripts/ui/places.gd").call("open", "farm", "week_cart")
	await create_timer(0.8).timeout
	var wood_card := main.find_child("Order_cart_wood_crate", true, false) as Control
	if wood_card == null:
		print("  FALHOU: sem o pedido de madeira na carroça: ", state.call("cart_order_ids"), " / ", main.find_children("Order_*", "", true, false).map(func(n: Node) -> String: return n.name))
		failures += 1
	else:
		wood_card.call("emit_signal", "pressed") if wood_card is BaseButton else null
		var up: Node = wood_card
		while up != null and up.get("scroll") == null:
			up = up.get_parent()
		if up != null:
			up.get("scroll").call("move_to", 100000.0)
		await create_timer(0.3).timeout
	await shot("e_carroca_pedido_de_madeira")
	(root.get_node("Events") as Node).emit_signal("sheet_close_requested")
	await create_timer(0.4).timeout

	# (f) o Livro, com a página "Da lagoa funda".
	state.call("dev_content_day", 15)
	load("res://scripts/ui/recipe_book_ui.gd").call("open", "")
	await create_timer(0.8).timeout
	var grid := main.find_child("BookGrid", true, false)
	if grid != null and grid.get("scroll") != null:
		grid.get("scroll").call("move_to", 100000.0)
	await shot("f_livro_da_lagoa_funda")

	print("PRACA WORKSHOP SHOTS: ", "PASS" if failures == 0 else "FALHOU (%d)" % failures)
	quit(0 if failures == 0 else 1)
