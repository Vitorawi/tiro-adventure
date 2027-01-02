extends SceneTree
## Caixa de sementes (horta nova): páginas, ordem, toque, arrasto, puxar, milho, pedido, troca, fechamento.
## Usa o Sítio de verdade (main.tscn), sem SaveManager. --headless --path game -s res://tests/seed_box_test.gd

var failures := 0
var state: Node
var events: Node
var database: Node
var main: Control
var farm: Control
var box_script: Script
var toasts: Array[String] = []
var real_crops: Dictionary


func _initialize() -> void:
	_run.call_deferred()
	create_timer(120).timeout.connect(func() -> void:
		print("SEED BOX TEST: FAIL (tempo)")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FALHOU: ", message)
		push_error("SEED_BOX: " + message)


func box() -> Control:
	return box_script.call("current") as Control


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func status(index: int) -> String:
	return state.call("plot_status", index)


func crop_at(index: int) -> String:
	return str((state.call("plot", index) as Dictionary).get("crop", ""))


func planted() -> Array[int]:
	var result: Array[int] = []
	for index: int in farm.call("plot_indices"):
		if crop_at(index) != "":
			result.append(index)
	return result


func empty_plots() -> void:
	var plots: Array = state.get("plots")
	for i in plots.size():
		plots[i] = {"crop": "", "ready_at": 0.0}
	state.call("_changed")


func open_box(index: int = 0, focus: String = "") -> Control:
	var current := box()
	if current:
		current.call("close", true)
	await frames()
	var result := box_script.call("open", farm, index, focus) as Control
	await frames()
	return result


func expose_plots() -> void:
	var current := box()
	var top: float = current.call("screen_top")
	var low := 0.0
	for index: int in farm.call("plot_indices"):
		if status(index) != "locked":
			low = maxf(low, (farm.call("world_to_screen", farm.call("plot_center", index)) as Vector2).y)
	if low > top - 8.0:
		farm.call("scroll_by", Vector2(0, low - top + 16.0))
		await frames()


func mouse(kind: String, at: Vector2) -> void:
	if kind == "motion":
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		return
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = kind == "press"
	button.button_mask = MOUSE_BUTTON_MASK_LEFT if button.pressed else 0
	button.position = at
	button.global_position = at
	root.push_input(button, true)


func click(at: Vector2) -> void:
	mouse("press", at)
	await process_frame
	mouse("release", at)
	await frames()


func center(node: Control) -> Vector2:
	return node.get_global_rect().get_center()


func tile(id: String) -> Control:
	return box().call("card", id) as Control


func _run() -> void:
	root.size = Vector2i(360, 780)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	database = root.get_node("Database")
	box_script = load("res://scripts/ui/seed_box.gd")
	real_crops = database.get("crops")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.get("progress").seen["npc_intro:bloblo"] = true
	for seed: String in ["pumpkin", "zucchini", "watermelon"]:
		state.get("progress").count("buy:week_%s_seed" % seed)
	state.set("unlocked_plots", 8)
	state.set("coins", 5000)
	Motion.reduced = true
	events.toast_requested.connect(func(text: String) -> void: toasts.append(text))
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(6)
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await frames(6)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	farm = main.find_child("World_farm", true, false)
	farm.call("recenter")
	await frames(4)
	empty_plots()
	(state.get("inventory") as RefCounted).call("from_dict", {})

	await _test_ready_art()
	await _test_pages()
	await _test_tap()
	await _test_swipe_and_guide_page()
	await _test_carry()
	await _test_corn()
	await _test_request()
	await _test_replant()
	await _test_quick_taps()
	await _test_closing()

	print("tempo dentro do teste: %.1f s" % (Time.get_ticks_msec() / 1000.0))
	print("SEED BOX TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## Culturas de mentira: `count` liberadas (tempos decrescentes, para provar a ordem) e duas trancadas.
func fake_crops(count: int) -> Dictionary:
	var result: Dictionary = {}
	for i in count:
		var data: Dictionary = (real_crops.carrot as Dictionary).duplicate(true)
		data["seconds"] = 60 * (count - i)
		data.erase("early_seconds")
		data.erase("requirements")
		result["fake_%02d" % i] = data
	for id: String in ["fake_lock_a", "fake_lock_b"]:
		var locked: Dictionary = (real_crops.carrot as Dictionary).duplicate(true)
		locked["requirements"] = {"quests": ["nao_existe"]}
		result[id] = locked
	var only: Dictionary = (real_crops.carrot as Dictionary).duplicate(true)
	only["greenhouse"] = "only"
	result["fake_greenhouse"] = only
	return result


## Abrir a caixa não carrega desenho nenhum na hora (era uma pausa de meio segundo) nem refaz a Mochila escondida.
func _test_ready_art() -> void:
	var hands := farm.call("farm_hands") as Control
	for i in 80:
		if (hands.get("_art_todo") as PackedStringArray).is_empty():
			break
		await wait(0.1)
	var listed: PackedStringArray = box_script.call("art_paths")
	check((hands.get("_art_todo") as PackedStringArray).is_empty() and (hands.get("_art") as Array).size() > listed.size(), "o Sítio carrega os desenhos da caixa aos poucos")
	var bag := main.find_child("BagScreen", true, false) as Control
	var bag_nodes := bag.find_children("*", "", true, false)
	Motion.reduced = false  # com a barra de abas descendo de verdade
	var current := await open_box(0)
	await wait(0.5)
	Motion.reduced = true
	check(bag.find_children("*", "", true, false) == bag_nodes, "a barra descendo não refaz a Mochila escondida")
	var pictures: Array[Node] = current.find_children("*", "TextureRect", true, false)
	pictures.append_array(farm.find_child("SeedAim", true, false).find_children("*", "Sprite2D", true, false))
	for node in pictures:
		var path := (node.get("texture") as Texture2D).resource_path
		check(path in listed, "desenho da caixa fora da lista de carregar antes: " + path)
	current.call("close", true)
	main.call("show_screen", &"pet")
	await frames()
	check((hands.get("_art") as Array).is_empty(), "o Sítio escondido devolve a memória dos desenhos")
	main.call("show_screen", &"map")
	await frames()


func _test_pages() -> void:
	for spec: Array in [[2, 1, 186.0], [4, 1, 300.0], [10, 2, 342.0], [29, 5, 342.0]]:
		var open_count: int = spec[0]
		database.set("crops", fake_crops(open_count))
		empty_plots()
		var current := await open_box(0)
		check(current != null, "abre com %d culturas" % open_count)
		if current == null:
			continue
		var ids: Array = current.call("entry_ids")
		check(ids.size() == open_count + 1, "%d liberadas + uma trancada (veio %d)" % [open_count, ids.size()])
		check(str(ids.back()) == "fake_lock_a", "a trancada é a próxima do crops.json e vem no fim")
		check(not "fake_greenhouse" in ids, "planta só de estufa fica fora")
		check(int(current.call("page_count")) == int(spec[1]), "%d culturas dão %d páginas" % [open_count + 1, spec[1]])
		check(absf((current.find_child("Box", true, false) as Control).size.y - float(spec[2])) < 0.5, "altura %d" % spec[2])
		for i in open_count - 1:
			check(float(database.get("crops")[ids[i]].seconds) <= float(database.get("crops")[ids[i + 1]].seconds), "ordem por tempo")
		check((current.find_child("PagePrev", true, false) as Control).visible == (int(spec[1]) > 1), "setas só com páginas")
		current.call("close", true)
	database.set("crops", real_crops)
	await frames()


func _test_tap() -> void:
	empty_plots()
	var current := await open_box(0)
	await expose_plots()
	check(current.find_child("Tile_carrot", true, false) != null, "cartão Tile_carrot")
	check((current.find_child("BoxTitle", true, false) as Control) != null, "título")
	var mark := farm.find_child("SeedAim", true, false) as Node2D
	check(mark != null, "marca no mundo")
	var aim: int = current.get("aim")
	var before := mark.position
	await click(center(tile("carrot")))
	check(crop_at(aim) == "carrot", "toque real planta no canteiro marcado")
	check(int(current.get("aim")) != aim and status(int(current.get("aim"))) == "empty", "a marca anda para um vazio")
	check(mark.position != before, "a marca mudou de lugar")
	check(planted().size() == 1, "um toque, um canteiro")
	# Tocar na trancada não planta.
	var locked: String = (current.call("entry_ids") as Array).back()
	if bool(tile(locked).get("locked")):
		current.call("turn", int(current.call("page_of", locked)), false)
		current.call("pick", locked)
		await frames()
		check(planted().size() == 1, "trancada não planta")


func _test_swipe_and_guide_page() -> void:
	database.set("crops", fake_crops(10))
	empty_plots()
	var current := await open_box(0)
	var view := current.find_child("View", true, false) as Control
	var from := view.get_global_rect().position + Vector2(280, 60)
	mouse("press", from)
	for i in 8:
		mouse("motion", from - Vector2(22.0 * (i + 1), 0))
		await process_frame
	mouse("release", from - Vector2(176, 0))
	await frames()
	check(int(current.get("page")) == 1, "arrastar para o lado troca de página")
	check(planted().is_empty(), "arrastar de lado não planta")
	await click(center(current.find_child("PagePrev", true, false) as Control))
	check(int(current.get("page")) == 0, "seta volta")
	await click(center(current.find_child("PageDot_1", true, false) as Control))
	check(int(current.get("page")) == 1, "bolinha leva à página")
	current.call("turn", 0, false)
	current.call("show_crop", "fake_00")
	check(int(current.get("page")) == 1, "o guia vira até a página do cartão apontado")
	current.call("close", true)
	database.set("crops", real_crops)
	await frames()


func _test_carry() -> void:
	empty_plots()
	var current := await open_box(0)
	await expose_plots()
	current.call("turn", int(current.call("page_of", "carrot")), false)
	await frames()
	var from := center(tile("carrot"))
	mouse("press", from)
	await process_frame
	mouse("motion", from - Vector2(0, 40))
	await process_frame
	var indices: Array = farm.call("plot_indices")
	var wanted: Array[int] = [int(indices[0]), int(indices[1]), int(indices[3])]
	var last := from
	for index: int in wanted:
		last = farm.call("world_to_screen", farm.call("plot_center", index)) as Vector2
		mouse("motion", last)
		await process_frame
	mouse("release", last)
	await frames(4)
	if planted().is_empty():
		print("  diag caixa topo=", current.call("screen_top"), " pontos=", wanted.map(func(i: int) -> Vector2: return farm.call("world_to_screen", farm.call("plot_center", i))), " de=", from)
	for index: int in wanted:
		check(crop_at(index) == "carrot", "puxar semeou o canteiro %d" % index)
	check(planted().size() >= 3, "vários canteiros num gesto")
	current.call("close", true)
	await frames()


func _test_corn() -> void:
	var corn := int(database.get("farm").corn_plot)
	empty_plots()
	var plots: Array = state.get("plots")
	for index: int in farm.call("plot_indices"):
		if index != corn:
			plots[index] = {"crop": "carrot", "planted_at": state.call("now"), "ready_at": float(state.call("now")) + 900.0}
	state.call("_changed")
	check(corn in farm.call("plot_indices"), "o canteiro do milho está na sala")
	var current := await open_box(corn)
	toasts.clear()
	current.call("pick", "carrot")
	await frames()
	check(status(corn) == "empty", "o canteiro 8 não aceita cenoura")
	check(toasts.has("Este canteiro é para milho"), "o motivo vai para o aviso")
	current.call("pick", "corn")
	await frames()
	check(crop_at(corn) == "corn", "o canteiro 8 aceita milho")
	# Marcado no canteiro do milho com outro vazio: a cenoura vai para o outro.
	var other := 3
	plots[corn] = {"crop": "", "ready_at": 0.0}
	plots[other] = {"crop": "", "ready_at": 0.0}
	state.call("_changed")
	current = await open_box(corn)
	check(int(current.get("aim")) == corn, "o toque marca o canteiro do milho")
	current.call("pick", "carrot")
	await frames()
	check(crop_at(other) == "carrot" and status(corn) == "empty", "outra planta vai para o vazio que aceita")
	check(int(current.get("aim")) == corn, "o do milho é o último que a marca procura")
	current.call("close", true)
	await frames()


func _test_request() -> void:
	empty_plots()
	var quests: Dictionary = database.get("quests")
	var chapter: int = state.get("progress").chapter_index()
	quests["_seed_wish"] = {"kind": "main", "chapter": chapter, "order": -100, "npc": "bloblo", "name": "Teste",
		"goals": [{"type": "stat", "key": "harvest:sweet_potato", "target": 99}], "rewards": {}}
	var current := await open_box(0)
	var page: int = current.call("page_of", "sweet_potato")
	check(page > 0, "batata-doce fica depois da primeira página")
	check(int(current.get("page")) == page, "a caixa abre na página do pedido")
	check(tile("sweet_potato").find_child("Face", true, false) != null, "o cartão pedido mostra o rosto")
	current.call("close", true)
	quests.erase("_seed_wish")
	state.call("_changed")
	await frames()
	current = await open_box(0, "carrot")
	check(int(current.get("page")) == int(current.call("page_of", "carrot")), "o Ir abre na página da planta")
	current.call("close", true)
	await frames()


func _test_replant() -> void:
	empty_plots()
	var current := await open_box(0)
	var index: int = current.get("aim")
	var carrots: int = state.get("progress").stat("plant:carrot")
	current.call("pick", "carrot")
	await frames()
	current.call("aim_at", index)
	current.call("pick", "potato")
	await frames()
	check(crop_at(index) == "potato", "tocar no plantado e escolher outra troca a planta")
	check(planted().size() == 1, "a troca não ocupa outro canteiro")
	check(int(state.get("progress").stat("plant:carrot")) == carrots, "o contador da antiga é desfeito")
	check(str(state.call("replant_error", index, "potato")) != "", "mesma planta não troca")
	state.call("water", index)
	check(str(state.call("replant_error", index, "carrot")) != "", "regado não troca")
	var plots: Array = state.get("plots")
	plots[index].watered = false
	plots[index].planted_at = float(state.call("now")) - 121.0
	check(str(state.call("replant_error", index, "carrot")) != "", "depois de 2 minutos não troca")
	current.call("close", true)
	await frames()


func _test_quick_taps() -> void:
	Motion.reduced = false
	empty_plots()
	var current := await open_box(0)
	await wait(0.8)
	current.call("turn", int(current.call("page_of", "carrot")), false)
	await frames()
	var at := center(tile("carrot"))
	for i in 6:
		mouse("press", at)
		mouse("release", at)
		await process_frame
	await wait(1.3)
	check(planted().size() == 6, "seis toques rápidos = seis canteiros (veio %d)" % planted().size())
	check(box() == current, "com vazio sobrando a caixa fica")
	var bar := main.get_node("Layout/TabBar") as Control
	check(absf(bar.offset_bottom) < 0.5 and bar.is_visible_in_tree(), "a barra de abas continua no lugar")
	current.call("close")
	await wait(0.5)
	check(absf(bar.offset_bottom) < 0.5, "a barra de abas segue no lugar")
	# Fechou com a semente ainda no ar: ela cai do mesmo jeito e o canteiro não fica preso.
	empty_plots()
	current = await open_box(0)
	var seeds: Rect2 = tile("carrot").get_global_rect()
	mouse("press", seeds.get_center())
	check(is_equal_approx(tile("carrot").modulate.a, 1.0), "cartão tocado durante a entrada fica inteiro")
	mouse("release", seeds.get_center())
	current.call("pick", "carrot")
	current.call("close", true)
	await wait(1.0)
	var fallen := planted().size()
	check(fallen >= 1 and (box_script.get("_held") as Dictionary).is_empty(), "fechar com a semente no ar planta (%d)" % fallen)
	Motion.reduced = true
	empty_plots()
	current = await open_box(0)
	current.call("pick", "carrot")
	check(planted().size() == 1, "com Menos animação planta na hora")
	current.call("close", true)
	await frames()


func _test_closing() -> void:
	empty_plots()
	var plots: Array = state.get("plots")
	var indices: Array = farm.call("plot_indices")
	for i in range(1, indices.size()):
		if int(indices[i]) != int(database.get("farm").corn_plot):
			plots[indices[i]] = {"crop": "carrot", "planted_at": state.call("now"), "ready_at": float(state.call("now")) + 900.0}
	plots[int(database.get("farm").corn_plot)] = {"crop": "corn", "planted_at": state.call("now"), "ready_at": float(state.call("now")) + 900.0}
	state.call("_changed")
	var current := await open_box(int(indices[0]))
	current.call("pick", "carrot")
	await wait(1.1)
	check(box() == null, "fecha sozinha quando acabam os vazios")
	empty_plots()
	current = await open_box(0)
	var other := box_script.call("open", farm, 1, "") as Control
	await frames()
	check(box() == other and main.find_children("SeedBox", "", false, false).size() == 1, "uma caixa por vez")
	await click(center(other.find_child("CloseBox", true, false) as Control))
	check(box() == null, "fecha no X")
	await open_box(0)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	await frames()
	check(box() == null, "fecha com Esc")
	await open_box(0)
	events.emit_signal("sheet_requested", "Teste", Control.new())
	await frames()
	check(box() == null, "folha fecha")
	events.emit_signal("sheet_close_requested")
	await frames()
	await open_box(0)
	events.emit_signal("world_requested", "farm", "")
	await frames()
	check(box() == null, "viagem fecha")
	await frames(6)
	await open_box(0)
	main.call("show_screen", &"pet")
	await frames()
	check(box() == null, "trocar de tela fecha")
