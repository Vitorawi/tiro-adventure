extends SceneTree
## O mapa vivo com movimento: abre na roda de nuvens, o Tirinho corre até o lugar, a festa de lugar novo,
## os avisos com o desenho certo e o botão do alto.

var failures := 0
var main: Control
var worlds: Control
var map: Control
var state: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("WORLD_MAP: " + message)


func frames(count := 4) -> void:
	for i in count: await process_frame


func until(ready: Callable, limit := 5.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(limit * 1000.0)
	while not ready.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return ready.call()


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func _phase() -> int:
	return int(map.get("phase"))


func _card(id: String) -> Button:
	return map.find_child("WorldCard_" + id, true, false)


func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	Motion.reduced = false
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	root.size = Vector2i(360, 780)
	await frames()
	state.call("dev_start_praca")
	_hide_modals()
	worlds = main.find_child("WorldsScreen", true, false)
	map = worlds.get_node("%MapView")
	main.call("show_screen", &"map")
	await frames()
	await _open_and_run()
	await _party()
	await _news()
	await _button()
	await _let_go()
	print("WORLD_MAP TEST: ", "PASS" if failures == 0 else "FAIL")
	main.queue_free()
	await process_frame
	quit(1 if failures else 0)


func _open_and_run() -> void:
	var phases: Dictionary = (map.get_script() as GDScript).get_script_constant_map().Phase
	var room: Control = worlds.get_node("%WorldHolder")
	check(map.get_child_count() == 0, "o mapa só se monta quando é aberto")
	worlds.call("show_map")
	check(_phase() == phases.OPENING and worlds.call("is_map_open"), "abre com a roda de nuvens")
	await frames(2)
	check(room.visibility_layer != 0, "a sala ainda aparece enquanto a roda fecha")
	check(await until(func() -> bool: return _phase() == phases.OPEN), "termina de abrir")
	await frames(2)
	check(room.visibility_layer == 0, "coberta, a sala deixa de ser desenhada")
	check(state.get("progress").seen.has("map:ready"), "na primeira vez ninguém faz festa: os lugares de sempre só ficam anotados")
	check(not (_card("farm").call("is_opening") as bool), "o Sítio já aparece aberto")
	var from := str(worlds.get("current_world"))
	var goal := "farm" if from != "farm" else "house"
	_card(goal).pressed.emit()
	check(_phase() == phases.RUNNING and worlds.get("current_world") == from, "o Tirinho corre antes de a sala trocar")
	_card(from).pressed.emit()
	check(str(map.get("_goal")) == goal, "outro toque no meio da corrida não muda o caminho")
	check(await until(func() -> bool: return worlds.get("current_world") == goal), "chega no lugar")
	check(worlds.call("is_traveling"), "a viagem dura até a roda abrir de novo")
	check(room.visibility_layer != 0, "a sala nova aparece por baixo das nuvens")
	check(await until(func() -> bool: return not map.visible), "o mapa sai de cima")
	check(not worlds.call("is_traveling") and not worlds.call("is_map_open"), "viagem terminada")
	worlds.call("show_map")
	(map.find_child("CloseSelector", true, false) as Button).pressed.emit()
	check(await until(func() -> bool: return not map.visible), "Voltar fecha, mesmo ainda abrindo")
	check(worlds.get("current_world") == goal and room.visibility_layer != 0, "e continua no mesmo lugar, à vista")


func _party() -> void:
	state.get("progress").claimed_quests["park_leash"] = true
	state.get("progress").stats["leash_training"] = 1
	state.call("_changed")
	_hide_modals()
	worlds.call("show_map")
	await frames()
	check(not _card("park").disabled and _card("park").call("is_opening"), "lugar que abriu espera a pessoa ver o cadeado cair")
	check((_card("park").find_child("WorldLock", true, false) as Control).visible, "o cadeado ainda está lá")
	check(await until(func() -> bool: return not _card("park").call("is_opening"), 8.0), "o lugar se abre")
	check(not (_card("park").find_child("WorldLock", true, false) as Control).visible, "sem cadeado depois da festa")
	map.call("dismiss")
	await frames()
	worlds.call("show_map")
	await frames()
	check(not _card("park").call("is_opening"), "a festa é uma vez só")


func _news() -> void:
	var notices := func(part: String) -> Control: return map.find_child("Notice_farm_" + part, true, false)
	var plots: Array = state.get("plots")
	plots[0].crop = ""
	state.get("finds").worlds["farm"] = {"pending": 0, "next_at": state.call("now") + 99999, "seed": 1, "spot": 0, "dug": 0}
	state.call("_changed")
	await frames()
	plots[0] = {"crop": "carrot", "planted_at": 1.0, "ready_at": 2.0}
	state.call("_changed")
	await create_timer(1.2).timeout
	var ready: Control = notices.call("ready")
	check(ready != null, "planta pronta vira aviso verde em cima do Sítio")
	if ready:
		check(str(ready.get("_word")) in ["Colher", "Pegar"], "o aviso diz o que fazer: " + str(ready.get("_word")))
		var picture := ready.find_child("WorldStatus_collections", true, false) as TextureRect
		check(picture != null and picture.texture != null, "e mostra o desenho da planta")
	state.get("finds").worlds["farm"].pending = 1
	map.call("refresh", str(worlds.get("current_world")))
	ready = notices.call("ready")
	var mound := ready.find_child("WorldStatus_finds", true, false) as TextureRect if ready else null
	check(mound != null and mound.texture != null, "montinho para cavar tem o desenho dele")
	for notice: Node in map.find_children("Notice_*", "Button", true, false):
		for picture: TextureRect in notice.find_children("WorldStatus_*", "TextureRect", true, false):
			check(picture.texture != null, "aviso sem desenho: %s/%s" % [notice.name, picture.name])


func _button() -> void:
	worlds.call("close_map")
	await until(func() -> bool: return not map.visible)
	worlds.call("enter", "house")
	await until(func() -> bool: return not worlds.call("is_traveling"))
	await create_timer(1.1).timeout
	var button: Button = worlds.get_node("%MapButton")
	check(button.text == "Casa" and button.is_visible_in_tree(), "o botão diz onde a pessoa está")
	check(button.get("_news") != null, "e mostra que há coisa pronta em outro lugar")
	check(button.get_global_rect().size.x >= 44.0 and button.get_global_rect().size.y >= 44.0, "alvo de toque grande")
	button.pressed.emit()
	check(worlds.call("is_map_open"), "o botão abre o mapa")
	map.call("dismiss")
	await frames()


func _let_go() -> void:
	map.call("forget")
	await frames()
	check(map.get_child_count() == 0, "longe do mapa, os desenhos saem da memória")
	worlds.call("show_map")
	await frames()
	check(_card("farm") != null and worlds.call("is_map_open"), "e ele se monta de novo")
	map.call("dismiss")
