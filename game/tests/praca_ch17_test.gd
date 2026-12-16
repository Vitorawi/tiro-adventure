extends "res://tests/praca_ch16_test.gd"
## Capítulo 17 inteiro pela interface (toques reais no guia, no Ir, na Nina, no treino, no passeio do Mirante, no Para crescer
## e no botão Crescer!): Rola, Tiro! -> O mirante (segurar a coleira no susto) -> Tudo pronto? (Para crescer) -> a cerimônia
## do Aventureiro -> o capítulo 18 começa.
##   godot --headless --path game -s res://tests/praca_ch17_test.gd

const ORDER17 := ["lookout_roll", "lookout_walk", "park_check", "growth_6_explorer"]


func _initialize() -> void:
	label = "PRACA CH17"
	super._initialize()


## Capítulos 12 a 16 já feitos: Bolota com coração, coragem Destemido (48), curral, vaca e vara de molinete.
func _finish_chapter_twelve() -> void:
	super._finish_chapter_twelve()
	for id: String in _progress().call("main_quests", 16):
		_progress().claimed_quests[id] = true
	for key: String in ["friend_met:bolota", "friend_gift:bolota", "fish_big", "cart_item:crate", "buy_animal:cow_barn"]:
		_progress().stats[key] = 1
	_progress().tricks["talk"] = true  # o Fala (capítulo 13) já foi aprendido
	_progress().stats["trick_learned:talk"] = 1
	_progress().stats["courage"] = 56
	_progress().stats["courage_level:4"] = 1
	state.call("dev_grant_upgrade", "cow_barn")
	state.call("_changed")


func _data() -> void:
	var quests: Dictionary = db.get("quests")
	var ids: Array = []
	for id: String in _progress().call("main_quests", 17):
		ids.append(id)
	check(ids == ORDER17, "capítulo 17 na ordem: %s" % [ids])
	check(str(quests.park_check.npc) == "lais" and str(quests.park_check.goals[0].key) == "growth_check", "o Tudo pronto? é passo da Laís, por contador")
	check(bool(quests.park_check.get("auto_claim", false)) and int(quests.park_check.rewards.coins) in range(10, 21), "o Tudo pronto? entrega sozinho, prêmio pequeno")
	check(int(quests.lookout_walk.order) < int(quests.park_check.order) and int(quests.park_check.order) < int(quests.growth_6_explorer.order), "o Tudo pronto? vem entre o Mirante e o crescer")
	var speech := str(quests.lookout_walk.dialogue)
	check("Segurar" in speech and "carinho" not in speech, "a fala do Mirante manda segurar a coleira, não fazer carinho: " + speech)
	var by_id := {}
	for lesson: Dictionary in db.get("week_tutorials"):
		by_id[str(lesson.id)] = lesson
	for pair: Array in [["roll", "lookout_roll"], ["lookout", "lookout_walk"], ["growth_check_go", "park_check"], ["growth_check", "park_check"]]:
		var lesson: Dictionary = by_id.get(pair[0], {})
		check(not lesson.is_empty() and str(lesson.quest) == pair[1] and bool(lesson.late) and int(lesson.day) == 17, "lição %s presa a %s" % [pair[0], pair[1]])
		check(str(quests[pair[1]].get("kind", "")) == "main", "%s é passo principal" % pair[1])
	check(str(by_id.roll.steps[3].target) == "Train_roll" and str(by_id.roll.steps[4].target) == "TrickPad", "a lição do Rola vai do Treino ao quadrado de desenhar")
	check(by_id.growth_check.steps.size() == 2 and str(by_id.growth_check.steps[0].target) == "GrowthHeroCard" and str(by_id.growth_check.steps[1].target) == "GrowthSteps", "o Tudo pronto? tem dois Entendi no Para crescer")
	check("Segurar" in str(by_id.lookout.text), "a lição do mirante fala do botão Segurar")


## Passeio inteiro com o robô: pula, agacha e SEGURA nos sustos (inclusive o da bicicleta).
func _autoplay_walk(walk: Control) -> void:
	var bot: GDScript = load("res://tests/helpers/leash_bot.gd")
	var done := {}
	var guard := 0
	while is_instance_valid(walk) and not bool(walk.get("finished")) and guard < 12000:
		guard += 1
		if str(walk.get("state")) == "walk":
			bot.call("apply_due", walk, float(walk.get("_clock")), done, [], true)
		step(walk)
	check(guard < 12000, "o passeio termina")


