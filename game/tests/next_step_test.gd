extends SceneTree
## Interface 2, etapa 03: a pílula do próximo passo (NextStep + QuestGuide) e o rodapé preso. Comportamento e contrato,
## não pixel: estados, toque, entrega uma vez só, linha 2 do HUD que some com folha, cartão só na Home e nomes das abas.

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
	state.call("reset")
	state.get("progress").seen["intro"] = true
	Motion.reduced = true
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 4:
		await process_frame
	await _hud_claim_resolutions()
	if "--before" in OS.get_cmdline_user_args():
		quit(1 if failures else 0)
		return
	await _footer()
	await _talk_step()
	await _claim_step()
	await _progress_step()
	await _shared_step()
	await _row2_hides()
	await _home_only()
	await _card_rows()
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
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var card: Variant = main.get(member)
		if card is CanvasLayer:
			(card as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	main.set("_quest_rewards", [] as Array[Dictionary])
	main.set("_chapter_done", 0)
	main.call("show_screen", &"pet")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	root.get_node("Events").emit_signal("state_changed")
	for i in 2:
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


## 1 e 2. Save novo: pílula visível no estado `talk`; o cartão leva ao lugar e fecha.
func _talk_step() -> void:
	await _reset_fresh()
	var step: Control = _step()
	var guide: Dictionary = _guide()
	check(step != null and step.visible, "a pílula aparece com a primeira missão")
	check(guide.id == "welcome" and guide.state == "progress", "save novo: welcome em estado talk (veio %s/%s)" % [guide.id, guide.state])
	check(not (step.find_child("StepCount", true, false) as Control).visible and not (step.find_child("StepPips", true, false) as Control).visible, "alvo 1 não mostra contagem")
	var heard: Array = []
	root.get_node("Events").world_requested.connect(func(world: String, place: String) -> void: heard.append([world, place]))
	step.pressed.emit()
	await process_frame
	await process_frame
	var card := main.find_child("StepCard", true, false)
	check(card != null and card.find_child("StepCardGo", true, false) != null and card.find_child("StepCardHelp", true, false) != null, "tocar abre o cartão com Ir e ?")
	var target: Dictionary = load("res://scripts/ui/places.gd").call("quest_target", "welcome")
	(card.find_child("StepCardGo", true, false) as Button).pressed.emit()
	await process_frame
	await process_frame
	await process_frame
	if target.has("world"):
		check(not heard.is_empty() and heard[0][0] == target.world and heard[0][1] == target.get("place", ""), "Ir pede o lugar do passo (%s)" % str(heard))
	else:
		check(not heard.is_empty() or target.has("screen") or target.has("intro"), "Ir leva ao destino do passo")
	check(main.get_node_or_null("PopoverCatcher") == null, "Ir fecha o cartão")


## 3. Pronto: "Pegar" visível, um toque entrega uma vez.
func _claim_step() -> void:
	root.get_node("Database").quests.welcome.erase("auto_claim")  # aqui se mede o passo pronto; no jogo ele se entrega sozinho
	await _reset_fresh()
	state.get("progress").stats["arrival_box"] = 1
	state.get("progress").stats["home_tour"] = 1
	state.call("_changed")
	await process_frame
	await process_frame
	var step: Control = _step()
	check(_guide().state == "ready", "depois de falar com a Laís o passo está pronto")
	check((step.find_child("StepClaim", true, false) as Control).visible, "StepClaim aparece no estado pronto")
	var coins: int = state.get("coins")
	var food: int = state.get("inventory").count("dog_food")
	var mash: int = state.get("inventory").count("puppy_mash")
	step.pressed.emit()
	await process_frame
	await process_frame
	check(state.get("progress").claimed_quests.has("welcome"), "tocar na pílula pronta conclui welcome")
	check(int(state.get("coins")) == coins, "o Ato 1 não paga moeda (veio %d)" % (int(state.get("coins")) - coins))
	check(state.get("inventory").count("puppy_mash") == mash + 1, "o prêmio exato é a papinha pronta")
	check(state.get("inventory").count("dog_food") == food, "estoque de ração preservado")
	check(_guide().id == "lais_feed", "a pílula já mostra lais_feed")
	step.pressed.emit()
	await process_frame
	check(state.get("inventory").count("puppy_mash") == mash + 1, "tocar de novo não paga de novo")
	var catcher := main.get_node_or_null("PopoverCatcher")
	if catcher:
		catcher.queue_free()
	await process_frame
	await process_frame


## 4. lais_farm (primeiro passo do Sítio, depois do Ato 1) anda: 0/1 → 1/1 e fica pronto.
func _progress_step() -> void:
	await _reset_fresh()
	state.call("dev_complete_quest", "lais_bed")
	state.call("_changed")
	await process_frame
	await process_frame
	var guide: Dictionary = _guide()
	check(guide.id == "lais_farm" and guide.state == "progress" and guide.value == 0, "lais_farm começa em progress 0/1 (veio %s/%s/%s)" % [guide.id, guide.state, guide.value])
	root.get_node("Database").quests.lais_farm.erase("auto_claim")  # este caso mede o pronto; o real se entrega sozinho
	state.get("progress").stats["open:farm"] = 1
	state.call("_changed")
	await process_frame
	await process_frame
	guide = _guide()
	check((_step().find_child("StepClaim", true, false) as Control).visible, "pronto mostra o Pegar")
	check(guide.state == "ready", "lais_farm fica pronto")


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
	await process_frame
	await process_frame
	var guide: Dictionary = _guide()
	check(guide.shared, "a história aponta para a linha do personagem (shared)")
	check(guide.id == progress.current_line_quest("merchant") or guide.id == "merchant_meet", "o passo é o da linha do Feirante (veio %s)" % guide.id)
	check(guide.npc == "merchant", "o retrato é o do Feirante (veio %s)" % guide.npc)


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


## 8. O cartão só aparece na Home, inclusive após atualizações de estado nas outras abas.
func _home_only() -> void:
	await _reset_fresh()
	var step: Control = _step()
	for screen_id: StringName in [&"map", &"tasks", &"bag"]:
		main.call("show_screen", screen_id)
		root.get_node("Events").emit_signal("state_changed")
		for i in 4:
			await process_frame
		check(not step.visible, "o cartão continua oculto em %s após atualizar o estado" % screen_id)
		main.call("show_screen", &"pet")
		await process_frame
		check(step.is_visible_in_tree(), "o cartão reaparece ao voltar de %s para a Home" % screen_id)


## 10. Mini-cartão: uma linha por objetivo, medalhão no feito, destaque no primeiro pendente.
func _card_rows() -> void:
	await _reset_fresh()
	var id := "main_5_cooking"
	var quest: Dictionary = root.get_node("Database").quests[id]
	state.get("progress").stats["produce:carrot_snack"] = 2
	var card: Control = load("res://scripts/ui/next_step.gd").call("card", id)
	root.add_child(card)
	await process_frame
	for i in quest.goals.size():
		check(card.find_child("StepGoal_%d" % i, true, false) != null, "o cartão tem a linha StepGoal_%d" % i)
	check(card.find_child("StepGoal_%d" % quest.goals.size(), true, false) == null, "e nenhuma linha a mais")
	check(card.find_child("StepGoalDone_0", true, false) != null, "o objetivo feito mostra o medalhão StepGoalDone_0")
	check(card.find_child("StepGoalDone_1", true, false) == null and card.find_child("StepGoalDone_2", true, false) == null, "os pendentes não mostram medalhão")
	var marked: Array[String] = []
	for row: Node in card.find_children("StepGoal_*", "PanelContainer", true, false):
		if row.has_meta("go_goal") and bool(row.get_meta("go_goal")):
			marked.append(str(row.name))
	check(marked == ["StepGoal_1"], "só o primeiro pendente leva go_goal (veio %s)" % str(marked))
	check(card.find_child("StepRewards", true, false) != null, "o cartão mostra os prêmios (StepRewards)")
	check(card.find_child("StepSpeech", true, false) != null and card.has_meta("popover_bare"), "StepSpeech existe e o cartão pede o Popover sem fundo")
	var tap := card.find_child("StepGoalGo_1", true, false) as Button
	check(tap != null and card.find_child("StepGoalGo_0", true, false) == null, "só objetivo pendente é tocável")
	check(tap != null and tap.size.y >= 43.5, "a linha pendente tem alvo de 44 px")
	for name in ["StepCardHelp", "StepCardGo"]:
		var button := card.find_child(name, true, false) as Control
		check(button != null and button.size.x >= 43.5 and button.size.y >= 43.5, "%s tem alvo de 44 px" % name)
	card.queue_free()
	await process_frame

## 6. História concluída: a pílula some.
func _story_done() -> void:
	await _reset_fresh()
	var progress: Object = state.get("progress")
	for chapter in range(1, (root.get_node("Database").progression.chapters.size()) + 1):
		for id: String in progress.main_quests(chapter):
			state.call("dev_complete_quest", id)
	state.call("_changed")
	await process_frame
	await process_frame
	check(_guide().state == "hidden", "história concluída: estado hidden")
	check(not _step().visible, "história concluída: a pílula some")


func _guide() -> Dictionary:
	return (load("res://scripts/ui/quest_guide.gd") as GDScript).call("current")


## Regressão Home: componente padrão, limites e resgate via toque nas três telas.
func _hud_claim_resolutions() -> void:
	root.get_node("Database").quests.welcome.erase("auto_claim")  # aqui se mede o passo pronto; no jogo ele se entrega sozinho
	Input.emulate_mouse_from_touch = true
	var before := "--before" in OS.get_cmdline_user_args()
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
			var file := ("antes" if before else "depois") + "_%dx%d.png" % [resolution.x, resolution.y]
			check(root.get_texture().get_image().save_png(folder + file) == OK, "captura " + file)
		if before: continue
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
		check(state.get("progress").claimed_quests.has("welcome"), "toque resgata welcome em %s" % resolution)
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
