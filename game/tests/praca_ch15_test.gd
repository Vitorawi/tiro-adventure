extends "res://tests/praca_ch14_test.gd"
## Capítulo 15 inteiro pela interface (toques reais no guia, no Ir, na placa de compra, na bancada, na Mochila, na carroça e na
## bandeja da Mel): montar a bancada -> tábuas -> armazém -> graveto (Dar) -> caixote na carroça -> vara de molinete -> a Mel ->
## um biscoito para a Mel -> o capítulo 16 começa.
##   godot --headless --path game -s res://tests/praca_ch15_test.gd

const ORDER15 := ["main_4_bench", "build_planks", "main_4_materials", "build_chew", "week_hide", "cart_crate", "build_reel_rod", "park_mel", "park_mel_treat"]
const BISCUIT := "dish_biscoito_aveia+leite_1"


func _initialize() -> void:
	label = "PRACA CH15"
	super._initialize()


## Capítulos 12 a 14 já feitos: trilha percorrida, Bosque aberto, três amigos conhecidos (dois com coração) e coragem Valente.
func _finish_chapter_twelve() -> void:
	for chapter in [12, 13, 14]:
		for id: String in _progress().call("main_quests", chapter):
			_progress().claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk", "nina_pipoca", "nina_trick", "nina_routes", "guide_wood", "guide_pebbles"]:
		_progress().claimed_quests[id] = true
	for key: String in ["leash_training", "park_tour", "courage_tour", "growth_tour", "forest_tour", "gather_started", "photo_open:h_first_walk", "leash_walk", "leash_walk:park_loop", "walk:park_loop", "leash_walk:forest_trail", "friend_met:pipoca", "friend_gift:pipoca", "friend_met:fred", "friend_gift:fred", "route:flower_street", "week_farewell"]:
		_progress().stats[key] = 1
	_progress().stats["leash_walk:park_loop"] = 2
	_progress().stats["courage"] = 40
	for level in [1, 2, 3]:
		_progress().stats["courage_level:%d" % level] = 1
	state.get("park").routes["park_loop"] = 2
	state.get("park").routes["to_park"] = 1
	state.call("dev_skip_leash_hints")
	for npc_id: String in db.get("npcs"):
		_progress().seen["npc_intro:" + npc_id] = true  # quem já foi apresentado nos capítulos anteriores não abre conversa sozinho
	state.set("coins", 600)
	state.get("inventory").call("add", "wood", 6)
	state.call("_changed")


func _data() -> void:
	var quests: Dictionary = db.get("quests")
	var ids: Array = []
	for id: String in _progress().call("main_quests", 15):
		ids.append(id)
	check(ids == ORDER15, "capítulo 15 na ordem: %s" % [ids])
	check(str(quests.park_mel_treat.npc) == "nina" and str(quests.park_mel_treat.goals[0].key) == "friend_gift:mel", "o biscoito da Mel é passo da Nina")
	check(bool(quests.park_mel_treat.get("auto_claim", false)) and int(quests.park_mel_treat.rewards.coins) in range(10, 21), "o passo da Mel entrega sozinho, prêmio pequeno")
	check(int(quests.park_mel.rewards.items.get(BISCUIT, 0)) >= 1, "o prêmio de conhecer a Mel traz o biscoito que ela gosta")
	check(str(state.call("friend_like_item", "mel")) == BISCUIT, "o favorito da Mel é o biscoito de aveia com leite")
	var by_id := {}
	for lesson: Dictionary in db.get("week_tutorials"):
		by_id[str(lesson.id)] = lesson
	for pair: Array in [["bench_buy", "main_4_bench"], ["plank_make", "build_planks"], ["warehouse_buy", "main_4_materials"], ["stick_give", "build_chew"], ["wood_order", "cart_crate"], ["reel_make", "merchant_fishing"], ["mel_hi", "park_mel"], ["mel_treat", "park_mel_treat"]]:
		var lesson: Dictionary = by_id.get(pair[0], {})
		check(not lesson.is_empty() and str(lesson.quest) == pair[1] and bool(lesson.late) and int(lesson.day) == 15, "lição %s presa a %s" % [pair[0], pair[1]])
		check(str(quests[pair[1]].get("kind", "")) == "main" or str(quests[pair[1]].get("kind", "")) == "line", "%s é uma missão que o guia aceita" % pair[1])
	check(str(by_id.stick_give.steps[1].target) == "GiveGift" and str(by_id.stick_give.steps[0].target) == "PetTab", "a lição do graveto vai à aba Tiro e termina no Dar")
	check(str(by_id.plank_make.steps[0].target) == "Dish_plank" and str(by_id.reel_make.steps[0].target) == "Dish_reel_rod", "as lições da bancada escolhem a receita")


