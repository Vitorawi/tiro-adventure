extends SceneTree
## Horta nova no mapa: camadas do `PlotView` por estado, gestos das `FarmHands` com toque de verdade (root.push_input),
## colheita parcial, abrir canteiro e "Menos animação". Usa o Sítio de verdade, sem SaveManager.
## --headless --path game -s res://tests/farm_view_test.gd

var failures := 0
var state: Node
var events: Node
var main: Control
var farm: Control
var toasts: Array[String] = []
var gained: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()
	create_timer(90).timeout.connect(func() -> void:
		print("FARM VIEW TEST: TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FALHOU: ", message)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func view(index: int) -> Node2D:
	return farm.call("plot_view", index) as Node2D


func layers(index: int) -> Dictionary:
	return view(index).call("layers")


func hands() -> Control:
	return farm.call("farm_hands") as Control


func fx() -> Control:
	return hands().get("fx") as Control


func status(index: int) -> String:
	return state.call("plot_status", index)


func center(index: int) -> Vector2:
	return farm.call("world_to_screen", farm.call("plot_center", index)) as Vector2


func camera() -> Vector2:
	return (farm.get("_content") as Control).position


func _mouse(kind: String, at: Vector2) -> void:
	var event: InputEventMouse
	if kind == "motion":
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		motion.relative = Vector2(12, 0)
		event = motion
	else:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = kind == "press"
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if button.pressed else 0
		event = button
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	root.push_input(event, true)


## Arrasta o dedo (toque + o mouse emulado dele) pelos pontos.
func drag(points: Array) -> void:
	_touch(0, points[0], true)
	_mouse("press", points[0])
	await process_frame
	var from: Vector2 = points[0]
	for i in range(1, points.size()):
		for step in 4:
			_mouse("motion", from.lerp(points[i], (step + 1) / 4.0))
			await process_frame
		from = points[i]
	_mouse("release", from)
	_touch(0, from, false)
	await process_frame


func tap(at: Vector2) -> void:
	_touch(0, at, true)
	_mouse("press", at)
	await process_frame
	_mouse("release", at)
	_touch(0, at, false)
	await process_frame


func empty_plots() -> void:
	var plots: Array = state.get("plots")
	for i in plots.size():
		plots[i] = {"crop": "", "ready_at": 0.0}
	(state.get("inventory") as RefCounted).call("from_dict", {})
	state.call("_changed")


func plant(indices: Array, ripe: bool = false) -> void:
	for index: int in indices:
		check(state.call("plant", index, "carrot") == "", "plantar %d" % index)
		if ripe:
			state.get("plots")[index]["ready_at"] = float(state.call("now")) - 1.0
	state.call("_changed")


## Volta a câmera e espera as animações curtas assentarem.
func settle(seconds: float = 0.15) -> void:
	farm.call("recenter")
	await wait(maxf(seconds, 0.45))


func _run() -> void:
	var began := Time.get_ticks_msec()
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	events = root.get_node("Events")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_grant_upgrade", "farm")
	state.call("_mark_all_seen")
	state.get("progress").seen["npc_intro:bloblo"] = true
	state.set("unlocked_plots", 5)
	state.set("coins", 500)
	Motion.reduced = false
	events.toast_requested.connect(func(text: String) -> void: toasts.append(text))
	events.items_gained.connect(func(items: Dictionary, coins: int, _origin: Vector2) -> void: gained.append({"items": items, "coins": coins}))
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await wait(0.3)
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await wait(0.6)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro):
		(intro as Node).queue_free()
	main.set("_modal_queue", [] as Array[Callable])
	farm = main.find_child("World_farm", true, false)
	farm.call("_animate_objects")
	check(hands() != null and view(0) != null, "o Sítio tem mãos e camadas nos canteiros")
	empty_plots()
	await settle()

	await _test_layers()
	await _test_water_and_drag()
	await _test_reap_drag()
	await _test_camera_and_pinch()
	await _test_buttons_and_box()
	await _test_partial()
	await _test_buy()
	await _test_reduced()

	print("tempo dentro do jogo: %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	print("FARM VIEW TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# 1 — cada estado mostra as camadas certas.
func _test_layers() -> void:
	empty_plots()
	plant([1, 2])
	plant([3], true)
	state.call("water", 2)
	await wait(1.2)
	var empty := layers(0)
	check(empty.bed and empty.plus and not empty.plant and not empty.drop and not empty.dry, "vazio: canteiro e +  %s" % empty)
	var thirsty := layers(1)
	check(thirsty.dry and thirsty.drop and thirsty.plant and thirsty.rail and not thirsty.wet and not thirsty.plus, "com sede: terra seca, gota, moldura  %s" % thirsty)
	check(int(thirsty.stage) == 0, "recém-plantado é montinho")
	var wet := layers(2)
	check(wet.wet and not wet.drop and not wet.dry and wet.rail, "regado: terra escura sem gota  %s" % wet)
	var ripe := layers(3)
	check(int(ripe.stage) == 4 and not ripe.rail and not ripe.drop and ripe.count == 0, "pronto: fase 4, sem moldura  %s" % ripe)
	var sale := layers(5)
	check(sale.sign and sale.spot and not sale.bed, "à venda: contorno e placa  %s" % sale)
	var closed := layers(7)
	check(not closed.sign and not closed.spot and not closed.bed and not closed.plant, "fechado: nada  %s" % closed)
	var before := toasts.size()
	await tap(center(7))
	await wait(0.2)
	check(not (hands().find_child("FarmBuy", false, false) as Control).visible and toasts.size() == before, "tocar no fechado que não está à venda não faz nada")
	await tap(center(1) + Vector2(0, 0))
	await wait(0.1)
	check(status(1) == "growing", "tocar na planta com sede não colhe nada")
	await tap(center(2))
	await wait(0.2)
	var tag := hands().find_child("TimeTag", false, false) as Control
	check(tag != null and tag.visible and str(tag.get("text")).contains(":"), "tocar na que cresce mostra o tempo")
	await wait(2.1)
	check(not tag.visible, "e a etiqueta some em 2 s")


# 2 — arrastar o dedo rega três canteiros; a terra muda e a planta dá um salto.
func _test_water_and_drag() -> void:
	empty_plots()
	plant([0, 1, 2])
	await settle(1.2)
	var stage_before := float(view(1).get("_growth"))
	var cam := camera()
	await drag([center(0), center(1), center(2)])
	await wait(1.3)
	for i in [0, 1, 2]:
		check(bool(state.call("plot", i).get("watered", false)), "canteiro %d regado no arrasto" % i)
		check(layers(i).wet and not layers(i).dry and not layers(i).drop, "canteiro %d: terra molhada %s" % [i, layers(i)])
	check(float(view(1).get("_growth")) > stage_before + 0.2, "a rega adianta o desenho (%.2f -> %.2f)" % [stage_before, float(view(1).get("_growth"))])
	check(camera().is_equal_approx(cam), "a câmera não se moveu ao regar")
	check(not bool(state.get("album_water_drag")), "o arrasto de rega termina")


# 3 — arrastar colhe três; os legumes vão para o cesto e depois para a Mochila.
func _test_reap_drag() -> void:
	empty_plots()
	plant([0, 1, 2], true)
	await settle()
	var cam := camera()
	gained.clear()
	await drag([center(0), center(1), center(2)])
	check(status(0) == "empty" and status(1) == "empty" and status(2) == "empty", "três colhidos num arrasto")
	var total := int((state.get("inventory") as RefCounted).call("count", "carrot"))
	check(total >= 3, "cenouras guardadas (%d)" % total)
	for event: Dictionary in gained:
		check((event.items as Dictionary).is_empty(), "o voo de sempre só leva moedas")
	check(camera().is_equal_approx(cam), "a câmera não se moveu ao colher")
	await wait(1.05)
	check(bool(fx().call("basket_visible")) and int(fx().call("basket_count")) > 0, "o cesto está recebendo")
	await wait(2.2)
	check(not bool(fx().call("basket_visible")), "o cesto foi embora")
	check(not layers(0).plant and layers(0).plus, "vazio de novo, com +  %s" % layers(0))


# 4 — começar fora de planta mexe a câmera; dois dedos não colhem.
func _test_camera_and_pinch() -> void:
	empty_plots()
	plant([3], true)
	await settle()
	farm.call("_zoom_at", (farm as Control).size / 2.0, 1.1)
	await wait(0.2)
	var cam := camera()
	var start := Vector2(40, 330)  # abaixo do botão do mapa
	check(int(hands().call("hit", start, false)) < 0, "o ponto de partida está fora dos canteiros")
	await drag([start, start + Vector2(120, 30), center(3)])
	check(status(3) == "ready", "arrasto que começa fora não colhe")
	check(not camera().is_equal_approx(cam), "e mexe a câmera")
	await settle(0.5)
	var at := center(3)
	_touch(0, at, true)
	_mouse("press", at)
	_touch(1, at + Vector2(90, 40), true)
	await process_frame
	_mouse("motion", at + Vector2(6, 0))
	await wait(0.2)
	_mouse("release", at)
	_touch(0, at, false)
	_touch(1, at + Vector2(90, 40), false)
	await wait(0.2)
	check(status(3) == "ready", "pinça em cima da planta não colhe")


# 5 — botões de canto e caixa de sementes.
func _test_buttons_and_box() -> void:
	empty_plots()
	plant([0, 1])
	plant([2, 3], true)
	await settle(0.6)
	var can := hands().find_child("CanButton", false, false) as Control
	var basket := hands().find_child("BasketButton", false, false) as Control
	check(can.visible and basket.visible, "regador e cesto aparecem quando servem")
	var tabs := main.find_child("TabBarArt", true, false) as Control
	check(can.get_global_rect().end.y <= tabs.global_position.y and basket.get_global_rect().end.y <= tabs.global_position.y, "os botões ficam acima das abas")
	await tap(basket.get_global_rect().get_center())
	await wait(1.0)
	check(status(2) == "empty" and status(3) == "empty", "tocar no cesto colhe tudo")
	await tap(can.get_global_rect().get_center())
	await wait(2.2)
	check(bool(state.call("plot", 0).get("watered", false)) and bool(state.call("plot", 1).get("watered", false)), "tocar no regador rega tudo")
	await wait(1.6)
	check(not can.visible and not basket.visible, "e os dois somem")
	await tap(center(2))
	await wait(0.6)
	var box_script: Script = load("res://scripts/ui/seed_box.gd")
	check(box_script.call("is_open_for", farm), "tocar no vazio abre a caixa de sementes")
	check(not layers(3).plus, "com a caixa aberta o + some")
	await tap(Vector2(40, 190))
	await wait(0.6)
	check(not box_script.call("is_open_for", farm), "tocar fora fecha a caixa")
	check(layers(3).plus, "e o + volta")


# 6 — depósito quase cheio: entra o que cabe, o resto fica com "×N".
func _test_partial() -> void:
	empty_plots()
	plant([4], true)
	var inventory := state.get("inventory") as RefCounted
	var total := 0
	for id: String in state.call("plot_job", 4).get("yield", {}):
		total += int(state.call("plot_job", 4)["yield"][id])
	check(total >= 2, "a cenoura rende 2 ou mais (%d)" % total)
	inventory.call("add", "carrot", int(state.call("storage_capacity", "silo")) - int(state.call("storage_used", "silo")) - 1)
	state.call("_changed")
	await settle(0.4)
	var before := int(inventory.call("count", "carrot"))
	await drag([center(4), center(4) + Vector2(16, 0)])
	await wait(0.3)
	var left := 0
	for id: String in state.call("plot_job", 4).get("yield", {}):
		left += int(state.call("plot_job", 4)["yield"][id])
	check(status(4) == "ready", "continua pronto")
	check(int(inventory.call("count", "carrot")) == before + 1, "entrou o que cabia")
	check(left == total - 1 or left >= 1, "o resto espera no canteiro (%d de %d)" % [left, total])
	check(int(layers(4).count) == left and layers(4).plant, "mostra ×%d  %s" % [left, layers(4)])
	var said := toasts.size()
	await tap(center(4))
	await wait(0.2)
	check(toasts.size() == said + 1 and status(4) == "ready", "sem espaço: um aviso só e nada se perde")
	await wait(1.8)


# 7 — placa, balão e canteiro novo.
func _test_buy() -> void:
	empty_plots()
	state.set("coins", 0)
	state.call("_changed")
	await settle(0.4)
	var buy := hands().find_child("FarmBuy", false, false) as Control
	await tap(center(5))
	await wait(0.4)
	check(buy.visible, "tocar no canteiro à venda abre o balão")
	var button := buy.find_child("BuyPlotButton", true, false) as Button
	var price := int(state.call("plot_cost", 5))
	var said := toasts.size()
	await tap(button.get_global_rect().get_center())
	await wait(0.2)
	check(int(state.get("unlocked_plots")) == 5 and toasts.size() > said and toasts[-1] == "Faltam %d moedas" % price, "sem moedas: avisa (%s)" % str(toasts.slice(said)))
	state.set("coins", 500)
	await tap(button.get_global_rect().get_center())
	await wait(1.4)
	check(int(state.get("unlocked_plots")) == 6 and int(state.get("coins")) == 500 - price, "comprou o canteiro")
	check(not buy.visible and layers(5).bed and layers(5).plus and not layers(5).sign, "o canteiro novo está no chão  %s" % layers(5))
	check(layers(6).sign, "a placa passa para o próximo")


# 8 — "Menos animação": colhe como antes, sem cesto.
func _test_reduced() -> void:
	Motion.reduced = true
	empty_plots()
	plant([0], true)
	await settle()
	gained.clear()
	await tap(center(0))
	await wait(0.2)
	check(status(0) == "empty", "colheu")
	check(gained.size() == 1 and not (gained[0].items as Dictionary).is_empty(), "o voo de sempre leva os itens")
	check(not bool(fx().call("basket_visible")) and not bool(fx().call("basket_busy")), "sem cesto")
	plant([1])
	await process_frame
	check(layers(1).dry and layers(1).drop, "estado final sem animação  %s" % layers(1))
	Motion.reduced = false
