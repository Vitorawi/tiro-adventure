extends SceneTree
## Capturas e MEDIDAS do Almanaque dos peixes. NÃO é teste da suíte; imprime FAIL e sai com 1 se algo sair torto.
## Rodar SEM --headless, uma resolução por vez:
##   & $env:GODOT_BIN --path game --resolution 360x780 -s res://tests/fish_almanac_shots.gd
## PNGs em build/screenshots/pesca_v2/almanaque/<largura>x<altura>/. Não grava o save pessoal.

var state: Node
var main: Control
var setup: GDScript
var book: GDScript
var folder := "res://../build/screenshots/pesca_v2/almanaque/"
var failures := 0
var only := ""


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	_run.call_deferred()
	create_timer(300).timeout.connect(func() -> void: quit(1))


func _snap(shot: String) -> void:
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var window := DisplayServer.window_get_size()
	var path := ProjectSettings.globalize_path(folder) + "%dx%d/" % [window.x, window.y]
	DirAccess.make_dir_recursive_absolute(path)
	image.save_png(path + shot + ".png")
	var almanac: Node = book.call("current")
	for problem: String in setup.call("problems", almanac, root.get_visible_rect().size):
		failures += 1
		print("  FAIL ", shot, ": ", problem)


func _shot_index(band: String, shot: String) -> void:
	book.call("current").call("show_index", band)
	await _snap(shot)


func _shot_page(id: String, shot: String) -> void:
	book.call("current").call("show_page", id)
	await create_timer(0.6).timeout
	await _snap(shot)


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_growth_ceremony", "_quest_reward", "_walk_result"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	setup = load("res://tests/helpers/almanac_setup.gd")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	_hide_modals()
	book = load("res://scripts/ui/fish_almanac.gd")
	book.call("open", main)
	await create_timer(0.5).timeout

	# Vazio: nunca pescou.
	await _shot_index("raso", "01_indice_raso_vazio")
	await _shot_page("fish_tambaqui", "02_pagina_desconhecido")

	# Misturado.
	setup.call("know", state, "fish_lambari", 3, 12.5, 14, 1)
	setup.call("know", state, "fish_barrigudinho", 2, 4.0, 2)
	setup.call("know", state, "fish_cara", 1)
	setup.call("know", state, "fish_mandi", 2, 24.0, 1)
	setup.call("know", state, "fish_carp", 2, 58.0, 3)
	setup.call("know", state, "fish_cascudo", 3, 41.0, 6, 2)
	setup.call("know", state, "fish_tucunare", 3, 58.0, 9, 0)
	setup.call("know", state, "fish_poraque", 2, 137.0, 1, 1)
	await _shot_index("raso", "03_indice_raso_misturado")
	await _shot_page("fish_lambari", "04_pagina_lambari")
	await _shot_page("fish_cara", "05_pagina_parcial_cara")
	await _shot_page("fish_mandi", "06_pagina_mandi")
	await _shot_index("meio", "07_indice_meio_misturado")
	await _shot_page("fish_cascudo", "08_pagina_cascudo")
	await _shot_index("fundo", "09_indice_fundo_misturado")
	await _shot_page("fish_tucunare", "10_pagina_tucunare")
	await _shot_page("fish_poraque", "11_pagina_poraque")

	# Completo.
	var db: Node = root.get_node("Database")
	for id: String in db.get("fishing").fish:
		setup.call("know", state, id, 3, float(db.get("fishing").fish[id].cm[1]) * 0.96, 7, 1)
	await _shot_index("raso", "12_indice_raso_completo")
	await _shot_index("fundo", "13_indice_fundo_completo")
	await _shot_page("fish_golden", "14_pagina_dourado")

	# Lendas.
	await _shot_index("lendas", "15_indice_lendas")
	await _shot_page("legend_barriguda", "16_pagina_lenda_desconhecida")
	setup.call("legend", state, "legend_vovo", 2)
	setup.call("legend", state, "legend_relampago", 1)
	await _shot_index("lendas", "17_indice_lendas_pegas")
	await _shot_page("legend_vovo", "18_pagina_vovo")
	await _shot_page("legend_relampago", "19_pagina_relampago")

	print("FISH ALMANAC SHOTS: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
