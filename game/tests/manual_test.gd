extends SceneTree
## Manual: cobertura do conteúdo, navegação, bloqueios, consulta sem modificar save.

var failures: int = 0
var manual: Script


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Manual: " + message)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	var state: Node = root.get_node("GameState")
	state.call("reset")
	manual = load("res://scripts/ui/game_manual.gd")
	var db: Node = root.get_node("Database")
	var before: Dictionary = state.call("to_dict").duplicate(true)
	for id: String in db.get("items"):
		check(not (manual.call("sources", id) as Array).is_empty(), id + ": precisa explicar uma fonte")
	# Tudo que se junta tem uma folha no Caderninho, e a consulta sabe dizer de onde a coisa vem.
	var model: Script = load("res://scripts/ui/notebook/notebook_model.gd")
	for id: String in db.get("items"):
		if not model.call("is_dish", id) and not id in db.get("codex").leave_out:
			check(str(model.call("place_of", id)) != "", id + ": precisa morar em algum lugar do caderno")
	check(state.call("to_dict") == before, "Consultar o manual não altera progresso/inventário")
	state.call("dev_unlock_everything")  # home nova: o Caderninho só entra depois do primeiro dia
	state.get("progress").seen["intro"] = true
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.2).timeout
	var button: Button = main.find_child("ManualButton", true, false)
	check(button != null and button.is_visible_in_tree(), "Manual visível na tela inicial")
	_shot("manual_home")
	button.pressed.emit()
	await create_timer(0.2).timeout
	check(main.find_child("NotebookScreen", true, false) != null, "Atalho abre manual")
	_shot("manual_resources")
	manual.call("open_item", "carrot_snack")
	await create_timer(0.8).timeout
	_shot("manual_recipe")
	check(main.find_child("BagOverlay", true, false) != null and main.find_child("Source_0", true, false) != null, "Tocar num recurso o mostra na prateleira, com a origem")
	manual.call("open_item", "carrot")
	await create_timer(0.8).timeout
	check(str(main.find_child("BagOverlay", true, false).call("selected")) == "carrot" and main.find_child("Source_0", true, false) != null, "Ingrediente mostra de onde vem (canteiros)")
	_shot("manual_crop")
	manual.call("open", "stations")
	await create_timer(0.2).timeout
	check(main.find_child("NotebookScreen", true, false) != null, "Atalho das estações abre o caderno na bancada")
	_shot("manual_stations")
	root.get_node("Events").emit_signal("sheet_close_requested")
	state.call("dev_unlock_everything")
	await create_timer(2.2).timeout
	main.get_node("Celebration").hide()
	main.call("show_screen", &"pet")
	await process_frame
	await process_frame
	_shot("manual_home_late")
	manual.call("open_item", "plank")
	await create_timer(0.2).timeout
	_shot("manual_plank")
	var go: Button = main.find_child("Source_0", true, false)
	check(go != null and not go.disabled, "Ir liberado quando a bancada existe")
	go.pressed.emit()  # a bolinha escolhe; quem leva é o botão
	await create_timer(0.3).timeout
	(main.find_child("BagOverlay", true, false).find_child("BagGo", true, false) as Button).pressed.emit()
	await create_timer(0.6).timeout
	check(main.get("_current_screen") == &"map", "Ir abre o mapa")
	check(main.find_child("World_farm", true, false) != null, "Bancada fica no sítio")
	main.queue_free()
	await process_frame
	print("MANUAL TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)


func _shot(file_name: String) -> void:
	if "--screenshots" in OS.get_cmdline_user_args():
		var folder := ProjectSettings.globalize_path("res://../build/screenshots/")
		DirAccess.make_dir_recursive_absolute(folder)
		root.get_texture().get_image().save_png(folder + file_name + ".png")


func _has_prefix(node: Node, prefix: String) -> bool:
	if node == null:
		return false
	if node is Label and str(node.get("text")).begins_with(prefix):
		return true
	for child: Node in node.get_children():
		if _has_prefix(child, prefix):
			return true
	return false
