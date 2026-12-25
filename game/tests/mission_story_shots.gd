extends SceneTree
## Prancha da história: cada passo principal (com a missão do personagem junto) como a tela de Missões o mostra, com o
## destino do Ir. NÃO é teste. Uso: `-s res://tests/mission_story_shots.gd -- --from=1 --to=17 --out=historia`
## → `build/missoes_jogo/<out>/NN_<id>.png` e `passos.json` (frase, prêmio, pessoa e destino de cada um).

var state: Node
var db: Node
var board: GDScript
var page: Control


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
	db = root.get_node("Database")
	board = load("res://scripts/ui/quest_board.gd")
	load("res://scripts/ui/motion.gd").set("reduced", true)
	var first := int(_arg("from", "1"))
	var last := int(_arg("to", "17"))
	var folder := ProjectSettings.globalize_path("res://").path_join("../build/missoes_jogo").path_join(_arg("out", "historia"))
	DirAccess.make_dir_recursive_absolute(folder)
	if first >= 12:
		state.dev_start_praca()
		if first > 12:
			state.dev_jump_to_chapter(first - 1)
	else:
		state.reset()
		state.finish_week_arrival()
		state.finish_home_tour()
		if first > 1:
			state.dev_jump_to_chapter(first - 1)
			state.finish_food_lesson()
	page = load("res://scripts/ui/mission_page.gd").new()
	root.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _frames(6)
	var rows: Array = []
	var number := 0
	for chapter in range(first, last + 1):
		for id: String in state.progress.main_quests(chapter):
			number += 1
			if not state.progress.claimed_quests.has(id):
				_calm()
				board.call("follow", "")
				page.call("_open")
				await _frames(3)
				var entry: Dictionary = board.call("story")
				var row := {"n": number, "chapter": chapter, "id": id, "quest": entry.get("quest", ""), "npc": entry.get("npc", ""), "steps": []}
				for step: Dictionary in entry.get("steps", []):
					(row.steps as Array).append({"text": step.text, "need": step.need, "have": step.have,
						"go": str(board.call("target", entry, step.index))})
				row["rewards"] = str(entry.get("rewards", {}))
				row["talk"] = entry.get("talk", "")
				row["people"] = board.call("people")
				rows.append(row)
				root.get_texture().get_image().save_png(folder.path_join("%03d_%s_fala.png" % [number, id]))
				for turn in 4:
					if bool(page.call("_talking", entry)):
						page.call("_on_more")
						await _frames(2)
				root.get_texture().get_image().save_png(folder.path_join("%03d_%s.png" % [number, id]))
			state.dev_complete_quest(id)
			if id == "first_meal":
				state.finish_food_lesson()
			await _frames(1)
	var file := FileAccess.open(folder.path_join("passos.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(rows, " "))
	file.close()
	print("mission_story_shots: ", rows.size(), " passos em ", folder)
	quit()


## Só o pedido da história: sem prêmio, caixinha nem novidade esperando.
func _calm() -> void:
	while not state.chapter_box().is_empty() or not state.prizes_waiting().is_empty():
		state.take_prizes()
		state.open_chapter_box()
	state.news.clear()


func _frames(count: int) -> void:
	for i in count:
		await process_frame
	await RenderingServer.frame_post_draw
