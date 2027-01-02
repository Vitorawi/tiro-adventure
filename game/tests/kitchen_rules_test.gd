extends "res://tests/kitchen_test.gd"
## Regras da cozinha do fogão pela tela nova: o que a lista mostra em cada capítulo, estrelas, tipos que abrem, prato novo,
## fila cheia sem perder nada, compra de espaço, avisos, HUD e Cozinhar junto. (Os testes das telas antigas do fogão viraram este.)

var toasts: Array[String] = []


func _scenarios() -> void:
	var events := root.get_node("Events")
	events.connect("toast_requested", func(text: String) -> void: toasts.append(text))
	_data()
	await _by_day()
	await _list()
	await _new_dish()
	await _fixed_type()
	await _tasted()
	await _full_queue()
	await _shell()


func _day(day: int) -> void:
	cook.call("close_current", true)
	_fresh(day)
	state.call("dev_content_day", day)


func _names(pattern: String) -> Array[String]:
	var out: Array[String] = []
	for each: Node in panel().find_children(pattern, "Control", true, false):
		if not each.is_queued_for_deletion():
			out.append(str(each.name))
	return out


func _card(id: String) -> Control:
	return find("Dish_" + id)


func _queue_size() -> int:
	return state.call("station", "stove").queue.size()


func _count(item: String) -> int:
	return int(state.get("inventory").call("count", item))


func _put(list: Array) -> void:
	for ingredient: String in list:
		panel().call("put", ingredient)
		await wait(0.55)


func _data() -> void:
	var db := root.get_node("Database")
	check((db.call("invent_problems") as Array).is_empty(), "invent.json coerente %s" % [db.call("invent_problems")])
	check(db.get("recipes").has("dish_batch") and not (db.call("recipes_for", "stove") as Array).has("dish_batch"), "a receita de suporte da fila não vira prato")


## Tipos e lugares da panela seguem a história.
func _by_day() -> void:
	for chapter: int in [2, 8]:
		_begin()
		state.call("dev_jump_to_chapter", chapter - 1)
		state.call("dev_grant_upgrade", "stove")
		state.call("dev_give_ingredients", 4)
		if chapter == 8:
			check(str(state.call("cook_invented", {"carrot": 1, "corn": 1}, "papinha")) == "", "descobre a papinha de cenoura e milho")
			state.call("station", "stove").queue.clear()  # neste ponto da história só há um lugar na fila
			check(str(state.call("cook", "carrot_snack")) == "", "faz o petisco de cenoura")
			state.call("station", "stove").queue.clear()
		state.call("_mark_all_seen")
		await _open()
		var early: Array[String] = []
		for type: String in ["papinha", "petisco", "sopinha", "biscoito", "mingau"]:
			if find("Cat_" + type) != null and not bool(state.call("dish_type_open", type)):
				early.append(type)
		check(early.is_empty(), "capítulo %d: só tipos abertos na fileira %s" % [chapter, early])
		var opened := bool(state.call("invent_open"))
		check((find("InventHalf") != null) == opened, "capítulo %d: Inventar aparece só quando abre" % chapter)
		panel().call("_go_tab", true)
		await wait(0.4)
		check(bool(panel().get("invent_mode")) == opened, "capítulo %d: e só troca quando existe" % chapter)
		if opened:
			check(int(panel().call("space")) >= 3, "cabem 3 ou mais na panela (%s)" % panel().call("space"))
			panel().call("_go_tab", false)
			await wait(0.4)
	check(_card("k_papinha_cenoura+milho") != null and int(_card("k_papinha_cenoura+milho").get("data").stars) == 1, "o prato inventado entra na lista com 1 estrela")
	check(_card("carrot_snack") != null and int(_card("carrot_snack").get("data").stars) == 1, "a receita feita tem 1 estrela")
	check(_card("puppy_mash") != null and int(_card("puppy_mash").get("data").stars) == 0, "a receita nunca feita não tem estrela")
	panel().call("_on_chip", "petisco")
	await wait(0.5)
	check(_card("carrot_snack") != null and _card("puppy_mash") == null, "o tipo filtra a lista")


