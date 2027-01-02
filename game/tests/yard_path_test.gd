extends SceneTree
## Caminho do quintal: estrelas por fase, 1 estrela abre a próxima, porteiras e baú; e a tela (`YardPath`).
## godot --headless --path game -s res://tests/yard_path_test.gd

var state: Node
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)


func _initialize() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)  # a conversa da Laís tem teste próprio (path_guide_test)
	create_timer(120).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func _fresh() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_week_goto", 6)
	state.call("dev_content_day", 10)
	state.call("dev_week_hour", 10)
	for mark: String in ["yard_ball_tutorial", "yard_rain_tutorial"]:
		state.get("progress").seen[mark] = true


## Joga a fase com um relatório vazio (0 ponto) e depois escreve a nota à mão: as regras de pontos têm testes próprios.
func _give(kind: String, level: int, stars: int) -> void:
	state.call("_note_stage_stars", kind, level, stars)
	var key := "ball_level" if kind == "ball" else "rain_level"
	if stars > 0:
		state.week.play[key] = maxi(int(state.week.play.get(key, 1)), mini(level + 1, 10))


func _run() -> void:
	state = root.get_node("GameState")
	root.get_node("Events").state_changed.disconnect(Callable(root.get_node("SaveManager"), "_schedule_save"))
	load("res://scripts/ui/home_pace.gd").set("enabled", false)
	_fresh()

	# 1. O caminho: 30 fases alternadas, só a primeira aberta, 6 porteiras.
	var path: Dictionary = state.call("yard_path")
	check((path.stages as Array).size() == 30 and (path.gates as Array).size() == 6, "30 fases e 6 porteiras")
	check(str(path.stages[0].kind) == "ball" and str(path.stages[1].kind) == "catch" and int(path.stages[5].level) == 3, "Bolinha e Chuva alternadas, nível a nível")
	check(bool(path.stages[0].open) and not bool(path.stages[1].open) and int(path.stars) == 0, "só a primeira fase aberta")
	check(str(state.call("start_yard_round", "catch", 1).get("error", "")) != "", "não começa fase fechada")
	check(str(state.call("start_yard_round", "ball", 2).get("error", "")) != "", "nem nível adiante")

	# 2. Uma partida sem acertos não dá estrela; a nota guardada é sempre a melhor.
	var round: Dictionary = state.call("start_yard_round", "ball", 1)
	check(round.has("id") and int(round.level) == 1, "começa a fase 1 no nível 1")
	var result: Dictionary = state.call("yard_ball_finish", int(round.id), {})
	check(int(result.get("stars", -1)) == 0 and not bool(state.call("yard_stage_open", 1)), "0 ponto = 0 estrela, a próxima segue fechada")
	_give("ball", 1, 1)
	check(bool(state.call("yard_stage_open", 1)) and int(state.call("yard_stars_total")) == 1, "1 estrela abre a próxima")
	_give("ball", 1, 3)
	_give("ball", 1, 2)
	check(int(state.call("yard_stage_stars", "ball", 1)) == 3, "fica a melhor nota")

	# 3. A fase escolhida é a que se joga, também no "jogar de novo".
	_give("catch", 1, 2)
	_give("ball", 2, 2)
	round = state.call("start_yard_round", "ball", 1)
	check(int(round.level) == 1, "rejogar a fase 1 usa o nível 1")
	state.call("cancel_yard_round", int(round.id))
	round = state.call("start_yard_round", "ball")
	check(int(round.level) == 1, "jogar de novo repete a fase escolhida")
	state.call("cancel_yard_round", int(round.id))

	# 4. A porteira: fecha a fase 6 até ter 12 estrelas; abrir paga o baú uma vez.
	_give("catch", 2, 1)
	_give("ball", 3, 1)
	state.week.play["path_stars"] = {"ball:1": 2, "catch:1": 1, "ball:2": 1, "catch:2": 1, "ball:3": 1}
	check(int(state.call("yard_stars_total")) == 6 and not bool(state.call("yard_stage_open", 5)), "com 6 estrelas a fase depois da porteira não abre")
	check(str(state.call("open_yard_gate", 0).get("error", "")) == "Faltam 6 estrelas.", "a porteira diz quanto falta")
	_give("ball", 1, 3)
	_give("catch", 1, 3)
	_give("ball", 2, 3)
	_give("catch", 2, 2)
	check(int(state.call("yard_stars_total")) == 12 and not bool(state.call("yard_stage_open", 5)), "12 estrelas: dá para abrir, mas a fase espera a porteira")
	check(str(state.call("open_yard_gate", 1).get("error", "")) != "", "não pula porteira")
	var coins := int(state.get("coins"))
	var opened: Dictionary = state.call("open_yard_gate", 0)
	check(int(opened.get("coins", 0)) == 20 and int(state.get("coins")) == coins + 20, "o baú da primeira porteira dá 20 moedas")
	check(str(state.call("open_yard_gate", 0).get("error", "")) != "" and int(state.get("coins")) == coins + 20, "só uma vez")
	check(bool(state.call("yard_stage_open", 5)), "a fase 6 abriu")

	# 5. Salvar e carregar guarda estrelas e porteiras; quem já tinha nível antes do caminho fica com 2 estrelas.
	var saved: Dictionary = state.call("to_dict")
	state.call("from_dict", saved)
	check(int(state.call("yard_stars_total")) == 12 and int(state.call("yard_gates_open")) == 1, "o save guarda o caminho")
	_fresh()
	state.week.play["ball_level"] = 4
	check(int(state.call("yard_stage_stars", "ball", 3)) == 2 and int(state.call("yard_stage_stars", "ball", 4)) == 0, "save antigo: níveis passados valem 2 estrelas")

	# 6. A tela: caminho no lugar da caixa, balão com Jogar, barra de baixo, porteira.
	_fresh()
	state.week.play["path_stars"] = {"ball:1": 3, "catch:1": 3, "ball:2": 1}
	state.week.play["ball_level"] = 3
	state.week.play["rain_level"] = 2
	var host := Control.new()
	host.size = Vector2(360, 780)
	root.add_child(host)
	var menu: Control = load("res://scripts/ui/yard_path.gd").new()
	menu.set("kind", "yard")
	load("res://scripts/ui/motion.gd").set("reduced", true)
	menu.call("_build", host)
	await process_frame
	check(menu.find_child("YardMenu", true, false) != null and menu.find_child("Stage_19", true, false) != null and menu.find_child("SoonSign", true, false) != null, "a caixa do quintal é o caminho, com as vinte fases")
	for id: String in ["PathTab", "ProgressTab", "CloseBox", "Gate_0", "Gate_3", "PathTiro"]:
		check(menu.find_child(id, true, false) != null, "tem " + id)
	check(str((menu.find_child("PathStars", true, false) as Label).text) == "7", "conta as estrelas no alto")
	check(str((menu.find_child("Gate_0", true, false) as Control).get_meta("state")) == "shut", "porteira fechada até a fase antes dela")
	(menu.find_child("Stage_3", true, false) as Button).pressed.emit()
	var play := menu.find_child("StagePlay", true, false) as Button
	check(play != null, "tocar na fase aberta mostra o balão com Jogar")
	(menu.find_child("Stage_4", true, false) as Button).pressed.emit()
	check(menu.find_child("StageBalloon", true, false) != null and _fresh_play(menu) == null, "fase fechada só explica")
	var box := menu.find_child("YardMenu", true, false) as Control
	var view := menu.find_child("PathView", true, false) as Control
	check(box.get_global_rect().end.y <= 780.0 - 77.0 and box.get_global_rect().position.y >= 100.0 and box.get_global_rect().encloses(view.get_global_rect()), "cabe entre o topo e a barra")
	for node: Node in menu.find_children("*", "Label", true, false):
		var label := node as Label
		if label.is_visible_in_tree() and label.get_global_rect().size.x > 0.0 and (label.get_global_rect().position.x < 0.0 or label.get_global_rect().end.x > 360.5):
			check(false, "texto fora da tela: " + label.text)
	(menu.find_child("ProgressTab", true, false) as Button).pressed.emit()
	var progress := menu.find_child("PathProgress", true, false) as Control
	check(progress.visible and not view.is_visible_in_tree(), "Progresso toma o lugar do mapa")
	check(str((progress.find_child("PlaceStars", true, false) as Label).text) == "7/15", "conta as estrelas do quintal")
	for game: String in ["ball", "catch", "show"]:
		(progress.find_child("Game_" + game, true, false) as Button).pressed.emit()
		var won := progress.find_children("Won_*", "Button", true, false)
		check(won.size() == 8 and won.any(func(one: Node) -> bool: return bool(one.get_meta("owned"))), "oito coisas para ganhar em " + game)
	check(menu.find_child("YardRun", true, false) == null, "a Corrida não mora mais no menu")
	(menu.find_child("PathTab", true, false) as Button).pressed.emit()
	# Porteira pronta: tocar abre e paga.
	state.week.play["path_stars"] = {"ball:1": 3, "catch:1": 3, "ball:2": 3, "catch:2": 2, "ball:3": 1}
	state.week.play["ball_level"] = 4
	state.week.play["rain_level"] = 3
	menu.call("_refresh")
	check(str((menu.find_child("Gate_0", true, false) as Control).get_meta("state")) == "ready", "com 12 estrelas a porteira chama")
	coins = int(state.get("coins"))
	(menu.find_child("Gate_0", true, false) as Button).pressed.emit()
	check(int(state.get("coins")) == coins + 20 and str((menu.find_child("Gate_0", true, false) as Control).get_meta("state")) == "open", "tocar abre a porteira e entrega o baú")
	check(bool(state.call("yard_stage_open", 5)), "a fase depois da porteira abriu")
	menu.call("close", true)
	host.queue_free()
	load("res://scripts/ui/motion.gd").set("reduced", false)
	await process_frame

	_story()
	print("Caminho do quintal: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(0 if failures == 0 else 1)


## O caminho nas missões e no crescer: contadores calculados, passo que anda sozinho e save de antes do portão.
func _story() -> void:
	var progress: Variant
	state.call("reset")
	state.call("_dev_complete_quest", "week_egg_dish")
	progress = state.get("progress")
	check(progress.stat("path_stage") == 1 and progress.stat("path_stars") == 0 and progress.stat("path_gate") == 0, "começo: fase 1, sem estrelas")
	check(str(progress.current_main_quest()) == "week_fetch", "o quintal abre pedindo para chegar à fase 3: " + str(progress.current_main_quest()))
	_give("ball", 1, 1)
	state.call("_changed")
	check(progress.stat("path_stage") == 2 and str(progress.current_main_quest()) == "week_fetch", "fase 2 ainda não basta")
	_give("catch", 1, 1)
	state.call("_changed")
	check(progress.stat("path_stage") == 3 and str(progress.current_main_quest()) == "week_biscuits", "chegou à fase 3: vêm os biscoitos")
	state.call("_dev_complete_quest", "week_book")
	check(str(progress.current_main_quest()) == "week_rope", "a fase 5 volta no capítulo 8: " + str(progress.current_main_quest()))
	_give("ball", 2, 1)
	_give("catch", 2, 1)
	state.call("_changed")
	check(progress.claimed_quests.has("week_rope"), "chegou à fase 5")
	state.call("_dev_complete_quest", "week_down")
	check(str(progress.current_main_quest()) == "week_gate", "depois vem o portão: " + str(progress.current_main_quest()))
	_give("ball", 1, 3)
	_give("catch", 1, 3)
	_give("ball", 2, 3)
	_give("catch", 2, 3)
	state.call("_changed")
	check(progress.stat("path_stars") == 12 and str(progress.current_main_quest()) == "week_gate", "12 estrelas: falta abrir")
	check(not state.call("open_yard_gate", 0).has("error") and str(progress.current_main_quest()) == "week_show", "abriu o portão: vem o show")
	state.call("_dev_complete_quest", "week_show")
	var old: Dictionary = state.call("to_dict")
	old.progression.claimed_quests.erase("week_gate")
	old.week.play.erase("path_gates")
	state.call("from_dict", old)
	check(state.get("progress").claimed_quests.has("week_gate") and str(state.get("progress").current_main_quest()) == "teeth_3_ring", "quem já fez o show segue em frente")
	# Todo pedido da história e do crescer cabe no caminho pintado (30 fases, 6 portões).
	var db: Node = root.get_node("Database")
	for quest: Dictionary in db.quests.values():
		for goal: Dictionary in quest.goals:
			if str(goal.get("key", "")).begins_with("path_"):
				check(int(goal.target) <= {"path_stage": 30, "path_stars": 90, "path_gate": 6}[str(goal.key)], "pedido cabe no trecho pintado: " + str(goal.label))
	for phase: Dictionary in db.growth.phases:
		for req: Dictionary in phase.get("requirements", []):
			if str(req.get("counter", "")) == "play_stars":
				check(int(req.qty) <= 90 and bool(req.total), "o crescer pede estrelas que já dá para ganhar")


func _fresh_play(menu: Control) -> Node:
	for node: Node in menu.find_children("StagePlay", "Button", true, false):
		if not node.is_queued_for_deletion():
			return node
	return null
