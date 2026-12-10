extends SceneTree
## Capturas da correção da Pipoca (Praça e mata, etapa 04): a missão em Pessoas com "Conhecer a Pipoca", a bandeja da
## Pipoca com o Tiro tímido (tremendo, "!" e mãozinha), o carinho e a missão com os dois objetivos feitos.
## Não é teste de regra. Rodar SEM --headless, 360x780:
##   godot --path game --resolution 360x780 -s res://tests/praca_pipoca_shots.gd -- --out=praca_pipoca

const T0 := 1791957600.0

var state: Node
var main: Node
var folder := ""


func _initialize() -> void:
	Engine.max_fps = 60
	var out := "praca_pipoca"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(120).timeout.connect(func() -> void:
		push_error("PRACA PIPOCA SHOTS: tempo excedido")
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
	main.set("_modal_queue", [] as Array[Callable])


func _park_room() -> Node:
	for node: Node in root.find_children("*", "Control", true, false):
		if node.get_script() != null and str(node.get("world_id")) == "park" and node.get("_npcs") != null:
			return node
	return null


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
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
	state.get("park").routes["park_loop"] = 2
	state.call("dev_content_day", 13)
	state.call("_mark_all_seen")
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").needs["happiness"] = 40.0
	state.get("dog").updated_at = float(state.get("test_time"))
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await pause(0.8)
	quiet()
	# 1. Missão da Nina em Pessoas (capítulo 13 aberto).
	main.call("show_screen", &"tasks")
	await pause(0.4)
	var tasks: Node = main.find_child("TasksScreen", true, false)
	tasks.call("choose_group", "characters")
	await pause(0.3)
	tasks.call("choose_character", "nina")
	await pause(0.5)
	await shot("a_missao_pessoas")
	# 2. O Ir leva à Pipoca na Praça: encontro, Tiro tímido e mãozinha.
	main.call("show_screen", &"pet")
	await pause(0.2)
	main.call("_on_world_requested", "park", "friend:pipoca")
	await pause(1.8)
	await shot("b_encontro_tiro_timido")
	var room := _park_room()
	var dog: Node2D = room.get("_dog")
	room.call("close_tray")
	await pause(0.8)
	await shot("c_tiro_tremendo")
	# 3. Carinho no Tiro.
	room.call("_handle_tap", dog.position - Vector2(0, 14))
	await pause(0.6)
	await shot("d_carinho_relaxou")
	# 4. A missão com os dois objetivos feitos.
	main.call("show_screen", &"tasks")
	await pause(0.4)
	tasks.call("choose_group", "characters")
	await pause(0.3)
	tasks.call("choose_character", "nina")
	await pause(0.5)
	await shot("e_missao_feita")
	print("PRACA PIPOCA SHOTS: ok em ", folder)
	quit(0)
