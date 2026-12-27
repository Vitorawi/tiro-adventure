extends SceneTree
## Compra no próprio lugar (`BuyBalloon`, `BuyInfo`, `BuyGhost`, `BuyShop`): os estados do balão, a compra pelo botão, as setas,
## o espaço da fila dentro da cozinha, a loja que veste o Tiro e a volta de tudo ao lugar ao fechar.
## --headless --path game -s res://tests/buy_balloon_test.gd

var state: Node
var main: Node
var events: Node
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


## Onde o teste está e há quanto tempo (o PC pode estar dividido com outros).
func step(text: String) -> void:
	print("%6d ms  %s" % [Time.get_ticks_msec(), text])


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Compra: " + message)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func script_of(path: String) -> GDScript:
	return load("res://scripts/ui/%s.gd" % path) as GDScript


func current() -> Control:
	return script_of("buy_balloon").call("current") as Control


func room(world: String) -> Control:
	return main.find_child("World_" + world, true, false) as Control


func press(id: String) -> bool:
	var button := current().find_child(id, true, false) as Button if current() != null else null
	if button == null or not button.is_visible_in_tree():
		return false
	button.pressed.emit()
	return true


func go(world: String) -> void:
	main.call("_on_world_requested", world, "")
	main.call("show_screen", &"map")
	await wait(0.3)
	main.set("_modal_queue", [] as Array[Callable])
	state._mark_all_seen()


func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	Engine.time_scale = 4.0
	Engine.max_fps = 0
	root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	events = root.get_node("Events")
	state.reset()
	state.progress.seen["intro"] = true
	step("dados")
	_data()
	step("casca")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var intro: Variant = main.get("_intro")
	if is_instance_valid(intro) and (intro as Node).is_inside_tree():
		(intro as Node).queue_free()
	step("história")
	for i in 120:
		if state.progress.current_main_quest() == "week_fridge":
			break
		var id: String = state.progress.current_main_quest()
		state.dev_complete_main_step()
		state.progress.claimed_quests[id] = true
	for id: String in ["stove", "dog_bed"]:
		state.dev_grant_upgrade(id)
	await go("house")
	step("map_lock")
	await _map_lock()
	step("missing_and_buy")
	await _missing_and_buy()
	step("reduced")
	await _reduced()
	step("queue_slot")
	await _queue_slot()
	step("bag")
	await _bag()
	step("arrows")
	await _arrows()
	step("pet_shop")
	await _pet_shop()
	step("níveis")
	await _levels()
	Engine.time_scale = 1.0
	print("buy_balloon_test: %s" % ("PASS" if failures == 0 else "%d FALHA(S)" % failures))
	quit(1 if failures > 0 else 0)


## Toda construção à venda tem uma frase curta que cabe no balão, e o "Ir" sempre leva a algum lugar.
func _data() -> void:
	var info := script_of("buy_info")
	var db := root.get_node("Database")
	for id: String in db.progression.upgrades:
		var data: Dictionary = db.progression.upgrades[id]
		if data.has("nature_unlock"):
			continue
		var began := Time.get_ticks_msec()
		var card: Dictionary = info.call("of", id)
		var took := Time.get_ticks_msec() - began
		if took > 60: print("   %s: %d ms" % [id, took])
		check(card.say != "" and card.say.length() <= 44, "%s: frase curta (%s)" % [id, card.say])
		check(db.buy.upgrades.has(id) or data.has("auto_grant"), id + " tem frase própria em buy.json")
		for gain: Dictionary in card.gains:
			check(gain.icon != null, id + ": plaquinha com desenho")
		if card.state in ["missing", "locked"]:
			began = Time.get_ticks_msec()
			check(not (info.call("way", id, card.needs[0] if card.state == "missing" else {}) as Dictionary).is_empty(), id + ": Ir tem destino")
			took = Time.get_ticks_msec() - began
			if took > 60: print("   %s: Ir %d ms" % [id, took])
	for id: String in db.buy.upgrades:
		check(db.progression.upgrades.has(id), "buy.json só fala do que existe: " + id)
	for offer: String in info.call("shop_offers", "petshop"):
		check(str(info.call("of", offer).say) != "", offer + " tem frase")


