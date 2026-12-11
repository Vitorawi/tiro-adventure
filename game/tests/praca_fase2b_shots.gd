extends SceneTree
## Capturas da revisão da fase 2 (parte B, capítulos 15 a 17): cada etapa com a lição/mão, Missões e o menu de passeios.
## Não é teste de regra. Rodar SEM --headless:
##   godot --path game --resolution 360x780 -s res://tests/praca_fase2b_shots.gd -- --out=fase2_b

const T0 := 1791957600.0

var state: Node
var main: Node
var folder := ""


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "fase2_b"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(600).timeout.connect(func() -> void:
		push_error("FASE2 SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()


func rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").needs["hunger"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func advance(seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)


func walk(route: String) -> void:
	rest()
	var plan: Dictionary = state.call("start_leash_walk", route)
	if plan.has("error"):
		return
	advance(55.0)
	state.call("leash_walk_finish", str(plan.id), {"elapsed": 55.0, "green_ratio": 0.9, "sniffed": [], "held": [], "calmed": [], "greeted": []})


func screen(id: StringName, name: String) -> void:
	root.get_node("Events").sheet_close_requested.emit()
	main.call("show_screen", id)
	await pause(1.2)
	quiet()
	await shot(name)


func menu(route: String, name: String) -> void:
	var panel := (load("res://scripts/ui/walks_ui.gd") as GDScript).call("trail_panel" if route == "forest_trail" else "build") as Control
	var events: Node = root.get_node("Events")
	events.sheet_requested.emit("Passeios", panel)
	await pause(6.0)
	await shot(name)
	var accept := main.find_child("TutorialAccept", true, false) as Button
	if accept != null and accept.is_visible_in_tree():
		accept.pressed.emit()
		await pause(1.0)
		await shot(name + "_depois_do_entendi")
	events.sheet_close_requested.emit()
	await pause(0.5)


func park_room() -> Node:
	var room: Node = null
	for node: Node in root.find_children("*", "Control", true, false):
		if node.get_script() != null and str(node.get("world_id")) == "park" and node.get("_npcs") != null:
			room = node
	return room


func tap_friend(id: String) -> void:
	var room := park_room()
	if room == null:
		return
	for npc: Node2D in room.get("_npcs"):
		if str(npc.get("friend_id")) == id:
			room.call("_handle_tap", npc.position - Vector2(0, 10))


func card(name: String) -> void:
	# Cartão de capítulo / modais: sem esconder nada.
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.show()
	await pause(3.5)
	await shot(name)
	for button_name: String in ["Primary", "Ghost", "CloseCeremony", "CloseResult"]:
		var button := main.find_child(button_name, true, false) as Button
		if button != null and button.is_visible_in_tree():
			button.pressed.emit()
			break
	await pause(1.0)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.set("test_time", T0)
	state.set("unlimited_storage", true)
	state.call("dev_start_teething")
	state.call("grow")
	state.call("claim_quest", "growth_3_teething")
	state.get("growth").ceremonies["teething"] = {"at": T0, "seen": true, "before": "puppy", "before_coat": 0.0, "delivered": {}, "summary": {}, "after_coat": 0.0}
	state.get("growth").pending_reveal = ""
	var guard := 0
	while str(state.get("progress").call("current_main_quest")) != "main_4_bench" and guard < 40:
		guard += 1
		state.call("dev_complete_main_step")
	state.call("dev_add_courage", maxi(0, 36 - int(state.call("courage"))))
	state.call("_mark_all_seen")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await pause(1.0)
	quiet()
	await pause(1.0)
	# ---- Capítulo 15
	await shot("a1_cap15_inicio_tiro")
	await screen(&"tasks", "a2_cap15_missoes")
	for step in 4:
		state.call("dev_complete_main_step")
	state.call("_mark_all_seen")
	main.call("show_screen", &"pet")
	await pause(1.5)
	quiet()
	await shot("a3_cap15_caixote_na_pilula")
	state.get("progress").stats["produce:crate"] = 1
	state.call("_changed")
	main.call("_on_world_requested", "farm", "week_cart")
	await pause(5.0)
	await shot("a4_cap15_licao_wood_order_depois_do_caixote")
	root.get_node("Events").sheet_close_requested.emit()
	await pause(0.5)
	state.get("progress").stats["cart_item:crate"] = 1
	state.call("dev_complete_main_step")
	state.call("dev_complete_main_step")
	state.call("_mark_all_seen")
	main.call("show_screen", &"pet")
	await pause(1.5)
	quiet()
	await shot("a5_cap15_mel_na_pilula")
	await screen(&"tasks", "a6_cap15_missoes_mel")
	main.call("_on_world_requested", "park", "")
	await pause(3.5)
	quiet()
	await shot("b1_cap15_mel_na_praca_lição")
	tap_friend("mel")
	await pause(1.0)
	await shot("b2_cap15_mel_conhecida_sem_bandeja")
	await card("b3_cap15_cartao_capitulo")
	# ---- Capítulo 16
	state.call("_mark_all_seen")
	main.call("show_screen", &"pet")
	await pause(1.5)
	quiet()
	await shot("c1_cap16_inicio")
	await screen(&"tasks", "c2_cap16_missoes_curral")
	for step in 3:
		state.call("dev_complete_main_step")
	state.call("_mark_all_seen")
	await screen(&"tasks", "c3_cap16_missoes_mingau")
	main.call("_on_world_requested", "house", "stove")
	await pause(5.0)
	await shot("c4_cap16_licao_milk_dish_fogao")
	root.get_node("Events").sheet_close_requested.emit()
	await pause(0.5)
	state.call("dev_complete_main_step")
	state.call("dev_complete_main_step")
	state.call("_mark_all_seen")
	main.call("show_screen", &"pet")
	await pause(1.5)
	quiet()
	await shot("c5_cap16_bolota_na_pilula")
	await screen(&"tasks", "c6_cap16_missoes_bolota")
	main.call("_on_world_requested", "park", "")
	await pause(3.5)
	quiet()
	await shot("d1_cap16_bolota_na_praca_licao")
	tap_friend("bolota")
	await pause(1.0)
	await shot("d2_cap16_bolota_conhecido")
	state.get("inventory").call("add", "dish_petisco_banana+leite_1", 1)
	state.call("dev_add_courage", maxi(0, 48 - int(state.call("courage"))))
	state.call("give_friend", "bolota")
	await card("d3_cap16_cartao_capitulo")
	# ---- Capítulo 17
	state.call("_mark_all_seen")
	main.call("show_screen", &"pet")
	await pause(1.5)
	quiet()
	await shot("e1_cap17_inicio_rola")
	await screen(&"tasks", "e2_cap17_missoes_rola")
	state.call("dev_complete_main_step")
	state.call("_mark_all_seen")
	main.call("show_screen", &"pet")
	await pause(1.5)
	quiet()
	await shot("e3_cap17_mirante_na_pilula")
	await screen(&"tasks", "e4_cap17_missoes_mirante")
	await menu("park_loop", "f1_cap17_menu_passeios_sem_deixar_no_mirante")
	var walk_script: GDScript = load("res://scripts/ui/leash_walk.gd")
	rest()
	state.call("dev_add_courage", maxi(0, 52 - int(state.call("courage"))))
	walk_script.call("start", "park_lookout")
	await pause(14.0)
	await shot("f2_cap17_minijogo_mirante_a")
	await pause(10.0)
	await shot("f3_cap17_minijogo_mirante_b")
	await pause(10.0)
	await shot("f4_cap17_minijogo_mirante_c")
	var game := main.find_child("LeashWalk", true, false)
	if game != null:
		game.call("cancel")
	await pause(0.5)
	rest()
	var plan: Dictionary = state.call("start_leash_walk", "park_lookout")
	var calmed: Array = []
	for i in (plan.events as Array).size():
		if str(plan.events[i].kind) == "story":
			calmed.append(i)
	advance(60.0)
	state.call("leash_walk_finish", str(plan.id), {"elapsed": 60.0, "green_ratio": 0.9, "sniffed": [], "held": [], "calmed": calmed, "greeted": []})
	state.call("_mark_all_seen")
	await pause(2.5)
	await shot("g1_cap17_resultado_do_mirante")
	for button_name: String in ["CloseResult", "Primary"]:
		var button := main.find_child(button_name, true, false) as Button
		if button != null and button.is_visible_in_tree():
			button.pressed.emit()
	await pause(1.0)
	quiet()
	await screen(&"tasks", "g2_cap17_missoes_aventureiro")
	load("res://scripts/ui/growth_ui.gd").call("open")
	await pause(1.5)
	await shot("g3_painel_de_crescimento_aventureiro")
	print("FASE2B SHOTS: ok em ", folder)
	quit(0)
