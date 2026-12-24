extends SceneTree
## Capturas dos pratos montados por peças nas telas do jogo. NÃO é teste. Rodar SEM --headless, por resolução:
##   godot --path game --resolution 360x780 -s res://tests/dish_art_shots.gd
## PNGs em build/screenshots/pratos_pecas/<largura>x<altura>_<tela>.png. Não grava o save pessoal.

const FOLDER := "res://../build/screenshots/pratos_pecas/"
const DISHES := [
	["papinha", ["cenoura", "ovo"]], ["papinha", ["batata", "peixe"]], ["papinha", ["abobora", "milho", "leite"]],
	["papinha", ["abobrinha", "arroz"]], ["sopinha", ["cenoura", "batata", "abobrinha"]], ["sopinha", ["batata_doce", "abobora", "peixe_grande"]],
	["mingau", ["aveia", "banana"]], ["mingau", ["arroz", "maca", "leite"]], ["petisco", ["batata_doce"]],
	["petisco", ["melancia", "leite"]], ["biscoito", ["aveia", "maca"]], ["biscoito", ["milho", "ovo"]],
]
var main: Control
var state: Node
var ids: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()
	create_timer(300).timeout.connect(func() -> void: quit(1))


func _hide_modals() -> void:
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


func _shot(shot_name: String, wait: float = 0.8) -> void:
	await create_timer(wait).timeout
	_hide_modals()
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(FOLDER)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])


func _close() -> void:
	root.get_node("Events").sheet_close_requested.emit()
	for script: String in ["cook_panel", "recipe_book_panel", "frame_panel", "notebook_panel"]:
		var panel: Script = load("res://scripts/ui/%s.gd" % script)
		if panel.has_method("close_current"):
			panel.call("close_current")
	await create_timer(0.5).timeout


func _run() -> void:
	var saver := root.get_node("SaveManager")
	saver.get_parent().remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("dev_week_goto", 17)
	state.call("_mark_all_seen")
	state.set("coins", 5000)
	for id: String in state.get("stations"):
		state.get("stations")[id].queue.clear()
	state.get("inventory").call("from_dict", {})
	var rules: Script = load("res://scripts/state/dish_rules.gd")
	for entry: Array in DISHES:
		var id: String = rules.call("make_id", entry[0], entry[1], 2)
		ids.append(id)
		state.get("inventory").call("add", id, 2)
		state.call("_note_dish", entry[0], entry[1], 2)
	for item: String in ["egg_mash", "fish_mash", "mashed_potato", "gororoba", "puppy_mash"]:
		state.get("inventory").call("add", item, 1)
	for item: String in ["carrot", "potato", "egg", "apple", "banana", "oat", "milk", "pumpkin", "corn"]:
		state.get("inventory").call("add", item, 6)
	state.call("_changed")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.2).timeout
	_hide_modals()

	main.call("show_screen", &"bag")
	await _shot("mochila", 1.2)

	root.get_node("Events").sheet_requested.emit(str(root.get_node("Database").call("item_name", ids[2])), (load("res://scripts/ui/sheet_builder.gd") as Script).call("item_detail", ids[2]))
	await _shot("item", 1.0)
	await _close()

	main.call("show_screen", &"pet")
	await create_timer(0.8).timeout
	_hide_modals()
	var tray := main.find_child("PetScreen", true, false).find_child("CareTray", true, false)
	if tray == null:
		for node: Node in main.find_children("*", "Control", true, false):
			if node.has_method("open_food_menu"):
				tray = node
				break
	state.get("dog").needs.hunger = 10.0
	state.call("_changed")
	tray.call("open_food_menu")
	await _shot("comida", 1.0)
	var menu := main.find_child("FoodMenu", true, false)
	menu.call("select_tab", "snacks")
	tray.call("_place_menu")
	await _shot("comida_petiscos")
	tray.call("close_food_menu")

	main.call("_on_world_requested", "house", "")
	main.call("show_screen", &"map")
	await create_timer(1.2).timeout
	_hide_modals()
	var house := main.find_child("World_house", true, false) as Control
	# Fila com pratos diferentes.
	for entry: Array in [[["carrot", "egg"], "papinha"], [["oat", "banana"], "mingau"], [["pumpkin", "corn"], "papinha"]]:
		var chosen := {}
		for item: String in entry[0]:
			chosen[item] = 1
		state.call("cook_invented", chosen, entry[1])
	var panel_script: Script = load("res://scripts/ui/cook_panel.gd")
	for attempt in 4:
		house.call("close_tray")
		house.call("open_station_tray", "stove", "")
		await create_timer(0.8).timeout
		_hide_modals()
		if panel_script.call("current") != null:
			break
	var panel: Control = panel_script.call("current")
	await _shot("fogao_pratos")
	panel.call("_set_mode", true)
	await create_timer(0.3).timeout
	var invent := panel.find_child("InventView", true, false)
	invent.call("reset_choices")
	await _shot("inventar_bandeja")
	invent.call("pick_known", str(state.call("dish_key", "papinha", ["cenoura", "ovo"])))
	await _shot("inventar_escolhido")
	invent.call("pick_known", str(state.call("dish_key", "papinha", ["cenoura", "ovo"])))
	invent.call("open_picker", 0)
	await _shot("inventar_janelinha")
	invent.call("close_picker")
	invent.call("set_slot", 0, "pumpkin")
	invent.call("set_slot", 1, "corn")
	await _shot("inventar_ja_conhecido")
	invent.call("reset_choices")
	invent.call("set_slot", 0, "potato")
	invent.call("set_slot", 1, "corn")
	await _shot("inventar_surpresa")
	await _close()

	# Balão sobre o fogão: cozinhando e pronto (a tigela não pode ficar achatada nem gigante).
	await _shot("casa_cozinhando", 1.0)
	for job: Dictionary in state.get("stations")["stove"].queue:
		job.ready_at = 1.0
	state.call("_changed")
	await _shot("casa_pronto", 1.2)

	var together: Script = load("res://scripts/ui/cook_together.gd")
	var spec := {"name": "Papinha", "output": ids[0], "items": ["carrot", "egg"], "check": func() -> String: return "",
		"cook": func(_stars: int, _together: bool) -> String: return ""}
	together.call("open", main, spec)
	await create_timer(0.3).timeout
	var game: Node = together.call("current")
	game.set("result", {"output": ids[2], "stars": 3, "seconds": 120.0})
	game.call("_show_result")
	await _shot("prato_pronto", 1.6)
	game.call("cancel")
	await create_timer(0.5).timeout

	(load("res://scripts/ui/recipe_book_ui.gd") as Script).call("open")
	await _shot("livro", 1.2)
	var book := main.find_child("RecipeBookScreen", true, false)
	book.set("dish_key", str(state.call("dish_key", "papinha", ["cenoura", "batata"])))
	book.set("dish_key", str(state.call("dish_key", "papinha", ["abobora", "milho", "leite"])))
	if book.has_method("_open_sheet"):
		book.call("_open_sheet", "dish", str(state.call("dish_key", "papinha", ["abobora", "milho", "leite"])))
		await _shot("livro_prato")
	await _close()

	main.call("show_screen", &"worlds")
	await create_timer(0.6).timeout
	root.get_node("Events").sheet_requested.emit("Vender", (load("res://scripts/ui/sell_ui.gd") as Script).call("build", "village"))
	await _shot("venda", 1.2)
	quit(0)
