extends SceneTree
## Aba Inventar do painel do fogão (CookInvent + CookInventPicker), no main.tscn de verdade, sem SaveManager.
## --headless --path game -s res://tests/cook_invent_test.gd

var failures := 0
var state: Node
var events: Node
var main: Control
var cook: Script
var toasts: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("COOK INVENT: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func panel() -> Control:
	return cook.call("current") as Control


func node(node_name: String) -> Control:
	return panel().find_child(node_name, true, false) as Control if panel() != null else null


func tap(target: Control) -> void:
	check(target != null, "peça para tocar existe")
	if target == null:
		return
	var hit := target.get_node_or_null("Hit") as Control
	if hit != null:
		target = hit
	var point := target.size / 2.0
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = point
		target.gui_input.emit(click)


func tap_card(scroll: Control, card: Control) -> void:
	check(card != null and scroll != null, "cartão na rolagem existe")
	if card == null or scroll == null:
		return
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = card.position + scroll.get("content").position + card.size / 2.0
		scroll.call("_gui_input", click)


func reset_world() -> void:
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("dev_week_goto", 7)
	state.call("_mark_all_seen")
	state.set("coins", 5000)
	for id: String in state.get("stations"):
		state.get("stations")[id].queue.clear()
	state.get("inventory").call("from_dict", {})
	state.set("animals", {})


## "Cozinhar junto" abre o minigame (E04): estes testes cobrem a regra da cozinha, então Pulam (cozinha como o botão).
func skip_together() -> void:
	var game := root.find_child("CookTogether", true, false)
	if game != null:
		game.call("skip")


func give(item: String, amount: int) -> void:
	state.get("inventory").call("add", item, amount)
	events.state_changed.emit()


func count(item: String) -> int:
	return int(state.get("inventory").call("count", item))


func open(room: Control) -> void:
	room.call("close_tray")
	room.call("open_station_tray", "stove", "")
	await frames(4)


func names(pattern: String) -> Array[String]:
	var result: Array[String] = []
	for each in panel().find_children(pattern, "Control", true, false):
		result.append(each.name)
	return result


func slot(i: int) -> Control:
	return node("InvSlot_%d" % i)


func card_state() -> String:
	return str(node("InvCard").get_meta("state"))


func queue_size() -> int:
	return state.call("station", "stove").queue.size()


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	cook = load("res://scripts/ui/cook_panel.gd")
	Motion.reduced = true
	root.size = Vector2i(360, 780)
	events.toast_requested.connect(func(text: String) -> void: toasts.append(text))
	reset_world()
	state.get("progress").owned.erase("stove_queue_3")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(4)
	main.call("_on_world_requested", "house", "")
	main.call("show_screen", &"map")
	await frames(4)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	var house := main.find_child("World_house", true, false) as Control
	house.call("_animate_objects")
	var db: Node = root.get_node("Database")

	# 0. Dados coerentes; a receita escondida existe mas não aparece como prato.
	check((db.call("invent_problems") as Array).is_empty(), "invent.json coerente: %s" % [db.call("invent_problems")])
	check(not (db.call("recipes_for", "stove") as Array).has("dish_batch"), "a receita de suporte não é receita listada")
	check(db.get("recipes").has("dish_batch") and not db.get("items").has("invented_dish"), "a receita escondida existe para a fila e não há prato provisório")
	# Um legume fica fora dos recomendados para testar a seção "Outros ingredientes".
	var rec_legume: Array = db.get("invent").recommended.legume
	rec_legume.erase("sweet_potato")

	# 1. Alternador: Inventar troca o miolo e o fundo; Pratos volta.
	await open(house)
	cook.set("invent_mode", false)
	tap(node("InventHalf"))
	await frames(2)
	check(node("InventView").is_visible_in_tree() and not node("DishList").is_visible_in_tree() and node("Slot_0").is_visible_in_tree(), "Inventar mostra o miolo novo, esconde a lista e mantém a fila")
	check(cook.get("invent_mode") == true, "o modo fica guardado")
	tap(node("DishesHalf"))
	await frames(2)
	check(not node("InventView").is_visible_in_tree() and node("DishList").is_visible_in_tree(), "Pratos volta")
	panel().call("close", true)
	await frames(2)
	await open(house)
	check(not node("InventView").is_visible_in_tree(), "a aba escolhida (Pratos) vale ao reabrir")
	tap(node("InventHalf"))
	await frames(2)

	# 2. Tipos de prato: escolher só troca o fundo; o número de espaços é o do tipo.
	var types: Array = db.get("invent").dish_types
	var type_nodes := names("InvType_*")
	check(type_nodes.size() == types.size(), "um cartão por tipo (%d)" % type_nodes.size())
	check(bool(node("InvType_" + str(types[0].id)).get_meta("selected")), "o primeiro tipo vem escolhido")
	check(names("InvSlot_*").size() == (types[0].slots as Array).size(), "espaços = os do tipo (%d)" % names("InvSlot_*").size())
	var scroll_types := node("InvTypes")
	tap_card(scroll_types, node("InvType_" + str(types[1].id)))
	await frames(2)
	check(bool(node("InvType_" + str(types[1].id)).get_meta("selected")) and not bool(node("InvType_" + str(types[0].id)).get_meta("selected")), "tocar escolhe o tipo")
	check(names("InvSlot_*").size() == (types[1].slots as Array).size(), "os espaços acompanham o tipo escolhido (%d)" % names("InvSlot_*").size())
	var cats_before := float(scroll_types.get("offset"))
	tap(node("InvTypeArrow"))
	check(float(scroll_types.call("max_offset")) <= 0.0 or float(scroll_types.get("offset")) > cats_before, "a seta rola os tipos (quando não cabem todos)")
	tap_card(scroll_types, node("InvType_" + str(types[0].id)))
	await frames(2)
	check(card_state() == "empty", "nada escolhido: cartão vazio (%s)" % card_state())
	check(bool(node("InvCookButton").get_meta("locked")) and bool(node("InvQueueButton").get_meta("locked")), "cartão vazio: os dois botões trancados")
	toasts.clear()
	tap(node("InvQueueButton"))
	check(not toasts.is_empty() and queue_size() == 0, "botão trancado toca e diz o motivo")

	# 3. Janelinha: recomendados fixos ("Acabou" com 0), outros só com quantidade.
	tap(slot(0))
	await frames(2)
	check(node("InvPicker") != null, "tocar num espaço abre a janelinha")
	var carrot := node("InvCell_carrot")
	check(carrot != null and bool(carrot.get_meta("recommended")) and bool(carrot.get_meta("out")), "recomendado sem estoque aparece como Acabou")
	check(carrot.find_child("OutPill", true, false) != null and carrot.find_child("Qty", true, false) == null, "selo Acabou no lugar da quantidade")
	tap_card(node("InvPickerScroll"), carrot)
	check(not bool(node("InvCell_carrot").get_meta("selected")), "o que acabou não se escolhe")
	check(node("InvCell_sweet_potato") == null, "não recomendado sem estoque não aparece")
	give("sweet_potato", 2)
	await frames(2)
	var sweet := node("InvCell_sweet_potato")
	check(sweet != null and not bool(sweet.get_meta("recommended")), "não recomendado com estoque aparece em Outros")
	check(node("HeadOther") != null, "cabeçalho dos outros ingredientes")
	tap(node("InvPickerClose"))
	await frames(2)
	check(node("InvPicker") == null and str(slot(0).get_meta("item")) == "", "o X fecha sem mudar nada")

	# 4. Selecionar / Remover; estados do cartão.
	give("carrot", 2)
	give("potato", 1)
	tap(slot(0))
	await frames(2)
	check(not bool(node("InvCell_carrot").get_meta("out")), "com estoque o recomendado é escolhível")
	tap_card(node("InvPickerScroll"), node("InvCell_carrot"))
	check(bool(node("InvCell_carrot").get_meta("selected")), "tocar marca a célula")
	tap(node("InvSelect"))
	await frames(2)
	check(node("InvPicker") == null and str(slot(0).get_meta("item")) == "carrot", "Selecionar põe no espaço e fecha")
	check(slot(0).find_child("Figure", true, false) != null, "espaço preenchido tem a figura")
	check(card_state() == "incomplete", "só cenoura: faltam ingredientes (%s)" % card_state())
	check(node("InvCookButton") != null and node("InvQueueButton") != null, "os dois botões existem")
	tap(slot(1))
	await frames(2)
	check(node("InvCell_potato") != null, "batata aparece no espaço livre (tem estoque; recomendados do livre são outros)")
	tap_card(node("InvPickerScroll"), node("InvCell_potato"))
	tap(node("InvSelect"))
	await frames(2)
	check(String(state.call("invent_match", {"carrot": 1, "potato": 1})) == "puppy_mash", "cenoura + batata batem com a papinha da vovó")
	check(card_state() == "new", "cenoura + batata: prato novo (%s)" % card_state())
	check((node("InvCardName") as Label).text == "Papinha de cenoura e batata", "nome automático do prato (%s)" % (node("InvCardName") as Label).text)
	tap(slot(1))
	await frames(2)
	check(bool(node("InvCell_potato").get_meta("in_pot")), "a batata está 'na panela' neste espaço")
	tap(node("InvRemove"))
	await frames(2)
	check(str(slot(1).get_meta("item")) == "" and card_state() == "incomplete", "Remover esvazia o espaço")
	# O que já está no outro espaço não conta de novo: cenoura x2 -> 1 no espaço 0, sobra 1 para o espaço 1.
	tap(slot(1))
	await frames(2)
	check((node("InvCell_carrot").find_child("Qty", true, false) as Label).text == "×1", "a quantidade desconta o que já está nos outros espaços")
	tap(node("InvPickerClose"))
	await frames(2)
	# O catcher fecha a janelinha por fora, sem mudar nada.
	tap(slot(1))
	await frames(2)
	var catcher := node("InvPickerCatcher")
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = Vector2(5, 5)
		catcher.gui_input.emit(click)
	await frames(2)
	check(node("InvPicker") == null, "tocar fora fecha a janelinha")

	# 5. Cozinhar junto no prato conhecido: a receita de sempre, 1 lote.
	tap(slot(1))
	await frames(2)
	tap_card(node("InvPickerScroll"), node("InvCell_potato"))
	tap(node("InvSelect"))
	await frames(2)
	check(card_state() == "new", "ainda prato novo (nunca cozinhado)")
	toasts.clear()
	tap(node("InvCookButton"))
	skip_together()
	await frames(2)
	check(queue_size() == 1 and str(state.call("station", "stove").queue[0].recipe) == "puppy_mash", "conhecido: a receita entra na fila")
	check(int(state.call("recipe_stars", "puppy_mash")) == 1, "cozinhar a receita a deixa com 1 estrela")
	check(count("carrot") == 1 and count("potato") == 0, "os ingredientes foram gastos")
	check(str(slot(0).get_meta("item")) == "" and card_state() == "empty", "depois de cozinhar os espaços esvaziam")

	# 6. Prato desconhecido: surpresa provisória.
	state.call("station", "stove").queue.clear()
	give("corn", 1)
	tap_card(scroll_types, node("InvType_" + str(types[0].id)))
	tap(slot(0))
	await frames(2)
	tap_card(node("InvPickerScroll"), node("InvCell_carrot"))
	tap(node("InvSelect"))
	await frames(2)
	tap(slot(2))
	await frames(2)
	tap_card(node("InvPickerScroll"), node("InvCell_corn"))
	tap(node("InvSelect"))
	await frames(2)
	check(card_state() == "new", "cenoura + milho: prato novo")
	tap(node("InvCookButton"))
	skip_together()
	await frames(2)
	check(queue_size() == 1 and str(state.call("station", "stove").queue[0].recipe) == "dish_batch", "prato novo: entra o lote do prato (receita de suporte)")
	check(count("carrot") == 0 and count("corn") == 0, "gastou os ingredientes escolhidos")
	state.call("station", "stove").queue[0]["ready_at"] = float(state.call("now")) - 1.0
	var got: Dictionary = state.call("collect", "stove")
	var dish_id := "dish_papinha_cenoura+milho_1"
	check(int(got.get(dish_id, 0)) == 1 and count(dish_id) == 1, "recolher entrega 1 prato do motor (%s)" % [got])
	check(bool(state.call("dish_known", "papinha", ["cenoura", "milho"])), "o prato fica conhecido")
	check(str(root.get_node("Database").call("item_name", dish_id)) == "Papinha de cenoura e milho", "o prato tem nome automático")

	# 7. Fila cheia: erro, nada gasto, escolha mantida.
	give("carrot", 8)
	give("corn", 1)
	for i in 3:
		state.call("cook", "carrot_snack")
	check(queue_size() == 3, "fila do fogão cheia (%d)" % queue_size())
	tap(slot(0))
	await frames(2)
	tap_card(node("InvPickerScroll"), node("InvCell_carrot"))
	tap(node("InvSelect"))
	await frames(2)
	tap(slot(2))
	await frames(2)
	tap_card(node("InvPickerScroll"), node("InvCell_corn"))
	tap(node("InvSelect"))
	await frames(2)
	var carrots := count("carrot")
	toasts.clear()
	tap(node("InvCookButton"))
	skip_together()
	await frames(2)
	check(toasts.has("Fila cheia"), "fila cheia avisa (%s)" % [toasts])
	check(count("carrot") == carrots and queue_size() == 3 and str(slot(0).get_meta("item")) == "carrot", "erro não gasta nem esvazia")

	# 8. Colocar na fila: cozinha como o botão normal (1 estrela, sem minigame).
	state.call("station", "stove").queue.clear()
	node("InventView").call("reset_choices")
	give("carrot", 2)
	give("potato", 2)
	tap(slot(0))
	await frames(2)
	tap_card(node("InvPickerScroll"), node("InvCell_carrot"))
	tap(node("InvSelect"))
	await frames(2)
	tap(slot(1))
	await frames(2)
	tap_card(node("InvPickerScroll"), node("InvCell_potato"))
	tap(node("InvSelect"))
	await frames(2)
	check(not bool(node("InvQueueButton").get_meta("locked")), "com prato montado o botão da fila abre")
	tap(node("InvQueueButton"))
	await frames(2)
	check(root.find_child("CookTogether", true, false) == null, "colocar na fila não abre minigame")
	check(queue_size() == 1 and str(state.call("station", "stove").queue[0].recipe) == "puppy_mash", "a fila recebe a receita (%d)" % queue_size())
	check(str(slot(0).get_meta("item")) == "" and card_state() == "empty", "os espaços esvaziam")

	# 9. Prato conhecido por receita fixa (sem prato do motor guardado) entra na conta e nas bolinhas, igual ao Livro.
	state.get("week").dishes.clear()
	state.call("_note_recipe", "puppy_mash", 1)
	node("InventView").call("reset_choices")
	await frames(2)
	node("InventView").call("set_slot", 0, "carrot")
	node("InventView").call("set_slot", 1, "potato")
	await frames(2)
	check(card_state() == "known", "a receita fixa já feita aparece como conhecida (%s)" % card_state())
	check((node("KnownCount") as Label).text.begins_with("1 de "), "e conta na bandeja (%s)" % (node("KnownCount") as Label).text)
	check(node("KnownDish0") != null and node("KnownDish1") == null, "com o prato numa bolinha só")
	var in_book := 0
	for row: Dictionary in state.call("recipe_book_rows", []):
		if str(row.type) == "papinha":
			in_book += 1
	check(in_book == 1, "o Livro conta o mesmo (%d)" % in_book)
	state.call("_note_dish", "papinha", ["batata", "cenoura"], 1)  # o mesmo prato pelos dois caminhos não conta duas vezes
	node("InventView").call("refresh")
	await frames(2)
	check((node("KnownCount") as Label).text.begins_with("1 de "), "sem repetir o mesmo prato (%s)" % (node("KnownCount") as Label).text)

	# 10. Tipo sem combinações próprias (o "Livre" das capturas): mostra os pratos de todos os tipos, nunca "0 de 0".
	var all_types_list := db.get("invent").dish_types as Array
	all_types_list.append({"id": "livre", "name": "Livre", "dish": "carrot_snack", "title": "Seu Prato", "slots": ["free", "free", "free", "free"], "hint": "Qualquer mistura.", "hint_long": "Quatro espaços livres."})
	node("InventView").set("type_id", "livre")
	panel().call("close", true)
	await frames(2)
	await open(house)
	node("InventView").call("choose_type", "livre")
	await frames(2)
	check((node("KnownTitle") as Label).text == "Pratos que você já inventou", "título de todos os pratos (%s)" % (node("KnownTitle") as Label).text)
	var count_text := (node("KnownCount") as Label).text
	check(count_text.begins_with("1 de ") and not count_text.ends_with("de 0") and int(count_text.get_slice(" de ", 1)) > 100, "total de todos os tipos (%s)" % count_text)
	node("InventView").call("choose_type", "papinha")
	all_types_list.pop_back()
	panel().call("close", true)
	await frames(2)
	rec_legume.append("sweet_potato")

	await _picked_dishes(house, db)

	print("COOK INVENT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# --- Prato já inventado escolhido na bandeja --------------------------------------------------

func in_card(node_name: String) -> Control:
	return node("InvCard").find_child(node_name, true, false) as Control


func known_nodes() -> Array:
	return panel().find_children("Known_*", "Control", true, false)


func known_node(key: String) -> Control:
	for each: Control in known_nodes():
		if str(each.get_meta("key")) == key:
			return each
	return null


func lane() -> Control:
	return node("KnownScroll")


func tap_known(key: String) -> void:
	tap_card(lane(), known_node(key))
	await frames(2)


func pot() -> Array:
	var result: Array = []
	for i in names("InvSlot_*").size():
		result.append(str(slot(i).get_meta("item")))
	return result


func inventory_snapshot() -> Dictionary:
	var result := {}
	for item: String in ["carrot", "potato", "corn", "egg", "apple", "rice", "oat", "banana"]:
		result[item] = count(item)
	return result


func _picked_dishes(house: Control, db: Node) -> void:
	reset_world()
	state.get("progress").owned.erase("stove_queue_3")
	state.get("week").dishes.clear()
	state.get("week").recipe_book.erase("tasted")
	state.call("_note_recipe", "carrot_snack", 2)  # receita fixa que pede 2 do mesmo
	state.call("_note_recipe", "puppy_mash", 1)
	state.call("_note_dish", "papinha", ["cenoura", "milho"], 3)  # prato do motor
	var motor_key := str(state.call("dish_key", "papinha", ["cenoura", "milho"]))
	give("carrot", 6)
	give("potato", 1)
	give("corn", 2)
	await open(house)
	cook.set("invent_mode", false)
	tap(node("InventHalf"))
	await frames(2)
	node("InventView").call("reset_choices")
	node("InventView").call("choose_type", "papinha")
	await frames(2)

	# Toque escolhe: nome, ingredientes, panela e botões.
	check(known_node("recipe:puppy_mash") != null and known_node(motor_key) != null, "bolinhas tocáveis com a chave do prato")
	for each: Control in known_nodes():
		var pad: Vector2 = each.get_meta("hit_pad", Vector2.ZERO)
		check(each.size.x + pad.x * 2.0 >= 43.99, "alvo da bolinha %s >= 44" % each.name)
	toasts.clear()
	var mystery := known_node("")
	tap_card(lane(), mystery)
	check(toasts.has("Você ainda não inventou esse") and card_state() == "empty", "o ? só avisa (%s)" % [toasts])
	await tap_known(motor_key)
	check(card_state() == "known" and bool(known_node(motor_key).get_meta("selected")), "tocar escolhe o prato (%s)" % card_state())
	check((in_card("InvCardName") as Label).text == "Papinha de cenoura e milho", "nome do prato escolhido")
	check(int(in_card("InvStars").get_meta("count")) == 3 and in_card("DetailTime") != null, "estrelas e tempo na tábua")
	check(in_card("Ingredient_carrot") != null and in_card("Ingredient_corn") != null, "cartões dos ingredientes")
	check(pot().has("carrot") and pot().has("corn"), "a panela mostra como se faz (%s)" % [pot()])
	check(not bool(node("InvQueueButton").get_meta("locked")) and not bool(node("InvCookButton").get_meta("locked")), "com tudo na mochila os botões abrem")

	# Aba Pratos e volta: mantém.
	tap(node("DishesHalf"))
	await frames(2)
	tap(node("InventHalf"))
	await frames(2)
	check(card_state() == "known" and bool(known_node(motor_key).get_meta("selected")), "trocar de aba mantém o prato")

	# Colocar na fila: cozinha o prato do motor, gasta o da receita e continua escolhido.
	var before := inventory_snapshot()
	tap(node("InvQueueButton"))
	await frames(2)
	check(queue_size() == 1 and str(state.call("station", "stove").queue[0].job.output).begins_with("dish_papinha_cenoura+milho_"), "enfileira o prato escolhido (motor)")
	check(count("carrot") == int(before.carrot) - 1 and count("corn") == int(before.corn) - 1 and count("potato") == int(before.potato), "gasta exatamente os ingredientes")
	check(card_state() == "known" and pot().has("corn"), "continua escolhido depois de pôr na fila")
	check(str((in_card("Ingredient_corn").find_child("Count", true, false) as Label).text) == "1/1", "a pílula atualiza na hora")
	tap(node("InvQueueButton"))
	await frames(2)
	check(queue_size() == 2 and count("corn") == 0, "repete com outro toque")

	# Falta ingrediente: apagado com "Falta" e botões trancados com motivo.
	check(card_state() == "known" and bool(node("InvQueueButton").get_meta("locked")) and bool(node("InvCookButton").get_meta("locked")), "sem milho: os dois botões trancados")
	var lacking := 0
	for i in names("InvSlot_*").size():
		if slot(i).has_meta("missing") and str(slot(i).get_meta("missing")) == "corn":
			lacking += 1
	check(lacking == 1, "o que falta aparece apagado no espaço")
	toasts.clear()
	var stock := count("carrot")
	tap(node("InvQueueButton"))
	tap(node("InvCookButton"))
	await frames(2)
	check(toasts.size() >= 2 and queue_size() == 2 and count("carrot") == stock and root.find_child("CookTogether", true, false) == null, "trancado diz o motivo e não gasta (%s)" % [toasts])

	# Receita fixa com 2 do mesmo, no tipo dela.
	state.call("station", "stove").queue.clear()
	events.state_changed.emit()
	node("InventView").call("choose_type", "petisco")
	await frames(2)
	check(card_state() == "empty" and pot().count("") == pot().size(), "trocar de tipo limpa (%s)" % [pot()])
	await tap_known("recipe:carrot_snack")
	check((in_card("InvCardName") as Label).text == db.call("item_name", "carrot_snack"), "nome da receita fixa")
	var need := int(state.call("recipe_inputs", "carrot_snack").carrot)
	check(need == 2 and pot().count("carrot") == 2, "os dois espaços pegam as duas cenouras (%s)" % [pot()])
	stock = count("carrot")
	tap(node("InvQueueButton"))
	await frames(2)
	check(queue_size() == 1 and str(state.call("station", "stove").queue[0].recipe) == "carrot_snack" and count("carrot") == stock - 2, "cook_many da receita escolhida, gastando 2")

	# Cozinhar junto abre o minigame com o prato certo e não desfaz a escolha.
	tap(node("InvCookButton"))
	await frames(2)
	var game := root.find_child("CookTogether", true, false)
	check(game != null, "o minigame abre")
	if game != null:
		var spec: Dictionary = game.get("spec")
		check(str(spec.output) == "carrot_snack" and (spec.items as Array) == ["carrot", "carrot"], "minigame do prato certo (%s)" % [spec.get("items")])
		game.call("skip")
		await frames(3)
	check(card_state() == "known" and queue_size() == 2, "depois do minigame o prato continua escolhido")

	# Fila cheia: motivo, nada gasto.
	give("carrot", 6)
	state.call("cook", "carrot_snack")
	await frames(2)
	toasts.clear()
	tap(node("InvQueueButton"))
	await frames(2)
	check(toasts.has("Fila cheia"), "fila cheia avisa (%s)" % [toasts])

	# Tocar de novo desfaz; mexer num espaço sai do modo mantendo o resto.
	await tap_known("recipe:carrot_snack")
	check(card_state() == "empty" and pot().count("") == pot().size() and not bool(known_node("recipe:carrot_snack").get_meta("selected")), "tocar de novo limpa (%s)" % [pot()])
	state.call("station", "stove").queue.clear()
	give("corn", 1)
	node("InventView").call("choose_type", "papinha")
	await tap_known(motor_key)
	var index := pot().find("corn")
	var carrot_at := pot().find("carrot")
	node("InventView").call("set_slot", index, "")
	await frames(2)
	check(not bool(known_node(motor_key).get_meta("selected")) and str(slot(carrot_at).get_meta("item")) == "carrot" and str(slot(index).get_meta("item")) == "", "set_slot sai do modo e mantém o resto (%s)" % [pot()])
	check(card_state() == "incomplete", "volta à prévia normal (%s)" % card_state())

	# Prato só provado (sem estar em week.dishes): cozinha.
	var tasted_key := str(state.call("dish_key", "papinha", ["batata", "milho"]))
	state.get("week").recipe_book["tasted"] = {tasted_key: "dish_papinha_batata+milho_1"}
	give("potato", 1)
	events.state_changed.emit()
	node("InventView").call("reset_choices")
	node("InventView").call("choose_type", "papinha")
	await frames(2)
	check(known_node(tasted_key) != null and not state.get("week").dishes.has(tasted_key), "o prato provado está na bandeja")
	await tap_known(tasted_key)
	check(not bool(node("InvQueueButton").get_meta("locked")), "o provado dá para cozinhar")
	tap(node("InvQueueButton"))
	await frames(2)
	check(queue_size() == 1 and str(state.call("station", "stove").queue[0].job.output).begins_with("dish_papinha_batata+milho"), "enfileira o prato provado")

	# Muitos pratos: a bandeja rola e o último é alcançável; a rolagem não volta ao começo.
	state.get("week").dishes.clear()
	var made := 0
	for combo: Dictionary in load("res://scripts/state/dish_rules.gd").call("combinations", 12):
		if str(combo.type) == "papinha" and made < 30:
			state.call("_note_dish", "papinha", combo.ingredients, 1)
			made += 1
	events.state_changed.emit()
	node("InventView").call("reset_choices")
	node("InventView").call("choose_type", "papinha")
	await frames(2)
	var scroll := lane()
	check(float(scroll.call("max_offset")) > 0.0 and node("KnownBar").visible, "%d pratos: a bandeja rola" % made)
	var all := known_nodes()
	var last: Control = null
	for each: Control in all:
		if str(each.get_meta("key")) != "":
			last = each
	var rows: Array = load("res://scripts/ui/cook_invent.gd").call("known_of", "papinha")
	check(str(last.get_meta("key")) == str(rows.back().key), "o último prato está na bandeja")
	scroll.call("scroll_to", 100000.0, false)
	var shift := float(scroll.get("offset"))
	var rect := Rect2(last.position + (scroll.get("content") as Control).position, last.size)
	check(Rect2(Vector2.ZERO, scroll.size).grow(1.0).encloses(rect), "o último fica à vista no fim (%s em %s)" % [rect, scroll.size])
	await tap_known(str(rows.back().key))
	check(card_state() == "known" and absf(float(lane().get("offset")) - shift) < 0.5, "escolher não volta a rolagem ao começo")
	panel().call("close", true)
	await frames(2)
