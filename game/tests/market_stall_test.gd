extends SceneTree
## Banca nova (`MarketStall`) com TOQUE REAL: vender vários produtos juntos, segurar, menos, Tudo, virar página; comprar com e
## sem moedas; pedido da carroça; e a casca do jogo volta ao normal quando a banca fecha.

var failures := 0
var state: Node
var main: Control


func _initialize() -> void:
	_run.call_deferred()
	create_timer(110.0).timeout.connect(func() -> void:
		push_error("MARKET STALL: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("MARKET STALL: " + message)
		print("  FAIL: ", message)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func stall() -> Control:
	return (load("res://scripts/ui/market_stall.gd") as Script).call("current") as Control


func find(id: String) -> Control:
	return stall().find_child(id, true, false) as Control if stall() != null else null


func touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * point
	event.pressed = down
	Input.parse_input_event(event)


func drag(from: Vector2, to: Vector2) -> void:
	touch(from, true)
	await process_frame
	for i in 8:
		var event := InputEventScreenDrag.new()
		event.position = root.get_final_transform() * from.lerp(to, (i + 1) / 8.0)
		event.relative = root.get_final_transform().basis_xform((to - from) / 8.0)
		Input.parse_input_event(event)
		await process_frame
	touch(to, false)
	await wait(0.45)


func tap(id: String, hold: float = 0.05) -> void:
	var node := find(id)
	check(node != null and node.is_visible_in_tree(), "%s está na tela" % id)
	if node == null:
		return
	var point := node.get_global_rect().get_center()
	touch(point, true)
	await wait(hold)
	touch(point, false)
	await wait(0.12)


func have(id: String) -> int:
	return state.get("inventory").call("count", id)


func label(id: String) -> String:
	var node := find(id) as Label
	return node.text if node != null and node.is_visible_in_tree() else ""


func hide_modals() -> void:
	for row: Dictionary in root.get_node("Database").get("week_tutorials"):
		state.get("week").tutorial[str(row.id)] = {"done": true}
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		var node: Variant = main.get(member)
		if node is CanvasLayer:
			(node as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	var talk := main.find_child("MissionTalk", true, false)
	if talk != null:
		talk.queue_free()


func _run() -> void:
	root.size = Vector2i(360, 780)
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await wait(0.5)
	state.call("dev_set_phase", "puppy")
	state.call("dev_week_goto", 3)
	state.call("dev_content_day", 6)
	state.get("progress").claimed_quests["bloblo_meet"] = true
	state.call("_mark_all_seen")
	hide_modals()
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await wait(1.2)
	hide_modals()
	await _selling()
	await _buying()
	await _from_item()
	await _long_note()
	await _cart()
	await _leaving()
	print("MARKET STALL TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures else 0)


func stock(items: Dictionary, coins: int) -> void:
	state.get("inventory").call("from_dict", items)
	state.set("coins", coins)
	state.call("_changed")


func open(spot: String) -> void:
	(load("res://scripts/ui/places.gd") as Script).call("run", "farm", spot)
	await wait(1.0)


func _selling() -> void:
	load("res://scripts/ui/sell_ui.gd").set("last_tab", "sell")
	stock({"carrot": 12, "potato": 5, "egg": 4, "strawberry": 7, "stone": 3, "wood": 9, "old_horseshoe": 2, "carrot_snack": 3}, 50)
	await open("place:early_market")
	check(stall() != null and stall().is_visible_in_tree(), "o Ir abre a banca em tela cheia")
	check(find("SellSelected") == null and label("PlateHint") != "", "começa com a cesta vazia e um convite")
	await tap("Sell_carrot")
	await tap("Sell_carrot")
	await tap("Sell_potato")
	check(label("QuantityValue") == "3", "cada toque joga um na cesta (%s)" % label("QuantityValue"))
	var price := func(id: String) -> int: return state.call("sale_price", id, "farm")
	check(label("SellTotalValue") == str(2 * price.call("carrot") + price.call("potato")), "total de vários produtos juntos")
	check((find("Sell_carrot").find_child("Have", true, false) as Label).text.contains("10"), "o cartão mostra o que sobra")
	await wait(0.5)
	check(find("SaleNote") != null and find("Line_carrot") != null and find("Line_potato") != null, "a notinha mostra cada produto escolhido")
	check(note("carrot", "LineCount") == "×2" and note("carrot", "LineValue") == str(2 * price.call("carrot")), "com a quantidade e o valor da linha")
	check(find("Minus") == null or not find("Minus").is_visible_in_tree(), "vender não tem − e + no balcão: é tudo na notinha")
	await tap("NoteMinus_potato")
	check(label("QuantityValue") == "2" and find("Line_potato") == null, "o − tira um, e a linha sai quando acaba")
	await tap("Sell_wood", 1.3)
	var many := int(note("wood", "LineCount").trim_prefix("×"))
	check(many >= 5, "segurar o cartão encheu a linha (%d)" % many)
	await tap("NoteMinus_wood", 0.9)
	check(find("Line_wood") == null or int(note("wood", "LineCount").trim_prefix("×")) <= many - 3, "segurar o − tira vários")
	await tap("Sell_wood")
	await tap("NoteOut_wood")
	check(find("Line_wood") == null and label("QuantityValue") == "2" and have("wood") == 9, "o × tira o produto inteiro, sem vender")
	await tap("Sell_egg", 1.1)
	check(int(label("QuantityValue")) >= 4, "segurar joga vários (%s)" % label("QuantityValue"))
	await tap("QuantityMax") if find("QuantityMax").is_visible_in_tree() else null
	check(label("QuantityValue") == "6", "Tudo leva todos os ovos (%s)" % label("QuantityValue"))
	check(have("egg") == 4 and state.get("coins") == 50, "nada é vendido antes do botão")
	var total := 2 * int(price.call("carrot")) + 4 * int(price.call("egg"))
	await tap("SellSelected")
	check(have("egg") == 0 and have("carrot") == 10 and have("potato") == 5, "vende só o que estava na cesta")
	check(state.get("coins") == 50 + total, "paga o total (%d)" % total)
	check(label("PlateHint").begins_with("Vendido"), "a placa agradece")
	await wait(2.2)
	check(find("SellSelected") == null, "a cesta volta vazia")
	# Virar a página com o dedo, e tocar no cartão que espia.
	var pager := find("SellGrid")
	var view := pager.get_global_rect()
	await drag(view.get_center() + Vector2(110, 0), view.get_center() - Vector2(90, 0))
	check(int(pager.get("page")) == 1, "arrastar vira a página")
	check(find("SellSelected") == null, "arrastar não escolhe nada")
	await drag(view.get_center() - Vector2(110, 0), view.get_center() + Vector2(90, 0))
	check(int(pager.get("page")) == 0, "e volta")


func _buying() -> void:
	stock({"carrot": 4}, 30)
	await tap("NotebookTab_buy")
	await wait(0.6)
	check(find("Buy_week_oat") != null and find("BuyItem") == null, "Comprar mostra os pacotes sem escolher por você")
	await tap("Buy_week_oat")
	await tap("Plus")
	check(label("QuantityValue") == "2" and label("BuyTotalValue") == "8", "mais aumenta a conta (%s)" % label("BuyTotalValue"))
	await tap("BuyItem")
	check(have("oat") == 2 and state.get("coins") == 22, "compra dois e paga 8")
	check(find("BuyItem") != null, "dá para levar outro sem esperar o agradecimento passar")
	await tap("Buy_week_oat")
	check(not label("PlateName").begins_with("Comprou") and label("PlateHint") == "", "tocar no cartão encerra o agradecimento")
	await wait(2.0)
	await tap("Buy_week_coop")
	var missing := find("Locked_BuyItem")
	check(missing != null and str(missing.get_meta("reason", "")).begins_with("Faltam"), "sem moedas o botão fica laranja e diz o que falta")
	await tap("Locked_BuyItem")
	await wait(0.6)
	check(find("Sell_carrot") != null and find("Buy_week_coop") == null, "faltando moedas, o botão leva a vender")
	await tap("CloseButton")
	await wait(0.5)
	check(stall() == null, "Sair fecha a banca")


func note(id: String, what: String) -> String:
	var line := find("Line_" + id)
	return (line.find_child(what, true, false) as Label).text if line != null else ""


## Muitos produtos: a notinha não estica sem fim, ganha páginas; e a cesta mostra um de cada.
func _long_note() -> void:
	stock({"carrot": 30, "potato": 5, "egg": 4, "strawberry": 7, "stone": 3, "wood": 9, "old_horseshoe": 2, "carrot_snack": 3}, 50)
	await open("place:early_market")
	var ids: Array = stall().call("_sellable")
	for id: String in ids:
		stall().call("_put", id, 30)
	await wait(1.2)
	check(find("NoteMore") != null and stall().find_children("Line_*", "", true, false).size() < ids.size(), "produtos demais viram páginas")
	var paper := find("SaleNote").get_global_rect()
	check(paper.end.y <= find("Plate").get_global_rect().position.y, "a notinha não cobre a placa (%s)" % paper)
	var before: String = stall().find_children("Line_*", "", true, false)[0].name
	await tap("NoteMore")
	await wait(0.4)
	check(stall().find_children("Line_*", "", true, false)[0].name != before, "tocar na página mostra os outros")
	for id: String in ids:
		check(int(stall().call("_count_goods", id)) >= 1, "a cesta mostra um de cada: " + id)
	for id: String in ids.slice(0, ids.size() - 1):
		stall().call("_remove", id, 99)
	await wait(0.6)
	check(find("NoteMore") == null and stall().find_children("Line_*", "", true, false).size() == 1, "tirando, a notinha encolhe")
	await tap("NoteOut_" + str(ids[ids.size() - 1]))
	await wait(0.6)
	check(find("SaleNote") == null and find("SellSelected") == null and find("Speech").modulate.a > 0.9, "cesta vazia: a notinha sai e a pessoa volta a falar")
	check(state.get("coins") == 50, "nada foi vendido")
	await tap("CloseButton")
	await wait(0.5)


## A apresentação automática de um personagem espera a banca fechar (senão a conversa abria por cima dela).
func _waits_for_talk() -> void:
	var blocked := false
	for view: Node in get_nodes_in_group("room_views"):
		if str(view.get("room_id")) == "farm":  # escondida atrás da banca: vale a pergunta, não a visibilidade
			blocked = bool(view.call("_intro_blocked"))
	check(blocked, "conversa automática espera a banca fechar")


## O "Vender" do detalhe de um item abre a banca com ele na cesta, na página dele; item que não se vende abre a venda comum.
func _from_item() -> void:
	stock({"carrot": 12, "potato": 5, "egg": 4, "strawberry": 7, "stone": 3, "wood": 9, "old_horseshoe": 2, "carrot_snack": 3}, 50)
	var places: Script = load("res://scripts/ui/places.gd")
	places.call("go", {"world": "farm", "place": "market:sell", "item": "old_horseshoe"})
	await wait(1.4)
	check(stall() != null and find("SellSelected") != null and label("QuantityValue") == "1", "o Vender do item abre com um na cesta")
	check(find("Sell_old_horseshoe") != null and bool(find("Sell_old_horseshoe").get_meta("selected", false)), "o item vem escolhido")
	var pager := find("SellGrid")
	check(pager != null and int(pager.get("page")) == int(pager.call("page_of", "old_horseshoe")), "na página dele")
	check(have("old_horseshoe") == 2 and state.get("coins") == 50, "nada é vendido sozinho")
	_waits_for_talk()
	await tap("CloseButton")
	await wait(0.5)
	places.call("go", {"world": "farm", "place": "market:sell", "item": "nao_existe"})
	await wait(1.4)
	check(stall() != null and find("SellSelected") == null, "item que não se vende: a venda comum, com a cesta vazia")
	await tap("CloseButton")
	await wait(0.5)


func _cart() -> void:
	stock({"puppy_mash": 9, "carrot": 6}, 40)
	# Celular mais baixo que 780: a barra de baixo tem de terminar inteira na tela.
	state.call("_dev_box", "box_closed", 3)
	root.size = Vector2i(360, 739)
	(load("res://scripts/ui/places.gd") as Script).call("open", "farm", "week_cart")
	await wait(1.6)
	var bar := stall().get("_bar") as Control
	check(absf(bar.position.y - float(stall().call("_bar_y"))) < 1.0, "a barra de baixo inteira em tela de 739 (está em %.0f, devia %.0f)" % [bar.position.y, float(stall().call("_bar_y"))])
	check(not (find("BoxBoard").get("_level_card") as Control).visible, "o detalhe do nível começa fechado")
	await tap("LevelChip")
	await wait(0.4)
	check(find("LevelCard") != null, "tocar no nível abre o balãozinho")
	await tap("LevelCard")
	await wait(0.4)
	check(not (find("BoxBoard").get("_level_card") as Control).visible, "outro toque fecha o balãozinho")
	check(find("CartBoard") != null and find("BoxBoard") != null, "a carroça abre na caixa de encomenda")
	check(find("NotebookTab_sell") == null, "sem Vender no Feirante")
	await tap("NotebookTab_buy")
	await wait(0.6)
	check(find("BuyGrid") != null, "a carroça também vende")
	var scene := find("BoxBoard")
	check(scene.is_visible_in_tree() and (scene.get("_man") as Control).is_visible_in_tree(), "Comprar mantém o Feirante e o fundo da Encomenda")
	check(not (scene.get("_job") as Control).is_visible_in_tree() and not (stall().get("_person") as Control).visible, "só a caixa sai de cena")
	var coins: int = state.coins
	await tap("Buy_cart_squeaky_ball" if find("Buy_cart_squeaky_ball") != null else str(find("BuyGrid").find_children("Buy_*", "", true, false)[0].name))
	await tap("BuyItem")
	await wait(2.0)
	check(state.coins < coins and (scene.get("_coins_text") as Label).text == str(state.coins), "as moedas do alto acompanham a compra")
	await tap("BoxHelp")
	await wait(0.8)
	check(str(stall().get("mode")) == "box" and (scene.get("_job") as Control).is_visible_in_tree(), "o ? leva à explicação da caixa")


func _leaving() -> void:
	main.call("show_screen", &"bag")
	await wait(0.6)
	check(stall() == null, "trocar de aba fecha a banca")
	var bar := main.get_node("Layout/TabBar") as Control
	var tab := bar.find_child("*Bag*", true, false) as Control
	check(bar.is_visible_in_tree() and bar.get_global_rect().end.y <= 781.0, "a barra das abas volta para o lugar")
	check((main.get_node("Layout/Screens") as Node).process_mode != Node.PROCESS_MODE_DISABLED, "as telas de trás voltam a andar")
	check(tab == null or tab.is_visible_in_tree(), "as abas estão à vista")
