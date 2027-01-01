extends SceneTree
## Régua das missões do começo até Dentinhos: para cada passo da história, a aba Missões e onde o Ir leva.
## xvfb-run -a godot --path game --resolution 360x780 -s res://tests/quest_clarity_shots.gd -- [--from=2] [--to=11] [--out=missoes_claras] [--only=week_soup]

const QUIET := ["week_tutorials"]

var state: Node
var db: Node
var main: Node
var folder := ""


func _initialize() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)  # a conversa da Laís tem teste próprio (path_guide_test)
	_run.call_deferred()


func _arg(name: String, fallback: String) -> String:
	for text: String in OS.get_cmdline_user_args():
		if text.begins_with("--%s=" % name):
			return text.get_slice("=", 1)
	return fallback


func _run() -> void:
	await process_frame
	state = root.get_node("GameState")
	db = root.get_node("Database")
	folder = ProjectSettings.globalize_path("res://../build/screenshots/%s/" % _arg("out", "missoes_claras"))
	DirAccess.make_dir_recursive_absolute(folder)
	var only := _arg("only", "")
	for chapter in range(int(_arg("from", "2")), int(_arg("to", "11")) + 1):
		for id: String in state.progress.main_quests(chapter):
			if only != "" and id not in only.split(","):
				continue
			for index in (db.quests[id].goals as Array).size():
				await _step(id, index)
	quit()


func _step(id: String, index: int) -> void:
	state.reset()
	state.progress.seen["intro"] = true
	var before := ""
	for chapter in range(1, int(db.quests[id].chapter) + 1):
		for other: String in state.progress.main_quests(chapter):
			if other == id:
				break
			before = other
	if int(db.quests[id].chapter) > 1:
		state.dev_set_phase("puppy")
	if before != "":
		state._dev_complete_quest(before)
	state.take_prizes()
	state.news.clear()
	for i in index:
		_do(db.quests[id].goals[i])
	state.dev_week_hour(9)
	if main != null:
		main.free()
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.8).timeout
	var board: GDScript = load("res://scripts/ui/quest_board.gd")
	var entry: Dictionary = board.call("story")
	print("%s/%d ativo=%s passo=%s destino=%s" % [id, index, state.progress.current_main_quest(), entry.get("now"), board.call("target", entry)])
	var tag := "%02d_%02d_%s_%d" % [int(db.quests[id].chapter), int(db.quests[id].order), id, index]
	main.call("show_screen", &"tasks")
	await _shot(tag + "_a", 2.2)
	load("res://scripts/ui/quest_actions.gd").call("go", entry)
	await _shot(tag + "_b", 3.2)


## Cumpre um objetivo só na conta, para ver o seguinte.
func _do(goal: Dictionary) -> void:
	var key := str(goal.key)
	match str(goal.type):
		"stat":
			if key.begins_with("path_"):
				state._dev_path(key, int(goal.target))
			else:
				state.progress.stats[key] = int(state.progress.stats.get(key, 0)) + int(goal.target)
		"plots":
			while state.unlocked_plots.size() < int(goal.target):
				state.unlocked_plots.append(state.unlocked_plots.size())
		"cart_dish":
			state.inventory.add("vegetable_soup", 1)


func _shot(name: String, seconds: float) -> void:
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder + name + ".png")
