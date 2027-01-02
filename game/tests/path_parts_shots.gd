extends SceneTree
## Fotos do caminho inteiro (as emendas entre os trechos) e do almoço da turma e o palco com o truque que a missão pede.
## xvfb-run -a godot --path game --resolution 360x780 --fixed-fps 60 -s res://tests/path_parts_shots.gd -- [--only=caminho|almoco|palco]
## Com --movie grava quadros (30 por segundo) em caminho_inteiro/filme_<cena>/, já dentro do jogo.
## Saída: build/screenshots/caminho_inteiro/

var state: Node
var film := ""
var frame := 0
var movie := false
var folder_of := ""
var folder := ProjectSettings.globalize_path("res://../build/screenshots/caminho_inteiro/")


func _initialize() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)  # a conversa da Laís tem teste próprio (path_guide_test)
	create_timer(300).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func wait(seconds: float) -> void:
	if film != "":
		for i in int(seconds * 30.0):
			RenderingServer.render_loop_enabled = false
			await process_frame
			RenderingServer.render_loop_enabled = true
			await process_frame
			root.get_texture().get_image().save_jpg("%s/f_%04d.jpg" % [film, frame], 0.92)
			frame += 1
		return
	RenderingServer.render_loop_enabled = false
	await create_timer(seconds).timeout
	RenderingServer.render_loop_enabled = true


func snap(name: String) -> void:
	if film != "": return
	RenderingServer.render_loop_enabled = true
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder + name + ".png")
	print("foto ", name)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	state = root.get_node("GameState")
	root.get_node("Events").state_changed.disconnect(Callable(root.get_node("SaveManager"), "_schedule_save"))
	load("res://scripts/ui/home_pace.gd").set("enabled", false)
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_week_goto", 6)
	state.call("dev_content_day", 10)
	state.call("dev_week_hour", 10)
	var args := " ".join(OS.get_cmdline_user_args())
	for piece: Array in [["caminho", _path], ["almoco", _lunch], ["palco", _stage]]:
		if not args.contains("--only=") or args.contains(piece[0]):
			movie = args.contains("--movie")
			folder_of = piece[0]
			await piece[1].call()
	quit()


## Começa a gravar daqui (com --movie).
func roll() -> void:
	if movie:
		film = folder + "filme_" + folder_of
		DirAccess.make_dir_recursive_absolute(film)


func _path() -> void:
	var stars := {}
	for level in range(1, 11):
		stars["ball:%d" % level] = 3 if level % 3 else 2
		stars["catch:%d" % level] = 2 if level % 2 else 3
		stars["run:%d" % level] = 3 if level % 2 else 2
	for id: String in ["run:9", "ball:10", "catch:10", "run:10"]: stars.erase(id)
	state.week.play.merge({"path_stars": stars, "ball_level": 9, "rain_level": 9, "run_level": 8, "path_gates": 5}, true)
	if movie:
		await _path_film()
		return
	var host := Control.new()
	host.size = Vector2(360, 780)
	root.add_child(host)
	var menu: Control = load("res://scripts/ui/yard_path.gd").new()
	menu.set("kind", "yard")
	menu.call("_build", host)
	await wait(1.6)
	await snap("caminho_0")
	var track: Control = menu.get("_track")
	var room: float = (menu.get("_view") as Control).size.y
	var total: float = menu.get("_total")
	for i in 10:
		track.position.y = -(total - room) * (1.0 - i / 9.0)
		await wait(0.2)
		await snap("caminho_%d" % (i + 1))
	(menu.find_child("ProgressTab", true, false) as BaseButton).pressed.emit()
	await wait(1.6)
	await snap("caminho_progresso")
	menu.call("close", true)
	host.queue_free()
	await process_frame


func _hide_modals(main: Node) -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer: layer.hide()


func _path_film() -> void:
	for lesson: Dictionary in root.get_node("Database").week_tutorials: state.week.tutorial[str(lesson.id)] = {"done": true}
	state.call("_mark_all_seen")
	for mark: String in ["yard_ball_tutorial", "yard_rain_tutorial", "npc_intro:bloblo"]: state.get("progress").seen[mark] = true
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(0.8)
	root.get_node("Events").world_requested.emit("farm", "")
	await wait(7.0)
	_hide_modals(main)
	roll()
	load("res://scripts/ui/yard_play.gd").call("menu")
	await wait(1.8)
	var menu: Control = load("res://scripts/ui/play_box.gd").call("current")
	menu.set("_touched", true)
	var track: Control = menu.get("_track")
	var room: float = (menu.get("_view") as Control).size.y
	var total: float = menu.get("_total")
	for leg: Array in [[-(total - room), 1.4], [0.0, 11.0]]:
		var tween := create_tween()
		tween.tween_property(track, "position:y", leg[0], leg[1]).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await wait(float(leg[1]) + 0.5)
	(main.find_child("ProgressTab", true, false) as BaseButton).pressed.emit()
	await wait(2.0)


func _lunch() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_set_phase", "puppy")
	state.call("_dev_complete_quest", "week_show")
	state.call("dev_week_hour", 10)
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(1.0)
	var step := str(root.get_node("Database").week_story.farewell.step)
	for quest: String in state.progress.main_quests(11):
		if quest != step: state.call("_dev_complete_quest", quest)
	state.call("take_prizes")
	print("passo: ", state.progress.current_main_quest())
	_hide_modals(main)
	if movie: state.inventory.add("puppy_mash", 2)
	roll()
	load("res://scripts/ui/places.gd").call("go", {"farewell": true})
	for id: String in [] if movie else state.call("meal_items_owned"): state.inventory.remove(id, state.inventory.count(id))
	root.get_node("Events").state_changed.emit()
	await wait(1.2)
	await snap("almoco_0_sem_prato")
	if not movie: state.inventory.add("puppy_mash", 1)
	state.inventory.add("fish_mash", 1)
	root.get_node("Events").state_changed.emit()
	await wait(0.3)
	await snap("almoco_1_faltam")
	if not movie: state.inventory.add("puppy_mash", 2)
	root.get_node("Events").state_changed.emit()
	await wait(0.3)
	await snap("almoco_2_escolher")
	for i in 3:
		var page := main.find_child("FarewellPanel", true, false)
		var tiles := page.find_children("Serve_*", "Button", true, false)
		if tiles.is_empty(): break
		(tiles[0] as Button).pressed.emit()
		await wait(0.2)
		if i == 0: await snap("almoco_3_voando")
		await wait(0.8)
	await wait(0.6)
	await snap("almoco_4_foto")
	print("completo: ", state.call("week_farewell_complete"))


func _stage() -> void:
	for biscuits: int in [4] if movie else [0, 4]:
		state.call("reset")
		state.get("progress").seen["intro"] = true
		state.call("dev_set_phase", "puppy")
		state.call("_dev_complete_quest", "week_biscuits")
		state.call("dev_week_hour", 10)
		for id: String in state.call("trick_lesson_cookies"): state.inventory.remove(id, state.inventory.count(id))
		if biscuits > 0: state.inventory.add("oat_biscuit", biscuits)
		var main: Node = load("res://scenes/main/main.tscn").instantiate()
		root.add_child(main)
		await wait(1.0)
		_hide_modals(main)
		roll()
		load("res://scripts/ui/trick_ui.gd").call("open")
		await wait(3.0)
		await snap("palco_%d" % biscuits)
		load("res://scripts/ui/play_box.gd").call("close_current", true)
		main.queue_free()
		await process_frame