## O balãozinho do mapa: cadeado vivo enquanto falta moeda; juntou, ele abre e vira "+"; gastou, o cadeado volta.
func _map_lock() -> void:
	var mark := (room("house").call("buy_sprite", "fridge") as Sprite2D).get_node("PurchaseMarker") as Node2D
	var lock := mark.get_node("MarkLock") as TextureRect
	state.coins = 6
	state._changed()
	await wait(0.3)
	check(mark.is_visible_in_tree() and lock.visible and lock.get("alive") and not mark.get("can_buy"), "sem moedas o cadeado está no balãozinho")
	lock.call("rattle")
	check(lock.texture == null, "tocado, ele se mexe")
	await wait(0.8)
	check(lock.texture != null, "e volta a ficar inteiro")
	state.coins = 52
	state._changed()
	check(mark.get("can_buy") and lock.visible, "com moedas o cadeado começa a abrir")
	await wait(1.6)
	check(not lock.visible and mark.get("_open"), "o cadeado caiu e ficou o +")
	state.coins = 6
	state._changed()
	await wait(0.2)
	check(lock.visible and lock.self_modulate.a == 1.0 and not mark.get("_open"), "sem moedas de novo, o cadeado volta inteiro")


func _missing_and_buy() -> void:
	var view := room("house")
	var fridge := view.call("buy_sprite", "fridge") as Sprite2D
	state.coins = 6
	state._changed()
	var zoom: float = view.call("zoom")
	events.sheet_requested.emit("Geladeira", script_of("progression_ui").call("purchase", "fridge"))
	await wait(1.2)
	check(current() != null and current().mode == "world", "a folha de compra vira o balão no lugar")
	check(not main.get_node("Sheet").call("is_open"), "nenhuma folha por baixo")
	check(current().info.state == "missing" and current().find_child("BuyWay", true, false) != null, "sem moedas o botão é Ir")
	check(current().find_child("BuildUpgrade", true, false) == null, "sem moedas não existe Comprar")
	check(view.call("zoom") > zoom, "a câmera chegou perto")
	check(view.find_child("BuyGhost", true, false) != null and fridge.visibility_layer == 0, "a coisa flutua no lugar do desenho")
	var balloon := current().get("balloon") as Control
	check(Rect2(Vector2.ZERO, Vector2(360, 780)).encloses(balloon.get_global_rect()), "balão dentro da tela")
	# Moeda chegando com o balão aberto: o botão vira Comprar sozinho.
	state.coins = 52
	state._changed()
	await wait(0.8)
	check(current().info.state == "ready" and press("BuildUpgrade"), "com moedas o botão é Comprar")
	check(state.has_upgrade("fridge") and state.coins == 12, "cobra uma vez e entrega na hora")
	check(not press("BuildUpgrade") or state.coins == 12, "tocar de novo não cobra de novo")
	await wait(4.0)
	check(current() == null, "fecha sozinho depois da queda")
	check(view.find_child("BuyGhost", true, false) == null and fridge.visibility_layer == 1 and fridge.visible, "o desenho de verdade volta")
	check(absf(float(view.call("zoom")) - zoom) < 0.02, "a câmera volta para onde estava")
	check(view.is_processing_input(), "a sala volta a receber o toque")
	# Desistir: nada muda.
	script_of("buy_balloon").call("open", "chest")
	await wait(0.6)
	script_of("buy_balloon").call("close_current")
	check(current() == null, "fechar solta na hora")
	await wait(0.6)
	check(not state.has_upgrade("chest") and state.coins == 12, "fechar não compra")


func _reduced() -> void:
	(load("res://scripts/ui/motion.gd") as GDScript).set("reduced", true)
	state.coins = 200
	state.dev_content_day(6)
	state._changed()
	script_of("buy_balloon").call("open", "fridge_2")
	await wait(0.3)
	check(current() != null and press("BuildUpgrade") and state.has_upgrade("fridge_2"), "Menos animação: compra igual")
	await wait(2.0)
	check(current() == null, "Menos animação: fecha igual")
	(load("res://scripts/ui/motion.gd") as GDScript).set("reduced", false)


func _queue_slot() -> void:
	state.coins = 100
	state._changed()
	script_of("cook_panel").call("open", room("house"), "stove")
	await wait(0.8)
	var panel := main.find_child("CookPanel", true, false) as Control
	var slot := panel.find_child("Slot_1", true, false) as Control
	check(slot.get_node("LockIcon").get("alive") and panel.find_child("Slot_2", true, false) == null, "na fila só aparece o próximo espaço à venda, com o cadeado vivo")
	panel.call("_open_upgrade", "stove_queue", slot)
	await wait(0.8)
	check(current() != null and current().mode == "ui", "o espaço da fila abre o balão apontado")
	check(is_instance_valid(panel) and panel.is_visible_in_tree(), "a cozinha continua aberta")
	check(not current().balloon.get_global_rect().intersects(slot.get_global_rect()), "o balão não cobre o espaço")
	check(press("BuildUpgrade") and state.station_slots("stove") == 2, "compra o espaço")
	await wait(4.2)
	check(current() == null and script_of("cook_panel").call("current") != null, "o balão sai e a cozinha fica")
	panel.call("_open_upgrade", "stove_queue_2", panel.find_child("Slot_1", true, false))
	await wait(0.8)
	var shut := current().find_child("BalloonLock", true, false) as Control if current() != null else null
	check(current() == null or current().info.state != "locked" or shut.is_visible_in_tree() and shut.get("alive"), "trancado: o cadeado aparece vivo no balão")
	main.call("show_screen", &"pet")
	await wait(0.3)


