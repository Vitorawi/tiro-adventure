extends SceneTree
## Filmes do caminho e do prêmio (M3), um PNG a cada 33 ms: a ida e a volta do Ir, Pegar um e três (faixa e tela), Dar e a
## caixinha. NÃO é teste: serve para olhar quadro a quadro e montar a tira ao lado da do protótipo.
##   & $env:GODOT_BIN --path game --resolution 360x780 --fixed-fps 30 -s res://tests/mission_motion_shots.gd -- --out=m3 [--only=ida]
## PNGs em build/screenshots/<out>/<largura>/<cena>/NNN.png

var state: Node
var main: Control
var page: Control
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
	folder = ProjectSettings.globalize_path("res://").path_join("../build/screenshots").path_join(_arg("out", "m3")).path_join(str(root.size.x))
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
	for key: String in ["ui:prize_hand:1", "ui:prize_hand:2", "ui:prize_hand:3", "ui:missions_hand"]:
		state.progress.seen[key] = true
	state.set("coins", 308)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await _wait(1.0)
	_shell()
	for case: Callable in [ida, volta, faixa1, faixa3, tela1, tela3, caixinha, dar]:
		if only == "" or String(case.get_method()) in only.split(","):
			await case.call()
	print("mission_motion_shots: ", folder)
	quit()


func _shell() -> void:
	main.set("_modal_queue", [] as Array[Callable])
	for member: String in ["_celebration", "_growth_ceremony", "_welcome", "_walk_result"]:
		main.get(member).hide()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _show(screen: StringName) -> void:
	_shell()
	for entry: Dictionary in load("res://scripts/ui/quest_board.gd").call("requests"):
		state.progress.seen["talk:" + str(entry.key)] = true
	if screen == &"map":
		root.get_node("Events").world_requested.emit("farm", "")
		await _wait(2.2)
	else:
		main.call("show_screen", screen)
		await _wait(1.4)
	page = main.find_child("MissionPage", true, false)


func _calm() -> void:
	while not state.chapter_box().is_empty() or not state.prizes_waiting().is_empty():
		state.take_prizes()
		state.open_chapter_box()
	state.news.clear()
	state.call("_changed")
	await _wait(0.4)


func _prize(id: String, npc: String, rewards: Dictionary, bone: bool = false) -> void:
	state.call("_queue_prize", {"id": id, "npc": npc, "bone": bone, "main": "week_hen" if bone else "", "chapter": state.progress.chapter_index() if bone else 0, "rewards": rewards})
	state.call("_changed")


func _tap(node_name: String, host: Node = main) -> void:
	var node := host.find_child(node_name, true, false) as Control
	if node == null or not node.is_visible_in_tree():
		push_error("FILME: %s não está à vista" % node_name)
		return
	_tap_at(node.get_global_rect().get_center())


func _tap_at(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)


func _strip_button() -> void:
	var step: Control = main.find_child("NextStep", true, false)
	_tap_at((step.get("strip").call("button_rect") as Rect2).get_center())


## `frames` quadros; `taps` = {quadro: o que fazer}.
func _film(id: String, frames: int, taps: Dictionary = {}) -> void:
	var path := folder.path_join(id)
	DirAccess.make_dir_recursive_absolute(path)
	OS.delay_msec(600)  # as travas de toque duplo contam o tempo de verdade
	for i in frames:
		if taps.has(i):
			(taps[i] as Callable).call()
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path.path_join("%03d.png" % i))


func ida() -> void:
	await _calm()
	await _show(&"pet")
	await _show(&"tasks")
	await _film("ida", 27, {1: _tap.bind("BalloonGo", page)})
	await _wait(1.0)


func volta() -> void:
	await _calm()
	await _show(&"map")
	await _film("volta", 27, {1: main.show_screen.bind(&"tasks")})
	await _wait(1.0)


func faixa1() -> void:
	await _calm()
	await _show(&"map")
	_prize("filme:1", "bloblo", {"coins": 15, "items": {"egg": 2}}, true)
	await _wait(1.5)
	await _film("faixa1", 150, {1: _strip_button})


func faixa3() -> void:
	await _calm()
	await _show(&"pet")
	_three("a")
	await _wait(1.5)
	await _film("faixa3", 170, {1: _strip_button})


func _three(tag: String) -> void:
	_prize("filme:%s1" % tag, "bloblo", {"coins": 15}, true)
	_prize("filme:%s2" % tag, "lais", {"coins": 40, "items": {"carrot": 3}})
	_prize("filme:%s3" % tag, "merchant", {"coins": 10, "items": {"egg": 1}})


func tela1() -> void:
	await _calm()
	await _show(&"pet")
	_prize("filme:4", "bloblo", {"coins": 15, "items": {"egg": 2}}, true)
	await _show(&"tasks")
	await _film("tela1", 130, {1: _tap.bind("BalloonGo", page)})


func tela3() -> void:
	await _calm()
	await _show(&"pet")
	_three("b")
	await _show(&"tasks")
	await _film("tela3", 150, {1: _tap.bind("BalloonGo", page)})


## Um pedido de entrega já com o que ele quer.
func dar() -> void:
	await _calm()
	await _show(&"pet")
	var board: GDScript = load("res://scripts/ui/quest_board.gd")
	var found := ""
	for chapter: int in [3, 7, 10, 20]:
		if state.progress.chapter_index() < chapter:
			state.dev_jump_to_chapter(chapter)
		for id: String in state.progress.active_steps().values():
			for goal: Dictionary in root.get_node("Database").quests[id].goals:
				if goal.type == "deliver" and found == "":
					found = id
		if found != "":
			break
	await _calm()
	if found == "":
		print("FILME: nenhum pedido de entrega aberto")
		return
	for goal: Dictionary in root.get_node("Database").quests[found].goals:
		if goal.type == "deliver":
			state.inventory.add(str(goal.key), int(goal.target))
		else:
			state.progress.stats[goal.key] = 99
	state.call("_changed")
	board.follow("quest:" + found)
	await _show(&"tasks")
	page.call("show_request", "quest:" + found)
	await _wait(0.8)
	await _film("dar", 130, {1: _tap.bind("BalloonGo", page)})


## O último ossinho do capítulo e a caixinha, na faixa.
func caixinha() -> void:
	await _calm()
	await _show(&"pet")
	var chapter: int = state.progress.chapter_index() + 1
	state.call("_queue_prize", {"id": "filme:9", "npc": "bloblo", "bone": true, "main": "x", "chapter": chapter, "rewards": {"coins": 10}})
	state.call("_queue_prize", {"id": "chapter:%d" % chapter, "kind": "chapter", "chapter": chapter, "npc": "bloblo",
		"rewards": {"coins": 30, "items": {"egg": 2}}})
	state.call("_changed")
	await _wait(1.5)
	await _film("caixinha", 330, {1: _strip_button, 170: _tap_at.bind(Vector2(root.size) / 2.0)})
