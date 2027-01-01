extends SceneTree
## Etapa 07 do plano "Praça e mata": curral, leite como ingrediente do motor de pratos (no máximo 1 por prato), os cinco
## pratos com leite, favoritos com prato (Mel e Bolota), pedidos da carroça com leite e o capítulo 16 de ponta a ponta.
## --headless --path game -s res://tests/praca_milk_test.gd

const T0 := 1791957600.0  # 08:00 UTC

var state: Node
var db: Node
var rules: GDScript
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Praça e mata (E07): " + message)


func _progress() -> RefCounted:
	return state.get("progress")


func _stat(key: String) -> int:
	return int(_progress().call("stat", key))


func _inv() -> RefCounted:
	return state.get("inventory")


func _advance(seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)


## Começo do capítulo 16: tudo até o 15 recebido, Praça e Natureza abertas, moedas à vontade.
func _chapter_sixteen() -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", true)
	state.call("reset")
	for chapter in range(1, 16):
		for id: String in _progress().main_quests(chapter):
			_progress().claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk", "nina_pipoca", "nina_trick", "nina_routes"]:
		_progress().claimed_quests[id] = true
	state.get("growth").phase = "teething"
	state.call("dev_add_coins", 5000)
	_progress().owned["stove"] = true
	_progress().owned["chicken_coop"] = true
	_progress().owned["farm"] = true
	state.call("dev_content_day", 16)
	state.call("_changed")


func _make_dish(type: String, picks: Array) -> String:
	var error := str(state.call("cook_dish", type, picks))
	if error != "":
		return error
	state.call("dev_finish_timers")
	state.call("collect", "stove")
	return ""


