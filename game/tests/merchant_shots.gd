extends "res://tests/market_stall_shots.gd"
## Fotos e filme da banca do Feirante no balcão (`MerchantBoard`): começo do capítulo 3, encomenda fechada no meio, níveis e a
## dança de dar um prato. NÃO é teste da suíte, mas imprime FAIL se algo sair da tela, se um texto ficar cortado ou se um
## alvo de toque ficar pequeno. Rodar SEM --headless: `--resolution 360x780 -s res://tests/merchant_shots.gd -- --out=feirante`
## `--video` grava os quadros (com `--fixed-fps 30`) em `<out>/quadros`. Não grava o save pessoal.

var _petisco := ""


func dish(type_id: String, items: Array, stars := 1) -> String:
	var id: String = load("res://scripts/state/dish_rules.gd").call("make_id", type_id, items, stars)
	state.get("inventory").call("add", id, 1)
	return id


## Capítulo 9, terceiro nível quase cheio e uma encomenda da Nina com uma tampa já aberta.
func middle(hearts: int = 92) -> void:
	state.call("dev_week_goto", 10)
	state.call("dev_content_day", 10)
	var quests: Dictionary = db.get("quests")
	for id: String in quests:
		if str(quests[id].get("kind", "")) == "main" and int(quests[id].get("chapter", 99)) < 10:
			state.get("progress").claimed_quests[id] = true
	state.get("progress").claimed_quests["merchant_meet"] = true
	state.call("_mark_all_seen")
	state.get("progress").stats["cart_delivery"] = 9
	state.get("inventory").call("from_dict", {})
	state.set("coins", 120)
	state.get("week").set("merchant", {"hearts": hearts, "asks": [{"kind": "ing", "key": "batata"}, {"kind": "group", "key": "doce"}],
		"known": ["cenoura", "batata", "banana", "maca"], "closed": {"client": "nina", "items": ["ovo", "banana"], "open": [], "misses": ["cenoura"], "tries": 1, "hints": ["ovo"]}})
	dish("papinha", ["batata", "ovo"], 3)
	dish("petisco", ["maca", "cenoura"])
	_petisco = dish("petisco", ["ovo", "banana"], 2)
	dish("mingau", ["aveia", "maca"])
	state.call("_changed")


func measure(name: String) -> void:
	var board := find("MerchantBoard")
	if board == null:
		check(false, name + ": sem balcão")
		return
	var bar := find("StallTabs").get_global_rect()
	for node: Node in board.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree() or label.text == "":
			continue
		var font := label.get_theme_font("font")
		var px := label.get_theme_font_size("font_size")
		var wide := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
			check(wide <= label.size.x + 1.5, "%s: \"%s\" cortado (%d > %d)" % [name, label.text, wide, label.size.x])
		check(px >= 11, "%s: \"%s\" pequeno (%d)" % [name, label.text, px])
	for card: String in ["LevelStrip", "ClosedOrder", "Ask_0", "Ask_1", "Tastes"]:
		var node := find(card)
		if node != null and node.is_visible_in_tree():
			var rect := node.get_global_rect()
			check(rect.position.x >= 6 and rect.end.x <= root.get_visible_rect().size.x - 6, "%s: %s sai do lado" % [name, card])
			check(rect.end.y <= bar.position.y + 14.0, "%s: %s entra na barra (%d x %d)" % [name, card, rect.end.y, bar.position.y])


func pic(name: String, check_it: bool = true) -> void:
	await shot(name, false)
	if check_it:
		measure(name)


