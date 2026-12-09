extends SceneTree
## Capturas da etapa 02 do plano "Praça e mata": painel Passeios, o minijogo Passear junto em cada momento (andando,
## cheirando, "!" do susto, Tiro travado com o anel, amigo, tutorial) e a volta do passeio. Não é teste de regra.
## Rodar SEM --headless, uma resolução por vez (o tamanho real entra no nome do arquivo):
##   godot --path game --resolution 360x780 -s res://tests/leash_shots.gd -- --out=praca_02
## Com `--gif` grava também os quadros de uma rodada (~20 fps) em <out>/gif/ (junte com tools/leash_gif.py).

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
	var out := "praca_02"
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
		push_error("LEASH SHOTS: tempo excedido")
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
	await frames(2)
	if held:
		release()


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
	if routes_mode:
		await route_shots()
		print("LEASH SHOTS: rotas ok em ", folder)
		quit(0)
		return
	# --- Painel ---
	await panel()
	await shot("a_painel_inicio")
	state.get("park").leash_best["park_loop"] = 2
	await close_sheet()
	await panel()
	await shot("a2_painel_patinhas")
	await close_sheet()
	state.get("progress").stats["walk"] = 0
	await panel()
	await shot("b_painel_bloqueio")
	await close_sheet()
	fresh()
	state.get("dog").needs["energy"] = 6.0
	state.get("dog").updated_at = float(state.get("test_time"))
	await panel()
	await shot("b2_painel_sem_energia")
	await close_sheet()
	# --- Minijogo ---
	fresh()
	var walk := await open("park_loop")
	if walk == null:
		push_error("LEASH SHOTS: não abriu")
		quit(1)
		return
	drive(walk, func() -> bool: return float(walk.get("progress")) > 0.08, 20.0)
	await pause(0.1)
	await shot("c_andando_verde")
	drive(walk, func() -> bool: return str(walk.get("state")) == "sniff", 60.0)
	await pause(0.1)
	await shot("d_cheirando")
	drive(walk, func() -> bool:
		for i in (walk.get("_events") as Array).size():
			if (walk.get("_warned") as Dictionary).has(i) and not (walk.get("_resolved") as Dictionary).has(i):
				return true
		return false, 60.0)
	await pause(0.1)
	await shot("e_susto_aviso")
	# Deixa passar sem segurar: o Tiro foge e trava.
	if held:
		release()
	drive(walk, func() -> bool: return str(walk.get("state")) == "frozen", 10.0, false)
	for i in 20:
		tick(walk, 1.0 / 30.0)
	await pause(0.1)
	await shot("f_travado_anel")
	var rect := walk.call("tiro_rect") as Rect2
	press(rect.get_center())
	for i in 18:
		tick(walk, 1.0 / 30.0)
	await pause(0.1)
	await shot("f2_acalmando")
	for i in 20:
		tick(walk, 1.0 / 30.0)
	release()
	if gif:
		await record_gif(walk)
	await finish_game()
	# Amigo passando (Pipoca): libera o amigo se o requisito pedir missão.
	fresh()
	var requirements: Dictionary = (root.get_node("Database").get("friends") as Dictionary).get("friends", {}).get("pipoca", {}).get("requirements", {})
	for quest_id: String in requirements.get("quests", []):
		state.get("progress").claimed_quests[quest_id] = true
	walk = await open("park_loop")
	if walk != null:
		drive(walk, func() -> bool:
			var friend := walk.find_child("FriendGreet", true, false) as Control
			return friend != null and friend.visible and friend.get_global_rect().get_center().x < 300.0, 90.0)
		await pause(0.1)
		await shot("g_amigo")
		await finish_game()
	# Tutorial.
	fresh()
	state.get("park").leash_tutorial = 0
	walk = await open("to_park")
	if walk != null:
		await pause(0.2)
		await shot("h_tutorial_1")
		drive(walk, func() -> bool: return str(walk.get("_tut_wait")) in ["scare", "scent"], 90.0, false)
		await pause(0.2)
		await shot("i_tutorial_4")
		await finish_game()
	# Volta: degrau novo, 3 patinhas.
	fresh()
	state.call("dev_add_courage", 2)
	walk = await open("park_loop")
	if walk != null:
		play_to_end(walk)
		await pause(1.8)
		await shot("j_volta_patinhas_degrau")
		await close_result()
	# Volta com a coragem já usada.
	state.set("test_time", float(state.get("test_time")) + 120.0)
	walk = await open("park_loop")
	if walk != null:
		drive(walk, func() -> bool: return not is_instance_valid(walk) or bool(walk.get("finished")), 120.0, false)
		await pause(1.5)
		await shot("k_volta_coragem_usada")
		await close_result()
	# Trilha do Bosque: termina na mata.
	fresh()
	state.call("dev_leash_ready", "forest_trail")
	walk = await open("forest_trail")
	if walk != null:
		play_to_end(walk)
		await pause(1.5)
		await shot("l_volta_entrar_na_mata")
		await close_result()
	print("LEASH SHOTS: ok em ", folder)
	quit(0)


func close_result() -> void:
	var close := main.find_child("CloseResult", true, false) as Button
	if close != null:
		close.pressed.emit()
	await pause(0.5)


## Uma cena de cada caminho (`--routes`) e os quadros de um GIF curto de cada um em <out>/gif_<caminho>/.
func route_shots() -> void:
	for route_id: String in ["park_loop", "flower_street", "forest_trail", "sunset_walk", "park_lookout"]:
		fresh()
		state.call("dev_leash_ready", route_id)
		var walk := await open(route_id)
		if walk == null:
			failures += 1
			continue
		drive(walk, func() -> bool: return float(walk.get("progress")) > 0.12, 30.0)
		var gif_dir := folder.path_join("gif_" + route_id)
		DirAccess.make_dir_recursive_absolute(gif_dir)
		for i in 90:
			drive(walk, func() -> bool: return false, 0.05, true, 0.05)
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.save_png(gif_dir.path_join("f_%04d.png" % i))
			if i == 30:
				image.save_png(folder.path_join("%dx%d_rota_%s.png" % [image.get_width(), image.get_height(), route_id]))
			if not is_instance_valid(walk) or bool(walk.get("finished")):
				break
		if held:
			release()
		await finish_game()


## ~20 fps de uma rodada (bot jogando bem) para o GIF.
func record_gif(_old: Control) -> void:
	await finish_game()
	fresh()
	var requirements: Dictionary = (root.get_node("Database").get("friends") as Dictionary).get("friends", {}).get("pipoca", {}).get("requirements", {})
	for quest_id: String in requirements.get("quests", []):
		state.get("progress").claimed_quests[quest_id] = true
	var walk := await open("park_loop")
	if walk == null:
		return
	var gif_dir := folder.path_join("gif")
	DirAccess.make_dir_recursive_absolute(gif_dir)
	var index := 0
	for i in 360:
		drive(walk, func() -> bool: return false, 0.05, true, 0.05)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(gif_dir.path_join("f_%04d.png" % index))
		index += 1
		if not is_instance_valid(walk) or bool(walk.get("finished")):
			break
	if held:
		release()
