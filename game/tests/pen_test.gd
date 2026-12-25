extends SceneTree
## O galinheiro novo (`PenScreen`) com toque de verdade: entrar pelo mapa, comprar no próprio ninho, raça trancada, milho no
## balde e em uma só, chocar, pegar ovo por ovo e tudo de uma vez, milho acabado, ampliar, sair, Ir e "Menos animação".
## --headless --path game -s res://tests/pen_test.gd

var failures := 0
var state: Node
var events: Node
var main: Control
var farm: Control
var toasts: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()
	create_timer(200).timeout.connect(func() -> void:
		print("PEN TEST: TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("  FALHOU: ", message)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Espera até `done` valer (no máximo `limit` segundos).
func until(done: Callable, limit: float = 4.0) -> bool:
	var end := Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await process_frame
	return done.call()


func pen() -> Control:
	return load("res://scripts/ui/pen/pen_screen.gd").call("current") as Control


func opened() -> bool:
	return pen() != null and pen().get("phase") == "open"


func yard() -> Node2D:
	return pen().get("yard") as Node2D


func balloon() -> Control:
	return pen().get("balloon") as Control


func look(i: int) -> String:
	return (yard().get("look") as Array)[i]


func nest(i: int) -> Vector2:
	return pen().call("to_screen", (yard().get("spots")[i] as Node2D).position) as Vector2


func hen(i: int) -> Vector2:
	return pen().call("to_screen", (yard().get("hens")[i] as Node2D).call("middle")) as Vector2


func center(node_name: String) -> Vector2:
	var node := pen().find_child(node_name, true, false) as Control
	return node.get_global_rect().get_center() if node != null else Vector2(-99, -99)


func have(id: String) -> int:
	return int((state.get("inventory") as RefCounted).call("count", id))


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


func tap(at: Vector2) -> void:
	_mouse("press", at)
	await process_frame
	_mouse("release", at)
	await process_frame


func drag(points: Array) -> void:
	_mouse("press", points[0])
	await process_frame
	var from: Vector2 = points[0]
	for i in range(1, points.size()):
		for step in 5:
			_mouse("motion", from.lerp(points[i], (step + 1) / 5.0))
			await process_frame
		from = points[i]
	_mouse("release", from)
	await process_frame


func ripen() -> void:
	for entry: Dictionary in (state.get("stations") as Dictionary)["chicken_coop"].queue:
		entry.ready_at = float(state.call("now")) - 0.1


func coop_sprite() -> Sprite2D:
	return farm.call("station_sprite", "chicken_coop") as Sprite2D


func enter() -> void:
	farm.call("_on_object_tapped", "place:chicken_coop", coop_sprite())
	check(await until(opened), "o galinheiro abriu")
	await wait(0.55)


## Só uma parte: -- --only=buy
func _wants(part: String) -> bool:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			return part in arg.trim_prefix("--only=").split(",")
	return true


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
	state.call("dev_content_day", 6)
	for id: String in ["farm", "chicken_coop", "stove", "silo", "fridge"]:
		state.call("_grant_upgrade", id)
	state.call("_mark_all_seen")
	state.get("progress").seen["npc_intro:bloblo"] = true
	state.set("coins", 40)
	Motion.reduced = false
	events.toast_requested.connect(func(text: String) -> void: toasts.append(text))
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

	await _part("enter_and_leave", _test_enter_and_leave)
	await _part("buy", _test_buy)
	await _part("feed", _test_feed)
	await _part("eggs", _test_eggs)
	await _part("no_corn", _test_no_corn)
	await _part("growth", _test_growth)
	await _part("reduced", _test_reduced)
	print("PEN TEST: %s (%d falhas, %.1f s)" % ["PASS" if failures == 0 else "FAIL", failures, (Time.get_ticks_msec() - began) / 1000.0])
	main.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures > 0 else 0)


## Cada parte diz quanto demorou (o computador pode estar ocupado).
func _part(title: String, body: Callable) -> void:
	if not _wants(title):
		return
	var began := Time.get_ticks_msec()
	await body.call()
	print("  %s: %.1f s" % [title, (Time.get_ticks_msec() - began) / 1000.0])


func _test_enter_and_leave() -> void:
	# De verdade: o dedo no galinheiro do mapa.
	farm.call("_tween_camera", coop_sprite().position, 1.0, 0.0)
	await wait(0.1)
	await tap(farm.call("world_to_screen", coop_sprite().position - Vector2(0, 50)))
	check(await until(opened), "tocar no galinheiro entra nele")
	await wait(0.6)
	check(not farm.is_visible_in_tree(), "o mapa descansa por baixo")
	check((main.get("_hud").get("next_step") as Control).is_visible_in_tree(), "a faixa do pedido continua à vista")
	check(not (pen().get("feed_button") as Control).get("shown"), "sem galinha não há balde")
	# Sair pela pílula.
	await tap(center("PenBack"))
	check(await until(func() -> bool: return main.find_child("PenScreen", true, false) == null), "a pílula volta para o Sítio")
	check(farm.is_visible_in_tree(), "o mapa voltou")
	# Tocar numa aba sai também; o Ir de outro lugar também.
	await enter()
	# O toque na faixa e nas abas é delas, mesmo com o quintal por cima do mapa.
	var strip := ((main.get("_hud") as Control).get("next_step") as Control).get("strip") as Control
	var go := (strip.call("button_rect") as Rect2).get_center()
	_mouse("motion", go)
	await process_frame
	check(root.gui_get_hovered_control() != null and strip.is_ancestor_of(root.gui_get_hovered_control()), "o botão da faixa recebe o toque: %s" % root.gui_get_hovered_control())
	await tap((main.find_child("BagTab", true, false) as Control).get_global_rect().get_center())
	check(await until(func() -> bool: return main.find_child("PenScreen", true, false) == null), "outra aba fecha a tela")
	main.call("show_screen", &"map")
	await wait(0.1)
	check(farm.is_visible_in_tree(), "o mapa está à vista depois da aba")
	await enter()
	var same := pen()
	events.emit_signal("world_requested", "farm", "chicken_coop")
	await wait(0.2)
	check(pen() == same and opened(), "Ir para cá mesmo não reabre a tela")
	events.emit_signal("world_requested", "farm", "early_market")
	await wait(0.4)
	check(pen() == null and farm.is_visible_in_tree(), "Ir para outro lugar sai do galinheiro")
	# A banca abre quando a câmera chega; fechada ela, nada pode sobrar por cima do mapa.
	var stall: GDScript = load("res://scripts/ui/market_stall.gd")
	check(await until(func() -> bool: return stall.call("current") != null, 8.0), "e abre a banca pedida")
	await wait(0.3)
	stall.call("close_current", true)
	events.emit_signal("sheet_close_requested")
	check(await until(func() -> bool: return stall.call("current") == null, 4.0), "a banca fecha")
	await wait(0.4)


func _test_buy() -> void:
	await enter()
	check(int(yard().call("free_spot")) == 0, "o primeiro ninho está à venda")
	_mouse("motion", nest(0))
	await process_frame
	check(root.gui_get_hovered_control() == pen(), "nada por cima do quintal: %s" % root.gui_get_hovered_control())
	await tap(nest(0))
	await wait(0.6)
	check(balloon().visible and pen().get("shop_spot") == 0, "tocar no ninho abre a compra ali")
	check((pen().get("candidate") as Node2D).get("breed") == "chicken_white", "a galinha branca se apresenta")
	await tap(center("PenNext"))
	await wait(0.3)
	check((pen().get("candidate") as Node2D).get("breed") == "chicken_brown", "a seta chama outra raça")
	check(pen().find_child("Locked_PenBuy", true, false) != null and str(balloon().get_meta("reason")) == "Pegue 0 de 8", "raça trancada mostra quanto falta")
	check(bool((pen().get("candidate") as Node2D).get("shade")), "raça trancada é uma sombra")
	pen().call("buy")
	check(state.call("animal_count", "chicken_coop") == 0, "raça trancada não vende")
	await tap(center("PenPrev"))
	await wait(0.5)
	await tap(center("PenBuy"))
	check(state.call("animal_count", "chicken_coop") == 1 and state.get("coins") == 10, "comprou uma, pagou 30")
	check(not (yard().get("order") as Array).is_empty() and pen().get("shop_spot") == -1, "ela já mora no ninho")
	await tap(center("PenBuy"))
	check(state.call("animal_count", "chicken_coop") == 1, "toque repetido não compra duas")
	check(await until(func() -> bool: return not (yard().get("hens")[0] as Node2D).call("busy"), 9.0), "ela termina a chegada")
	check(look(0) == "hungry" and not balloon().visible, "e fica com fome")
	check(await until(func() -> bool: return float((pen().get("_cam") as Dictionary).zoom) < 1.01), "a câmera volta")
	# Sem moedas para a segunda.
	await tap(nest(1))
	await wait(0.6)
	check(str(balloon().get_meta("reason")) == "Faltam 40", "sem moedas diz quanto falta: %s" % balloon().get_meta("reason"))
	await tap(Vector2(335, 250))
	await wait(0.3)
	check(pen().get("shop_spot") == -1 and not balloon().visible, "tocar fora fecha a compra")
	state.set("coins", 500)
	check(state.call("buy_animal", "chicken_white") == "", "a segunda entra por fora")
	await wait(0.6)


func _test_feed() -> void:
	pen().call("close", true)
	await wait(0.1)
	(state.get("inventory") as RefCounted).call("add", "corn", 5)
	await enter()
	check((yard().get("order") as Array).size() == 2 and (yard().get("hungry").call() as Array).size() == 2, "duas com fome")
	check((pen().get("feed_button") as Control).get("shown") and (pen().get("feed_button") as Control).get("count") == 5, "o balde mostra o milho")
	await wait(0.5)
	# Só uma: toque nela.
	await tap(hen(0))
	check(have("corn") == 4 and (yard().get("hungry").call() as Array) == [1], "tocar numa galinha alimenta só ela")
	check(look(0) == "feast", "ela vai comer")
	await tap(center("PenFeed"))
	check(have("corn") == 3 and (yard().get("hungry").call() as Array).is_empty(), "o balde alimenta quem falta")
	await tap(center("PenFeed"))
	check(have("corn") == 3, "o balde não gasta à toa")
	check(await until(func() -> bool: return look(0) == "laying" and look(1) == "laying", 9.0), "as duas comem e vão chocar")
	var spot := yard().get("spots")[0] as Node2D
	await wait(0.4)
	check(str((spot.get("tag") as Node2D).get("text")) != "" and (spot.get("tag") as Node2D).visible, "o tempo que falta aparece")
	check(not (pen().get("feed_button") as Control).get("shown"), "ninguém com fome: o balde sai")


func _test_eggs() -> void:
	ripen()
	check(await until(func() -> bool: return look(0) == "ready" and look(1) == "ready"), "os ovos ficaram prontos na tela")
	check(await until(func() -> bool: return (yard().get("spots")[1] as Node2D).call("has_eggs")), "o ovo aparece no ninho")
	check((pen().get("basket_button") as Control).get("shown"), "o cesto aparece")
	await tap(nest(0))
	check(have("egg") == 1 and look(0) == "hungry" and look(1) == "ready", "tocar num ninho pega só aquele ovo")
	await wait(0.4)
	await tap(center("PenBasket"))
	await wait(0.2)
	check(have("egg") == 2, "o cesto pega o resto")
	check(await until(func() -> bool: return not (pen().get("fx") as Control).call("basket_visible"), 5.0), "o cesto entrega na Mochila")
	# Do mapa: com ovo pronto o toque já pega tudo, sem entrar; o toque seguinte entra.
	pen().call("feed_all")
	pen().call("close", true)
	ripen()
	await wait(0.4)
	farm.call("_tween_camera", coop_sprite().position, 1.0, 0.0)
	await wait(0.2)
	await tap(farm.global_position + (farm.call("world_to_screen", coop_sprite().position - Vector2(0, 46)) as Vector2))
	await wait(0.2)
	check(have("egg") == 4 and pen() == null, "tocar no galinheiro no mapa pega os ovos sem entrar: %d" % have("egg"))
	check(bool(((farm.call("farm_hands") as Control).get("fx") as Control).call("basket_visible")), "os ovos vão no cesto da horta")
	await wait(0.5)
	(state.get("inventory") as RefCounted).call("add", "corn", 2)
	await tap(farm.global_position + (farm.call("world_to_screen", coop_sprite().position - Vector2(0, 46)) as Vector2))
	check(await until(opened), "sem ovo pronto, o toque entra")
	await wait(0.55)
	# De uma passada só, com os dois prontos ao entrar (o Ir da faixa entra mesmo com ovo pronto).
	pen().call("feed_all")
	pen().call("close", true)
	ripen()
	await wait(0.1)
	farm.call("open_station_tray", "chicken_coop", "", false, coop_sprite())
	check(await until(opened), "o Ir entra com ovo pronto")
	await wait(0.55)
	check(look(0) == "ready" and look(1) == "ready" and (yard().get("spots")[0] as Node2D).call("has_eggs"), "volta e encontra os ovos")
	await drag([nest(0), nest(1)])
	check(have("egg") == 6, "passar o dedo pega os dois: %d" % have("egg"))
	check(have("corn") == 1, "o milho bate: %d" % have("corn"))
	# Um punhado do balde, solto perto da segunda: só ela come.
	check(await until(func() -> bool: return (pen().get("feed_button") as Control).get("shown") and not (yard().get("hens")[1] as Node2D).call("busy"), 6.0), "o balde voltou")
	await wait(0.5)
	await drag([center("PenFeed"), Vector2(180, 560), hen(1) + Vector2(0, 60)])
	check(have("corn") == 0 and (yard().get("hungry").call() as Array) == [0], "o punhado alimenta a mais perto: %s" % [yard().get("hungry").call()])
	check(not (pen().get("handful") as Node2D).visible, "o punhado some da mão")
	await wait(0.3)


func _test_no_corn() -> void:
	(state.get("inventory") as RefCounted).call("from_dict", {})
	state.call("_changed")
	await wait(1.2)
	await tap(center("PenFeed"))
	await wait(0.5)
	check(balloon().visible and pen().get("shop_spot") == -1, "sem milho o balão avisa")
	await tap(center("PenBuy"))
	await wait(0.9)
	check(pen() == null, "Plantar sai do galinheiro")
	check(load("res://scripts/ui/seed_box.gd").call("current") != null, "e abre as sementes na horta")
	farm.call("close_tray")
	var box: Variant = load("res://scripts/ui/seed_box.gd").call("current")
	if box != null:
		(box as Node).call("close")
	await wait(0.4)


func _test_growth() -> void:
	state.call("dev_set_phase", "teething")
	await wait(0.2)
	main.set("_modal_queue", [] as Array[Callable])
	(main.get("_growth_ceremony") as CanvasLayer).hide()
	await enter()
	check((yard().get("spots")[2] as Node2D).get("kind") == "grow", "a placa Ampliar aparece no próximo lugar")
	# A placa abre o balão de compra por cima do quintal (o mapa segue descansando por baixo) e a compra é ali mesmo.
	var deal: Dictionary = root.get_node("Database").get("progression").upgrades.chicken_coop_2
	state.set("coins", int(deal.get("cost", 0)) + 50)
	for item: String in deal.get("materials", {}):
		(state.get("inventory") as RefCounted).call("add", item, int(deal.materials[item]))
	state.call("_changed")
	await wait(0.3)
	await tap(pen().call("to_screen", (yard().get("spots")[2] as Node2D).position - Vector2(0, 40)) as Vector2)
	var offer: GDScript = load("res://scripts/ui/buy_balloon.gd")
	check(await until(func() -> bool: return offer.call("current") != null), "a placa abre o balão de compra")
	check(str((offer.call("current") as Control).get("mode")) == "stage" and opened() and not farm.visible, "o quintal continua atrás do balão")
	await wait(0.8)
	await tap(((offer.call("current") as Control).get("_go") as Button).get_global_rect().get_center())
	check(await until(func() -> bool: return state.call("has_upgrade", "chicken_coop_2")), "um toque amplia")
	check(await until(func() -> bool: return offer.call("current") == null, 8.0), "o balão sai sozinho")
	await wait(0.5)
	check((yard().get("spots")[2] as Node2D).get("kind") == "nest" and (yard().get("spots")[3] as Node2D).get("kind") == "nest", "ampliou: dois ninhos novos")
	# Raça nova no meio do elenco: cada lote segue a sua dona.
	(state.get("progress") as Object).get("stats")["produce:egg"] = 60
	(state.get("inventory") as RefCounted).call("add", "corn", 20)
	state.set("coins", 900)
	pen().call("feed_one", 1)
	state.call("buy_animal", "chicken_brown")
	state.call("buy_animal", "chicken_white")
	pen().call("close", true)
	await wait(0.1)
	await enter()
	check((yard().get("order") as Array) == ["chicken_white", "chicken_white", "chicken_brown", "chicken_white"], "cada uma no seu ninho: %s" % [yard().get("order")])
	check(look(1) == "laying" and look(2) == "hungry" and look(3) == "hungry", "quem comeu continua sendo a mesma")
	pen().call("close", true)
	await wait(0.1)


func _test_reduced() -> void:
	Motion.reduced = true
	await enter()
	check(opened(), "Menos animação: abre na hora")
	var before := have("corn")
	pen().call("feed_all")
	check(look(0) == "laying" and have("corn") < before, "Menos animação: come e já está no ninho")
	ripen()
	await wait(0.4)
	check(look(0) == "ready" and (yard().get("spots")[0] as Node2D).call("has_eggs"), "Menos animação: o ovo aparece")
	pen().call("reap_all")
	check(have("egg") > 0 and look(0) == "hungry", "Menos animação: pega tudo")
	pen().call("close")
	await wait(0.1)
	check(pen() == null and farm.is_visible_in_tree(), "Menos animação: sai na hora")
	Motion.reduced = false