func _bag() -> void:
	main.call("show_screen", &"bag")
	await wait(0.4)
	script_of("buy_balloon").call("open", "fridge_3")
	await wait(0.4)
	check(current() != null and current().mode == "stage", "na Mochila a coisa aparece em cima do balão")
	main.call("show_screen", &"pet")
	await wait(0.2)
	check(current() == null, "trocar de aba fecha")


func _arrows() -> void:
	for id: String in ["main_4_bench", "week_plots"]:
		state.dev_complete_quest(id)
	state.progress.claimed_quests["trail_pebbles"] = true
	state.progress.claimed_quests["week_plots"] = true
	await go("farm")
	await wait(0.6)
	var spots: Array = room("farm").call("buy_spots")
	check(spots.size() >= 2, "duas ou mais à venda no Sítio: " + str(spots))
	script_of("buy_balloon").call("open", spots[0])
	await wait(1.0)
	check(press("BalloonNext") and current().offer == spots[1], "a seta leva para a próxima")
	await wait(1.0)
	check(get_nodes_in_group("buy_ghosts").size() == 1, "só uma coisa flutua por vez")
	var view := room("farm")
	for id: String in view.call("buy_spots"):
		var board := view.call("_sign_of", id) as Sprite2D
		if board == null or id == current().offer:
			continue
		var at: Vector2 = view.call("world_to_screen", board.get_transform() * board.get_rect().get_center())
		check(view.call("buy_at", at) == id, "o toque na placa acha a compra: " + id)
	script_of("buy_balloon").call("close_current", true)
	check(current() == null and room("farm").is_processing_input(), "sair já devolve a sala")


func _pet_shop() -> void:
	state.dev_complete_quest("nina_routes")
	state.dev_grant_upgrade("petshop")
	state.dev_set_phase("explorer")
	state.coins = 70
	state._changed()
	await go("park")
	await wait(0.6)
	script_of("places").call("open", "park", "petshop")
	await wait(0.8)
	check(current() != null and current().get("shop") == "petshop" and current().offer == "wear:red_scarf", "o pet shop abre provando a primeira roupa")
	if current() == null:
		return
	var tiro: Node = current().get("_moves")
	check(tiro.try_on == {"neck": "red_scarf"} and state.progress.equipped.neck == "", "provar não veste de verdade")
	check(press("BuildUpgrade") and state.progress.collection.has("red_scarf") and state.coins == 10, "compra a roupa")
	await wait(3.5)
	check(current() != null and state.progress.equipped.neck == "red_scarf", "sai vestido e a loja continua aberta")
	check(current().info.state == "owned" and press("BuyWay") and state.progress.equipped.neck == "", "o botão tira")
	await wait(0.6)
	check(press("BalloonNext"), "seta na loja")
	await wait(0.6)
	check(current().offer == "wear:blue_collar" and current().info.state == "missing", "a próxima mostra o que falta")
	script_of("buy_balloon").call("close_current", true)


## Ampliar: a trilha dos níveis, a marca verde no mapa e o que falta para o próximo.
func _levels() -> void:
	for id: String in ["silo", "warehouse"]:
		state.dev_grant_upgrade(id)
	var steps: Dictionary = script_of("buy_info").call("levels", "silo_2")
	check(steps.ids.size() == 5, "o silo tem cinco níveis: " + str(steps.get("ids", [])))
	check((script_of("buy_info").call("levels", "silo") as Dictionary).is_empty(), "construir pela primeira vez não é nível")
	await go("farm")
	var mark := (room("farm").call("buy_sprite", "silo") as Sprite2D).get_node("UpMark") as Node2D
	state.coins = 0
	root.get_node("Events").state_changed.emit()
	await wait(0.2)
	check(not mark.visible, "sem moedas o mapa não mostra a seta")
	state.coins = 5000
	root.get_node("Events").state_changed.emit()
	await wait(0.2)
	check(mark.visible, "quando dá para pagar a seta aparece em cima do silo")
	script_of("buy_balloon").call("open", "silo_2")
	await wait(1.2)
	check(current().find_child("LevelTrack", true, false).visible and current().info.verb == "Ampliar", "o balão mostra a trilha e Ampliar")
	check(press("BuildUpgrade") and state.has_upgrade("silo_2"), "amplia no toque")
	await wait(4.2)
	check(current() == null, "depois da festa o balão sai")