## Receita trancada não ocupa a caixa; a que veio de um "Ir" aparece e diz o motivo; a ordem não dança.
func _list() -> void:
	_day(11)
	var recipes: Dictionary = root.get_node("Database").get("recipes")
	var had: Variant = recipes["mashed_potato"].get("requirements")
	var locked := "mashed_potato"
	recipes[locked]["requirements"] = {"stats": {"zz_never": 99}}
	_add({"carrot": 6, "potato": 6})
	await _open()
	var ids := (panel().call("_dishes") as Array).map(func(entry: Dictionary) -> String: return str(entry.id))
	check(not locked in ids, "trancada sem pedido fica fora da caixa")
	await _open(locked)
	check(str(panel().get("selected")) == locked and _button_text() != "Cozinhar", "vinda do Ir ela aparece e não deixa cozinhar (%s)" % _button_text())
	if had == null: recipes[locked].erase("requirements")
	else: recipes[locked]["requirements"] = had
	await _open("carrot_snack")
	var before := (panel().call("_dishes") as Array).map(func(entry: Dictionary) -> String: return str(entry.id))
	state.call("cook_many", "carrot_snack", 1)
	state.get("inventory").call("from_dict", {})
	panel().call("flush")
	await wait(0.3)
	check((panel().call("_dishes") as Array).map(func(entry: Dictionary) -> String: return str(entry.id)) == before, "a ordem não muda depois de cozinhar")
	check(find("Ingredient_carrot") != null and not bool(find("Ingredient_carrot").get_meta("ok")), "sem cenoura o cartão marca o que falta")
	check(_button_text().begins_with("Ir "), "e o botão leva até ela (%s)" % _button_text())


## Prato novo pela panela: entra na fila, gasta, fica conhecido e sai pronto. Prato igual a uma receita vira a receita.
func _new_dish() -> void:
	_day(11)
	_add({"carrot": 3, "corn": 1, "potato": 1})
	await _open("invent")
	panel().call("_on_chip", "papinha")
	await _put(["cenoura", "milho"])
	await tap(find("InvQueueButton"))
	await wait(0.4)
	check(root.find_child("CookTogether", true, false) == null, "Cozinhar não abre o minigame")
	check(_queue_size() == 1 and str(state.call("station", "stove").queue[0].recipe) == "dish_batch", "o prato novo entra na fila")
	check(_count("carrot") == 2 and _count("corn") == 0, "gasta só o que foi para a panela")
	check(bool(state.call("dish_known", "papinha", ["cenoura", "milho"])), "o prato fica conhecido")
	await wait(4.6)
	state.call("station", "stove").queue[0]["ready_at"] = float(state.call("now")) - 1.0
	panel().call("flush")
	await wait(0.2)
	await tap(find("Slot_0"))
	await wait(0.3)
	check(_count("dish_papinha_cenoura+milho_1") == 1 and _queue_size() == 0, "tocar no pronto guarda o prato")
	panel().call("_go_tab", true)
	await _put(["cenoura", "batata"])
	panel().call("_on_chip", "papinha")
	await tap(find("InvQueueButton"))
	await wait(0.4)
	check(_queue_size() == 1 and str(state.call("station", "stove").queue[0].recipe) == "puppy_mash", "cenoura com batata é a papinha da vovó")
	check(int(state.call("recipe_stars", "puppy_mash")) == 1, "e ela ganha 1 estrela")
	await wait(4.6)


## Escolheu o tipo: ele fica, a caixa só mostra o que serve, o que não serve volta; tocar de novo solta.
func _fixed_type() -> void:
	_day(11)
	_add({"carrot": 3, "corn": 2, "potato": 2, "egg": 2, "apple": 2, "oat": 2, "fish_tilapia": 1})
	await _open("invent")
	var all := (panel().call("_shown") as Array).size()
	panel().call("_on_chip", "mingau")
	await wait(0.4)
	var shown: Array = panel().call("_shown")
	check(shown.size() < all and "maca" in shown and not "cenoura" in shown and not "ovo" in shown, "mingau só mostra o que vai no mingau %s" % [shown])
	await shot("tipo_mingau")
	await _put(["maca", "maca"])
	check(str(panel().get("type_id")) == "mingau", "o tipo escolhido não muda")
	await _put(["cenoura"])
	check(not "cenoura" in (panel().get("picks") as Array) and str(panel().get("type_id")) == "mingau", "o que não serve não entra")
	for i in 6:
		panel().call("idea")
		await wait(0.5)
		if str(panel().get("type_id")) != "mingau": break
	check(str(panel().get("type_id")) == "mingau", "a ideia do Tiro respeita o tipo")
	await wait(1.0)
	panel().call("_on_chip", "sopinha")
	await wait(0.5)
	check(str(panel().get("type_id")) == "sopinha" and not "maca" in (panel().get("picks") as Array), "trocar de tipo devolve o que não serve %s" % [panel().get("picks")])
	await shot("tipo_sopinha")
	panel().call("_on_chip", "sopinha")
	await wait(0.5)
	check(str(panel().get("chosen_type")) == "" and (panel().call("_shown") as Array).size() == all, "tocar de novo solta o tipo")


