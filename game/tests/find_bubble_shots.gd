extends SceneTree
## Capturas do balão do faro (`FindBubble`). Rode SEM --headless, com --resolution 360x780 (e 390x844, 412x915).
## Cava de verdade no Sítio (montinho → `RoomView._dig_find`) e grava em build/screenshots/find_bubble/.
## Falha (código 1) se o balão sair da tela, cobrir o HUD/abas, cortar texto ou abrir cartão grande indevido.
var state: Node
var main: Node
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	await create_timer(0.7).timeout
	await RenderingServer.frame_post_draw
	var size := root.get_visible_rect().size
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/find_bubble/")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder + "%dx%d_%s.png" % [int(size.x), int(size.y), name])


func check(name: String) -> void:
	var bubble := main.find_child("FindBubble", true, false) as Control
	if bubble == null:
		failures.append(name + ": balão não apareceu")
		return
	var card := bubble.find_child("FindCard", true, false) as Control
	var rect := card.get_global_rect()
	print(name, " origem ", bubble.get("_origin"), " cartão ", rect, " embaixo ", bubble.get("_below"))
	var screen := root.get_visible_rect()
	if rect.position.x < 8 or rect.end.x > screen.size.x - 8:
		failures.append(name + ": balão fora da tela na horizontal")
	if rect.position.y < 128:
		failures.append(name + ": balão sobre o HUD")
	if rect.end.y > screen.size.y - 90:
		failures.append(name + ": balão sobre as abas")
	for label: Label in card.find_children("*", "Label", true, false):
		var text_box := label.get_global_rect()
		if text_box.position.x < rect.position.x + 20.0 or text_box.end.x > rect.end.x - 20.0 or text_box.end.y > rect.end.y - 14.0:
			failures.append(name + ": texto colado na borda em " + label.name)
		var font := label.get_theme_font("font")
		var px := label.get_theme_font_size("font_size")
		var lines := maxi(1, label.get_line_count())
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > label.size.x + 1:
			failures.append(name + ": texto cortado em " + label.name)
		if label.get_visible_line_count() < lines:
			failures.append(name + ": linhas escondidas em " + label.name)
	if main.get_node("Celebration").visible:
		failures.append(name + ": abriu o cartão grande")


func dig(farm: Control) -> void:
	var finds: Dictionary = state.get("finds").worlds
	finds.farm.pending = 1
	state.call("_changed")
	farm.call("point_at", "find")
	await create_timer(1.2).timeout
	farm.call("_dig_find")
	# O achado é dado na hora; o balão espera o Tiro correr, cavar e o achado sair da terra.
	for tick in 90:
		if main.find_child("FindBubble", true, false) != null:
			return
		await create_timer(0.1).timeout


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	for id in ["welcome", "lais_bed", "bloblo_meet", "bloblo_more_crops"]:
		state.get("progress").claimed_quests[id] = true
	state.get("progress").seen["intro"] = true
	state.get("progress").seen["npc_intro:bloblo"] = true
	state.call("_changed")
	state.call("dev_advance_time", 25.0)
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	main.get_node("Celebration").hide()
	main.call("show_screen", &"map")
	main.call("_on_world_requested", "farm", "")
	await create_timer(3.0).timeout
	var farm: Control = main.get_node("%WorldsScreen").get("_views")["farm"]
	# 1) mudas de morango (novidade sem item), 2) ferradura velha, 3) pedaço do mapa 1.
	for name: String in ["a_morango", "b_ferradura", "c_mapa"]:
		await dig(farm)
		await create_timer(0.5).timeout
		check(name)
		await shot(name)
		var bubble: Node = main.find_child("FindBubble", true, false)
		if bubble:
			bubble.call("close")
		await create_timer(0.4).timeout
	# 4) o quarto pedaço do mapa também é só o balão ("Mapa completo!").
	for n in [2, 3]:
		state.get("progress").count("find_item:map_piece_%d" % n, 1)
	var result := {"new": ["map_piece_4"], "items": {"map_piece_4": 1}, "label": "", "icon": "find_paw", "origin": Vector2(180, 500)}
	state.get("progress").count("find_item:map_piece_4", 1)
	root.get_node("Events").emit_signal("find_discovered", result)
	await create_timer(1.0).timeout
	check("d_mapa_completo")
	await shot("d_mapa_completo")
	if failures.is_empty():
		print("FIND BUBBLE SHOTS: OK")
		quit(0)
	else:
		for failure in failures:
			print("FAIL ", failure)
		quit(1)
