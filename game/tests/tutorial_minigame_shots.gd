extends SceneTree
## Capturas do guia sobre minijogos e na carroça (30/11/2026). NÃO é teste.
## Rodar SEM --headless: & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/tutorial_minigame_shots.gd
## PNGs em build/screenshots/tutorial_minigame/: carroça (itens à venda), bolinha (fala embaixo)
## e Inventar com o Cozinhar junto aberto (o guia do Inventar some).

const FOLDER := "res://../build/screenshots/tutorial_minigame/"
var main: Control
var state: Node
var db: Node
var failures := 0


func _initialize() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)  # a conversa da Laís tem teste próprio (path_guide_test)
	_run.call_deferred()
	create_timer(300).timeout.connect(func() -> void: quit(1))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", message)


func _wait(seconds: float = 0.6) -> void:
	await create_timer(seconds).timeout


func _save(shot_name: String) -> void:
	await _wait(0.8)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(FOLDER)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])


func _node(node_name: String) -> Control:
	for node: Node in main.find_children(node_name, "Control", true, false):
		if (node as Control).is_visible_in_tree() and not node.is_queued_for_deletion():
			return node as Control
	return null


func _clear_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var modal: Variant = main.get(member)
		if modal is CanvasLayer:
			(modal as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func _guide() -> Array:
	var guide := main.find_child("WeekTutorial", true, false) as Control
	if guide == null or not guide.visible:
		return ["", -1]
	return [str(guide.get("active")), int(guide.get("step"))]


## Conclui os passos principais até (sem incluir) `stop`; só a lição `keep` continua aberta.
func _until(stop: String, keep: String) -> void:
	var stop_quest: Dictionary = db.quests[stop]
	var ids: Array = db.quests.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return int(db.quests[a].get("chapter", 99)) * 1000 + int(db.quests[a].get("order", 0)) < int(db.quests[b].get("chapter", 99)) * 1000 + int(db.quests[b].get("order", 0)))
	for id: String in ids:
		var quest: Dictionary = db.quests[id]
		if quest.get("kind", "") != "main" or state.progress.claimed_quests.has(id):
			continue
		if int(quest.chapter) < int(stop_quest.chapter) or (int(quest.chapter) == int(stop_quest.chapter) and int(quest.order) < int(stop_quest.order)):
			state.dev_complete_quest(id)
	for lesson: Dictionary in db.week_tutorials:
		state.week.tutorial[str(lesson.id)] = {} if str(lesson.id) == keep else {"done": true}


func _press(node_name: String) -> void:
	var button := _node(node_name) as BaseButton
	_check(button != null, "botão %s visível" % node_name)
	if button != null:
		button.pressed.emit()
	await _wait(0.5)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", str(load("res://scripts/util/build_info.gd").call("data_dir")) + "tutorial_minigame_descartavel.json")
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/helpers/week_story_clock.gd"))
	state.call("set_clock", 1792411200.0)
	state.call("reset")
	state.call("_count", "arrival_box")
	state.call("finish_week_arrival")
	state.call("finish_home_tour")
	state.get("week").tutorial["arrival"] = {"done": true}
	Motion.reduced = true
	state.progress.seen["intro"] = true
	state.call("finish_fishing_tutorial")
	state.call("finish_album_tutorial")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await _wait(1.5)

	# 1. Carroça depois da primeira entrega: o destaque pega "À venda" e a lista.
	_until("week_cart_order", "cart")
	state.call("_count", "cart_delivery")
	state.set("coins", 200)
	await _wait(0.6)
	_clear_modals()
	root.get_node("Events").world_requested.emit("farm", "week_cart")
	await _wait(1.8)
	_clear_modals()
	await _wait(0.8)
	print("  carroça: ", _guide())
	_check(_guide() == ["cart", 2], "carroça: passo dos itens à venda")
	await _save("a_carroca_a_venda")
	root.get_node("Events").sheet_close_requested.emit()
	await _wait(0.6)

	# 2. Bolinha: a fala vai embaixo da área do arremesso.
	_until("week_fetch", "fetch")
	await _wait(0.6)
	_clear_modals()
	load("res://scripts/ui/yard_play.gd").call("open")
	await _wait(1.0)
	_clear_modals()
	load("res://scripts/ui/play_box.gd").call("current").call("play_stage", 0)   # a Bolinha é a primeira fase do caminho
	await _wait(1.0)
	print("  bolinha: ", _guide())
	_check(_guide()[0] == "fetch", "bolinha: guia do Buscar")
	await _save("b_bolinha")
	var yard := _node("YardPlay")
	if yard != null:
		await _press("YardExit")
	await _wait(0.6)

	# 3. Inventar: o tipo de prato com guia; com o Cozinhar junto aberto o guia some.
	_until("week_invent", "invent")
	state.call("dev_give_ingredients")
	state.call("dev_grant_upgrade", "stove")
	state.set("coins", 200)
	await _wait(0.6)
	_clear_modals()
	root.get_node("Events").world_requested.emit("house", "")
	await _wait(1.6)
	_clear_modals()
	var room: Node = main.find_child("World_house", true, false)
	var panel: Variant = load("res://scripts/ui/cook_panel.gd").call("open", room, "stove")
	await _wait(1.0)
	_check(panel != null, "fogão aberto")
	if panel != null:
		panel.call("_open_invent")
	await _wait(0.8)
	print("  inventar: ", _guide())
	_check(_guide() == ["invent", 1], "Inventar: escolher o tipo")
	await _save("c_inventar_tipo")
	load("res://scripts/ui/cook_together.gd").call("open", main, {"name": "Papinha", "output": "carrot", "items": {"pumpkin": 1, "corn": 1}, "check": Callable(), "cook": func(_stars: int, _together: bool) -> void: pass, "on_done": Callable()})
	await _wait(1.2)
	print("  cozinhar junto: ", _guide())
	_check(_guide()[0] != "invent", "Cozinhar junto aberto: sem o guia do Inventar por cima")
	await _save("d_cozinhar_junto")
	if panel != null:
		pass

	print("TUTORIAL MINIGAME SHOTS: ", "OK" if failures == 0 else "FALHAS %d" % failures)
	quit(0 if failures == 0 else 1)