func _story() -> void:
	# 1. Rola, Tiro!: Ir -> Nina -> Treino -> Treinar (Rola) -> o quadrado de desenhar.
	check(_main() == "lookout_roll", "o capítulo 17 começa pelo Rola, Tiro!: " + _main())
	await create_timer(1.0).timeout
	await _pill_go("roll")
	var guide: Node
	for round in 8:
		guide = await _wait_any("roll", [1, 2, 3, 4], 120)
		if guide == null:
			return
		await _guide_ok(guide, "rola_%d" % int(guide.get("step")))
		var at := int(guide.get("step"))
		if at == 4:
			break
		await _tap_at((guide.get("_anchor_rect") as Rect2).get_center())
		await create_timer(0.5).timeout
		var g2 := main.find_child("WeekTutorial", true, false)
	check(int(guide.get("step")) == 4, "o guia chegou ao quadrado de desenhar: " + str(guide.get("step")))
	check(_visible("TrickTrack") != null and _visible("TrickPad") != null, "o treino do Rola está aberto")
	check(not bool(state.get("progress").tricks.get("roll", false)), "o Rola ainda não foi aprendido")
	check(state.call("learn_trick", "roll") == "", "ensina o Rola (o gesto tem teste próprio): " + str(state.call("learn_trick_error", "roll")))
	await frames(6)
	_quiet()
	check(_progress().claimed_quests.has("lookout_roll") and _main() == "lookout_walk", "o Rola entregou sozinho; próximo: o mirante (%s)" % _main())
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	root.get_node("Events").sheet_close_requested.emit()
	await frames(4)

	# 2. O mirante: Ir começa o passeio junto; a bicicleta pede para segurar a coleira.
	await create_timer(1.0).timeout
	_rest()
	await _pill_go("lookout")
	var walk := game()
	check(walk != null and str(walk.get("route")) == "park_lookout", "o Ir começa o passeio do Mirante")
	if walk == null:
		return
	walk.set("manual", true)
	walk.set_process(false)
	_autoplay_walk(walk)
	await frames(6)
	_quiet()
	check(_stat("leash_walk:park_lookout") >= 1, "o Mirante contou")
	check(bool(state.get("park").calm_story.get("bike", false)), "a bicicleta foi segurada")
	check(int(state.call("courage")) >= 70, "Aventureiro (70) no Mirante: %d" % int(state.call("courage")))
	check(_progress().claimed_quests.has("lookout_walk") and _main() == "park_check", "o Mirante entregou sozinho; próximo: Tudo pronto? (%s)" % _main())
	await create_timer(1.0).timeout

	# 3. Tudo pronto?: Ir abre o Para crescer; dois Entendi.
	await _pill_go("growth_check_go")
	for wait in 240:
		await frames(1)
		if main.find_child("GrowthHeroCard", true, false) != null:
			break
	check(main.find_child("GrowthHeroCard", true, false) != null, "o Ir abriu o painel Para crescer")
	for n in 2:
		guide = await _wait_guide("growth_check", n)
		await _guide_ok(guide, "tudo_pronto_%d" % n)
		if guide == null:
			return
		check(_stat("growth_check") == 0, "a conferência só conta no último Entendi (passo %d)" % n)
		_accept(guide)
	await create_timer(0.5).timeout
	_quiet()
	check(_stat("growth_check") == 1, "a conferência contou")
	check(_progress().claimed_quests.has("park_check") and _main() == "growth_6_explorer", "passo entregue sozinho; próximo: o crescer (%s)" % _main())

	# 4. O Aventureiro: com tudo feito o botão Crescer! aparece; a cerimônia fecha o capítulo.
	state.call("dev_complete_growth_reqs")
	await frames(6)
	await _shot("crescer_pronto")
	var grow_button := _visible("GrowButton") as Button
	check(grow_button != null, "o botão Crescer! aparece com tudo pronto")
	if grow_button == null:
		return
	grow_button.pressed.emit()
	var close: Button
	for wait in 200:
		await create_timer(0.1).timeout
		close = main.find_child("CloseCeremony", true, false) as Button
		if close != null and close.is_visible_in_tree():
			break
	check(str(state.get("growth").phase) == "explorer", "o Tiro cresceu: " + str(state.get("growth").phase))
	check(close != null and close.is_visible_in_tree(), "a cerimônia do Aventureiro abriu")
	await _shot("cerimonia")
	if close != null:
		close.pressed.emit()
	await frames(6)
	_quiet()
	check(state.call("claim_quest", "growth_6_explorer") == "", "recebe o Aventureiro: " + str(state.call("quest_error", "growth_6_explorer")))
	await frames(6)
	check(17 in chapters, "o capítulo 17 completou")
	check(int(_progress().call("chapter_index")) == 18, "o capítulo 18 começa: " + str(_progress().call("chapter_index")))
