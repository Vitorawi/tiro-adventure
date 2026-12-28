extends SceneTree
## Horta: caixa de sementes, toque e arrasto nos canteiros, "Ir" e o que as sementes respeitam.
## Usa o Sítio de verdade (main.tscn), sem SaveManager.
## --headless --path game -s res://tests/tray_test.gd

var failures := 0
var state: Node
var events: Node
var main: Control
var farm: Control
var tray_script: Script
var box_script: Script
var toasts: Array[String] = []
var sheets := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("TRAY: " + message)


## Bandeja aberta agora (null se não há ou se está fechando).
func tray() -> Control:
	var current: Variant = tray_script.get("current")
	if current is Control and is_instance_valid(current) and not bool((current as Control).get("closing")):
		return current as Control
	return null


## Dedo que deixa o fantasma (40 px acima) exatamente sobre o centro do canteiro.
func finger_for(index: int) -> Vector2:
	return (farm.call("world_to_screen", farm.call("plot_center", index)) as Vector2) + Vector2(0, 40)


func empty_plots() -> void:
	var plots: Array = state.get("plots")
	for i in plots.size():
		plots[i] = {"crop": "", "ready_at": 0.0}
	state.call("_changed")


func status(index: int) -> String:
	return state.call("plot_status", index)


func mouse_event(kind: String, position: Vector2) -> InputEvent:
	if kind == "motion":
		var motion := InputEventMouseMotion.new()
		motion.position = position
		motion.global_position = position
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		return motion
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = kind == "press"
	button.position = position
	button.global_position = position
	button.button_mask = MOUSE_BUTTON_MASK_LEFT if button.pressed else 0
	return button


func _run() -> void:
	root.size = Vector2i(360, 780)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	tray_script = load("res://scripts/ui/action_tray.gd")
	box_script = load("res://scripts/ui/seed_box.gd")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.get("progress").seen["npc_intro:bloblo"] = true  # a apresentação da vovó abriria uma folha por cima da horta
	state.set("unlocked_plots", 9)
	state.set("coins", 5000)
	for seed: String in ["pumpkin", "zucchini", "watermelon"]:
		state.get("progress").count("buy:week_%s_seed" % seed)  # mais de uma página na caixa
	Motion.reduced = true
	events.toast_requested.connect(func(text: String) -> void: toasts.append(text))
	events.sheet_requested.connect(func(_title: String, _content: Control) -> void: sheets += 1)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 4: await process_frame
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	for i in 4: await process_frame
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	farm = main.find_child("World_farm", true, false)
	farm.call("_animate_objects")
	empty_plots()
	check((farm.call("plot_indices") as Array).size() == 9, "Sítio com os 9 canteiros do fundo (a estufa é bandeja)")
	var boundary: Sprite2D = farm.find_child("greenhouse", true, false)
	check(boundary.texture.resource_path.ends_with("sitio/greenhouse.webp") and boundary.get_meta("action") == "place:greenhouse", "estufa é uma construção com acesso próprio")
	var greenhouse_panel: Control = load("res://scripts/ui/sheet_builder.gd").call("farm_view", "", true)
	root.add_child(greenhouse_panel)
	await process_frame
	check(greenhouse_panel.find_child("GreenhousePlots", true, false).get_child_count() == 4, "painel da estufa só tem seus quatro canteiros")
	greenhouse_panel.queue_free()

	await _test_state_helpers()
	await _test_plot_at()
	await _test_tap_plants()
	await _test_drag_plant()
	await _test_greenhouse_and_locked()
	await _test_harvest()
	await _test_full_storage()
	await _test_water()
	await _test_closing()
	await _test_real_input()
	await _test_other_paths()
	await _test_first_water_hint()

	print("TRAY TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _test_first_water_hint() -> void:
	main.call("_on_world_requested", "farm", "")
	for i in 4: await process_frame
	empty_plots()
	state.get("progress").claimed_quests.erase("bloblo_more_crops")
	state.get("progress").stats.water = 0
	farm.call("clear_pointer")
	check(farm.call("plant_plot", 0, "carrot") == "", "primeira plantação real")
	for i in 4: await process_frame
	check(is_instance_valid(farm.get("_pointer")), "plantar antes da primeira rega aponta o canteiro")
	check(not bool(state.call("plot", 0).get("watered", false)), "seta não rega sozinha")
	if "--water-guide-shots" in OS.get_cmdline_user_args():
		var folder := ProjectSettings.globalize_path("res://../build/screenshots/care_guides")
		DirAccess.make_dir_recursive_absolute(folder)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("first_water.png"))
	farm.call("_on_plot_tapped", 0)
	check(bool(state.call("plot", 0).get("watered", false)), "toque indicado rega de verdade")
	check(not is_instance_valid(farm.get("_pointer")), "rega remove indicação")
	farm.call("plant_plot", 1, "carrot")
	for i in 4: await process_frame
	check(not is_instance_valid(farm.get("_pointer")), "não repete orientação depois de aprender a regar")
	empty_plots()
	state.get("progress").stats.water = 0
	state.get("progress").claimed_quests.bloblo_more_crops = true
	farm.call("plant_plot", 0, "carrot")
	for i in 4: await process_frame
	check(not is_instance_valid(farm.get("_pointer")), "missão concluída também dispensa seta")