## Toque de verdade (pressionar e soltar) no meio de um controle.
func _tap(control: Control) -> void:
	# O painel da cozinha é escalado: o centro vem da transformação, não de get_global_rect().
	var point := (control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)).get_center()
	await _tap_at(point)


func _tap_at(point: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = point
	down.global_position = point
	root.push_input(down, true)
	await frames(2)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = point
	up.global_position = point
	root.push_input(up, true)
	await frames(2)


## Espera o guia numa das paradas da lição.
func _wait_any(id: String, stops: Array, tries: int = 100) -> Node:
	var guide := main.find_child("WeekTutorial", true, false)
	for i in tries:
		if guide != null and guide.visible and str(guide.get("active")) == id and int(guide.get("step")) in stops:
			await create_timer(0.3).timeout
			return guide
		await create_timer(0.1).timeout
	check(false, "o guia não chegou em %s %s (ativo: %s %s)" % [id, stops, str(guide.get("active")) if guide != null else "?", str(guide.get("step")) if guide != null else "?"])
	return null


## Primeiro controle visível com esse nome (pode haver cópias escondidas de painéis fechados).
func _visible(node_name: String) -> Control:
	for node: Node in main.find_children(node_name, "Control", true, false):
		if (node as Control).is_visible_in_tree():
			return node as Control
	return null


func _wait_main(id: String, tries: int = 60) -> void:
	for i in tries:
		if _main() == id:
			return
		await create_timer(0.1).timeout


func _lesson_done(id: String) -> bool:
	return bool(state.get("week").tutorial.get(id, {}).get("done", false))


## Compra pela placa: Ir leva ao Sítio, o guia aponta a placa e depois o Construir.
func _buy_by_plate(lesson: String, upgrade: String, name: String) -> void:
	await create_timer(1.0).timeout
	await _pill_go(lesson)
	var guide := await _wait_any(lesson, [0, 1])
	await _guide_ok(guide, name + " placa")
	if guide == null:
		return
	if int(guide.get("step")) == 0:
		var anchor: Rect2 = guide.get("_anchor_rect")
		await _tap_at(anchor.get_center())
		guide = await _wait_any(lesson, [1])
		await _guide_ok(guide, name + " construir")
		if guide == null:
			return
	check(not state.call("has_upgrade", upgrade), "%s ainda não foi comprada" % upgrade)
	check(_press("BuildUpgrade"), "Construir na janela de compra")
	await create_timer(0.6).timeout
	_quiet()
	check(state.call("has_upgrade", upgrade), "%s comprada" % upgrade)


## Bancada: Ir abre o painel; o guia aponta a receita e depois o Fazer.
func _bench_make(lesson: String, recipe: String, name: String) -> void:
	await create_timer(1.0).timeout
	await _pill_go(lesson)
	# O Ir já abre a bancada com a receita escolhida (e rolada até ela): o guia vai direto ao Fazer.
	var guide := await _wait_any(lesson, [0, 1], 120)
	await _guide_ok(guide, name + " receita")
	if guide == null:
		return
	if int(guide.get("step")) == 0:
		var card := _visible("Dish_" + recipe)
		check(card != null, "o cartão da receita " + recipe)
		if card == null:
			return
		await _tap(card)
		guide = await _wait_any(lesson, [1])
	await _guide_ok(guide, name + " fazer")
	check(not _lesson_done(lesson), "a lição só termina no Fazer")
	var queue := _visible("QueueButton")
	check(queue != null and not bool(queue.get_meta("locked", false)), "Fazer na bancada está livre")
	if queue != null:
		await _tap(queue)
	await create_timer(0.6).timeout
	_quiet()
	check(int(_stat("queued:" + recipe)) >= 1, "a fila contou " + recipe)


func _story() -> void:
	# 1. Montar a bancada: Ir -> placa de compra -> Construir.
	check(_main() == "main_4_bench", "o capítulo 15 começa pela bancada: " + _main())
	# Sem madeira para a bancada: a lição aponta a placa desenhada; abrir a janela e fechar sem comprar a termina.
	state.get("inventory").counts.erase("wood")
	await create_timer(1.0).timeout
	# Sem usar o Ir (ele abre a compra sozinho): só mostra a placa; o guia a aponta.
	root.get_node("Events").world_requested.emit("farm", "look:buy:workbench")
	await create_timer(1.5).timeout
	_quiet()
	var plate_guide := await _wait_any("bench_buy", [0])
	await _guide_ok(plate_guide, "bancada placa")
	if plate_guide == null:
		return
	var plate_rect: Rect2 = plate_guide.get("_anchor_rect")
	check(plate_rect.size.x <= 90.0 and plate_rect.size.y <= 90.0, "o recorte da placa é do tamanho da placa (%s)" % plate_rect.size)
	var plate_center := Vector2.ZERO
	for room: Node in root.get_tree().get_nodes_in_group("room_views"):
		if not (room.is_visible_in_tree() and room.get("_objects") != null):
			continue
		for sprite: Node in room.get("_objects"):
			if sprite.get_meta("sign_upgrade", "") == "workbench" and (sprite as CanvasItem).is_visible_in_tree():
				var drawn: Rect2 = (sprite as Node2D).get_transform() * (sprite as Sprite2D).get_rect()
				plate_center = (room.call("world_to_screen", drawn.get_center()) as Vector2)
				break
	check(plate_center != Vector2.ZERO and plate_rect.has_point(plate_center), "o recorte contém o centro da placa desenhada (%s em %s)" % [plate_center, plate_rect])
	await _tap_at(plate_rect.get_center())
	await create_timer(0.8).timeout
	check(main.find_child("BuildUpgrade", true, false) != null or main.find_child("PurchaseCard", true, false) != null, "a janela de compra abriu")
	root.get_node("Events").sheet_close_requested.emit()
	await create_timer(1.5).timeout
	var after := main.find_child("WeekTutorial", true, false)
	check(after == null or not after.visible or str(after.get("active")) != "bench_buy", "depois de abrir e fechar a compra a lição não volta à placa")
	check(_lesson_done("bench_buy"), "a lição da bancada terminou")
	state.get("inventory").call("add", "wood", 6)
	check(str(state.call("buy_upgrade", "workbench")) == "", "bancada comprada com as seis madeiras")
	await frames(4)
	_quiet()
	check(_progress().claimed_quests.has("main_4_bench") and _main() == "build_planks", "a bancada entregou sozinha; próximo: tábuas (%s)" % _main())

	# 2. Fazer tábuas: a primeira pelo guia, as outras pelo motor (cada uma com a madeira que gasta).
	state.get("inventory").call("add", "wood", 3)
	await _bench_make("plank_make", "plank", "tábua")
	check(_lesson_done("plank_make") or _stat("queued:plank") >= 1, "a lição da tábua cumpriu")
	state.call("dev_finish_timers")
	check(str(state.call("collect", "workbench").get("error", "")) == "", "recolhe a primeira tábua")
	load("res://scripts/ui/cook_panel.gd")
	for n in 5:
		state.get("inventory").call("add", "wood", 3)
		check(str(state.call("cook_many", "plank", 1)) == "", "tábua %d" % (n + 2))
		state.call("dev_finish_timers")
		state.call("collect", "workbench")
	await frames(4)
	_quiet()
	check(_progress().claimed_quests.has("build_planks") and _main() == "main_4_materials", "seis tábuas; próximo: o armazém (%s)" % _main())

	# 3. O armazém.
	# O armazém usa tábuas: com SÓ as seis do passo ele é comprado e sobram três para o caixote.
	state.get("inventory").call("add", "stone", 2)
	check(int(state.get("inventory").call("count", "plank")) == 6, "seis tábuas na mochila antes do armazém")
	await _buy_by_plate("warehouse_buy", "warehouse", "armazém")
	check(int(state.get("inventory").call("count", "plank")) == 3, "o armazém gastou 3 tábuas e sobraram 3 para o caixote")
	check(_progress().claimed_quests.has("main_4_materials") and _main() == "build_chew", "o armazém entregou sozinho; próximo: o graveto (%s)" % _main())

	# 4. O graveto: o motor faz (a bancada já foi ensinada); o guia leva à aba Tiro -> Dar (botão ao lado dele).
	state.get("inventory").counts.erase("first_leash")  # a coleira do atalho do teste não entra na frente do graveto
	state.get("inventory").call("add", "stick", 3)
	state.get("inventory").call("add", "wood", 1)
	check(str(state.call("cook_many", "stick_chew", 1)) == "", "faz o graveto de mastigar")
	state.call("dev_finish_timers")
	state.call("collect", "workbench")
	# Mochila aberta (com qualquer filtro): o guia nunca fica preso em "Abra a Mochila".
	main.call("show_screen", &"bag")
	await frames(6)
	_quiet()
	var guide := await _wait_guide("stick_give", 0)
	check(guide != null and str(guide.get("_shown").steps[0].target) == "PetTab", "com a Mochila aberta o guia leva à aba Tiro, não à Mochila")
	main.call("show_screen", &"pet")
	await frames(6)
	_quiet()
	guide = await _wait_guide("stick_give", 1)
	await _guide_ok(guide, "graveto dar")
	var gift := _visible("GiveGift")
	check(gift != null and str(gift.get_meta("item", "")) == "stick_chew", "o botão Dar está ao lado do Tiro com o graveto")
	if gift == null:
		return
	await _tap(gift)
	await create_timer(0.8).timeout
	_quiet()
	check(_stat("week_delivered:stick_chew") >= 1 or _progress().claimed_quests.has("build_chew"), "o Tiro ganhou o graveto")
	check(_progress().claimed_quests.has("build_chew") and _main() == "week_hide", "o graveto entregou sozinho; próximo: o Pega no ar! (%s)" % _main())
	check(state.call("yard_open", "air") and not state.call("yard_open", "run"), "o graveto dado abre o Pega no ar!, não a Corrida")
	state.call("yard_arcade_rules", "air").min_seconds = 0.0  # partida curta só no teste
	var air_round: Dictionary = state.call("start_yard_round", "air")
	check(air_round.has("id") and state.call("yard_arcade_finish", int(air_round.get("id", -1)), 8).get("done", false), "uma partida do Pega no ar!")
	check(_progress().claimed_quests.has("week_hide") and _main() == "cart_crate", "jogou; entregou sozinho; próximo: o caixote (%s)" % _main())
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	root.get_node("Events").sheet_close_requested.emit()
	await frames(4)

	# 5. O caixote: feito na bancada (motor), entregue na carroça pelo guia existente.
	check(str(state.call("cook_many", "crate", 1)) == "", "faz o caixote com as 3 tábuas que sobraram do armazém")
	state.call("dev_finish_timers")
	state.call("collect", "workbench")
	main.call("show_screen", &"pet")
	await frames(6)
	_quiet()
	await create_timer(1.0).timeout
	await _pill_go()
	guide = await _wait_guide("wood_order", 0, 120)
	await _guide_ok(guide, "pedido do caixote")
	var order := main.find_child("Order_cart_wood_crate", true, false) as Control
	check(order != null, "o pedido de madeira da carroça")
	if order == null:
		return
	await _tap(order)
	check(_press("DeliverOrder"), "Entregar o caixote")
	await create_timer(0.8).timeout
	_quiet()
	check(_stat("cart_item:crate") >= 1 and _progress().claimed_quests.has("cart_crate"), "o caixote foi entregue")
	check(_main() == "build_reel_rod", "próximo: a vara de molinete (%s)" % _main())
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	root.get_node("Events").sheet_close_requested.emit()
	await frames(4)

	# 6. A vara de molinete: Ir -> receita -> Fazer.
	state.call("give_rod", "bamboo_rod")
	state.call("dev_fish_xp", 100)
	state.set("coins", maxi(int(state.get("coins")), 200))
	check(str(state.call("buy_shop_item", "fishing_line_pack", 1)) == "", "carretel de linha")
	state.get("inventory").call("add", "plank", 2)
	state.get("inventory").call("add", "stick", 4)
	await _bench_make("reel_make", "reel_rod", "vara")
	state.call("dev_finish_timers")
	state.call("collect", "workbench")
	await frames(4)
	_quiet()
	check(_progress().claimed_quests.has("merchant_fishing") and _progress().claimed_quests.has("build_reel_rod"), "a vara entregou sozinha")
	check(_main() == "park_mel", "próximo: a Mel (%s)" % _main())

	# 7. A Mel: Ir leva à Praça e tocar nela é conhecer; o prêmio traz o biscoito.
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	root.get_node("Events").sheet_close_requested.emit()
	await frames(4)
	await _pill_go("mel_hi")
	for wait in 80:
		if state.call("friend_met", "mel"):
			break
		await create_timer(0.1).timeout
	check(state.call("friend_met", "mel"), "o Ir leva à Mel e ela é conhecida")
	await create_timer(0.6).timeout
	_quiet()
	check(_progress().claimed_quests.has("park_mel") and _main() == "park_mel_treat", "a Mel entregou sozinha; próximo: o biscoito (%s)" % _main())
	var biscuits := int(state.get("inventory").call("count", BISCUIT))
	check(biscuits >= 2, "o prêmio deu os biscoitos de aveia com leite: %d" % biscuits)

	# 8. Um biscoito para a Mel: Ir abre a bandeja dela; o guia aponta Dar petisco.
	await create_timer(1.0).timeout
	await _pill_go()
	guide = await _wait_guide("mel_treat", 1, 120)
	await _guide_ok(guide, "biscoito_mel")
	var give := main.find_child("GiveTreat", true, false) as Button
	check(give != null and give.is_visible_in_tree() and not give.disabled, "Dar petisco na bandeja da Mel")
	if give == null:
		return
	give.pressed.emit()
	await create_timer(0.6).timeout
	_quiet()
	check(int(state.get("inventory").call("count", BISCUIT)) == biscuits - 1, "o biscoito saiu da Mochila")
	check(int(state.call("friend_hearts", "mel")) == 1 and _stat("friend_gift:mel") == 1, "a Mel ganhou o primeiro coração")
	check(int(state.call("friends_with_hearts", 1)) >= 1, "conta como mais um amigo com coração")
	await frames(6)
	check(15 in chapters, "o capítulo 15 completou")
	check(int(_progress().call("chapter_index")) == 16 and _main() == "farm_cow_barn", "o capítulo 16 começa pelo curral: " + _main())
