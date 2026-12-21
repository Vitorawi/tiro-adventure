extends "res://tests/praca_ch13_test.gd"
## Capítulo 14 inteiro pela interface (toques reais no guia, no Ir, na bandeja do Fred, no passeio da trilha e na bandeja
## do Bosque): O Fred -> um petisco para o Fred -> um passeio novo: a trilha (Passear junto, com a Nina) -> conhecer o Guia
## no Bosque -> Conhecer o Bosque (Entendi ×3) -> madeira (Buscar) -> pedrinhas -> o capítulo 15 começa.
##   godot --headless --path game -s res://tests/praca_ch14_test.gd

const ORDER14 := ["trail_fred", "trail_fred_treat", "trail_walk", "park_forest_tour", "trail_wood", "trail_pebbles"]


func _initialize() -> void:
	label = "PRACA CH14"
	super._initialize()


## Capítulos 12 e 13 já feitos: Praça aberta, Pipoca conhecida, coragem de quem terminou o 13.
func _finish_chapter_twelve() -> void:
	for chapter in [12, 13]:
		for id: String in _progress().call("main_quests", chapter):
			_progress().claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk", "nina_pipoca", "nina_trick", "nina_routes"]:
		_progress().claimed_quests[id] = true
	for key: String in ["leash_training", "park_tour", "courage_tour", "growth_tour", "photo_open:h_first_walk", "leash_walk", "leash_walk:park_loop", "walk:park_loop", "friend_met:pipoca", "friend_gift:pipoca", "route:flower_street"]:
		_progress().stats[key] = 1
	_progress().stats["leash_walk:park_loop"] = 2
	_progress().stats["courage"] = 16
	_progress().stats["courage_level:1"] = 1
	_progress().stats["courage_level:2"] = 1
	_progress().stats["week_farewell"] = 1
	state.get("park").routes["park_loop"] = 2
	state.get("park").routes["to_park"] = 1
	state.call("dev_skip_leash_hints")
	state.call("_changed")


func _data() -> void:
	var quests: Dictionary = db.get("quests")
	var ids: Array = []
	for id: String in _progress().call("main_quests", 14):
		ids.append(id)
	check(ids == ORDER14, "capítulo 14 na ordem: %s" % [ids])
	check(str(quests.trail_fred_treat.goals[0].key) == "friend_gift:fred" and str(quests.park_forest_tour.goals[0].key) == "talk:guide" and str(quests.park_forest_tour.goals[1].key) == "forest_tour", "objetivos novos por contador")
	check(str(quests.park_forest_tour.npc) == "guide" and str(quests.trail_fred_treat.npc) == "nina" and str(quests.trail_walk.npc) == "nina", "quem fala em cada passo novo")
	check(not quests.has("trail_guide") and not ("guide" in db.get("worlds").park.npcs) and ("guide" in db.get("worlds").nature.npcs), "o Guia só mora no Bosque")
	check(db.get("walks").walks.forest_trail.requirements.quests == ["trail_fred_treat"], "a trilha abre depois do petisco do Fred")
	check(not db.get("npcs").guide.get("introduction", []).is_empty(), "o Guia se apresenta na primeira conversa")
	check(int(quests.trail_fred.rewards.items.get("sweet_potato_chips", 0)) >= 1, "o prêmio do Fred traz o petisco que ele gosta")
	check(str(db.get("friends").friends.fred.wishes[0].likes) == "sweet_potato_chips", "o Fred gosta de chips de batata-doce")
	for id: String in ["trail_fred_treat", "park_forest_tour"]:
		check(bool(quests[id].get("auto_claim", false)) and int(quests[id].rewards.coins) in range(10, 26), "%s: entrega sozinho, prêmio pequeno" % id)
	check(not quests.has("guide_meet") and int(quests.park_forest_tour.rewards.coins) == 25 and quests.guide_wood.requirements.quests == ["park_forest_tour"], "conhecer o Guia e o Bosque é uma missão só, com um prêmio; a madeira espera o Bosque")
	var by_id := {}
	for lesson: Dictionary in db.get("week_tutorials"):
		by_id[str(lesson.id)] = lesson
	for removed: String in ["trail_fred", "fred_treat", "trail_guide", "trail"]:
		check(not by_id.has(removed), "sem lição %s: o passo se explica sozinho" % removed)
	for pair: Array in [["forest_tour", "park_forest_tour"], ["wood_gather", "guide_wood"]]:
		var lesson: Dictionary = by_id.get(pair[0], {})
		check(not lesson.is_empty() and str(lesson.quest) == pair[1] and bool(lesson.late) and int(lesson.day) == 14, "lição %s presa a %s" % [pair[0], pair[1]])
	check(by_id.forest_tour.steps.size() == 3 and str(by_id.forest_tour.steps[0].target) == "@place_trees", "o tour do Bosque tem três Entendi no lugar do Bosque")
	check(str(by_id.wood_gather.steps[0].target) == "Material_wood", "a lição da madeira aponta Buscar")