# --- 7.1 plant_error / harvest_error ----------------------------------------------------

func _test_state_helpers() -> void:
	check(state.call("plant_error", 0, "carrot") == "", "plant_error vazio quando dá para plantar")
	check(state.call("plant_error", 9, "carrot") != "", "estufa recusa cenoura")
	check(state.call("plant_error", 0, "herbs") != "", "sítio recusa planta só da estufa")
	check(state.call("plant_error", 0, "blueberry") != "", "planta bloqueada por requisito")
	check(state.call("plant_error", 0, "nada") == "Semente desconhecida", "semente desconhecida")
	check(state.call("harvest_error", 0) == "Ainda não está pronto", "harvest_error de canteiro vazio")
	for index in [0, 9]:
		for crop_id: String in ["carrot", "herbs", "strawberry", "blueberry"]:
			var predicted: String = state.call("plant_error", index, crop_id)
			var done: String = state.call("plant", index, crop_id)
			check((predicted == "") == (done == ""), "plant e plant_error concordam (%d, %s)" % [index, crop_id])
			check(predicted == "" or predicted == done, "mesmo motivo (%d, %s)" % [index, crop_id])
			empty_plots()
	state.call("plant", 0, "carrot")
	check(state.call("harvest_error", 0) == "Ainda não está pronto", "plantado mas crescendo")
	state.call("dev_finish_timers")
	check(state.call("harvest_error", 0) == "", "pronto e cabe no depósito")
	empty_plots()


# --- 7.3 plot_at -------------------------------------------------------------------------

func _test_plot_at() -> void:
	for index in farm.call("plot_indices"):
		var center: Vector2 = farm.call("plot_center", index)
		check(farm.call("plot_at", center) == index, "plot_at acha o centro do canteiro %d" % index)
	var center0: Vector2 = farm.call("plot_center", 0)
	check(farm.call("plot_at", center0 + Vector2(0, -300)) == -1, "longe de todos = −1")
	# Losango de 74×50: ampliado 20%, ainda pega um pouco para fora do canto (e não pega muito longe).
	check(farm.call("plot_at", center0 + Vector2(40, 0)) == 0, "folga de 20% à direita")
	check(farm.call("plot_at", center0 + Vector2(0, -29)) == 0, "folga de 20% em cima")
	check(farm.call("plot_at", center0 + Vector2(0, -80)) != 0, "bem acima não é o canteiro 0")
	# Entre dois vizinhos vence o mais perto.
	var between: Vector2 = (farm.call("plot_center", 1) as Vector2).lerp(farm.call("plot_center", 2), 0.3)
	check(farm.call("plot_at", between) == 1, "ponto perto do 1 escolhe o 1")
	check(farm.call("plot_anchor", 0).above.y < center0.y, "a bandeja aponta para cima do canteiro")
	var screen: Vector2 = farm.call("world_to_screen", center0)
	check((farm.call("screen_to_world", screen) as Vector2).distance_to(center0) < 0.01, "screen_to_world desfaz world_to_screen")


