extends SceneTree
## Capturas da caixa de sementes. NÃO é teste.
## Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/seed_box_shots.gd
## PNGs em build/screenshots/seed_box/box_<largura>x<altura>_<tela>.png. Não grava o save pessoal.

var state: Node
var database: Node
var main: Control
var farm: Control
var box_script: Script
var real_crops: Dictionary
var folder := "res://../build/screenshots/seed_box/"


func _initialize() -> void:
	_run.call_deferred()
	create_timer(300).timeout.connect(func() -> void: quit(1))


func status(index: int) -> String:
	return state.call("plot_status", index)


func box() -> Control:
	return box_script.call("current") as Control


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(shot_name: String, delay: float = 0.8) -> void:
	await wait(delay)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "box_%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])
	var current := box()
	if current:
		var node := current.find_child("Box", true, false) as Control
		print("[%s] caixa %s tela %s marca=%s página=%s" % [shot_name, node.get_global_rect(), root.get_visible_rect().size, current.get("aim"), current.get("page")])


func hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


## Sítio com `plots` canteiros e as sementes pedidas (`seeds`) já descobertas.
func scene(plots: int, seeds: Array, everything: bool = false) -> void:
	var current := box()
	if current:
		current.call("close", true)
	database.set("crops", real_crops)
	state.call("reset")
	var progress: Object = state.get("progress")
	progress.seen["intro"] = true
	progress.seen["npc_intro:bloblo"] = true
	if everything:
		state.call("dev_unlock_everything")
	progress.claimed_quests["growth_1_puppy"] = true
	state.call("_grant_upgrade", "farm")
	for seed: String in seeds:
		progress.count("buy:week_%s_seed" % seed)
	state.call("_mark_all_seen")
	state.set("unlocked_plots", plots)
	state.set("coins", 500)
	(state.get("inventory") as RefCounted).call("from_dict", {})
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await wait(0.6)
	hide_modals()
	farm = main.find_child("World_farm", true, false)
	farm.call("recenter")
	if everything:
		await wait(2.5)
	hide_modals()
	var list: Array = state.get("plots")
	for i in list.size():
		list[i] = {"crop": "", "ready_at": 0.0}
	state.call("_changed")
	await wait(0.5)


func open(index: int = 0, focus: String = "") -> Control:
	farm.call("close_tray")
	return box_script.call("open", farm, index, focus) as Control


## Enquanto a sala não enquadra sozinha os canteiros (`frame_plots`), sobe a câmera só para a captura.
func expose() -> void:
	var current := box()
	var top: float = current.call("screen_top")
	var low := 0.0
	for index: int in farm.call("plot_indices"):
		if status(index) != "locked":
			low = maxf(low, (farm.call("world_to_screen", farm.call("plot_center", index)) as Vector2).y)
	if low > top - 8.0:
		print("  (câmera subida à mão: ", low - top + 24.0, ")")
		farm.call("scroll_by", Vector2(0, low - top + 24.0))


## Deixa `count` culturas na horta comum (as inventadas usam o desenho de uma de verdade).
func many(count: int) -> void:
	var crops: Dictionary = {}
	var items: Dictionary = database.get("items")
	for id: String in real_crops:
		var data: Dictionary = (real_crops[id] as Dictionary).duplicate(true)
		data.erase("greenhouse")
		data.erase("requirements")
		crops[id] = data
	var names := ["Alface", "Ervilha", "Pepino", "Tomate", "Repolho", "Pimentão", "Beterraba", "Brócolis", "Couve-flor", "Girassol", "Melão", "Framboesa", "Abacaxi"]
	for i in count - crops.size():
		var id := "fake_%02d" % i
		var data: Dictionary = (crops.carrot as Dictionary).duplicate(true)
		data["seconds"] = 200 + 700 * i
		data.erase("early_seconds")
		crops[id] = data
		var item: Dictionary = (items.carrot as Dictionary).duplicate(true)
		item["name"] = names[i % names.size()]
		items[id] = item
	database.set("crops", crops)


func mouse(kind: String, at: Vector2) -> void:
	if kind == "motion":
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		return
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = kind == "press"
	button.button_mask = MOUSE_BUTTON_MASK_LEFT if button.pressed else 0
	button.position = at
	button.global_position = at
	root.push_input(button, true)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "seed_box_descartavel.json"))
	state = root.get_node("GameState")
	database = root.get_node("Database")
	box_script = load("res://scripts/ui/seed_box.gd")
	real_crops = database.get("crops")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(1.5)
	hide_modals()

	# Três: cenoura, batata e a próxima (trancada).
	await scene(6, [])
	open()
	await wait(0.6)
	expose()
	await shot("a_tres")
	box().call("pick", "carrot")
	await shot("a2_plantando", 0.16)
	await shot("a3_plantou", 0.9)
	box().call("close")
	await shot("a4_fechando", 0.15)
	await shot("a5_fechada", 1.2)

	# Onze culturas: duas páginas; pedido com rosto na segunda.
	await scene(6, ["pumpkin", "zucchini", "watermelon"])
	many(11)
	var quests: Dictionary = database.get("quests")
	quests["_seed_wish"] = {"kind": "main", "chapter": state.get("progress").chapter_index(), "order": -100, "npc": "bloblo", "name": "Teste",
		"goals": [{"type": "stat", "key": "harvest:sweet_potato", "target": 99}], "rewards": {}}
	open()
	await wait(0.6)
	expose()
	await shot("b_pedido")
	box().call("turn", 0)
	await shot("b2_passando", 0.1)
	await shot("b3_onze", 0.8)
	quests.erase("_seed_wish")
	box().call("close", true)

	# Muitas.
	await scene(9, [])
	many(24)
	open()
	await wait(0.6)
	expose()
	await shot("c_muitas")
	box().call("turn", 1)
	await shot("c2_pagina2")
	box().call("turn", 3)
	await shot("c3_ultima")

	# Puxando a planta para a horta.
	await scene(9, ["pumpkin", "zucchini", "watermelon"])
	open()
	await wait(0.9)
	expose()
	await wait(0.4)
	box().call("turn", 0, false)
	var tile := box().call("card", "carrot") as Control
	var from := tile.get_global_rect().get_center()
	mouse("press", from)
	await wait(0.1)
	await shot("d0_apertado", 0.1)
	mouse("motion", from - Vector2(0, 30))
	var last := from
	for index in [0, 1, 4]:
		last = farm.call("world_to_screen", farm.call("plot_center", index)) as Vector2
		mouse("motion", last)
		await wait(0.12)
	await shot("d_puxando", 0.3)
	mouse("release", last)
	await shot("d2_semeou", 0.8)
	box().call("close", true)

	# O guia da vovó apontando o cartão.
	await scene(6, [])
	var progress: Object = state.get("progress")
	progress.claimed_quests.erase("growth_1_puppy")
	print("FIM")
	quit(0)