## Gancho das capturas (o arquivo de capturas sobrescreve).
func _snap(_name: String) -> void:
	pass


func _press(name: String) -> bool:
	var button := main.find_child(name, true, false) as Button
	if button == null or not button.is_visible_in_tree():
		return false
	button.pressed.emit()
	return true


func _story() -> void:
	# 1. O Fred: Ir leva à Praça e tocar nele é conhecer.
	check(_main() == "trail_fred", "o capítulo 14 começa no Fred: " + _main())
	var chips := int(state.get("inventory").call("count", "sweet_potato_chips"))
	await create_timer(1.0).timeout
	await _pill_go()
	for wait in 80:
		if state.call("friend_met", "fred"):
			break
		await create_timer(0.1).timeout
	check(state.call("friend_met", "fred"), "o Ir leva ao Fred e ele é conhecido")
	await create_timer(0.5).timeout
	_quiet()
	check(_progress().claimed_quests.has("trail_fred") and _main() == "trail_fred_treat", "o Fred entregou o passo; próximo: o petisco (%s)" % _main())
	check(int(state.get("inventory").call("count", "sweet_potato_chips")) >= chips + 2, "o prêmio deu os chips de batata-doce")

	# 2. Um petisco para o Fred: Ir abre a bandeja dele; o guia aponta Dar petisco.
	await create_timer(1.0).timeout
	await _pill_go()
	for wait in 40:
		if main.find_child("GiveTreat", true, false) != null:
			break
		await create_timer(0.1).timeout
	var give := main.find_child("GiveTreat", true, false) as Button
	check(give != null and give.is_visible_in_tree() and not give.disabled, "Dar petisco na bandeja do Fred")
	if give == null:
		return
	check(main.find_child("Hearts", true, false) != null, "os corações aparecem na bandeja")
	var before := int(state.get("inventory").call("count", "sweet_potato_chips"))
	give.pressed.emit()
	await create_timer(0.6).timeout
	_quiet()
	check(int(state.get("inventory").call("count", "sweet_potato_chips")) == before - 1, "o petisco saiu da Mochila")
	check(int(state.call("friend_hearts", "fred")) == 1 and _stat("friend_gift:fred") == 1, "o Fred ganhou o primeiro coração")
	check(int(state.call("friends_with_hearts", 1)) >= 1, "conta como mais um amigo com coração")
	check(_progress().claimed_quests.has("trail_fred_treat") and _main() == "trail_walk", "passo entregue sozinho; próximo: o passeio novo da trilha (%s)" % _main())
	check(str(db.get("walks").walks.forest_trail.requirements.quests[0]) == "trail_fred_treat", "a trilha espera só o petisco")

	# 3. Um passeio novo: Ir começa o passeio junto pela trilha.
	main.call("show_screen", &"pet")
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	await create_timer(0.8).timeout
	_rest()
	await _pill_go()
	var walk := game()
	check(walk != null and str(walk.get("route")) == "forest_trail", "o passeio da trilha começa")
	if walk == null:
		return
	walk.set("manual", true)
	walk.set_process(false)
	_autoplay_walk(walk)
	await frames(6)
	check(_stat("leash_walk:forest_trail") == 1 and state.call("has_upgrade", "forest_open"), "a trilha contou e o Bosque abriu")
	check(_progress().claimed_quests.has("trail_walk") and _main() == "park_forest_tour", "passo entregue sozinho; próximo: o Guia no Bosque (%s)" % _main())
	var entered := false
	for wait in 40:
		if _press("EnterWorld"):
			entered = true
			break
		await create_timer(0.1).timeout
	check(entered, "o cartão da volta leva à Natureza (Entrar)")
	await create_timer(1.5).timeout
	_quiet()

	# 4. O Guia: conhece-se no Bosque (a primeira conversa é a apresentação); depois os três Entendi do lugar.
	load("res://scripts/ui/places.gd").call("open_npc", "guide")
	await create_timer(0.5).timeout
	await _snap("guia_bosque")
	check(_stat("talk:guide") >= 1 and not _progress().claimed_quests.has("park_forest_tour"), "falou com o Guia; a visita ao Bosque ainda falta")
	# Continuar e Vamos! fecham a conversa e a lição começa; a folha não volta por cima dela.
	for button_name: String in ["IntroductionNext", "IntroductionGo"]:
		check(_press(button_name), "a apresentação tem %s" % button_name)
		await create_timer(0.4).timeout
	check(not main.get_node("Sheet").call("is_open"), "Vamos! fecha a conversa do Guia")
	var tour := await _wait_guide("forest_tour", 0, 120)
	check(tour != null and tour.visible and (tour.get("_anchor_rect") as Rect2).has_area(), "a lição do Bosque aparece e é visível na tela")
	# Falar de novo com ele e tocar em Ir também leva à lição, sem reabrir a conversa.
	load("res://scripts/ui/places.gd").call("open_npc", "guide")
	await create_timer(0.6).timeout
	check(_press("QuestGo_park_forest_tour"), "a conversa tem Ir")
	await create_timer(2.5).timeout
	check(not main.get_node("Sheet").call("is_open"), "o Ir não reabre a conversa do Guia")
	_quiet()
	for n in 3:
		var guide := await _wait_guide("forest_tour", n, 120)
		await _guide_ok(guide, "bosque_%d" % n)
		if guide == null:
			return
		check(_stat("forest_tour") == 0, "o tour só conta no último Entendi (passo %d)" % n)
		_accept(guide)
	await create_timer(0.5).timeout
	_quiet()
	check(_stat("forest_tour") == 1, "o tour do Bosque contou")
	check(_progress().claimed_quests.has("park_forest_tour") and _main() == "trail_wood", "passo entregue sozinho; próximo: madeira (%s)" % _main())

	# 5. Madeira: Ir abre a bandeja do Bosque; o guia aponta Buscar.
	await create_timer(1.0).timeout
	await _pill_go()
	var guide := await _wait_guide("wood_gather", 0, 120)
	await _guide_ok(guide, "madeira")
	check(main.find_child("SlotTray", true, false) != null, "a bandeja mostra as vagas de busca")
	check(_press("Material_wood"), "Buscar madeira na bandeja")
	await create_timer(0.5).timeout
	_quiet()
	check(_stat("gather_started") == 1 and not str(state.call("gathering_entry", "trees", 0)).is_empty(), "a busca começou na primeira vaga")
	state.call("dev_finish_timers")
	check(str(state.call("collect_gathering", "trees", 0)) == "", "recolhe a madeira")
	await frames(4)
	_quiet()
	check(_progress().claimed_quests.has("guide_wood") and _main() == "trail_pebbles", "a madeira entregou sozinha; próximo: pedrinhas (%s)" % _main())

	# 6. Pedrinhas: busca no Bosque; a coragem Valente vem do que já foi feito.
	check(str(state.call("start_next_gathering", "trees", "pebbles", "stone")) == "", "busca de pedrinhas")
	state.call("dev_finish_timers")
	check(str(state.call("collect_gathering", "trees", 0)) == "", "recolhe as pedrinhas")
	await frames(4)
	_quiet()
	check(int(state.call("courage")) >= 30, "coragem Valente: %d" % int(state.call("courage")))
	check(_progress().claimed_quests.has("guide_pebbles") and _progress().claimed_quests.has("trail_pebbles"), "as pedrinhas entregaram sozinhas")
	check(14 in chapters, "o capítulo 14 completou")
	check(int(_progress().call("chapter_index")) == 15, "o capítulo 15 começa: %s" % _main())