func _photos() -> void:
	if wants("comeco"):
		state.get("inventory").call("from_dict", {})
		state.call("_changed")
		cart()
		await wait(1.4)
		await pic("a1_vazia")
		await close()
		state.get("inventory").call("add", "puppy_mash", 1)
		dish("sopinha", ["cenoura", "batata"])
		cart()
		await wait(1.4)
		await pic("a2_primeiro")
		await close()
	middle()
	if wants("meio"):
		cart()
		await wait(1.4)
		await pic("b1_pedidos")
		find("DishShelf").call("show_id", "dish_papinha_batata+ovo_3")
		(find("MerchantBoard") as Control).call("_choose", "dish_papinha_batata+ovo_3")
		await wait(0.7)
		await pic("b2_escolhido")
		(find("MerchantBoard") as Control).call("_on_dish", "dish_papinha_batata+ovo_3")
		for i in 10:
			await wait(0.62)
			await pic("b3_dando_%02d" % i, false)
		await wait(4.0)
		await pic("b4_depois")
		(find("MerchantBoard") as Control).call("_choose", _petisco)
		await wait(0.4)
		(find("MerchantBoard") as Control).call("_on_dish", _petisco)
		for i in 14:
			await wait(0.62)
			await pic("b5_acertou_%02d" % i, false)
		await wait(4.0)
		await pic("b6_depois")
		press("NotebookTab_levels")
		await wait(0.9)
		await pic("c1_niveis")
		press("NotebookTab_buy")
		await wait(0.9)
		await pic("c2_comprar", false)
		await close()
	if wants("madeira"):
		state.call("dev_content_day", 15)
		state.get("progress").claimed_quests["main_4_bench"] = true
		cart()
		await wait(1.4)
		await pic("d1_madeira")
		await close()


## A banca ou, com ela fechada, a cozinha do fogão.
func find(node_name: String) -> Control:
	var host: Control = stall()
	if host == null:
		host = (load("res://scripts/ui/cook_panel.gd") as Script).call("current") as Control
	return host.find_child(node_name, true, false) as Control if host != null else null


func _pull(node_name: String) -> void:
	var node := find(node_name)
	var pot := find("Pot")
	if node == null or pot == null:
		print("  (sem ", node_name, ")")
		return
	await _swipe(node.get_global_rect().get_center(), pot.get_global_rect().get_center())


## A volta inteira: ver o pedido na banca, dar um prato, abrir a tampa, ir cozinhar o que falta, voltar e acertar a encomenda.
## `--fixed-fps 30 --video --only=volta`.
func _video() -> void:
	middle(76)
	for id: String in ["stove", "fridge"]:
		state.call("dev_grant_upgrade", id)
	state.get("inventory").call("from_dict", {})
	state.call("dev_give_ingredients", 3)
	dish("papinha", ["batata", "ovo"], 1)
	state.get("week").merchant.asks = [{"kind": "ing", "key": "batata"}, {"kind": "ing", "key": "peixe"}]
	state.call("_changed")
	cart()
	await wait(1.2)
	await super()
	await wait(1.6)
	await _tap("Dish_dish_papinha_batata+ovo_1", 1.2)
	await _tap("DeliverOrder", 6.4)
	await _tap("Dish_cook", 3.2)
	var cook := (load("res://scripts/ui/cook_panel.gd") as Script).call("current") as Control
	if cook == null:
		check(false, "vídeo: a cozinha não abriu")
		return
	for ticket: Control in (find("Orders").get("tickets") as Array).duplicate():
		if str(ticket.get_meta("order", "")) == "cart:closed" or "Closed" in str(ticket.name) or "closed" in str(ticket.name):
			ticket.name = "SurpriseTicket"
	await _tap("SurpriseTicket", 1.6)
	await _pull("InvCell_banana")  # o ovo já caiu na panela pelo pedido
	await wait(0.8)
	await _tap("InvQueueButton", 4.6)
	var queue: Array = state.call("station", "stove").queue
	if queue.is_empty():
		check(false, "vídeo: nada foi para a fila")
		return
	queue[0]["ready_at"] = float(state.call("now")) - 1.0
	cook.call("flush")
	await wait(0.8)
	await _tap("Slot_0", 1.8)
	cart()
	await wait(2.2)
	await _tap("Dish_dish_petisco_ovo+banana_1", 1.0)
	await _tap("DeliverOrder", 9.5)
	await _tap("NotebookTab_levels", 3.0)
