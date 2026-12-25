extends "res://tests/praca_ch15_test.gd"
## Capítulo 16 inteiro pela interface (toques reais no guia, no Ir, na placa de compra, no curral, na loja de animais, nos
## canteiros, na pesca e na bandeja do Bolota): o curral -> a primeira vaca -> trigo e leite -> mingau -> peixe grande ->
## ensopado -> o Bolota (picolé) -> o capítulo 17 começa.
##   godot --headless --path game -s res://tests/praca_ch16_test.gd

const ORDER16 := ["farm_cow_barn", "farm_first_cow", "farm_milk", "farm_run", "farm_milk_porridge", "farm_big_fish", "lais_fish_stew", "park_bolota"]
const POPSICLE := "dish_petisco_banana+leite_1"


func _initialize() -> void:
	super._initialize()
	label = "PRACA CH16"  # depois: o de cima põe o nome dele


## Capítulos 12 a 15 já feitos: três amigos com coração, coragem de quem terminou o 15, vara de molinete e armazém.
func _finish_chapter_twelve() -> void:
	for chapter in [12, 13, 14, 15]:
		for id: String in _progress().call("main_quests", chapter):
			_progress().claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk", "nina_pipoca", "nina_trick", "nina_routes", "guide_wood", "guide_pebbles", "merchant_fishing"]:
		_progress().claimed_quests[id] = true
	for key: String in ["leash_training", "park_tour", "courage_tour", "growth_tour", "forest_tour", "gather_started", "photo_open:h_first_walk", "leash_walk", "leash_walk:park_loop", "walk:park_loop", "leash_walk:forest_trail", "friend_met:pipoca", "friend_gift:pipoca", "friend_met:fred", "friend_gift:fred", "friend_met:mel", "friend_gift:mel", "route:flower_street", "week_farewell", "rod:reel_rod", "produce:plank", "produce:crate", "cart_item:crate"]:
		_progress().stats[key] = 1
	_progress().stats["leash_walk:park_loop"] = 2
	_progress().stats["courage"] = 40
	for level in [1, 2, 3]:
		_progress().stats["courage_level:%d" % level] = 1
	state.get("park").routes["park_loop"] = 2
	state.get("park").routes["to_park"] = 1
	state.call("dev_skip_leash_hints")
	for npc_id: String in db.get("npcs"):
		_progress().seen["npc_intro:" + npc_id] = true
	for upgrade: String in ["farm", "stove", "chicken_coop", "workbench", "warehouse"]:
		state.call("dev_grant_upgrade", upgrade)
	state.call("give_rod", "bamboo_rod")
	state.call("give_rod", "reel_rod")
	state.call("dev_fish_xp", 100)
	state.set("coins", 3000)
	state.get("inventory").call("add", "plank", 8)
	state.get("inventory").call("add", "bait_dough", 4)
	state.call("_changed")


func _data() -> void:
	var quests: Dictionary = db.get("quests")
	var ids: Array = []
	for id: String in _progress().call("main_quests", 16):
		ids.append(id)
	check(ids == ORDER16, "capítulo 16 na ordem: %s" % [ids])
	check(str(quests.farm_big_fish.goals[0].key) == "fish_big" and int(quests.farm_big_fish.rewards.coins) in range(10, 21), "o peixe grande é passo novo, por contador, prêmio pequeno")
	check(int(quests.lais_fish_stew.rewards.items.get(POPSICLE, 0)) >= 1, "o prêmio do ensopado traz o picolé do Bolota")
	check(str(state.call("friend_like_item", "bolota")) == POPSICLE, "o favorito do Bolota é o picolé de banana com leite")
	# Plano das missões, regra 5 ("Frase curta"): a fala diz só o que fazer; o degrau de coragem é um passo do pedido.
	check("picolé" in str(quests.park_bolota.dialogue) and "Destemido" in str(quests.park_bolota.goals[2].label), "a fala do Bolota pede o picolé e o passo diz Destemido")
	check(str(quests.farm_milk.goal_go["produce:milk"].place) == "cow_barn", "o Ir do leite leva ao curral")
	var by_id := {}
	for lesson: Dictionary in db.get("week_tutorials"):
		by_id[str(lesson.id)] = lesson
	for pair: Array in [["cow_barn_buy", "farm_cow_barn"], ["cow_buy", "farm_first_cow"], ["wheat_plant", "farm_milk"], ["cow_feed", "farm_milk"], ["milk_dish", "farm_milk_porridge"], ["big_fish", "farm_big_fish"], ["bolota_hi", "park_bolota"], ["bolota_treat", "park_bolota"]]:
		var lesson: Dictionary = by_id.get(pair[0], {})
		check(not lesson.is_empty() and str(lesson.quest) == pair[1] and bool(lesson.late) and int(lesson.day) == 16, "lição %s presa a %s" % [pair[0], pair[1]])
		check(str(quests[pair[1]].get("kind", "")) == "main", "%s é passo principal" % pair[1])
	check(str(by_id.cow_buy.steps[0].target) == "AnimalAction" and str(by_id.cow_buy.steps[1].target) == "Buy_cow_white", "a lição da vaca vai do cercadinho à loja")
	check(by_id.big_fish.steps.size() == 1 and str(by_id.big_fish.steps[0].target) == "@place_fishing", "a lição do peixe leva à lagoa; lá a tela ensina")


