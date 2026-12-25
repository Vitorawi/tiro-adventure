extends SceneTree
## A faixa do próximo passo (NextStep) e o rodapé preso. Comportamento e contrato, não pixel: o passo da vez, toque,
## entrega uma vez só, linha 2 do HUD que some com folha, abas em que a linha aparece e nomes das abas.

var failures: int = 0
var state: Node
var main: Control


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("NEXT_STEP: " + message)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	load("res://scripts/ui/home_pace.gd").set("enabled", false)  # aqui a história anda sem esperar o Tiro (o compasso tem o home_pace_test)
	state.call("reset")
	state.get("progress").seen["intro"] = true
	Motion.reduced = true
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 4:
		await process_frame
	await _hud_claim_resolutions()
	await _footer()
	await _talk_step()
	await _claim_step()
	await _progress_step()
	await _shared_step()
	await _row2_hides()
	await _screens()
	await _story_done()
	Motion.reduced = false
	print("NEXT STEP TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)


func _step() -> Control:
	return main.find_child("NextStep", true, false) as Control


func _reset_fresh() -> void:
	# A chegada do jogo novo (aberta junto com a casca) fala na faixa: aqui ela já passou.
	if is_instance_valid(main.get("_intro")):
		(main.get("_intro") as Node).free()
		main.call("set_tabs_hidden", "arrival", false)
	# Cartões de comemoração de testes anteriores não podem sobrar na tela.
	var catcher := main.get_node_or_null("PopoverCatcher")
	if catcher:
		catcher.queue_free()
		await process_frame
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var card: Variant = main.get(member)
		if card is CanvasLayer:
			(card as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	main.call("show_screen", &"pet")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	_step().set("_tapped_at", -10000)
	_board().call("follow", "")
	root.get_node("Events").emit_signal("state_changed")
	for i in 4:
		await process_frame
	main.call("_check_row2")  # o relógio de 0,2 s da casca pode ainda não ter visto os cartões fechados


## 9. Rodapé: a tábua ilustrada (altura = largura × 311/1080) e o nome de cada aba.
func _footer() -> void:
	var bar := main.get_node("Layout/TabBar") as Control
	check(is_equal_approx(bar.size.y, roundf(main.size.x * 311.0 / 1080.0)), "o rodapé tem a altura da tábua ilustrada (veio %f)" % bar.size.y)
	check(is_equal_approx(bar.get_global_rect().end.y, main.size.y), "o rodapé fica preso à borda de baixo")
	(main.find_child("BagTab", true, false) as Control).visible = true
	await process_frame
	for pair: Array in [["PetTab", "Tiro"], ["MapTab", "Mapa"], ["TasksTab", "Missões"], ["BagTab", "Mochila"]]:
		var title := main.find_child(pair[0], true, false).find_child("Title", true, false) as Label
		check(title != null and title.text == pair[1] and title.is_visible_in_tree(), "aba %s mostra o nome %s" % [pair[0], pair[1]])
	(main.find_child("BagTab", true, false) as Control).visible = false


## 1 e 2. Save novo: a faixa pede o welcome com "Ir", e o toque leva ao lugar.
func _talk_step() -> void:
	await _reset_fresh()
	var step: Control = _step()
	var entry := _current()
	check(step != null and step.visible, "a faixa aparece com a primeira missão")
	check(entry.quest == "welcome" and step.call("state") == "request", "save novo: pede o welcome (veio %s/%s)" % [entry.quest, step.call("state")])
	check(_shows("StepGo") and not _shows("StepCount") and not _shows("StepPips"), "alvo 1 mostra o Ir, sem contagem")
	var heard: Array = []
	root.get_node("Events").world_requested.connect(func(world: String, place: String) -> void: heard.append([world, place]))
	var target: Dictionary = _board().call("target", entry)
	(step.find_child("StepGo", true, false) as Button).pressed.emit()
	for i in 3:
		await process_frame
	if target.has("world"):
		check(not heard.is_empty() and heard[0][0] == target.world and heard[0][1] == target.get("place", ""), "Ir pede o lugar do passo (%s)" % str(heard))
	else:
		check(not heard.is_empty() or target.has("screen") or target.has("intro"), "Ir leva ao destino do passo")


## 3. Pronto: "Pegar" visível, um toque entrega uma vez.
func _claim_step() -> void:
	root.get_node("Database").quests.welcome.erase("auto_claim")  # aqui se mede o passo pronto; no jogo ele se entrega sozinho
	await _reset_fresh()
	state.get("progress").stats["arrival_box"] = 1
	state.get("progress").stats["home_tour"] = 1
	var coins: int = state.get("coins")
	var food: int = state.get("inventory").count("dog_food")
	var mash: int = state.get("inventory").count("puppy_mash")
	state.call("_changed")
	for i in 4:
		await process_frame
	var step: Control = _step()
	check(state.get("progress").claimed_quests.has("welcome"), "o welcome conclui sozinho")
	check(step.call("state") == "prize" and _shows("StepClaim"), "e o prêmio espera na faixa com Pegar (veio %s)" % step.call("state"))
	check(state.get("inventory").count("puppy_mash") == mash, "sem tocar, nada entra")
	step.pressed.emit()
	for i in 4:
		await process_frame
	check(int(state.get("coins")) == coins, "o Ato 1 não paga moeda (veio %d)" % (int(state.get("coins")) - coins))
	check(state.get("inventory").count("puppy_mash") == mash + 1, "o prêmio exato é a papinha pronta")
	check(state.get("inventory").count("dog_food") == food, "estoque de ração preservado")
	check(_current().quest == "lais_feed", "a faixa já mostra lais_feed")
	step.pressed.emit()
	await process_frame
	check(state.get("inventory").count("puppy_mash") == mash + 1, "tocar de novo não paga de novo")


## 4. lais_farm (primeiro passo do Sítio, depois do Ato 1) anda: 0/1 e, feito, o prêmio espera.
func _progress_step() -> void:
	await _reset_fresh()
	state.call("dev_complete_quest", "lais_bed")
	state.call("_changed")
	for i in 4:
		await process_frame
	var entry := _current()
	check(entry.quest == "lais_farm" and int(entry.steps[entry.now].have) == 0, "lais_farm começa em 0/1 (veio %s)" % str(entry.get("quest")))
	root.get_node("Database").quests.lais_farm.erase("auto_claim")  # este caso mede o prêmio esperando; o real se entrega sozinho
	state.get("progress").stats["open:farm"] = 1
	state.call("_changed")
	for i in 4:
		await process_frame
	check(state.get("progress").claimed_quests.has("lais_farm"), "lais_farm conclui")
	check(state.call("prize_waiting", "quest:lais_farm") or _step().call("state") != "prize", "e o que ele paga espera o toque")


## 5. História que aponta para personagem: o passo é o da linha dele.
func _shared_step() -> void:
	await _reset_fresh()
	var progress: Object = state.get("progress")
	var done := false
	for chapter in range(1, (root.get_node("Database").progression.chapters.size()) + 1):
		for id: String in progress.main_quests(chapter):
			if id == "first_sale":
				done = true
				break
			state.call("dev_complete_quest", id)
		if done:
			break
	state.call("_changed")
	for i in 4:
		await process_frame
	var entry: Dictionary = _board().call("story")
	check(entry.quest == progress.current_line_quest("merchant") or entry.quest == "merchant_meet", "o passo é o da linha do Feirante (veio %s)" % entry.quest)
	check(entry.npc == "merchant", "o busto é o do Feirante (veio %s)" % entry.npc)


## 7. A linha 2 some com a folha aberta e volta ao fechar.
func _row2_hides() -> void:
	await _reset_fresh()
	var row2 := main.find_child("HudRow2", true, false) as Control
	check(row2.modulate.a == 1.0, "linha 2 começa visível")
	root.get_node("Events").emit_signal("sheet_requested", "x", Control.new())
	await create_timer(0.35).timeout
	check(row2.modulate.a == 0.0, "folha aberta esconde a linha 2")
	root.get_node("Events").emit_signal("sheet_close_requested")
	await create_timer(0.45).timeout
	check(row2.modulate.a == 1.0, "ao fechar a folha a linha 2 volta")
	main.call("set_row2_blocker", "teste", true)
	check(row2.modulate.a == 0.0, "um bloqueio por chave também esconde")
	main.call("set_row2_blocker", "teste", false)
	check(row2.modulate.a == 1.0, "e solta ao remover a chave")


## 8. A linha aparece na Home e no Mapa; em Missões e Mochila a faixa não repete a história.
func _screens() -> void:
	await _reset_fresh()
	var step: Control = _step()
	for screen_id: StringName in [&"map", &"tasks", &"bag"]:
		main.call("show_screen", screen_id)
		root.get_node("Events").emit_signal("state_changed")
		await create_timer(0.6).timeout
		for i in 8:  # um aviso pode falar ali por um instante: o que se confere é a história
			if str(main.get("_notice").call("showing")) == "":
				break
			main.get("_notice").call("finish_current")
			await process_frame
		var shown := screen_id == &"map"
		check(step.is_visible_in_tree() == shown, "a faixa em %s: %s" % [screen_id, "à vista" if shown else "recolhida"])
		main.call("show_screen", &"pet")
		await create_timer(0.6).timeout
		check(step.is_visible_in_tree(), "a faixa volta ao sair de %s para a Home" % screen_id)


## 6. História concluída: a faixa não pede mais história.
func _story_done() -> void:
	await _reset_fresh()
	var progress: Object = state.get("progress")
	for chapter in range(1, (root.get_node("Database").progression.chapters.size()) + 1):
		for id: String in progress.main_quests(chapter):
			state.call("dev_complete_quest", id)
	state.call("_changed")
	for i in 4:
		await process_frame
	check((_board().call("story") as Dictionary).is_empty(), "história concluída: sem passo da história")
	check(str(_current().get("kind", "")) != "story", "e a faixa não pede história")


func _board() -> GDScript:
	return load("res://scripts/ui/quest_board.gd") as GDScript


func _current() -> Dictionary:
	return _board().call("current")


func _shows(node_name: String) -> bool:
	return (_step().find_child(node_name, true, false) as Control).is_visible_in_tree()


## Regressão Home: componente padrão, limites e resgate via toque nas três telas.
func _hud_claim_resolutions() -> void:
	root.get_node("Database").quests.welcome.erase("auto_claim")  # aqui se mede o passo pronto; no jogo ele se entrega sozinho
	Input.emulate_mouse_from_touch = true
	for resolution: Vector2i in [Vector2i(360, 780), Vector2i(390, 844), Vector2i(412, 915)]:
		root.size = resolution
		await _reset_fresh()
		state.get("progress").stats["arrival_box"] = 1
		state.get("progress").stats["home_tour"] = 1
		state.call("_changed")
		state.update_week()
		for candidate: Dictionary in state.week_card_candidates():
			state.take_week_card(candidate)
		main.call("_check_row2")
		await create_timer(0.7).timeout  # a faixa troca de pessoa com uma animação curta
		var step := _step()
		var claim := step.find_child("StepClaim", true, false) as Control
		var face := step.find_child("StepBust", true, false) as Control
		check(claim.is_visible_in_tree() and step.modulate.a > 0.99, "Pegar visível em %s" % resolution)
		check(step.get_global_rect().encloses(claim.get_global_rect()), "Pegar dentro do cartão em %s" % resolution)
		check(not face.get_global_rect().intersects(claim.get_global_rect()), "Pegar sem sobrepor retrato em %s" % resolution)
		if "--shots" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			var folder := ProjectSettings.globalize_path("res://../build/screenshots/hud_pegar/")
			DirAccess.make_dir_recursive_absolute(folder)
			var file := "faixa_%dx%d.png" % [resolution.x, resolution.y]
			check(root.get_texture().get_image().save_png(folder + file) == OK, "captura " + file)
		var button := claim as Button
		check(button != null, "StepClaim é botão")
		if button == null: continue
		check((button.get_node("Caption") as Label).text == "Pegar" and not button.disabled, "Pegar ativo")
		check((button.get_node("Art") as TextureRect).texture.resource_path.ends_with("mission_claim.png"), "Pegar é verde (o Ir é laranja)")
		check(button.size.x >= 44 and button.size.y >= 44, "alvo de toque mínimo 44 px")
		var coins: int = state.get("coins")
		var food: int = state.get("inventory").count("dog_food")
		var mash: int = state.get("inventory").count("puppy_mash")
		var point := root.get_final_transform() * claim.get_global_rect().get_center()
		await _screen_tap(point)
		check(not state.call("prize_waiting", "quest:welcome"), "toque pega o prêmio do welcome em %s" % resolution)
		check(int(state.get("coins")) == coins and state.get("inventory").count("puppy_mash") == mash + 1 and state.get("inventory").count("dog_food") == food, "prêmio exato em %s" % resolution)
		await _screen_tap(point)
		check(int(state.get("coins")) == coins and state.get("inventory").count("puppy_mash") == mash + 1 and state.get("inventory").count("dog_food") == food, "segundo toque não duplica em %s" % resolution)
		print("HUD PEGAR %s: toque e estilo verificados" % resolution)
	await _reset_fresh()


func _screen_tap(point: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = point
		event.pressed = down
		Input.parse_input_event(event)
		for i in 2: await process_frame
	for i in 4: await process_frame
