extends SceneTree
## Capturas da tela de Missões dentro do jogo (HUD e abas de verdade). NÃO é teste.
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/mission_page_shots.gd -- --out=missoes_jogo/pagina
## Os nomes 01…15 usam os dados das fotos-alvo (`helpers/mission_stage.gd`) na própria página; os "jogo_*" são
## estados reais do save. Saída em build/<out>/<largura>x<altura>/. Prancha: py -I build/missoes_jogo/prancha_pagina.py

var state: Node
var events: Node
var main: Control
var screen: Control
var page: Control
var folder := ""
var only: PackedStringArray = []  # --only=04_hoje,15_feito
var phase := "puppy"               # --phase=teething (o Tiro muda de desenho)


func _initialize() -> void:
	_run.call_deferred()


func frames(count: int = 4) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	load("res://scripts/ui/motion.gd").set("reduced", true)
	var out := "missoes_jogo/pagina"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
		elif arg.begins_with("--phase="):
			phase = arg.trim_prefix("--phase=")
	await frames()
	var size := DisplayServer.window_get_size()  # a tela lógica segue 360 de largura
	folder = ProjectSettings.globalize_path("res://../build/") + "%s/%dx%d/" % [out, size.x, size.y]
	DirAccess.make_dir_recursive_absolute(folder)
	state.reset()
	state.finish_week_arrival()
	state.finish_home_tour()
	state.dev_jump_to_chapter(2)  # HUD completo (moedas e as quatro abas), como nas fotos
	state.dev_set_phase(phase)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames(8)
	screen = main.find_child("TasksScreen", true, false)
	await _targets()
	if only.is_empty():
		await _real()
	print("capturas em ", folder)
	quit()


func _clear() -> void:
	events.sheet_close_requested.emit()
	main.set("_modal_queue", [] as Array[Callable])
	for member: String in ["_celebration", "_growth_ceremony", "_welcome", "_walk_result"]:
		if main.get(member) != null:
			main.get(member).hide()
	for node: Node in main.find_children("*", "", true, false):
		var script := node.get_script() as Script
		if script != null and script.resource_path.ends_with("week_tutorial.gd"):
			node.process_mode = Node.PROCESS_MODE_DISABLED
			node.set("visible", false)


func _open() -> void:
	_clear()
	main.call("show_screen", &"tasks")
	await frames()
	page = screen.find_child("MissionPage", true, false)


func _shot(shot_name: String) -> void:
	await frames(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder + shot_name + ".png")


## Os dados das fotos-alvo postos direto na página (o jogo não mexe nela enquanto isso).
func _targets() -> void:
	await _open()
	events.state_changed.disconnect(Callable(page, "_queue"))
	var stage: GDScript = load("res://tests/helpers/mission_stage.gd")
	var art: GDScript = load("res://scripts/ui/quest_art.gd")
	for id: String in stage.get("NAMES"):
		if not only.is_empty() and not id in only:
			continue
		var data: Dictionary = stage.call("scene", id)
		var mid: String = data.mid
		var texture: Texture2D = null
		if mid == "news":
			texture = load("res://assets/sprites/ui/missions/open_praca.png")
		elif mid != "tiro":
			texture = art.call("person", mid)
		page.set("_npc", mid)
		page.call("_set_mid", mid, texture, true)
		page.get("_faces").call("set_people", data.faces)
		page.get("_faces").call("select", data.selected)
		page.get("_balloon").set("visible", false)
		page.call("_set_balloon", data.content, "enter")
		page.get("_road").call("set_road", data.road[0], data.road[1], data.road[2], data.road[3])
		page.call("_set_rays", data.win)
		await _shot(id)
	events.state_changed.connect(Callable(page, "_queue"))
	main.call("show_screen", &"pet")
	await frames()


## Estados de verdade, para ver a tela como o jogador vê.
func _real() -> void:
	for chapter: int in [1, 3, 16]:
		state.reset()
		state.dev_jump_to_chapter(chapter - 1)
		if chapter >= 12:
			state.dev_set_phase("teething")
		state.news.clear()
		state.take_prizes()
		await frames()
		await _open()
		await _shot("jogo_cap%02d" % chapter)
		main.call("show_screen", &"pet")
		await frames()
	state._queue_prize({"id": "shot:a", "npc": "lais", "rewards": {"coins": 7}})
	state._changed()
	await frames()
	await _open()
	await _shot("jogo_pronta")
	main.call("show_screen", &"pet")
	state.take_prizes()
	state.news.assign(["chapter:11"])
	state._changed()
	await frames()
	await _open()
	await _shot("jogo_novidade")