# --- 1. toque no canteiro vazio -------------------------------------------------------------

## Caixa de sementes aberta agora (null se não há ou se está fechando).
func box() -> Control:
	return box_script.call("current") as Control


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


## A câmera leva o canteiro para a vista antes de a caixa abrir.
func wait_box() -> Control:
	var deadline := Time.get_ticks_msec() + 3000
	while box() == null and Time.get_ticks_msec() < deadline:
		await process_frame
	await frames()
	return box()


func open_box(index: int) -> Control:
	farm.call("close_tray")
	await frames()
	farm.call("open_plot_tray", index)
	return await wait_box()


func center_of(index: int) -> Vector2:
	return farm.call("world_to_screen", farm.call("plot_center", index)) as Vector2


func layers(index: int) -> Dictionary:
	return (farm.call("plot_view", index) as Node).call("layers")


func hands() -> Control:
	return farm.call("farm_hands") as Control


## Toque e arrasto de verdade, pelo mundo (como o `_gui_input` da sala recebe).
func world_drag(points: Array) -> void:
	farm.call("_gui_input", mouse_event("press", points[0]))
	var from: Vector2 = points[0]
	for i in range(1, points.size()):
		for step in 4:
			farm.call("_gui_input", mouse_event("motion", from.lerp(points[i], (step + 1) / 4.0)))
			await process_frame
		from = points[i]
	farm.call("_gui_input", mouse_event("release", from))
	await frames()


func world_tap(at: Vector2) -> void:
	farm.call("_gui_input", mouse_event("press", at))
	farm.call("_gui_input", mouse_event("release", at))
	await frames()


## Puxa o cartão da caixa para fora e passa por canteiros (toque real, pela janela).
func pull_card(current: Control, id: String, indices: Array) -> void:
	current.call("turn", int(current.call("page_of", id)), false)
	await frames()
	var from := (current.call("card", id) as Control).get_global_rect().get_center()
	root.push_input(mouse_event("press", from), true)
	await process_frame
	root.push_input(mouse_event("motion", from - Vector2(0, 40)), true)
	await process_frame
	var last := from
	for index: int in indices:
		last = center_of(index)
		root.push_input(mouse_event("motion", last), true)
		await process_frame
	root.push_input(mouse_event("release", last), true)
	await frames(4)


func _test_tap_plants() -> void:
	toasts.clear()
	empty_plots()
	farm.call("_animate_objects")
	var point: Vector2 = farm.call("plot_center", 0)
	check(farm.call("_handle_tap", point), "toque no canteiro 0 é tratado")
	var current := await wait_box()
	check(current != null, "tocar no canteiro vazio abre a caixa de sementes")
	if current == null:
		return
	check(sheets == 0, "nenhum painel grande abriu")
	check(tray() == null, "nenhuma bandeja de ação sobre os canteiros")
	var ids: Array = current.call("entry_ids")
	check("carrot" in ids, "a caixa oferece cenoura")
	check(not ("herbs" in ids), "sítio não oferece plantas da estufa")
	check(ids[0] != "blueberry", "bloqueadas vão para o fim")
	check(status(0) == "empty", "o toque que abriu a caixa não planta")
	var wood := current.find_child("Box", true, false) as Control
	check(wood.get_global_rect().end.y <= farm.get_viewport_rect().size.y + 1.0, "a caixa cabe na tela")
	check(toasts.is_empty(), "abrir não gera aviso de erro")
	# A última página usada volta aberta.
	check(int(current.call("page_count")) > 1, "há mais de uma página")
	current.call("turn", 1, false)
	farm.call("close_tray")
	var again := await open_box(4)
	check(again != null and int(again.get("page")) == 1, "a caixa volta na última página usada")
	if again:
		again.call("turn", 0, false)
		again.call("aim_at", 3)
		again.call("pick", "potato")
		check(status(3) == "growing" and state.call("plot", 3)["crop"] == "potato", "escolher a batata planta no canteiro marcado")
	farm.call("close_tray")
	await frames()
	empty_plots()


