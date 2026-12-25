extends SceneTree
## Missões por pessoa: um rosto por quem pede, trocar de pessoa, prêmio avisado no rosto e as coisas do dia e da semana.
var failures := 0
var main: Control
var page: Control
var state: Node
var board: GDScript

func _initialize() -> void:
	_run.call_deferred()
	create_timer(200).timeout.connect(func() -> void: quit(1))

func frames() -> void:
	for i in 5: await process_frame

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("TASK GROUPS: " + message)

func clear_modals() -> void:
	main.set("_modal_queue", [] as Array[Callable])
	for member: String in ["_celebration", "_welcome", "_growth_ceremony", "_walk_result"]:
		var modal: CanvasLayer = main.get(member)
		if modal: modal.hide()
	main.find_child("Toast", true, false).hide()

func capture(id: String) -> void:
	if "--screenshots" not in OS.get_cmdline_user_args(): return
	clear_modals()
	await create_timer(0.2).timeout
	await frames()
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/tasks_groups")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join("%s_%d.png" % [id, root.size.x]))

func shown() -> Dictionary:
	return page.get("_content")

## Tudo o que está aberto aparece: rostos e balão dentro da tela, alvo de dedo.
func fits(context: String) -> void:
	var screen := page.get_global_rect()
	var balloon := page.find_child("MissionBalloon", true, false) as Control
	check(balloon.visible and screen.grow(1.0).encloses(balloon.get_global_rect()), context + ": balão inteiro")
	for npc: String in board.call("people"):
		var tile := page.find_child("Face_" + npc, true, false) as Control
		if (page.find_child("MissionFaces", true, false) as Control).visible:
			check(tile != null and tile.is_visible_in_tree() and screen.grow(1.0).encloses(tile.get_global_rect()) and tile.size.y >= 44.0, context + ": rosto " + npc)

func _run() -> void:
	for key: String in ["auto_claim", "claim_sheet"]:
		root.get_node("Database").quests.welcome.erase(key)  # aqui se mede o "Pegar" do welcome; no jogo ele se entrega sozinho
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	board = load("res://scripts/ui/quest_board.gd")
	state.call("reset")
	state.get("progress").seen.intro = true
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.call("take_prizes")
	state.call("open_chapter_box")
	(state.get("news") as Array).clear()
	for id: String in ["main_9_coop", "nina_walk"]:
		state.get("progress").claimed_quests.erase(id)
	state.get("inventory").call("from_dict", {})
	state.call("_changed")
	main.call("show_screen", &"tasks")
	await frames()
	clear_modals()
	page = main.find_child("MissionPage", true, false)
	await create_timer(0.4).timeout
	var people: Array = board.call("people")
	check(people.size() > 1 and (page.find_child("MissionFaces", true, false) as Control).visible, "um rosto por quem pede: %s" % str(people))
	var waiting: Array = state.call("prizes_waiting")
	check(not waiting.is_empty() and bool(shown().gold) and shown().btn == "claim", "a missão pronta avisa e tem Pegar")
	var owner := str(waiting[0].npc) if str(waiting[0].npc) != "" else "tiro"
	var ready := page.find_child("Face_" + owner, true, false) as Control
	check(ready != null and bool(ready.get_meta("ready", false)), "o rosto de quem tem prêmio mostra o ✓: " + owner)
	for viewport: Vector2i in [Vector2i(360, 780), Vector2i(390, 844), Vector2i(412, 915)]:
		root.size = viewport
		await frames()
		fits("prêmio em %d" % viewport.x)
		await capture("premio")
	var coins: int = state.get("coins")
	state.call("take_prizes")
	await frames()
	clear_modals()
	check(not bool(shown().gold), "depois de receber vem um pedido")
	for viewport: Vector2i in [Vector2i(360, 780), Vector2i(390, 844), Vector2i(412, 915)]:
		root.size = viewport
		await frames()
		people = board.call("people")
		for npc: String in people:
			var tasks: Control = main.find_child("TasksScreen", true, false)
			tasks.call("choose_character", npc)
			await frames()
			check(page.get("_npc") == npc, "escolher %s mostra o pedido dele" % npc)
		fits("pedidos em %d" % viewport.x)
		await capture("personagens")
	var keys: Array = (board.call("requests") as Array).map(func(row: Dictionary) -> String: return str(row.key))
	var weekly := keys.filter(func(key: String) -> bool: return key.begins_with("weekly:"))
	check("today" in keys and not weekly.is_empty(), "Hoje e Semana no quadro: %s" % str(keys))
	for key: String in ["today"] + weekly:
		page.call("show_request", key)
		await frames()
		check(shown().key == key, "abre " + key)
		fits(key)
	await capture("dia_semana")
	print("TASK GROUPS TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)
