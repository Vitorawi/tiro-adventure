extends SceneTree
## Capturas do ajuste "primeiro passeio curto": lição dos dois jeitos, Pular, Terminar no meio e volta depois de terminar cedo.
## Rodar SEM --headless, uma resolução por vez (o tamanho real entra no nome do arquivo):
##   godot --path game --resolution 360x780 -s res://tests/leash_short_shots.gd -- --out=praca_passeio_curto

const T0 := 1791936000.0

var state: Node
var main: Node
var leash: GDScript
var folder := ""
var gif := false
var routes_mode := false
var failures := 0
var held := false
var spot := Vector2(180, 300)


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "praca_passeio_curto"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg == "--gif":
			gif = true
		elif arg == "--routes":
			routes_mode = true
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(240).timeout.connect(func() -> void:
		push_error("LEASH SHORT SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func game() -> Control:
	return leash.call("running") as Control


func set_input(on: bool, point: Vector2) -> void:
	held = on
	spot = point
	var walk := game()
	if walk != null:
		walk.set("holding", on)
		walk.set("_finger", point)
		walk.set("_pointer", 0 if on else -2)


func press(point: Vector2) -> void:
	set_input(true, point)


func release() -> void:
	set_input(false, spot)


func fresh() -> void:
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "teething"
	for id: String in ["main_2_order", "nina_meet", "nina_walk", "park_leash", "park_first_walk"]:
		state.get("progress").claimed_quests[id] = true
	state.get("progress").stats["walk"] = 10
	rest()


func rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


func panel(title: String = "Passeios") -> void:
	main.call("show_screen", &"pet")
	await frames(2)
	root.get_node("Events").emit_signal("sheet_requested", title, load("res://scripts/ui/progression_ui.gd").call("walks_panel"))
	await pause(0.6)


func close_sheet() -> void:
	root.get_node("Events").emit_signal("sheet_close_requested")
	await pause(0.5)


## Um passo do jogo (e o relógio de parede do teste).
func tick(walk: Control, seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)
	walk.call("tick", seconds)


## Joga com o bot de toque até a condição valer (máx. `limit` segundos de jogo). `perfect` segura nos sustos e solta nos cheiros.
func drive(walk: Control, cond: Callable, limit: float = 60.0, perfect: bool = true, dt: float = 1.0 / 30.0) -> bool:
	var spent := 0.0
	while is_instance_valid(walk) and spent < limit and not cond.call():
		spent += dt
		var want := false
		var st := str(walk.get("state"))
		var events_list: Array = walk.get("_events")
		var next := int(walk.get("_next"))
		if perfect:
			want = float(walk.get("rhythm")) > 0.58
			if next < events_list.size():
				var event: Dictionary = events_list[next]
				var ahead := (float(event.t) - float(walk.get("progress"))) * float(walk.get("_duration"))
				if str(event.kind) in ["scare", "story"] and ahead < 1.2:
					want = true
				elif str(event.kind) == "scent" and ahead < 1.1:
					want = false
		if st == "sulk":
			want = false
		if st == "frozen":
			var rect := walk.call("tiro_rect") as Rect2
			if not held or not rect.has_point(spot):
				if held:
					release()
				press(rect.get_center())
		elif st == "tutorial":
			want = str(walk.get("_tut_wait")) == "scare"
			if want != held:
				press(Vector2(180, 300)) if want else release()
		elif want != held:
			press(Vector2(180, 300)) if want else release()
		tick(walk, dt)
	return is_instance_valid(walk) and cond.call()


func play_to_end(walk: Control) -> void:
	drive(walk, func() -> bool: return not is_instance_valid(walk) or bool(walk.get("finished")), 400.0, true)
	if held:
		release()


func open(route: String) -> Control:
	rest()
	quiet()
	leash.call("open", main, route, {"manual": true})
	await pause(0.25)
	return game()


func finish_game() -> void:
	if game() != null:
		game().call("cancel")


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	leash = load("res://scripts/ui/leash_walk.gd")
	fresh()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await pause(0.8)
	quiet()
	# 1. Primeiro passeio (to_park): curto, com o Pular.
	fresh()
	state.get("park").leash_tutorial = 0
	var walk := await open("to_park")
	if walk != null:
		await pause(0.2)
		await shot("a_primeiro_passeio_pular")
		await finish_game()
	# 1b. O mesmo depois do tutorial (andando).
	fresh()
	state.get("park").leash_tutorial = 5
	walk = await open("to_park")
	if walk != null:
		drive(walk, func() -> bool: return float(walk.get("progress")) > 0.3, 30.0)
		await pause(0.1)
		await shot("a2_curto_andando")
		await finish_game()
	# 2. Passeio comum no meio, com o Terminar.
	fresh()
	walk = await open("park_loop")
	if walk != null:
		drive(walk, func() -> bool: return float(walk.get("progress")) > 0.5, 60.0)
		await pause(0.1)
		await shot("b_meio_terminar")
		# 3. Terminar: o cartão de volta.
		(walk.find_child("LeashFinish", true, false) as Button).pressed.emit()
		await pause(0.3)
		main.get("_modal_queue")
		for member: String in ["_walk_result"]:
			var layer: Variant = main.get(member)
			if layer is CanvasLayer:
				layer.show()
		await pause(1.8)
		await shot("c_volta_terminou_cedo")
		await close_result()
	# 4. Lição dos dois jeitos no painel Passeios da Praça.
	fresh()
	state.get("park").routes["to_park"] = 1
	state.get("progress").stats["leash_walk:to_park"] = 1
	for id: String in ["park_leash", "park_first_walk", "park_meet_nina"]:
		state.get("progress").claimed_quests[id] = true
	state.call("dev_leash_ready", "park_loop")
	var quests: Dictionary = root.get_node("Database").get("quests")
	for quest_id: String in quests:
		if str(quests[quest_id].get("kind", "")) == "main" and int(quests[quest_id].get("chapter", 0)) < 12:
			state.get("progress").claimed_quests[quest_id] = true
	print("capitulo: ", state.call("content_day"))
	for lesson: Dictionary in root.get_node("Database").get("week_tutorials"):
		if str(lesson.id) != "leash_panel":
			state.get("week").tutorial[str(lesson.id)] = {"done": true}
	main.call("show_screen", &"map")
	await pause(0.4)
	root.get_node("Events").emit_signal("world_requested", "park", "walk")
	await pause(2.0)
	for i in 3:
		var novo := main.find_child("UnlockClose", true, false) as Button
		if novo != null and novo.is_visible_in_tree():
			novo.pressed.emit()
		await pause(1.2)
	await shot("d_licao_dois_jeitos_1")
	var accept := main.find_child("TutorialAccept", true, false) as Button
	if accept != null and accept.is_visible_in_tree():
		accept.pressed.emit()
	await pause(1.0)
	await shot("d2_licao_dois_jeitos_2")
	print("LEASH SHORT SHOTS: ok em ", folder, " aceitar=", accept)
	quit(0)


func close_result() -> void:
	var close := main.find_child("CloseResult", true, false) as Button
	if close != null:
		close.pressed.emit()
	await pause(0.5)