func _plant_wheat() -> void:
	var room: Node = main.find_child("World_farm", true, false)
	var index := -1
	for i in state.get("plots").size():
		if str(state.get("plots")[i].get("crop", "")) == "" and room != null and (room.call("plot_indices") as Array).has(i):
			index = i
			break
	check(index >= 0, "há canteiro vazio para o trigo")
	var dock: Object = load("res://scripts/ui/farm_dock.gd").call("current")
	check(dock != null, "o menu do canteiro está aberto")
	if dock != null and index >= 0:
		dock.call("tap_tile", "wheat")
		dock.call("drag_plots", [index])


func _story() -> void:
	# 1. O curral: Ir -> placa de compra -> Construir.
	check(_main() == "farm_cow_barn", "o capítulo 16 começa pelo curral: " + _main())
	await _buy_by_plate("cow_barn_buy", "cow_barn", "curral")
	check(_progress().claimed_quests.has("farm_cow_barn") and _main() == "farm_first_cow", "o curral entregou sozinho; próximo: a primeira vaca (%s)" % _main())

	# 2. A primeira vaca: Ir abre o curral vazio -> Comprar vaca -> loja -> escolher. Sem moedas o guia explica.
	await create_timer(1.0).timeout
	await _pill_go("cow_buy")
	var guide := await _wait_any("cow_buy", [0])
	await _guide_ok(guide, "curral vazio")
	check(_visible("AnimalAction") != null and _visible("EmptyShelter") != null, "o curral vazio convida a comprar a primeira vaca")
	var coins := int(state.get("coins"))
	var action := _visible("AnimalAction")
	if action == null:
		return
	await _tap(action)
	guide = await _wait_any("cow_buy", [1, 2])
	await _guide_ok(guide, "loja de animais")
	check(_visible("AnimalGrid") != null, "a loja de animais abriu")
	state.set("coins", 10)
	state.call("_changed")
	guide = await _wait_any("cow_buy", [2])
	await _guide_ok(guide, "faltam moedas da vaca")
	check(_visible("Locked_Buy_cow_white") != null, "sem moedas a vaca fica bloqueada")
	state.set("coins", coins)
	state.call("_changed")
	guide = await _wait_any("cow_buy", [1])
	await _guide_ok(guide, "escolher a vaca")
	var card := _visible("Buy_cow_white")
	check(card != null, "o cartão da vaca pintadinha")
	if card == null:
		return
	await _tap(card)
	await create_timer(0.8).timeout
	_quiet()
	check(int(state.call("animal_count", "cow_barn")) == 1 and _stat("buy_animal:cow_barn") >= 1, "a primeira vaca foi comprada")
	check(_progress().claimed_quests.has("farm_first_cow") and _main() == "farm_milk", "a vaca entregou sozinha; próximo: trigo e leite (%s)" % _main())
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	root.get_node("Events").sheet_close_requested.emit()
	await frames(4)

	# 3. Trigo: Ir aos canteiros -> canteiro vazio -> arrastar o trigo -> (espera) -> colher.
	await create_timer(1.0).timeout
	await _pill_go("wheat_plant")
	guide = await _wait_any("wheat_plant", [0])
	await _guide_ok(guide, "canteiro vazio do trigo")
	if guide == null:
		return
	await _tap_at((guide.get("_anchor_rect") as Rect2).get_center())
	guide = await _wait_any("wheat_plant", [1])
	await _guide_ok(guide, "semente de trigo")
	_plant_wheat()
	await create_timer(0.8).timeout
	_quiet()
	check(_stat("plant:wheat") >= 1, "o trigo foi plantado")
	await create_timer(0.6).timeout
	var hidden := main.find_child("WeekTutorial", true, false)
	check(hidden != null and not (hidden.visible and str(hidden.get("active")) == "wheat_plant"), "com o trigo crescendo o guia fica quieto")
	state.call("dev_finish_timers")
	await frames(4)
	guide = await _wait_any("wheat_plant", [2])
	await _guide_ok(guide, "colher o trigo")
	if guide == null:
		return
	await _tap_at((guide.get("_anchor_rect") as Rect2).get_center())
	await create_timer(0.8).timeout
	_quiet()
	check(_stat("harvest:wheat") >= 1, "o trigo foi colhido")
	check(int(state.get("inventory").call("count", "wheat")) >= 2, "trigo na Mochila para a vaca")

	# 4. Dar trigo à vaca: Ir leva ao curral (o leite é o objetivo que falta) -> Alimentar.
	main.call("show_screen", &"pet")
	await create_timer(1.0).timeout
	await _pill_go("cow_feed")
	guide = await _wait_any("cow_feed", [0])
	await _guide_ok(guide, "alimentar a vaca")
	check(_visible("AnimalAction") != null and str((_visible("AnimalAction") as Button).text).begins_with("Alimentar"), "o botão diz Alimentar")
	check(_press("AnimalAction"), "Alimentar a vaca")
	await create_timer(0.6).timeout
	_quiet()
	check(_stat("queued:milk") >= 1, "a vaca começou a fazer leite")
	state.call("dev_finish_timers")
	check(str(state.call("collect", "cow_barn").get("error", "")) == "", "recolhe o leite")
	await frames(4)
	_quiet()
	check(_progress().claimed_quests.has("farm_milk") and _main() == "farm_run", "o leite entregou sozinho; próximo: a Corrida (%s)" % _main())
	check(state.call("yard_open", "run"), "o primeiro leite abriu a Corrida")
	state.call("yard_arcade_rules", "run").min_seconds = 0.0  # partida curta só no teste
	var run_round: Dictionary = state.call("start_yard_round", "run")
	check(run_round.has("id") and state.call("yard_arcade_finish", int(run_round.get("id", -1)), 8).get("done", false), "uma partida da Corrida")
	check(_progress().claimed_quests.has("farm_run") and _main() == "farm_milk_porridge", "jogou; próximo: o mingau (%s)" % _main())

	# 5. Mingau com leite: o motor cozinha (a lição do Inventar já existia); dar ao Tiro.
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	root.get_node("Events").sheet_close_requested.emit()
	main.call("show_screen", &"pet")
	await frames(4)
	state.get("inventory").call("add", "oat", 2)
	state.get("inventory").call("add", "banana", 4)
	state.get("inventory").call("add", "milk", 2)
	check(str(state.call("cook_dish", "mingau", ["oat", "banana", "milk"])) == "", "cozinha o mingau com leite")
	state.call("dev_finish_timers")
	state.call("collect", "stove")
	var porridge := ""
	for item_id: String in state.get("inventory").get("counts"):
		if item_id.begins_with("dish_mingau") and int(state.get("inventory").call("count", item_id)) > 0:
			porridge = item_id
	check(porridge != "" and state.call("feed", porridge), "dá o mingau ao Tiro")
	await frames(4)
	_quiet()
	check(_progress().claimed_quests.has("farm_milk_porridge") and _main() == "farm_big_fish", "o mingau entregou sozinho; próximo: o peixe grande (%s)" % _main())

	# 6. Peixe grande: Ir leva à lagoa; a caixa de pesca abre sozinha -> molinete -> massa de milho -> pescar.
	state.call("choose_rod", "bamboo_rod")
	state.get("inventory").call("add", "bait_worm", 3)
	await create_timer(1.0).timeout
	await _pill_go("big_fish")
	guide = await _wait_any("big_fish", [0], 160)
	await _guide_ok(guide, "lagoa do peixe grande")
	if guide == null:
		return
	await _tap_at((guide.get("_anchor_rect") as Rect2).get_center())
	await create_timer(1.0).timeout
	var lake_script := load("res://scripts/ui/lake_game.gd") as GDScript
	var game := lake_script.get("current") as Control
	check(game != null, "tocar na lagoa abre a tela da pesca")
	if game == null:
		return
	check(not (main.find_child("WeekTutorial", true, false) as Control).visible, "com a lagoa aberta o guia sai da frente")
	# A vovó pediu um peixe grande: a folha certa abre sozinha (a da isca, se o molinete já é a vara em uso).
	var rod := game.find_child("Rod_reel_rod", true, false) as BaseButton
	if rod != null and str(state.call("current_rod")) != "reel_rod":
		rod.pressed.emit()
		await frames(4)
		(game.find_child("Bench_bait", true, false) as BaseButton).pressed.emit()
		await frames(4)
	var bait := game.find_child("Bait_bait_dough", true, false) as BaseButton
	check(bait != null, "a massa de milho na folha da isca")
	if bait == null:
		return
	bait.pressed.emit()
	await frames(4)
	check(str((state.get("fishing") as RefCounted).get("bait")) == "bait_dough", "a massa vai na linha")
	var bot := load("res://tests/helpers/lake_bot.gd") as GDScript
	game.set("manual", true)
	game.set_process(false)
	# Até vir um dos peixes do ensopado (a massa também atrai outros do Meio).
	var stew := false
	for attempt in 30:
		var brain: RefCounted = bot.get("Brain").new("good", bot.get("SKILLS"), 5 + attempt)
		game.set("robot", func(run: Object) -> void: brain.call("think", run))
		var guard := 0
		while str(game.get("phase")) in ["play", "landed"] and guard < 60 * 180:
			game.call("advance", 1.0 / 60.0)
			guard += 1
		if str(game.get("phase")) == "card":
			stew = str((game.get("outcome") as Dictionary).fish) in ["fish_carp", "fish_pacu", "fish_tambaqui"]
			if stew:
				break
			game.call("again")
			await frames(2)
		if int(state.get("inventory").call("count", "bait_dough")) <= 0:
			state.get("inventory").call("add", "bait_dough", 3)
	check(str(game.get("phase")) == "card", "o peixe veio: " + str(game.get("phase")))
	game.call("leave")
	await create_timer(0.5).timeout
	await frames(4)
	_quiet()
	check(_stat("fish_big") >= 1, "pegou um peixe grande (massa de milho)")
	check(_progress().claimed_quests.has("farm_big_fish") and _main() == "lais_fish_stew", "o peixe entregou sozinho; próximo: o ensopado (%s)" % _main())

	# 7. Ensopado com o peixe que veio da lagoa; o prêmio traz os picolés.
	var fish := ""
	for id: String in ["fish_carp", "fish_pacu", "fish_tambaqui"]:
		if int(state.get("inventory").call("count", id)) > 0:
			fish = id
	check(fish != "", "o peixe grande está na Mochila")
	state.get("inventory").call("add", "carrot", 2)
	state.get("inventory").call("add", "potato", 2)
	check(str(state.call("cook_many", "fish_stew_" + fish.trim_prefix("fish_"), 1)) == "", "cozinha o ensopado")
	state.call("dev_finish_timers")
	state.call("collect", "stove")
	state.set("test_time", float(state.get("test_time")) + 7200.0)
	check(state.call("feed", "fish_stew"), "dá o ensopado ao Tiro")
	await frames(4)
	_quiet()
	check(_progress().claimed_quests.has("lais_fish_stew") and _main() == "park_bolota", "o ensopado entregou sozinho; próximo: o Bolota (%s)" % _main())
	var popsicles := int(state.get("inventory").call("count", POPSICLE))
	check(popsicles >= 2, "o prêmio deu os picolés de banana com leite: %d" % popsicles)

	# 8. O Bolota: Ir leva à Praça; tocar nele é conhecer; o guia leva ao Dar petisco.
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	root.get_node("Events").sheet_close_requested.emit()
	await frames(4)
	await _pill_go("bolota_hi")
	for wait in 80:
		if state.call("friend_met", "bolota"):
			break
		await create_timer(0.1).timeout
	check(state.call("friend_met", "bolota"), "o Ir leva ao Bolota e ele é conhecido")
	await create_timer(0.6).timeout
	_quiet()
	check(not _progress().claimed_quests.has("park_bolota"), "o passo do Bolota espera o picolé")
	await create_timer(1.0).timeout
	await _pill_go()
	guide = await _wait_guide("bolota_treat", 1, 120)
	await _guide_ok(guide, "picolé do Bolota")
	var give := main.find_child("GiveTreat", true, false) as Button
	check(give != null and give.is_visible_in_tree() and not give.disabled, "Dar petisco na bandeja do Bolota")
	if give == null:
		return
	give.pressed.emit()
	await create_timer(0.6).timeout
	_quiet()
	check(int(state.get("inventory").call("count", POPSICLE)) == popsicles - 1, "o picolé saiu da Mochila")
	check(int(state.call("friend_hearts", "bolota")) == 1 and _stat("friend_gift:bolota") == 1, "o Bolota ganhou o primeiro coração")
	await frames(6)
	check(_progress().claimed_quests.has("park_bolota"), "o Bolota entregou sozinho (coragem %d): %s" % [int(state.call("courage")), str(state.call("quest_error", "park_bolota"))])
	check(16 in chapters, "o capítulo 16 completou")
	check(int(_progress().call("chapter_index")) == 17 and _main() == "lookout_roll", "o capítulo 17 começa pelo Rola, Tiro!: " + _main())
