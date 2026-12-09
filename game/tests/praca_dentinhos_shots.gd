extends SceneTree
## Capturas do atalho DEV "Protótipo: pronto para Dentinhos": home com o aviso, painel de crescimento, quadro da
## cerimônia e Missões no capítulo 12. Não é teste de regra.
## Rodar SEM --headless:  godot --path game --resolution 360x780 -s res://tests/praca_dentinhos_shots.gd

const T0 := 1791957600.0

var state: Node
var main: Node
var folder := ""


func _initialize() -> void:
	Engine.max_fps = 60
	folder = ProjectSettings.globalize_path("res://../build/screenshots/praca_dentinhos")
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(120).timeout.connect(func() -> void:
		push_error("PRACA DENTINHOS SHOTS: tempo excedido")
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
	state.call("dev_start_teething")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await pause(1.5)
	await shot("a_home_pronto")
	load("res://scripts/ui/growth_ui.gd").call("open")
	await pause(1.0)
	await shot("b_painel_crescimento")
	root.get_node("Events").emit_signal("sheet_close_requested")
	var panel: Node = main.find_child("GrowthScreen", true, false)
	if panel != null and panel.has_method("queue_free"):
		panel.queue_free()
	await pause(0.5)
	var reason: Variant = state.call("grow")
	print("grow -> '", reason, "'")
	for i in 3:
		await pause(1.0)
		await shot("c_cerimonia_%d" % i)
	main.get("_growth_ceremony").set("_skip", true)
	await pause(3.0)
	await shot("c_cerimonia_cartao")
	# Fecha a cerimônia (botão do cartão) e recebe o prêmio do passo.
	var close_button: Node = main.find_child("CloseCeremony", true, false)
	if close_button is BaseButton:
		(close_button as BaseButton).emit_signal("pressed")
	await pause(1.0)
	await shot("d_depois_cerimonia")
	print("claim -> '", state.call("claim_quest", "growth_3_teething"), "'")
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])
	main.call("show_screen", &"tasks")
	await pause(1.0)
	await shot("e_missoes_cap12")
	var later: Node = main.find_child("UnlockClose", true, false)
	if later is BaseButton:
		(later as BaseButton).emit_signal("pressed")
	await pause(1.0)
	await shot("f_missoes_cap12_limpa")
	print("PRACA DENTINHOS SHOTS: ok em ", folder)
	quit(0)
