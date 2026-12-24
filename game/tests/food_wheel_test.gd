extends SceneTree
## A roda de comidas da home: a lista (`Pantry`) e a roda (`FoodWheel`) com toque de verdade, sem a casca do jogo.
##   godot --headless --path game -s res://tests/food_wheel_test.gd
var _failures: int = 0
var state: Node
var database: Node
var pantry: GDScript = null
var wheel: Control
var given: Array = []
var events: Array[String] = []
var bowled: Array = []


func _initialize() -> void:
	_run.call_deferred()
	create_timer(120).timeout.connect(func() -> void:
		push_error("tempo esgotado")
		quit(1))


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _stock(items: Dictionary) -> void:
	var inventory: RefCounted = state.get("inventory")
	for id: String in database.get("items"):
		var have := int(inventory.call("count", id))
		if have > 0:
			inventory.call("remove", id, have)
	for id: String in items:
		inventory.call("add", id, int(items[id]))


func _list() -> Array:
	return pantry.call("entries")


func _dish(type: String, ingredients: Array, stars: int) -> String:
	return str((load("res://scripts/state/dish_rules.gd") as GDScript).call("make_id", type, ingredients, stars))


func _event(at: Vector2, pressed: Variant) -> void:
	var event: InputEventMouse
	if pressed == null:
		event = InputEventMouseMotion.new()
		(event as InputEventMouseMotion).button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		event = InputEventMouseButton.new()
		(event as InputEventMouseButton).button_index = MOUSE_BUTTON_LEFT
		(event as InputEventMouseButton).pressed = pressed
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func _tap(at: Vector2) -> void:
	_event(at, true)
	await process_frame
	_event(at, false)
	await process_frame


func _drag(from: Vector2, to: Vector2, steps: int = 6) -> void:
	_event(from, true)
	for i in steps:
		await _wait(0.016)
		_event(from.lerp(to, float(i + 1) / steps), null)
	await process_frame
	_event(to, false)
	await process_frame


func _card(item: String) -> Control:
	return wheel.find_child("Care_" + item, true, false) as Control


## Centro do desenho do prato da frente na tela (o ponto de toque).
func _front_point() -> Vector2:
	var card := _card(str(wheel.call("front_item")))
	return card.get_global_transform() * Vector2(56, 67)


func _settle() -> void:
	await _wait(1.3)


func _show(list: Array, best: int) -> void:
	if bool(wheel.get("is_open")):
		wheel.call("close")
		await _wait(0.6)
	wheel.call("setup", list, best)
	wheel.call("open")
	await _wait(0.9)


