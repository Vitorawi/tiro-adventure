extends SceneTree
## Capturas da etapa 04 do plano "Praça e mata": a Pipoca pulando no Tiro, Tiro travado com o anel, os dois se
## cheirando, a volta com "Conheceu a Pipoca!", bandeja da Pipoca com Brincar, Bolinha a dois e a lição `duo`.
## Não é teste de regra. Rodar SEM --headless, uma resolução por vez:
##   godot --path game --resolution 360x780 -s res://tests/praca_friends_shots.gd -- --out=praca_04

const T0 := 1791936000.0

var state: Node
var main: Node
var leash: GDScript
var folder := ""
var held := false
var spot := Vector2(180, 300)


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "praca_04"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(240).timeout.connect(func() -> void:
		push_error("PRACA FRIENDS SHOTS: tempo excedido")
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


func rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").needs["happiness"] = 20.0
	state.get("dog").updated_at = float(state.get("test_time"))


func quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


## Save no começo do capítulo 13 (park_pipoca ativo).
func fresh() -> void:
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	var progress: RefCounted = state.get("progress")
	progress.seen["intro"] = true
	state.get("growth").phase = "teething"
	for chapter in range(1, 13):
		for id: String in progress.main_quests(chapter):
			progress.claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk"]:
		progress.claimed_quests[id] = true
	progress.stats["leash_walk:to_park"] = 1
	progress.stats["leash_walk:park_loop"] = 2
	progress.stats["courage"] = 6
	progress.stats["courage_level:1"] = 1
	progress.stats["week_farewell"] = 1
	progress.stats["walk"] = 10
	state.get("park").routes["park_loop"] = 2
	state.call("dev_content_day", 13)
	state.call("_mark_all_seen")
	rest()


func tick(walk: Control, seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)
	walk.call("tick", seconds)


func ticks(walk: Control, count: int, dt: float = 1.0 / 30.0) -> void:
	for i in count:
		if is_instance_valid(walk):
			tick(walk, dt)


func drive(walk: Control, cond: Callable, limit: float, dt: float = 1.0 / 30.0) -> void:
	var spent := 0.0
	while is_instance_valid(walk) and spent < limit and not cond.call():
		spent += dt
		var want := float(walk.get("rhythm")) > 0.58
		var events_list: Array = walk.get("_events")
		var next := int(walk.get("_next"))
		if next < events_list.size() and str(events_list[next].kind) == "scent" and (float(events_list[next].t) - float(walk.get("progress"))) * float(walk.get("_duration")) < 1.1:
			want = false
		if str(walk.get("state")) == "frozen":
			var rect := walk.call("tiro_rect") as Rect2
			if not held or not rect.has_point(spot):
				set_input(true, rect.get_center())
			tick(walk, dt)
			continue
		if want != held:
			set_input(want, Vector2(180, 300))
		tick(walk, dt)


func open_walk(route: String) -> Control:
	rest()
	quiet()
	leash.call("open", main, route, {"manual": true})
	await pause(0.25)
	return game()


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
	# --- Pipoca no Passear junto ---
	var walk := await open_walk("park_loop")
	if walk == null:
		push_error("PRACA FRIENDS SHOTS: não abriu")
		quit(1)
		return
	drive(walk, func() -> bool:
		for i in (walk.get("_events") as Array).size():
			if str((walk.get("_events") as Array)[i].kind) == "story" and (walk.get("_warned") as Dictionary).has(i):
				return true
		return false, 60.0)
	await pause(0.1)
	await shot("a_pipoca_pula")
	set_input(true, Vector2(180, 300))  # segurar não vale: o susto da história sempre foge
	drive(walk, func() -> bool: return str(walk.get("state")) == "frozen", 10.0)
	ticks(walk, 12)
	await pause(0.1)
	await shot("b_tiro_travado")
	var rect := walk.call("tiro_rect") as Rect2
	set_input(true, rect.get_center())
	ticks(walk, 40)
	await pause(0.1)
	await shot("c_se_cheirando")
	set_input(false, spot)
	drive(walk, func() -> bool: return not is_instance_valid(walk) or bool(walk.get("finished")), 400.0)
	if held:
		set_input(false, spot)
	await pause(1.8)
	await shot("d_volta_conheceu_pipoca")
	var close := main.find_child("CloseResult", true, false) as Button
	if close != null:
		close.pressed.emit()
	await pause(0.5)
	# --- Bandeja da Pipoca e Bolinha a dois ---
	quiet()
	main.call("_on_world_requested", "park", "friend:pipoca")
	await pause(1.2)
	await shot("e_bandeja_pipoca")
	var duo := main.find_child("PlayDuo_pipoca", true, false) as Button
	if duo != null:
		duo.pressed.emit()
	await pause(0.8)
	await shot("f_bolinha_dois_comeco")
	var yard := root.find_child("YardPlay", true, false) as Control
	if yard != null:
		var settings: Dictionary = (root.get_node("Database").get("friends") as Dictionary).settings
		settings.duo.friend_catch = 1.0
		var origin := Vector2(yard.get("_stage").size.x * 0.5, yard.get("_stage").size.y * 0.82) + (yard.get("_stage") as Control).position
		yard.set("_dragging", true)
		yard.set("_start", origin)
		yard.set("_finger", origin)
		yard.call("_release", origin + Vector2(0, (yard.get("_stage") as Control).size.y * 0.32), false)
		await pause(0.5)
		await shot("g_amigo_pegando")
		await pause(2.0)
		await shot("h_amigo_voltou")
		settings.duo.friend_catch = 0.33
		yard.call("cancel")
	await pause(0.4)
	# --- Aviso "Conheceu o Fred!" e lição duo ---
	state.get("progress").stats["courage"] = 30
	state.get("progress").stats["courage_level:2"] = 1
	state.call("greet_friend", "fred")
	await pause(1.0)
	await shot("i_aviso_conheceu_fred")
	state.get("week").tutorial["arrival"] = {"done": true}
	state.get("progress").claimed_quests["nina_pipoca"] = true  # park_duo passa a ser o passo da vez
	state.call("_mark_all_seen")
	quiet()
	main.call("_on_world_requested", "park", "friend:pipoca")
	await pause(3.0)
	await shot("j_licao_duo")
	print("PRACA FRIENDS SHOTS: ok em ", folder)
	quit(0)
