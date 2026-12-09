extends SceneTree
## Capturas da etapa 05 do plano "Praça e mata": a Praça com o portão da trilha e o Guia, o painel da trilha
## (bloqueado e liberado), o galho no Passear junto, a volta com "Entrar na mata", a Natureza com o Bosque aberto
## e o Guia, a bandeja do Bosque (madeira e pedra), Prado e Caverna fechados com o motivo e o seletor de mundos.
## Não é teste de regra. Rodar SEM --headless, uma resolução por vez:
##   godot --path game --resolution 360x780 -s res://tests/praca_trail_shots.gd -- --out=praca_05

const T0 := 1791936000.0

var state: Node
var main: Node
var leash: GDScript
var folder := ""
var held := false
var spot := Vector2(180, 300)


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "praca_05"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(300).timeout.connect(func() -> void:
		push_error("PRACA TRAIL SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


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


## Começo do capítulo 14, Fred já conhecido (o Guia aparece), coragem no degrau 1.
func fresh() -> void:
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	var progress: RefCounted = state.get("progress")
	progress.seen["intro"] = true
	state.get("growth").phase = "teething"
	for chapter in range(1, 14):
		for id: String in progress.main_quests(chapter):
			progress.claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk", "nina_pipoca", "nina_trick", "nina_routes"]:
		progress.claimed_quests[id] = true
	progress.stats["leash_walk:to_park"] = 1
	progress.stats["leash_walk:park_loop"] = 2
	progress.stats["courage"] = 6
	progress.stats["courage_level:1"] = 1
	progress.stats["week_farewell"] = 1
	progress.stats["walk"] = 10
	state.get("park").routes["park_loop"] = 2
	state.call("dev_content_day", 14)
	progress.claimed_quests["trail_fred"] = true  # depois do salto de capítulo, que reescreve as missões recebidas
	state.call("_changed")
	state.call("_mark_all_seen")
	rest()


func tick(walk: Control, seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)
	walk.call("tick", seconds)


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


func open_place(world: String, place: String) -> void:
	quiet()
	main.call("_on_world_requested", world, place)
	await pause(1.4)


func close_sheets() -> void:
	(root.get_node("Events") as Node).emit_signal("sheet_close_requested")
	await pause(0.4)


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
	var places: GDScript = load("res://scripts/ui/places.gd")
	# --- A Praça: portão da trilha e o Guia ---
	await open_place("park", "")
	await pause(1.2)
	await shot("a_praca_portao_e_guia")
	# --- Painel da trilha: bloqueado (coragem 1) ---
	places.call("open", "park", "trail")
	await pause(0.8)
	await shot("b_trilha_bloqueada")
	await close_sheets()
	# --- O Guia na conversa e o painel liberado (coragem 2 e a conversa) ---
	state.get("progress").stats["courage"] = 16
	state.get("progress").stats["courage_level:2"] = 1
	state.call("talk_to", "guide")
	var claim_error := str(state.call("claim_quest", "guide_meet"))
	if claim_error != "":
		push_error("PRACA TRAIL SHOTS: guide_meet: " + claim_error)
	if not (state.get("progress") as RefCounted).get("claimed_quests").has("trail_guide"):
		push_error("PRACA TRAIL SHOTS: trail_guide não acompanhou: " + str(state.call("quest_error", "trail_guide")))
	state.call("_mark_all_seen")
	rest()
	places.call("open", "park", "trail")
	await pause(0.8)
	await shot("c_trilha_liberada")
	await close_sheets()
	# --- Passeio da trilha: o galho estalando ---
	quiet()
	leash.call("open", main, "forest_trail", {"manual": true})
	await pause(0.3)
	var walk := game()
	if walk == null:
		push_error("PRACA TRAIL SHOTS: não abriu o passeio")
		quit(1)
		return
	drive(walk, func() -> bool:
		for i in (walk.get("_events") as Array).size():
			if str((walk.get("_events") as Array)[i].kind) == "scare" and (walk.get("_warned") as Dictionary).has(i):
				return true
		return false, 120.0)
	await pause(0.1)
	await shot("d_galho_estalando")
	set_input(true, Vector2(180, 300))
	drive(walk, func() -> bool: return not is_instance_valid(walk) or bool(walk.get("finished")), 400.0)
	if held:
		set_input(false, spot)
	await pause(1.8)
	await shot("e_volta_entrar_na_mata")
	var enter := main.find_child("EnterWorld", true, false) as Button
	if enter != null:
		enter.pressed.emit()
	else:
		push_error("PRACA TRAIL SHOTS: sem botão EnterWorld")
	await pause(3.0)
	quiet()
	await shot("f_natureza_bosque_e_guia")
	# --- Bandeja do Bosque: madeira e pedra ---
	await open_place("nature", "place:trees")
	await shot("g_bandeja_bosque")
	await close_sheets()
	# --- Prado e Caverna fechados, com o motivo ---
	places.call("open", "nature", "rocks")
	await pause(0.8)
	await shot("h_caverna_fechada")
	await close_sheets()
	places.call("open", "nature", "fibers")
	await pause(0.8)
	await shot("i_prado_fechado")
	await close_sheets()
	# --- Seletor de mundos ---
	var worlds: Control = main.find_child("WorldsScreen", true, false)
	worlds.call("show_map")
	await pause(3.2)
	await shot("j_seletor_de_mundos")
	print("PRACA TRAIL SHOTS: ok em ", folder)
	quit(0)