func _run() -> void:
	root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	database = root.get_node("Database")
	pantry = load("res://scripts/ui/pantry.gd")
	state.call("reset")
	await process_frame
	_pantry_checks()

	wheel = (load("res://scripts/ui/food_wheel.gd") as GDScript).new()
	root.add_child(wheel)
	wheel.connect("given", func(item: String, from: Vector2) -> void: given.append([item, from]))
	wheel.connect("closed", func() -> void: events.append("closed"))
	wheel.connect("bowled", func(item: String, from: Vector2) -> void: bowled.append([item, from]))
	await process_frame
	_check(wheel.size == Vector2(360, 780), "roda não ocupa a tela: %s" % wheel.size)

	await _one()
	await _five()
	await _many()
	await _bowl()
	await _reduced()

	_stock({})
	await _show(_list(), 0)
	_check(wheel.call("front_item") == "", "vazio não tem prato da frente")
	var go := wheel.find_child("FoodEmptyGo", true, false) as Button
	_check(go.is_visible_in_tree() and go.size.y >= 44.0, "vazio sem o botão Ir cozinhar")
	var worlds: Array = []
	root.get_node("Events").connect("world_requested", func(world: String, what: String) -> void: worlds.append([world, what]))
	await _tap(go.get_global_rect().get_center())
	_check(worlds == [["house", "place:stove"]] and not wheel.get("is_open"), "Ir cozinhar: %s" % str(worlds))

	print("food_wheel_test: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	quit(1 if _failures > 0 else 0)


func _pantry_checks() -> void:
	_stock({})
	_check(_list().is_empty(), "estoque vazio devia dar lista vazia")
	_check(int(pantry.call("best", _list())) == 0, "melhor prato do vazio é 0")
	var mash: Dictionary = state.call("dish_of_item", "puppy_mash")
	var one := _dish("papinha", mash.ingredients, 1)
	var two := _dish("papinha", mash.ingredients, 2)
	_stock({"dog_food": 2, "carrot_snack": 1, two: 1, one: 2, "puppy_mash": 1, "vegetable_soup": 1, "strawberry_pop": 1, "cheese_bites": 1, "oat_biscuit": 1})
	var list := _list()
	var types: Array = []
	var by_item := {}
	for entry: Dictionary in list:
		types.append(entry.type)
		by_item[entry.item] = entry
	_check(types == ["papinha", "sopinha", "petisco", "petisco", "biscoito", "outros", "outros"], "ordem dos tipos: %s" % str(types))
	var first: Dictionary = list[0]
	_check(int(first.count) == 4 and (first.items as Array).size() == 3 and first.item == "puppy_mash", "estrelas e receita não juntaram: %s" % str(first))
	_check(str(first.name) != "" and first.icon != null, "nome ou desenho faltando")
	_check(str(by_item["cheese_bites"].type) == "petisco", "petisco de queijo sem tipo")
	_check(str(by_item["dog_food"].mark) == "new", "nunca provada devia ser Nova")
	var fav := str(state.call("favorite_food"))
	state.get("growth").tastes["dog_food"] = "liked"
	state.get("growth").tastes[fav] = "loved"
	_stock({"dog_food": 1, fav: 1})
	list = _list()
	for entry: Dictionary in list:
		if entry.item == fav: _check(entry.mark == "fav", "favorita sem coração")
		else: _check(entry.mark in ["", "meal"], "já provada não é Nova: %s" % entry.mark)
	_check(str(list[int(pantry.call("best", list))].item) == fav, "melhor prato devia ser a favorita")
	# O que o crescimento pede pelo nome passa na frente da favorita.
	var wanted := ""
	for phase: Dictionary in database.get("growth").phases:
		var at: int = database.get("growth").phases.find(phase)
		for req: Dictionary in phase.get("requirements", []):
			if wanted == "" and str(req.type) == "feed" and str(req.item) not in ["any", "favorite"]:
				wanted = str(req.item)
				state.get("growth").set("phase", str(database.get("growth").phases[at - 1].id))
	_stock({"dog_food": 1, fav: 1, wanted: 1})
	list = _list()
	_check(str(list[int(pantry.call("best", list))].item) == wanted, "melhor prato devia ser o pedido (%s)" % wanted)
	state.call("reset")
	state.call("finish_food_lesson")
	state.get("growth").taste_seed = 0  # a favorita é a papinha de abóbora, não a da vovó
	_stock({"puppy_mash": 1, "dog_food": 1})
	state.get("growth").tastes["puppy_mash"] = "liked"
	list = _list()
	_check(str(list[0].mark) == "meal", "refeição que conta sem sol/lua: %s" % str(list[0].mark))


func _one() -> void:
	# A primeira comida da vida dele: sem botão, para aprender a levar até a boca.
	state.get("progress").stats.erase("feed")
	_stock({"puppy_mash": 1})
	await _show(_list(), 0)
	var give := wheel.find_child("FoodGive", true, false) as Control
	_check(not give.is_visible_in_tree(), "primeira comida não tem botão Dar")
	_check((wheel.find_child("FoodPlate", true, false) as Control).size.x == 220.0, "placa da primeira comida")
	given.clear()
	await _drag(_front_point(), Vector2(180, 360))
	_check(given.size() == 1 and given[0][0] == "puppy_mash" and not wheel.get("is_open"), "arrastar até a boca: %s" % str(given))
	# Depois disso, um prato só também tem o Dar, e tocar no prato entrega.
	state.get("progress").stats["feed"] = 1
	await _show(_list(), 0)
	_check(give.is_visible_in_tree() and (wheel.find_child("FoodPlate", true, false) as Control).size.x == 316.0, "um prato só devia ter o Dar")
	given.clear()
	await _tap(_front_point())
	_check(given.size() == 1 and not wheel.get("is_open"), "tocar no prato único entrega: %s" % str(given))


func _five() -> void:
	_stock({"puppy_mash": 2, "vegetable_soup": 1, "carrot_snack": 1, "apple_biscuit": 1, "dog_food": 1})
	await _show(_list(), 0)
	_check(wheel.find_child("Type_papinha", true, false) == null, "até 5 pratos não há tipos")
	_check((wheel.call("all_cards") as Array).size() == 5, "5 pratos")
	given.clear()
	var front := str(wheel.call("front_item"))
	# Soltar fora devolve o prato.
	await _drag(_front_point(), Vector2(20, 200))
	await _wait(0.3)
	_check(given.is_empty() and wheel.get("is_open") and wheel.call("front_item") == front, "soltar fora não dá nada")
	# Giro com embalo para exatamente num prato.
	var cy: float = wheel.get("_cy")
	var before: float = wheel.get("_pos")
	await _drag(Vector2(290, cy + 20), Vector2(90, cy + 20), 5)
	await _settle()
	_check(is_equal_approx(float(wheel.get("_pos")), roundf(float(wheel.get("_pos")))), "giro não parou num prato: %f" % wheel.get("_pos"))
	_check(absf(float(wheel.get("_pos")) - before) >= 1.0, "o giro não saiu do lugar")
	# O nó Care_<comida> acompanha o prato.
	var card := _card(str(wheel.call("front_item")))
	_check(absf((card.get_global_transform() * Vector2(56, 97)).x - 180.0) < 1.0, "Care_ fora do centro")
	_check(card.get_global_rect().size.x >= 44.0, "prato pequeno demais")
	var give := wheel.find_child("FoodGive", true, false) as Control
	front = str(wheel.call("front_item"))
	await _tap(give.get_global_rect().get_center())
	_check(given.size() == 1 and given[0][0] == front and not wheel.get("is_open"), "Dar: %s" % str(given))


func _many() -> void:
	var items := {}
	var dish_data: Dictionary = database.get("dishes")
	for named: Dictionary in dish_data.named:
		if items.size() >= 14: break
		items[_dish(str(named.type), named.ingredients, 1)] = 2
	items.merge({"dog_food": 3, "strawberry_pop": 1, "frozen_carrot": 1, "growth_kibble": 1})
	_stock(items)
	var list := _list()
	_check(list.size() == 18, "esperava 18 pratos: %d" % list.size())
	await _show(list, 0)
	for type: String in ["papinha", "outros"]:
		var chip := wheel.find_child("Type_" + type, true, false) as Control
		_check(chip != null and chip.get_global_rect().size.y >= 44.0, "tipo %s" % type)
		if chip == null: continue
		await _tap(chip.get_global_rect().position + Vector2(28, 30))
		await _settle()
		_check(str(list[int(wheel.get("_front"))].type) == type, "tipo %s não girou até ele" % type)
	var soups := wheel.find_child("Type_sopinha", true, false) as Control
	if soups:
		await _tap(soups.get_global_rect().position + Vector2(28, 30))
		await _settle()
		var first_soup := str(wheel.call("front_item"))
		await _tap(soups.get_global_rect().position + Vector2(28, 30))
		await _settle()
		_check(wheel.call("front_item") != first_soup, "tocar de novo no tipo vai ao próximo")
	wheel.call("reveal", "frozen_carrot")
	await _settle()
	_check(wheel.call("front_item") == "frozen_carrot", "reveal")
	# Atualizar com ela aberta: a quantidade muda sem sair do prato; acabou, os outros se ajeitam.
	items["frozen_carrot"] = 4
	_stock(items)
	wheel.call("setup", _list(), 0)
	await _wait(0.1)
	_check(wheel.call("front_item") == "frozen_carrot" and (wheel.find_child("FoodCount", true, false) as Label).text == "×4", "atualizar quantidade")
	items.erase("frozen_carrot")
	_stock(items)
	wheel.call("setup", _list(), 0)
	await _settle()
	_check(wheel.get("is_open") and _card("frozen_carrot") == null and wheel.call("front_item") != "", "prato acabado")
	_check(is_equal_approx(float(wheel.get("_pos")), roundf(float(wheel.get("_pos")))), "não assentou depois de atualizar")
	events.clear()
	var close := wheel.find_child("FoodClose", true, false) as Control
	await _tap(close.get_global_rect().get_center())
	_check(not wheel.get("is_open") and events == ["closed"], "X")
	await _show(_list(), 0)
	await _tap(Vector2(180, 120))
	_check(not wheel.get("is_open"), "tocar fora fecha")


## Comedouro: tocar nele ou soltar o prato ali avisa, sem fechar a roda (e vale antes de "tocar fora fecha").
func _bowl() -> void:
	_stock({"puppy_mash": 2, "vegetable_soup": 1, "carrot_snack": 1})
	await _show(_list(), 0)
	wheel.set("bowl", Rect2(12, 420, 70, 50))
	bowled.clear()
	given.clear()
	var front := str(wheel.call("front_item"))
	await _tap(Vector2(40, 440))
	_check(bowled.size() == 1 and bowled[0][0] == front and wheel.get("is_open") and given.is_empty(), "tocar no comedouro: %s" % str(bowled))
	await _drag(_front_point(), Vector2(40, 445))
	_check(bowled.size() == 2 and given.is_empty() and wheel.get("is_open"), "arrastar até o comedouro: %s" % str(bowled))
	wheel.set("bowl", Rect2())
	await _tap(Vector2(40, 200))
	_check(bowled.size() == 2 and not wheel.get("is_open"), "sem comedouro, tocar fora fecha")


func _reduced() -> void:
	var motion: GDScript = load("res://scripts/ui/motion.gd")
	motion.set("reduced", true)
	_stock({"puppy_mash": 1, "vegetable_soup": 1, "carrot_snack": 1})
	var list := _list()
	wheel.call("setup", list, 2)
	wheel.call("open")
	await process_frame
	_check(wheel.call("front_item") == str(list[2].item), "Menos animação: abre direto no prato")
	_check((wheel.find_child("WheelBody", true, false) as Control).position.y == 0.0, "Menos animação: sem subida")
	wheel.call("spin_to", 0)
	_check(wheel.call("front_item") == str(list[0].item), "Menos animação: sem voltas")
	wheel.call("close")
	motion.set("reduced", false)