# --- 2. plantar vários puxando o cartão ----------------------------------------------------------

func _test_drag_plant() -> void:
	toasts.clear()
	empty_plots()
	state.call("plant", 0, "carrot")
	var planted_at: float = state.call("plot", 0)["planted_at"]
	var current := await open_box(1)
	check(current != null, "caixa no canteiro 1")
	if current == null:
		return
	await pull_card(current, "carrot", [1, 2, 3, 0])
	check(status(1) == "growing" and status(2) == "growing" and status(3) == "growing", "puxar plantou 1, 2 e 3")
	check(float(state.call("plot", 0)["planted_at"]) == planted_at, "canteiro 0 (já plantado) ficou intacto")
	check(state.call("plot", 0)["crop"] == "carrot", "0 continua cenoura")
	check(toasts.is_empty(), "nenhum aviso de erro no arrasto")
	# A horta inteira num gesto: o canteiro de milho fica vazio.
	farm.call("close_tray")
	await frames()
	empty_plots()
	toasts.clear()
	var whole := await open_box(0)
	check(whole != null and status(0) == "empty", "abrir pelo Ir não planta")
	if whole:
		await pull_card(whole, "carrot", [0, 1, 2, 3, 4, 5, 6, 7, 8])
	var planted := 0
	for i in 9:
		if status(i) == "growing": planted += 1
	check(planted == 8 and status(int(root.get_node("Database").get("farm").corn_plot)) == "empty", "o gesto de cenoura deixa o canteiro de milho vazio (%d)" % planted)
	farm.call("close_tray")
	await frames()
	empty_plots()


# --- 3 e 4. estufa e planta bloqueada (a estufa é uma bandeja: os canteiros dela não estão no mapa) ---

func _test_greenhouse_and_locked() -> void:
	empty_plots()
	toasts.clear()
	farm.call("open_greenhouse_tray")
	await frames()
	var current := tray()
	check(current != null, "bandeja da estufa")
	if current == null:
		return
	var ids: Array = current.call("entry_ids")
	check(not ("carrot" in ids) and ("herbs" in ids) and ("strawberry" in ids), "estufa oferece ervas/morango, não cenoura")
	var card := current.call("item_node", "herbs") as Control
	var label := card.find_child("CaptionLabel", true, false) as Label if card else null
	var caption := label.text if label else ""
	check(caption == TimeText.short(int(Database_crop_seconds("herbs") * 0.7)), "o tempo do cartão considera a estufa (%s)" % caption)
	current.call("tap_item", "herbs")
	await frames()
	var plant := current.find_child("Plant", true, false) as Button
	check(plant != null, "o detalhe tem Plantar")
	if plant:
		plant.pressed.emit()
	await frames()
	check(status(9) == "growing" and state.call("plot", 9)["crop"] == "herbs", "as ervas entram na estufa")
	check(status(0) == "empty", "e não no canteiro comum")
	empty_plots()
	await frames()
	# Planta bloqueada: cadeado, não planta, e o "?" abre o "Como fazer".
	check("blueberry" in ids, "mirtilo aparece na estufa")
	var locked_card := current.call("item_node", "blueberry") as Control
	check(locked_card != null and locked_card.find_child("LockIcon", true, false) != null, "bloqueada mostra cadeado")
	sheets = 0
	current.call("tap_item", "blueberry")
	await frames()
	check(current.find_child("Plant", true, false) == null, "bloqueada não tem Plantar")
	var note := current.find_child("LockHint", true, false) as Control
	check(note != null, "e mostra o motivo")
	if note:
		var buttons := note.find_children("*", "Button", true, false)
		check(not buttons.is_empty(), "com o botão do Como fazer")
		if not buttons.is_empty():
			(buttons.back() as Button).pressed.emit()
	await frames()
	check(status(9) == "empty", "tocar na bloqueada não planta")
	check(sheets == 1, "a ajuda abre o Como fazer")
	events.emit_signal("sheet_close_requested")
	farm.call("close_tray")
	await frames()


