extends SceneTree
## Capturas do atalho DEV "Protótipo: começar no cap. 12": home do Tiro (SEM esconder modais), Missões, Mochila, painel
## Passeios e o minijogo começando. Não é teste de regra.
## Rodar SEM --headless:  godot --path game --resolution 360x780 -s res://tests/praca_prototype_shots.gd

const T0 := 1791957600.0

var state: Node
var main: Node
var folder := ""


func _initialize() -> void:
	Engine.max_fps = 60
	folder = ProjectSettings.globalize_path("res://../build/screenshots/praca_prototipo")
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(120).timeout.connect(func() -> void:
		push_error("PRACA PROTOTIPO SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.set("test_time", T0)
	state.call("dev_start_praca")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await pause(1.5)
	await shot("a_home")
	main.call("show_screen", &"tasks")
	await pause(0.8)
	await shot("b_missoes_cap12")
	main.call("show_screen", &"bag")
	await pause(0.8)
	await shot("c_mochila_coleira")
	# Passo 1 de verdade: Dar a coleira; depois o painel Passeios e o primeiro Passear junto.
	state.call("deliver_growth", "first_leash")
	state.call("claim_quest", "park_leash")
	main.call("show_screen", &"pet")
	await pause(0.8)
	await shot("d_home_passo2")
	# O "Novo!" da Nina é o jogo de verdade; depois da captura ele é dispensado para ver as outras telas.
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])
	main.call("show_screen", &"tasks")
	await pause(0.8)
	await shot("e_missoes_passo2")
	main.call("show_screen", &"pet")
	await pause(0.4)
	root.get_node("Events").emit_signal("sheet_requested", "Passeios", load("res://scripts/ui/progression_ui.gd").call("walks_panel"))
	await pause(0.8)
	await shot("f_passeios")
	root.get_node("Events").emit_signal("sheet_close_requested")
	await pause(0.5)
	load("res://scripts/ui/leash_walk.gd").call("start", "park_loop")
	await pause(1.0)
	await shot("g_minijogo_comeca")
	await pause(1.5)
	await shot("h_minijogo_andando")
	print("PRACA PROTOTIPO SHOTS: ok em ", folder)
	quit(0)