func _dish_item(prefix: String) -> String:
	for item_id: String in _inv().get("counts"):
		if item_id.begins_with(prefix) and int(_inv().call("count", item_id)) > 0:
			return item_id
	return ""


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	rules = load("res://scripts/state/dish_rules.gd")
	state.set_script(load("res://tests/friend_clock.gd"))
	_chapter_sixteen()
	_data()
	_engine()
	_named()
	_book()
	_friends()
	_cart()
	_chapter()
	print("PRACA MILK TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _data() -> void:
	var dishes: Dictionary = db.get("dishes")
	check(dishes.categories.has("laticinio"), "categoria Laticínio")
	var milk: Dictionary = dishes.ingredients.get("leite", {})
	check(not milk.is_empty() and int(milk.opens) == 16 and int(milk.max_per_dish) == 1 and milk.items == ["milk"], "ingrediente leite abre no 16, máx. 1 por prato")
	check(FileAccess.file_exists("res://assets/sprites/ui/icons/item_milk.png"), "ícone do leite")
	check((db.call("dish_problems") as Array).is_empty(), "dishes.json coerente: %s" % [db.call("dish_problems")])
	check((db.call("cooking_problems") as Array).is_empty(), "cooking.json coerente: %s" % [db.call("cooking_problems")])
	check((db.call("invent_problems") as Array).is_empty(), "invent.json coerente: %s" % [db.call("invent_problems")])
	var cart: Dictionary = db.get("progression").cart_catalog
	for id in ["cart_milk_porridge", "cart_milk_treats", "cart_special_stew"]:
		check(cart.has(id), "pedido " + id)
	check(db.get("friends").friends.mel.wishes[0].likes == "dish:biscoito:aveia+leite", "Mel gosta do biscoitinho de leite")
	check(db.get("friends").friends.bolota.wishes[0].likes == "dish:petisco:banana+leite", "Bolota gosta do picolé")


## 1. Motor: leite no máximo 1 por prato, só em papinha, mingau, petisco e biscoito.
func _engine() -> void:
	check(str(rules.call("ingredient_of_item", "milk")) == "leite", "o item leite é o ingrediente leite")
	check(not ("leite" in rules.call("available", 15)) and ("leite" in rules.call("available", 16)), "leite abre no capítulo 16")
	var plan: Dictionary = state.call("dish_plan", "papinha", ["potato", "milk", "pumpkin"], 1)
	check(str(plan.error) == "" and str(plan.name) == "Papinha cremosa", "papinha batata + leite + abóbora: %s / %s" % [plan.error, plan.name])
	var two: Dictionary = rules.call("evaluate", "papinha", ["batata", "leite", "leite"])
	check(str(two.state) == "blocked" and str(two.reason) == "Só um leite por prato", "dois leites bloqueiam: " + str(two))
	var preview: Dictionary = state.call("dish_preview", "papinha", ["potato", "milk", "milk"])
	check(str(preview.state) == "blocked" and str(preview.reason) == "Só um leite por prato", "a prévia mostra o bloqueio: " + str(preview))
	_inv().call("add", "milk", 4)
	_inv().call("add", "potato", 4)
	check(str(state.call("cook_dish_error", "papinha", ["potato", "milk", "milk"])) == "Só um leite por prato", "não cozinha com dois leites")
	check(str(rules.call("evaluate", "sopinha", ["cenoura", "batata", "leite"]).state) == "gororoba", "sopinha não aceita leite")
	check(str(rules.call("evaluate", "mingau", ["aveia", "banana", "leite"]).state) == "dish", "mingau aceita leite")
	check(str(rules.call("evaluate", "petisco", ["banana", "leite"]).state) == "dish", "petisco aceita leite")
	check(str(rules.call("evaluate", "biscoito", ["aveia", "leite"]).state) == "dish", "biscoito aceita leite")
	for entry: Dictionary in rules.call("combinations", 16):
		var count := 0
		for ingredient_id: String in entry.ingredients:
			count += 1 if ingredient_id == "leite" else 0
		check(count <= 1, "nenhuma combinação lista dois leites: " + str(entry))
	var duples: Array = rules.call("duples_of", ["banana", "leite"])
	check(duples.size() == 1 and str(duples[0].id) == "cremoso_banana", "dupla Cremoso de banana")
	check((rules.call("duples_of", ["aveia", "leite"]) as Array).size() == 1, "dupla Café da roça")
	check(str(rules.call("taste", ["leite"])) == "cremoso", "leite é cremoso")
	check("Conta como prato com leite" in rules.call("key_notes", "papinha", ["batata", "leite"]), "nota de ingrediente-chave do leite")


## 2. Pratos com nome de leite, contadores de cozinhar e comer.
func _named() -> void:
	for id in ["mingau_aveia_leite", "papinha_cremosa", "arroz_doce", "biscoito_leite", "picole_banana_leite"]:
		var found := false
		for entry: Dictionary in db.get("dishes").named:
			found = found or str(entry.id) == id
		check(found, "prato com nome " + id)
	var cases := {
		"mingau_aveia_leite": ["mingau", ["oat", "banana", "milk"], "Mingau de aveia com leite"],
		"arroz_doce": ["mingau", ["rice", "apple", "milk"], "Arroz-doce do Tiro"],
		"biscoito_leite": ["biscoito", ["oat", "milk"], "Biscoitinho de leite"],
		"picole_banana_leite": ["petisco", ["banana", "milk"], "Picolé de banana com leite"],
	}
	for id: String in cases:
		var plan: Dictionary = state.call("dish_plan", cases[id][0], cases[id][1], 1)
		check(str(plan.error) == "" and str(plan.name) == cases[id][2], "%s: %s / %s" % [id, plan.error, plan.name])
	_inv().call("add", "oat", 4)
	_inv().call("add", "banana", 4)
	_inv().call("add", "milk", 4)
	check(_make_dish("mingau", ["oat", "banana", "milk"]) == "", "cozinha o mingau de aveia com leite")
	check(_stat("cook_named:mingau_aveia_leite") == 1 and _stat("cook_with:leite") == 1, "conta cook_named e cook_with")
	var porridge := _dish_item("dish_mingau")
	check(porridge != "", "o mingau chegou à mochila")
	check(state.call("feed", porridge), "o Tiro come o mingau")
	check(_stat("feed_named:mingau_aveia_leite") == 1 and _stat("feed_with:leite") == 1, "conta feed_named e feed_with")


## 3. O Livro de receitas ganha a página "Do curral".
func _book() -> void:
	var pages: Array = state.call("recipe_book_pages")
	var found := {}
	for page: Dictionary in pages:
		found[str(page.id)] = page
	check(found.has("curral") and int(found.curral.total) == 3 and str(found.curral.name) == "Do curral", "página Do curral com 3 pratos: " + str(pages.size()))
	check(int(found.get("curral", {}).get("done", 0)) >= 1, "o mingau com leite já conta como feito")
	state.call("dev_content_day", 15)
	var still := false
	for page: Dictionary in state.call("recipe_book_pages"):
		still = still or str(page.id) == "curral"
	check(not still, "a página só abre no capítulo 16")
	state.call("dev_content_day", 16)
	check(int(state.call("recipe_undiscovered_count", "leite")) > 0, "o livro conta combinações com leite por descobrir")


## 4. Favoritos com prato: Mel e Bolota.
func _friends() -> void:
	_progress().stats["courage"] = 60
	for level in [1, 2, 3]:
		_progress().stats["courage_level:%d" % level] = 1
	_progress().claimed_quests["farm_milk_porridge"] = true
	check(state.call("friend_unlocked", "bolota"), "Bolota liberado")
	state.get("friend_state").visitor = "bolota"
	state.get("friend_state").visitor_window = state.call("friend_window")
	check("bolota" in state.call("friends_present"), "Bolota na Praça")
	check(str(state.call("give_friend_error", "bolota")) == "Falta Picolé de banana com leite", "sem picolé: " + str(state.call("give_friend_error", "bolota")))
	_inv().call("add", "dish_petisco_banana+leite_1", 1)
	_inv().call("add", "dish_petisco_banana+leite_2", 1)
	check(str(state.call("friend_like_item", "bolota")) == "dish_petisco_banana+leite_2", "escolhe o picolé de mais estrelas: " + str(state.call("friend_like_item", "bolota")))
	check(int(state.call("friend_like_count", "bolota")) == 2, "conta os dois picolés")
	check(str(state.call("give_friend", "bolota")) == "", "dá o picolé ao Bolota: " + str(state.call("give_friend_error", "bolota")))
	check(int(_inv().call("count", "dish_petisco_banana+leite_2")) == 0 and int(_inv().call("count", "dish_petisco_banana+leite_1")) == 1, "gastou o de 2 estrelas")
	check(_stat("friend_gift:bolota") == 1 and int(state.call("friend_hearts", "bolota")) >= 1, "coração do Bolota")
	# Mel: biscoitinho de leite (outro prato não serve).
	state.get("friend_state").visitor = "mel"
	state.get("friend_state").visitor_window = state.call("friend_window")
	check("mel" in state.call("friends_present"), "Mel na Praça")
	_inv().call("add", "dish_biscoito_aveia+banana_1", 1)
	check(str(state.call("give_friend_error", "mel")) == "Falta Biscoitinho de leite", "outro biscoito não serve: " + str(state.call("give_friend_error", "mel")))
	_inv().call("add", "dish_biscoito_aveia+leite_1", 1)
	check(str(state.call("friend_like_name", "mel")) == "Biscoitinho de leite", "nome da vontade da Mel (a 1ª)")
	check(str(state.call("give_friend", "mel")) == "", "Mel aceita o biscoitinho de leite: " + str(state.call("give_friend_error", "mel")))
	check(_stat("friend_gift:mel") == 1, "conta friend_gift:mel")
	# Carinha da lista de petiscos: ícone e nome vêm do prato.
	check(str(state.call("friend_like_name", "pipoca")) != "", "nome do favorito de item comum")
	check(str(state.call("friend_like_item", "pipoca")) == "carrot_snack", "favorito comum continua sendo o item")


## 5. Pedidos da carroça com leite.
func _cart() -> void:
	_progress().claimed_quests["farm_milk"] = true
	_inv().get("counts").clear()
	for id in ["cart_milk_porridge", "cart_milk_treats"]:
		check(str(state.call("order_error", id)) != "", id + " sem prato não entrega")
	_inv().call("add", "dish_mingau_aveia+banana+leite_2", 1)
	check(bool(state.call("cart_order_view", "cart_milk_porridge").ready), "mingau com leite serve o mingau cremoso")
	_inv().call("add", "dish_mingau_aveia+banana_1", 1)
	var view: Dictionary = state.call("cart_order_view", "cart_milk_treats")
	check(not bool(view.ready), "mingau não serve os petiscos cremosos")
	_inv().call("add", "dish_petisco_banana+leite_1", 2)
	check(bool(state.call("cart_order_view", "cart_milk_treats").ready), "dois petiscos com leite servem")
	for day in 40:
		if "cart_milk_treats" in state.call("cart_order_ids"):
			break
		_advance(86400.0)
	check("cart_milk_treats" in state.call("cart_order_ids"), "o pedido de petiscos entra na carroça de algum dia")
	var coins := int(state.get("coins"))
	check(str(state.call("fulfill_order", "cart_milk_treats")) == "", "entrega os petiscos: " + str(state.call("order_error", "cart_milk_treats")))
	check(int(state.get("coins")) - coins >= 90, "paga pelo menos 90: %d" % (int(state.get("coins")) - coins))
	# Ensopado de peixe (receita fixa) conta como sopinha com peixe grande.
	_inv().call("add", "fish_stew", 2)
	check(bool(state.call("cart_order_view", "cart_special_stew").ready) or int(state.call("cart_order_view", "cart_special_stew").lines[0].have) >= 1, "o ensopado de peixe vale como sopinha de peixe grande")


## 6. Capítulo 16 de ponta a ponta com ações reais.
func _chapter() -> void:
	_chapter_sixteen()
	_progress().claimed_quests["cart_crate"] = true
	state.call("dev_fish_xp", 100)
	state.call("give_rod", "bamboo_rod")
	state.call("give_rod", "reel_rod")
	check(_progress().call("current_main_quest") == "farm_cow_barn", "começa no curral: " + str(_progress().call("current_main_quest")))
	check(str(state.call("upgrade_error", "cow_barn")) != "" , "curral pede as tábuas")
	_inv().call("add", "plank", 6)
	check(str(state.call("buy_upgrade", "cow_barn")) == "", "compra o curral: " + str(state.call("upgrade_error", "cow_barn")))
	check(state.call("animal_count", "cow_barn") == 0, "o curral chega vazio")
	check(_progress().claimed_quests.has("farm_cow_barn"), "recebe o curral: " + str(state.call("quest_error", "farm_cow_barn")))
	check(str(state.call("plant_error", 0, "wheat")) != "", "trigo trava até a primeira vaca")
	check(state.call("animal_price", "cow_white") == 80, "primeira vaca custa 80")
	check(state.call("buy_animal", "cow_white") == "", "compra a primeira vaca")
	check(_progress().claimed_quests.has("farm_first_cow"), "recebe a primeira vaca: " + str(state.call("quest_error", "farm_first_cow")))
	check(str(state.call("plant_error", 0, "wheat")) == "", "trigo liberado: " + str(state.call("plant_error", 0, "wheat")))
	check(str(state.call("plant", 0, "wheat")) == "", "planta o trigo")
	state.call("dev_finish_timers")
	state.call("harvest", 0)
	check(_stat("harvest:wheat") >= 1, "colheu trigo")
	check(str(state.call("cook_many", "milk", 1)) == "", "alimenta a vaca: " + str(state.call("cook_many_error", "milk", 1)))
	state.call("dev_finish_timers")
	state.call("collect", "cow_barn")
	check(_stat("produce:milk") >= 1 and int(_inv().call("count", "milk")) >= 2, "leite recolhido")
	check(_progress().claimed_quests.has("farm_milk"), "recebe o trigo e leite: " + str(state.call("quest_error", "farm_milk")))
	check(_progress().call("current_main_quest") == "farm_run" and state.call("yard_open", "run"), "o leite abriu a Corrida: " + str(_progress().call("current_main_quest")))
	_progress().stats["play_run"] = 1  # a partida real é coberta em yard_unlock_test e play_week_test
	state.call("_changed")
	check(_progress().claimed_quests.has("farm_run"), "a Corrida entregou sozinha")
	_inv().call("add", "oat", 2)
	_inv().call("add", "banana", 2)
	check(_make_dish("mingau", ["oat", "banana", "milk"]) == "", "cozinha o mingau com leite")
	check(state.call("feed", _dish_item("dish_mingau")), "dá o mingau ao Tiro")
	check(_progress().claimed_quests.has("farm_milk_porridge"), "recebe o mingau: " + str(state.call("quest_error", "farm_milk_porridge")))
	# Peixe grande (vara de molinete e massa de milho): passo novo antes do ensopado.
	check(_progress().call("current_main_quest") == "farm_big_fish", "passo do peixe grande: " + str(_progress().call("current_main_quest")))
	_progress().stats["fish_big"] = 1
	state.call("_changed")
	check(_progress().claimed_quests.has("farm_big_fish") and _progress().call("current_main_quest") == "lais_fish_stew", "o peixe grande entregou sozinho")
	# Ensopado de peixe (vara de molinete).
	_inv().call("add", "fish_carp", 2)
	_inv().call("add", "carrot", 2)
	_inv().call("add", "potato", 2)
	check(str(state.call("cook_many", "fish_stew_carp", 1)) == "", "cozinha o ensopado: " + str(state.call("cook_many_error", "fish_stew_carp", 1)))
	state.call("dev_finish_timers")
	state.call("collect", "stove")
	_advance(7200.0)
	check(state.call("feed", "fish_stew"), "dá o ensopado ao Tiro")
	check(_progress().claimed_quests.has("lais_fish_stew"), "recebe o ensopado: " + str(state.call("quest_error", "lais_fish_stew")))
	# Bolota: encontro, picolé e coragem 48.
	check(_progress().call("current_main_quest") == "park_bolota", "passo do Bolota: " + str(_progress().call("current_main_quest")))
	_progress().stats["courage"] = 48
	for level in [1, 2, 3]:
		_progress().stats["courage_level:%d" % level] = 1
	check("bolota" in state.call("friends_present"), "a história põe o Bolota na Praça")
	check(str(state.call("greet_friend", "bolota")) == "" and state.call("friend_met", "bolota"), "conhece o Bolota")
	_inv().call("add", "banana", 2)
	_inv().call("add", "milk", 2)
	check(_make_dish("petisco", ["banana", "milk"]) == "", "faz o picolé de banana com leite")
	check(str(state.call("give_friend", "bolota")) == "", "dá o picolé: " + str(state.call("give_friend_error", "bolota")))
	check(_progress().claimed_quests.has("park_bolota"), "recebe o Bolota: " + str(state.call("quest_error", "park_bolota")))
	check(_progress().call("chapter_index") == 17 and _progress().call("current_main_quest") == "lookout_roll", "capítulo 17 ativo: " + str(_progress().call("current_main_quest")))