func Database_crop_seconds(crop_id: String) -> float:
	return float((root.get_node("Database").get("crops") as Dictionary)[crop_id].seconds)


# --- 5. colher -------------------------------------------------------------------------------

func _test_harvest() -> void:
	empty_plots()
	toasts.clear()
	for i in 6:
		state.call("plant", i, "carrot")
	state.call("dev_finish_timers")
	farm.call("_animate_objects")
	var coins_before: int = state.get("coins")
	var carrots_before: int = state.get("inventory").call("count", "carrot")
	for i in 6:
		farm.call("_on_plot_tapped", i)
		await process_frame
		await process_frame
		check(status(i) == "empty", "toque colhe a cenoura %d" % i)
		check(tray() == null and box() == null, "colher %d não abre nada sobre os canteiros" % i)
	check(state.get("coins") == coins_before, "colher não paga moeda (etapa 09)")
	check(state.get("inventory").call("count", "carrot") == carrots_before + 12, "seis toques colhem seis canteiros sem perda")
	# Plantar continua disponível no próximo toque deliberado num canteiro já vazio.
	farm.call("_on_plot_tapped", 0)
	check(await wait_box() != null, "tocar depois no canteiro vazio abre a caixa de sementes")
	farm.call("close_tray")
	await frames()
	empty_plots()


# --- 6. armazenamento cheio -----------------------------------------------------------------------------

func _test_full_storage() -> void:
	empty_plots()
	toasts.clear()
	for i in 4:
		state.call("plant", i, "carrot")
	state.call("dev_finish_timers")
	farm.call("recenter")
	farm.call("_animate_objects")
	await frames()
	var inventory: Object = state.get("inventory")
	var carrots: int = inventory.call("count", "carrot")
	inventory.call("add", "carrot", 5000)
	check(state.call("harvest_error", 1) != "", "depósito cheio: harvest_error explica")
	farm.call("_on_plot_tapped", 1)
	await frames()
	check(status(1) == "ready", "toque com depósito cheio não colhe")
	check(toasts.size() == 1, "um aviso só (do próprio harvest)")
	# Passar o dedo por cima não colhe nem perde plantas, avisando uma vez só no gesto.
	toasts.clear()
	await world_drag([center_of(1), center_of(2), center_of(3)])
	check(status(1) == "ready" and status(2) == "ready" and status(3) == "ready", "arrasto com depósito cheio mantém as plantas")
	check(toasts.size() == 1, "o arrasto avisa só uma vez (%s)" % str(toasts))
	# O botão do cesto também respeita o depósito e explica.
	toasts.clear()
	hands().call("reap_all")
	await frames(6)
	var kept := 0
	for i in 4:
		if status(i) == "ready": kept += 1
	check(kept == 4 and toasts.size() == 1, "o cesto mantém as plantas e avisa uma vez (%s)" % str(toasts))
	inventory.call("remove", "carrot", int(inventory.call("count", "carrot")) - carrots)
	empty_plots()


# --- 9. regar -------------------------------------------------------------------------------------------------

