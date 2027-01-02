extends SceneTree
## O alto da cozinha sem nada em cima de nada: o papel da caixa do Feirante, os bilhetes dos pedidos, a lâmpada da Dica,
## Habilidades, a setinha, o cartão da receita e o chapéu do Tiro, em Cozinhar e em Inventar, em três tamanhos de tela.
## Com janela, `-- --shots=<pasta>` grava as telas.

const SIZES := [Vector2i(380, 780), Vector2i(360, 780), Vector2i(439, 780), Vector2i(390, 844)]
var state: Node
var folder := ""
var failures := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): folder = "res://../build/screenshots/%s/" % arg.trim_prefix("--shots=")
	_run.call_deferred()


func check(ok: bool, text: String) -> void:
	if ok: return
	failures += 1
	print("FAIL: ", text)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _run() -> void:
	await process_frame
	state = root.get_node("GameState")
	for c: Dictionary in root.get_node("Events").state_changed.get_connections():
		if (c.callable as Callable).get_method() == &"_schedule_save": root.get_node("Events").state_changed.disconnect(c.callable)
	load("res://scripts/ui/motion.gd").set("reduced", true)
	if folder != "": DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	for area: Vector2i in SIZES:
		await _size(area)
	print("KITCHEN SPACE TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(mini(failures, 1))


func _size(area: Vector2i) -> void:
	root.size = area
	state.call("reset")
	state.progress.seen["intro"] = true
	state.call("dev_set_phase", "puppy")
	state.call("dev_jump_to_chapter", 8)
	state.call("dev_grant_upgrade", "stove")
	state.coins = 60
	state.call("_dev_box", "box_level", 4)  # cinco ingredientes no papel
	for item: String in ["carrot", "potato", "pumpkin", "oat", "egg", "corn", "rice", "banana"]: state.inventory.add(item, 9)
	for list: Array in [["biscoito", ["oat", "carrot"]], ["biscoito", ["oat", "corn"]], ["papinha", ["carrot", "pumpkin"]], ["sopinha", ["carrot", "potato"]]]:
		var told: String = state.call("cook_dish", list[0], list[1])
		if told != "": print("prato ", list, ": ", told)
		for entry: Dictionary in state.call("station", "stove").queue: entry.ready_at = 0.0
		state.call("collect", "stove")
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(0.5)
	main.call("_on_world_requested", "house", "")
	main.call("show_screen", &"map")
	await wait(1.2)
	for modal: String in ["_celebration", "_welcome", "_walk_result"]:
		var node: Variant = main.get(modal)
		if node is CanvasItem or node is CanvasLayer: node.visible = false
	load("res://scripts/ui/places.gd").call("run", "house", "cookbook:")
	await wait(0.5)
	var panel: Control = load("res://scripts/ui/cook_panel.gd").call("current")
	if panel == null:
		check(false, "a cozinha não abriu")
		return
	await wait(0.8)
	var label := "%dx%d" % [area.x, area.y]
	var ids: Array = (panel.get("orders") as Array).map(func(o: Dictionary) -> String: return str(o.id))
	check(ids.any(func(id: String) -> bool: return id.begins_with("box:")), label + ": a caixa está no varal " + str(ids))
	var rail: Control = panel.get("_rail")
	for mode: String in ["cozinhar", "inventar"]:
		panel.call("_go_tab", mode == "inventar", true)
		await wait(0.3)
		if mode == "cozinhar": panel.call("_on_card", _dish(panel))
		await wait(0.2)
		for page in (rail.get("_pages") as Array).size():
			rail.call("turn", page)
			await wait(0.2)
			var where := "%s %s página %d" % [label, mode, page + 1]
			_look(panel, where)
			await _shot("%s_%s_%d" % [label, mode, page + 1])
		rail.call("turn", 0)
	panel.call("close", true)
	main.queue_free()
	await wait(0.2)


func _dish(panel: Control) -> String:
	for entry: Dictionary in panel.call("_entries"):
		if "oat" in str(entry.id) or "biscoito" in str(entry.id): return str(entry.id)
	return str(panel.call("_entries")[0].id)


func _look(panel: Control, where: String) -> void:
	var rail: Control = panel.get("_rail")
	var card: Control = panel.get("_card")
	var chef: Node2D = panel.get("_chef")
	var paper := (card.get("_paper") as Control).get_global_rect()
	var zoom := chef.get_global_transform().get_scale().y
	var tall: float = chef.get("size") * zoom
	# O chapéu começa onde o desenho começa (440/460 acima dos pés).
	var hat := Rect2(chef.global_position.x - tall * 0.2, chef.global_position.y - tall * 440.0 / 460.0 + tall * 0.02, tall * 0.4, tall * 0.3)
	var skills := (panel.get("_hat") as Control).get_global_rect()
	for ticket: Control in rail.call("_shown_ids"):
		var box := (ticket.get("sheet") as Control).get_global_rect() if "sheet" in ticket else (ticket.get("button") as Control).get_global_rect()
		check(not box.intersects(paper), "%s: o cartão da receita cobre o bilhete (%.0f > %.0f)" % [where, box.end.y, paper.position.y])
		check(not box.intersects(hat), "%s: o bilhete corta o chapéu (%.0f > %.0f)" % [where, box.end.y, hat.position.y])
		check(not ticket.get_global_rect().intersects(skills), where + ": bilhete embaixo de Habilidades")
		if "lamp" in ticket:
			var text := ticket.get("text") as Label
			var said := Rect2(text.global_position, text.get_global_transform().get_scale() * Vector2(text.size))
			check(not text.get_meta("lines_over", false), where + ": a frase não cabe: " + text.text)
			check(not said.intersects((ticket.get("lamp") as Control).get_global_rect()), "%s: a lâmpada cobre a frase «%s»" % [where, text.text])
			for line: Array in [["Batata-doce não vale!", true, "Esse não vale!"], ["Acabou a batata-doce!", true, "Esse já acabou!"], ["Dica: leva batata-doce e abóbora!", false, "Use o que acendeu!"],
					["Esse ele já provou!", true], ["Aí falta para outro!", true], ["Esse vale!", false], ["Os três no fogo!", false], ["Tudo pronto!", false], ["Um de cada:", false], ["Use só isto:", false]]:
				ticket.call("_speak", line)
				check(not text.get_meta("lines_over", false), "%s: «%s» não cabe em %.0f" % [where, line[0], text.size.x])
			check(said.size.x > 40.0, where + ": sobra pouco para a frase")
	for arrow: Control in [rail.get("_prev"), rail.get("_next")]:
		if not arrow.visible: continue
		check(not arrow.get_global_rect().intersects(paper), where + ": o cartão cobre a setinha")
		check(not arrow.get_global_rect().intersects(skills), where + ": Habilidades cobre a setinha")


func _shot(id: String) -> void:
	if folder == "": return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(folder + id + ".png"))
