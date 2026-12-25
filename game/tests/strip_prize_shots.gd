extends SceneTree
## Fotos da faixa ligada ao jogo, nas abas Tiro, Mapa e Missões, em cada coisa que ela diz. NÃO é teste.
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/strip_prize_shots.gd -- --out=m1b [--only=pronta]
## PNGs em build/screenshots/<out>/<largura>/. Falha alto se a faixa encosta na pílula do mundo ou nos rostos.

var state: Node
var main: Control
var strip: Control
var folder := ""
var only := ""


func _initialize() -> void:
	_run.call_deferred()


func _arg(name: String, fallback: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--%s=" % name):
			return argument.get_slice("=", 1)
	return fallback


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	only = _arg("only", "")
	folder = ProjectSettings.globalize_path("res://").path_join("../build/screenshots").path_join(_arg("out", "m1b")) \
		.path_join(str(root.size.x))
	DirAccess.make_dir_recursive_absolute(folder)
	state.reset()
	state.finish_week_arrival()
	state.finish_home_tour()
	state.dev_jump_to_chapter(4)
	state.dev_set_phase("puppy")
	state.finish_food_lesson()
	for lesson: Dictionary in root.get_node("Database").week_tutorials:
		state.week.tutorial[lesson.id] = {"done": true}
	for phase: String in state.growth.ceremonies:
		state.growth.ceremonies[phase].seen = true
	for npc: String in root.get_node("Database").npcs:
		state.progress.seen["npc_intro:" + npc] = true
	state.set("coins", 308)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await _wait(1.0)
	main.set("_modal_queue", [] as Array[Callable])
	for member: String in ["_celebration", "_growth_ceremony", "_welcome", "_walk_result"]:
		main.get(member).hide()
	strip = main.find_child("NextStep", true, false)
	_calm()
	await _both("pedido")
	state.call("_queue_prize", {"id": "foto:1", "npc": "bloblo", "bone": true, "main": "week_hen", "chapter": 5, "rewards": {"coins": 15}})
	state.call("_changed")
	await _both("pronta")
	state.call("_queue_prize", {"id": "foto:2", "npc": "lais", "rewards": {"coins": 40, "items": {"carrot": 3}}})
	state.call("_queue_prize", {"id": "foto:3", "npc": "merchant", "rewards": {"coins": 10, "items": {"egg": 1}}})
	state.call("_changed")
	await _both("varias")
	_calm()
	# Um capítulo ainda não pago (o atalho DEV já pagou as caixinhas anteriores).
	state.call("_queue_prize", {"id": "chapter:6", "kind": "chapter", "chapter": 6, "npc": "bloblo", "rewards": {}})
	state.call("_changed")
	await _both("caixinha")
	_calm()
	state.news.append("chapter:5")
	state.call("_changed")
	await _both("novidade")
	_calm()
	state.inventory.add("chew_ring", 1)
	state.call("_changed")
	await _both("presente")
	print("strip_prize_shots: ", folder)
	quit()


func _both(id: String) -> void:
	if only != "" and only != id:
		return
	for screen: StringName in [&"pet", &"map", &"tasks"]:
		if screen == &"map":
			root.get_node("Events").world_requested.emit("farm", "")
			await _wait(1.8)
		else:
			main.call("show_screen", screen)
			await _wait(1.1)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("%s_%s.png" % [id, screen]))
		if screen == &"map" and strip.visible:
			var mine: Rect2 = strip.get_global_rect()
			for other: String in ["MapButton", "PlacesButton"]:
				var node := main.find_child(other, true, false) as Control
				if node != null and node.is_visible_in_tree() and node.get_global_rect().intersects(mine):
					push_error("FAIXA encosta em %s (%s)" % [other, id])


func _calm() -> void:
	while not state.chapter_box().is_empty() or not state.prizes_waiting().is_empty():
		state.take_prizes()
		state.open_chapter_box()
	state.news.clear()
	state.call("_changed")


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