func _test_water() -> void:
	empty_plots()
	toasts.clear()
	for i in 4:
		state.call("plant", i, "carrot")
	farm.call("recenter")
	await frames()
	sheets = 0
	var water_before: int = state.get("progress").stat("water")
	farm.call("_on_plot_tapped", 0)
	check(state.call("water_error", 0) == "Já foi regado", "toque num crescendo regável rega na hora")
	await frames(4)
	check(box() == null and tray() == null, "regar não abre nada")
	var button: Object = hands().get("can_button")
	check((button as Control).visible and int(button.get("count")) == 3, "o regador mostra os que faltam (%d)" % int(button.get("count")))
	await world_drag([center_of(1), center_of(2), center_of(1)])
	check(state.call("water_error", 1) != "" and state.call("water_error", 2) != "", "arrasto regou 1 e 2")
	check(state.call("water_error", 3) == "", "3 ficou sem regar")
	check(state.get("progress").stat("water") == water_before + 3, "cada canteiro só uma vez (%d)" % (state.get("progress").stat("water") - water_before))
	farm.call("_on_plot_tapped", 3)
	check(state.call("water_error", 3) != "", "toque rega o 3")
	await frames(4)
	# Já regado: o toque mostra o tempo que falta numa etiqueta.
	farm.call("_on_plot_tapped", 3)
	await frames()
	var tag := hands().find_child("TimeTag", false, false) as Control
	check(tag != null and tag.visible and str(tag.get("text")) != "", "canteiro regado mostra o tempo restante")
	check(layers(3).wet, "e a terra fica molhada")
	check(sheets == 0 and tray() == null and box() == null, "nada de painel grande nem de caixa")
	# O botão do regador rega todos.
	empty_plots()
	for i in 4:
		state.call("plant", i, "carrot")
	await frames()
	hands().call("water_all")
	await frames(6)
	var dry := 0
	for i in 4:
		if state.call("water_error", i) == "": dry += 1
	check(dry == 0, "o regador rega todos")
	empty_plots()


# --- 8. fechar -----------------------------------------------------------------------------------------------------

func _test_closing() -> void:
	empty_plots()
	var current := await open_box(5)
	check(current != null, "caixa aberta")
	sheets = 0
	events.emit_signal("sheet_requested", "Teste", Label.new())
	await frames()
	check(box() == null, "abrir um painel fecha a caixa")
	events.emit_signal("sheet_close_requested")
	await frames()
	# Tocar fora de canteiros e da caixa fecha sem plantar (o toque é consumido).
	current = await open_box(5)
	await world_tap(farm.global_position + Vector2(20, 200))
	check(box() == null, "tocar fora fecha a caixa")
	check(status(4) == "empty" and status(5) == "empty", "o toque que fechou não plantou nada")
	# Só existe uma caixa por vez.
	await open_box(5)
	await open_box(6)
	check(main.find_children("SeedBox", "", true, false).size() == 1, "uma caixa por vez")
	# Mexer na câmera não fecha a caixa.
	var zoom: float = farm.get("_zoom")
	farm.call("_zoom_at", farm.size / 2.0, zoom * 1.3)
	await frames()
	check(box() != null, "mexer na câmera não fecha a caixa")
	farm.call("recenter")
	await frames()
	# Trocar de aba esconde a sala: fecha.
	main.call("show_screen", &"pet")
	await frames()
	check(box() == null, "trocar de aba fecha a caixa")
	main.call("show_screen", &"map")
	await frames()
	empty_plots()


# --- Evento real (mouse/toque emulado) ---------------------------------------------------------------------------------------

func _test_real_input() -> void:
	empty_plots()
	farm.call("recenter")
	await frames()
	await open_box(0)
	await world_drag([center_of(1), center_of(1) + Vector2(3, 2), center_of(2), center_of(3)])
	check(status(1) == "empty" and status(2) == "empty" and status(3) == "empty", "deslizar a partir do canteiro não planta (só puxando o cartão)")
	check(farm.get("tray_dragging") == false, "e o mundo não fica preso")
	# Toque simples com tremida pequena (< 12 px) continua sendo toque: não planta nada.
	farm.call("close_tray")
	farm.call("recenter")
	await frames()
	empty_plots()
	var spot := center_of(4)
	await world_drag([spot, spot + Vector2(3, 2)])
	var planted := 0
	for i in 9:
		if status(i) == "growing": planted += 1
	check(planted == 0, "toque com tremida pequena não planta (%d)" % planted)
	farm.call("close_tray")
	await frames()
	empty_plots()


# --- Outros caminhos ("Ir", painel de canteiros) -------------------------------------------------------------------------------

