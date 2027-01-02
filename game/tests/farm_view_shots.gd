extends SceneTree
## Capturas da horta nova no mapa. NÃO é teste.
## Rodar SEM --headless, na resolução desejada:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/farm_view_shots.gd
## PNGs em build/screenshots/horta_a/<largura>x<altura>_<tela>.png. Não grava o save pessoal.

var state: Node
var main: Control
var farm: Control
var folder := "res://../build/screenshots/horta_a/"


func _initialize() -> void:
	_run.call_deferred()
	create_timer(500).timeout.connect(func() -> void: quit(1))


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(shot_name: String, seconds: float = 0.0) -> void:
	if seconds > 0.0:
		await wait(seconds)
	# Os avisos do desbloqueio de teste não entram na foto (o de "não coube" fica).
	if not shot_name.begins_with("k_"):
		for node: Node in [main.find_child("TopNotice", true, false), main.find_child("MomentNotice", true, false)]:
			if node is CanvasItem:
				(node as CanvasItem).visible = false
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var image := root.get_texture().get_image()
	image.save_png(path + "%dx%d_%s.png" % [image.get_width(), image.get_height(), shot_name])


func hands() -> Control:
	return farm.call("farm_hands") as Control


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])


## Canteiros: "." vazio, "s" com sede, "w" regado (meio do caminho), "r" pronto, "m" montinho regado.
func _plots(open: int, layout: String, crops: Array = ["carrot"]) -> void:
	var plots: Array = state.get("plots")
	for i in plots.size():
		plots[i] = {"crop": "", "ready_at": 0.0}
	state.set("unlocked_plots", open)
	(state.get("inventory") as RefCounted).call("from_dict", {})
	for i in layout.length():
		var mark := layout[i]
		if mark == ".":
			continue
		var crop := str(crops[i % crops.size()])
		var error: String = state.call("plant", i, crop)
		if error != "":
			print("  plantar ", i, " ", crop, ": ", error)
			continue
		var plot: Dictionary = state.get("plots")[i]
		var seconds := float(plot.ready_at) - float(state.call("now"))
		var done: float = {"s": 0.45, "w": 0.55, "r": 1.0, "m": 0.02}[mark]
		# Só para a foto: empurra o relógio do canteiro para o ponto pedido.
		var shift := seconds * done + (2.0 if mark == "r" else 0.0)
		plot["ready_at"] = float(plot.ready_at) - shift
		if plot.has("planted_at"):
			plot["planted_at"] = float(plot.planted_at) - shift
		if mark == "w" or mark == "m":
			plot["watered"] = true
	state.call("_changed")


func _fresh_view() -> void:
	# Estado final, sem animação de entrada: esconde e mostra a horta.
	_hide_modals()
	farm.call("_animate_objects")
	farm.call("recenter")
	await wait(0.9)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.get_node("Events").state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	saver.set("_save_path", (str(load("res://scripts/util/build_info.gd").call("data_dir")) + "horta_descartavel.json"))
	state = root.get_node("GameState")
	state.call("reset")
	var progress: Object = state.get("progress")
	progress.seen["intro"] = true
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(1.0)
	_hide_modals()
	state.call("dev_unlock_everything")
	state.call("_grant_upgrade", "farm")
	state.call("_mark_all_seen")
	progress.seen["npc_intro:bloblo"] = true
	state.set("coins", 500)
	for crop: String in ["potato", "zucchini", "pumpkin", "wheat", "strawberry", "corn", "watermelon", "corn"]:
		progress.unlocks["crop:" + crop] = true
	progress.unlocks["crop:sweet_potato"] = true
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await wait(2.5)
	farm = main.find_child("World_farm", true, false)

	_plots(2, "..")
	await _fresh_view()
	await shot("a_comeco")

	_plots(6, "sssss")
	await _fresh_view()
	await shot("b_cinco_com_sede")

	_plots(9, "rrrrrrrrr", ["carrot", "potato", "zucchini", "pumpkin", "wheat", "strawberry", "corn", "watermelon", "corn"])
	await _fresh_view()
	await shot("c_tudo_pronto", 1.0)

	_plots(9, ".smwwrrsm", ["carrot", "potato", "strawberry", "zucchini", "pumpkin", "wheat", "watermelon", "potato", "corn"])
	await _fresh_view()
	await shot("d_misturado")

	# Etiqueta do tempo.
	hands().call("look", 3)
	await shot("e_tempo", 0.45)
	await wait(2.0)

	# Regando.
	_plots(6, "sssss")
	await _fresh_view()
	hands().call("water_all")
	await shot("f_regando_1", 0.62)
	await shot("f_regando_2", 0.55)
	await wait(2.6)
	await shot("f_regado")

	# Colhendo: saltando, voando, cesto cheio, indo para a Mochila.
	_plots(9, "rrrrrrrrr", ["carrot", "potato", "zucchini", "pumpkin", "wheat", "strawberry", "corn", "watermelon", "corn"])
	await _fresh_view()
	hands().call("reap_all")
	await shot("g_colhendo_1", 0.42)
	await shot("g_colhendo_2", 0.45)
	await shot("g_colhendo_3", 0.55)
	await shot("h_cesto_cheio", 0.38)
	await shot("i_para_a_mochila", 0.45)
	await shot("j_depois", 1.4)

	# Parcial: não coube tudo.
	_plots(6, "rr")
	(state.get("inventory") as RefCounted).call("add", "carrot", int(state.call("storage_capacity", "silo")) - 1)
	state.call("_changed")
	await _fresh_view()
	farm.call("harvest_plot", 0)
	await shot("k_nao_coube", 3.2)

	# Comprar o próximo.
	_plots(5, ".....")
	await _fresh_view()
	await shot("l_a_venda")
	hands().call("open_sale")
	await shot("m_balao", 0.5)
	var button := hands().find_child("BuyPlotButton", true, false) as Button
	button.pressed.emit()
	await shot("n_caindo", 0.3)
	await shot("o_comprado", 1.2)

	print("FARM VIEW SHOTS: fim")
	quit(0)