## Cada prato diz se o Tiro já comeu e se gostou, no cartão e na receita.
func _tasted() -> void:
	_day(11)
	_add({"carrot": 6, "potato": 6, "corn": 3})
	var dishes := ["carrot_snack", "puppy_mash", "mashed_potato"]
	var tastes: Dictionary = state.get("growth").get("tastes")
	tastes.clear()
	(state.get("week").get("recipe_book") as Dictionary).erase("tasted")
	for id: String in dishes: state.get("progress").stats.erase("feed:" + id)
	check(str(state.call("dish_taste", "puppy_mash")) == "", "nunca comeu")
	tastes["carrot_snack"] = "loved"
	tastes["puppy_mash"] = "grimace"
	await _open("carrot_snack")
	check(str(_card("carrot_snack").get_meta("taste")) == "favorite" and str(_card("puppy_mash").get_meta("taste")) == "grimace", "o cartão mostra o rostinho")
	check(_mood() == "Comeu e ama!", "a receita diz que ele ama (%s)" % _mood())
	await shot("gosto_ama")
	await _open("puppy_mash")
	check(_mood() == "Comeu e não gostou", "a receita diz que não gostou (%s)" % _mood())
	await shot("gosto_nao")
	tastes.erase("puppy_mash")
	await _open("puppy_mash")
	check(_mood() == "Ainda não comeu", "a receita diz que falta comer (%s)" % _mood())


func _mood() -> String:
	return str((find("DishTaste").get_child(-1) as Label).text)


## Fila cheia: nada se gasta e a panela continua como estava. Espaço trancado abre a compra.
func _full_queue() -> void:
	_day(11)
	_add({"carrot": 30, "corn": 2})
	for i in int(state.call("station_slots", "stove")):
		state.call("cook", "carrot_snack")
	await _open("invent")
	panel().call("_on_chip", "papinha")
	await _put(["cenoura", "milho"])
	var carrots := _count("carrot")
	var size := _queue_size()
	panel().call("cook")
	await wait(0.5)
	check(_count("carrot") == carrots and _queue_size() == size and (panel().get("picks") as Array).size() == 2, "fila cheia não gasta nem esvazia a panela")
	_day(11)
	for id: String in ["stove_queue_3", "stove_queue_2"]:
		state.get("progress").owned.erase(id)
	_add({"plank": 3})  # o que o espaço custa, além das moedas
	await _open()
	var shut := ""
	for node_name: String in _names("Slot_*"):
		if str(find(node_name).get_meta("state")) == "locked":
			shut = node_name
			break
	check(shut != "", "sobra um espaço trancado na fila %s" % [_names("Slot_*")])
	if shut != "":
		await tap(find(shut))
		await wait(0.7)
		var balloon := main.find_child("BuyBalloon", true, false) as Control
		check(balloon != null and balloon.get("mode") == "ui", "tocar nele abre a compra ali mesmo")
		check(panel() != null, "e a cozinha continua aberta")
		await shot("o_comprar_lugar")
		if balloon != null:
			var had := int(state.call("station_slots", "stove"))
			balloon.call("_buy")
			await wait(2.6)
			check(int(state.call("station_slots", "stove")) == had + 1, "comprou: a fila ganha um lugar")
			check(panel() != null and str(find(shut).get_meta("state")) == "free", "e ele aparece livre na hora (%s)" % (find(shut).get_meta("state") if panel() != null else "?"))
		await shot("p_lugar_novo")
	root.get_node("Events").emit_signal("sheet_requested", "Teste", Label.new())
	await wait(0.4)
	check(panel() == null, "abrir uma folha fecha a cozinha")
	root.get_node("Events").emit_signal("sheet_close_requested")
	await wait(0.4)


## HUD, avisos, Cozinhar junto por cima e fechar.
func _shell() -> void:
	_day(11)
	_add({"carrot": 6, "potato": 6})
	main.call("show_screen", &"map")
	await wait(0.5)
	house = main.find_child("World_house", true, false) as Control
	await _open("puppy_mash")
	var bar := main.find_child("WorldBar", true, false) as CanvasItem
	check(bool(main.call("hud_hidden")) and not bar.is_visible_in_tree(), "o HUD e a pílula do mundo somem")
	check(not bool(main.call("minigame_running")), "a cozinha não é minijogo: os avisos aparecem")
	(main.get("_notice").get("_queue") as Array).clear()  # uma conquista dourada do preparo sairia antes
	main.get("_notice").call("finish_current")
	await wait(0.4)
	root.get_node("Events").emit_signal("toast_requested", "Aviso de teste")
	await wait(0.4)
	var toast := main.get("_notice").call("node_on_screen") as Control
	check(toast != null and toast.is_visible_in_tree() and toast.get_global_rect().position.y < 100.0, "o aviso aparece com a cozinha aberta")
	await tap(find("TogetherButton"))
	await wait(0.6)
	var game: Control = load("res://scripts/ui/cook_together.gd").call("current")
	check(game != null, "Junto abre o Cozinhar junto")
	if game != null:
		game.call("cancel")
	await wait(0.5)
	check(panel() != null and _count("carrot") == 6 and _queue_size() == 0, "sair dele volta para a cozinha sem gastar")
	await tap(find("CloseButton"))
	await wait(0.6)
	check(panel() == null and not bool(main.call("hud_hidden")) and bar.is_visible_in_tree(), "Sair devolve o HUD e a pílula")