func _test_other_paths() -> void:
	empty_plots()
	farm.call("recenter")
	await process_frame
	toasts.clear()
	var places: Script = load("res://scripts/ui/places.gd")
	# "Ir" com planta pedida: caixa no primeiro canteiro vazio, aberta na página da planta e com o cartão dourado.
	state.call("plant", 0, "carrot")
	places.call("run", "farm", "crop:potato")
	var current := await wait_box()
	check(current != null, "Ir com planta abre a caixa")
	if current:
		check(int(current.get("aim")) == 1, "no primeiro canteiro vazio (%d)" % int(current.get("aim")))
		check(int(current.get("page")) == int(current.call("page_of", "potato")), "na página da planta pedida")
		var art := (current.call("card", "potato") as Control).find_child("Art", true, false) as TextureRect
		check(art.texture.resource_path.ends_with("card_want.png"), "a planta pedida vem destacada")
		check(status(1) == "empty", "navegar não planta sozinho")
		current.call("pick", "potato")
		check(status(1) == "growing" and state.call("plot", 1)["crop"] == "potato", "plantou a planta pedida no canteiro marcado")
	# Sem canteiro vazio: aponta e avisa.
	for i in 9:
		if status(i) == "empty":
			state.call("plant", i, "carrot")
	for i in range(9, 13):
		state.call("plant", i, "herbs")
	toasts.clear()
	farm.call("close_tray")
	await frames()
	places.call("run", "farm", "crop:carrot")
	await process_frame
	check(box() == null and "Todos os canteiros estão ocupados" in toasts, "sem vazio: aviso 'Todos os canteiros estão ocupados'")
	check(farm.find_child("Pointer", true, false) != null, "e o alfinete aponta o primeiro canteiro")
	farm.call("clear_pointer")
	# Ir geral: abre a caixa direto, sem passar pelo resumo antigo.
	empty_plots()
	var worlds: Control = main.find_child("WorldsScreen", true, false)
	worlds.call("enter", "farm", "plots")
	var deadline := Time.get_ticks_msec() + 3000
	while box() == null and Time.get_ticks_msec() < deadline:
		await process_frame
	var sheet: Control = main.find_child("Sheet", true, false)
	check(box() != null and "carrot" in box().call("entry_ids"), "Ir para canteiros abre a caixa de sementes direto")
	check(not sheet.call("is_open"), "Ir para canteiros não abre o painel antigo")
	farm.call("close_tray")
	await frames()
	# Estufa respeita seus próprios canteiros, mesmo com a horta vazia.
	places.call("run", "farm", "place:greenhouse")
	await frames()
	check(tray() != null and "herbs" in tray().call("entry_ids"), "Ir para estufa abre as sementes dela")
	farm.call("close_tray")
	await frames()
	empty_plots()
	for i in 9:
		state.call("plant", i, "carrot")
	state.call("dev_finish_timers")
	places.call("run", "farm", "plots")
	await frames(8)
	check(box() == null and tray() == null, "horta pronta não abre nada por cima")
	check(status(0) == "ready", "Ir não colhe automaticamente")
	check((hands().get("basket_button") as Control).visible, "e o cesto fica à mão")
	empty_plots()
	# A consulta explícita continua disponível e leva à barra ao tocar na grade.
	places.call("open", "farm", "plots")
	await create_timer(0.3).timeout
	var tile: Button = null
	for button: Button in sheet.find_children("*", "Button", true, false):
		var caption := button.find_child("CaptionLabel", true, false) as Label
		if str(button.name).begins_with("Plot_") and caption != null and caption.text == "Livre":
			tile = button
			break
	check(tile != null, "resumo de canteiros tem canteiros livres (sem botão Plantar)")
	check(sheet.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Plantar").is_empty(), "os botões Plantar saíram da grade")
	if tile:
		tile.pressed.emit()
		for i in 30: await process_frame
		check(await wait_box() != null, "tocar numa linha do resumo abre a caixa")
		check(not sheet.call("is_open"), "e fecha o painel")
	farm.call("close_tray")
	empty_plots()
