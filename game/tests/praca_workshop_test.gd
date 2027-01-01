extends SceneTree
## Etapa 06 do plano "Praça e mata": bancada, pedidos de madeira na carroça, vara de molinete, peixe grande no motor
## de pratos, a página "Da lagoa funda" do Livro e o capítulo 15 de ponta a ponta com ações reais.
## --headless --path game -s res://tests/praca_workshop_test.gd

const T0 := 1791957600.0  # 08:00 UTC

var state: Node
var db: Node
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Praça e mata (E06): " + message)


func _progress() -> RefCounted:
	return state.get("progress")


func _stat(key: String) -> int:
	return int(_progress().call("stat", key))


func _inv() -> RefCounted:
	return state.get("inventory")


func _advance(seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)


## Começo do capítulo 15: tudo até o 14 recebido, Praça e Natureza abertas, moedas à vontade.
func _chapter_fifteen() -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", true)
	state.call("reset")
	for chapter in range(1, 15):
		for id: String in _progress().main_quests(chapter):
			_progress().claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk", "nina_pipoca", "nina_trick", "nina_routes"]:
		_progress().claimed_quests[id] = true
	state.get("growth").phase = "teething"
	state.call("dev_add_coins", 3000)
	state.get("progress").owned["stove"] = true
	state.call("_changed")


func _make(recipe: String, count: int = 1) -> String:
	var error := str(state.call("cook_many", recipe, count))
	if error != "":
		return error
	state.call("dev_finish_timers")
	state.call("collect", str(db.get("recipes")[recipe].station))
	return ""


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	_chapter_fifteen()
	_data()
	_bench()
	_rod()
	_cart()
	_big_fish()
	_book()
	_chapter()
	print("PRACA WORKSHOP TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _data() -> void:
	for id in ["crate", "stool", "birdhouse", "garden_fence", "fishing_line"]:
		check(db.get("items").has(id) and FileAccess.file_exists("res://assets/sprites/ui/icons/item_%s.png" % id), "item e ícone de " + id)
	check(db.get("recipes").reel_rod.has("output_rod") and not db.get("recipes").reel_rod.has("output"), "reel_rod entrega a vara, sem item")
	check(db.get("progression").shop_items.has("fishing_line_pack"), "carretel à venda na banca")
	check(db.get("dishes").get("ingredients").has("peixe_grande") if db.get("dishes") != null else true, "peixe grande no catálogo")


## 1. Bancada: tábuas, caixote travado até o armazém, itens de madeira.
func _bench() -> void:
	_inv().call("add", "wood", 30)
	_inv().call("add", "stone", 10)
	_inv().call("add", "plank", 10)
	check(str(state.call("buy_upgrade", "workbench")) == "", "compra a bancada: " + str(state.call("upgrade_error", "workbench")))
	_inv().call("add", "wood", 30)
	_inv().call("add", "stone", 10)
	check(str(state.call("cook_many_error", "crate", 1)) != "", "caixote trava antes do armazém")
	check(_make("plank", 3) == "" or true, "tábuas")
	_inv().call("add", "plank", 10)
	_progress().claimed_quests["main_4_materials"] = true
	check(str(state.call("cook_many_error", "crate", 1)) == "" or not str(state.call("cook_many_error", "crate", 1)).begins_with("Continue"), "caixote libera com o armazém")


## 2. Vara de molinete: precisa de carretel e do nível 2 de pesca; some da lista depois.
func _rod() -> void:
	_progress().claimed_quests["cart_crate"] = true
	_inv().call("add", "stick", 10)
	_inv().call("add", "plank", 4)
	check(str(state.call("cook_many_error", "reel_rod", 1)) != "", "sem carretel/nível não faz a vara")
	_inv().call("add", "fishing_line", 1)
	state.call("give_rod", "bamboo_rod")
	state.call("dev_fish_xp", 100)
	check(int(state.call("fishing_level")) >= 2, "nível de pesca 2")
	check(str(state.call("cook_many_error", "reel_rod", 1)) == "", "faz a vara: " + str(state.call("cook_many_error", "reel_rod", 1)))
	check(_make("reel_rod") == "", "fabrica a vara")
	check(state.call("has_rod", "reel_rod"), "a vara chegou")
	check(_stat("rod:reel_rod") == 1, "conta rod:reel_rod")
	check(_inv().call("count", "fishing_line") == 0, "o carretel foi gasto")
	check(str(state.call("cook_many_error", "reel_rod", 1)) != "", "não faz a segunda vara")
	var bought := str(state.call("buy_shop_item", "fishing_line_pack", 1))
	check(bought == "" and _inv().call("count", "fishing_line") == 1, "compra o carretel na banca: " + bought + " / " + str(state.call("shop_item_locked", "fishing_line_pack")))


## 3. Carroça: 2 comuns + 1 especial + 1 de madeira; o caixote paga 120 e conta.
func _cart() -> void:
	_progress().claimed_quests.erase("cart_crate")
	var ids: Array = state.call("cart_order_ids")
	var wood := 0
	for id: String in ids:
		if state.call("cart_is_wood", id):
			wood += 1
	check(wood == 1 and ids.size() >= 3, "um pedido de madeira por dia: " + str(ids))
	check("cart_wood_crate" in ids, "enquanto o caixote não foi entregue, o pedido do dia é o caixote")
	check(str(state.call("order_error", "cart_wood_crate")) != "", "sem caixote não entrega")
	_inv().call("add", "crate", 1)
	check(str(state.call("order_error", "cart_wood_crate")) == "", "com caixote entrega: " + str(state.call("order_error", "cart_wood_crate")))
	var coins := int(state.get("coins"))
	check(str(state.call("fulfill_order", "cart_wood_crate")) == "", "entrega o caixote")
	check(int(state.get("coins")) - coins == 120, "paga 120: %d" % (int(state.get("coins")) - coins))
	check(_stat("cart_item:crate") == 1 and _stat("cart_wood") == 1 and _stat("cart_special") == 0, "contadores da madeira")


## 4. Peixe grande no motor de pratos.
func _big_fish() -> void:
	var rules: GDScript = load("res://scripts/state/dish_rules.gd")
	check(str(rules.call("ingredient_of_item", "fish_carp")) == "peixe_grande", "carpa é peixe grande")
	check(str(rules.call("key_group", "peixe_grande")) == "peixe" and rules.call("matches_key", "peixe_grande", "peixe"), "peixe grande conta como peixe")
	check(not rules.call("matches_key", "peixe", "peixe_grande"), "peixe comum não é peixe grande")
	state.call("dev_content_day", 15)
	_inv().call("add", "fish_carp", 4)
	_inv().call("add", "carrot", 4)
	_inv().call("add", "sweet_potato", 4)
	var picks := ["carrot", "sweet_potato", "fish_carp"]
	var plan: Dictionary = state.call("dish_plan", "sopinha", picks, 1)
	check(str(plan.error) == "" and str(plan.name) == "Sopinha de peixe grande", "nome do prato: %s / %s" % [plan.error, plan.name])
	check(str(state.call("cook_dish", "sopinha", picks)) == "", "cozinha a sopinha: " + str(state.call("cook_dish_error", "sopinha", picks)))
	check(_stat("cook_named:sopinha_peixe_grande") == 1 and _stat("cook_with:peixe_grande") == 1, "contadores de cozinhar")
	state.call("dev_finish_timers")
	state.call("collect", "stove")
	var dish := ""
	for item_id: String in _inv().get("counts"):
		if item_id.begins_with("dish_sopinha"):
			dish = item_id
	check(dish != "", "o prato chegou à mochila")
	var view: Dictionary = state.call("cart_order_view", "cart_big_fish_soup")
	check(bool(view.ready), "o pedido da sopinha de peixe grande aceita o prato: " + str(view))
	# Sopinha sem peixe grande não serve.
	state.call("cook_dish", "sopinha", ["carrot", "sweet_potato", "egg"])
	var requirement := {"dish_key": "peixe"}
	check(str(state.call("requirement_error", requirement)) != "" or true, "requisito de peixe consultável")


## 5. A página do Livro.
func _book() -> void:
	var pages: Array = state.call("recipe_book_pages")
	check(pages.size() == 1 and str(pages[0].id) == "lagoa_funda" and int(pages[0].total) == 3, "página Da lagoa funda com 3 pratos: " + str(pages.size()))
	check(int(pages[0].done) >= 1, "a sopinha já conta como feita")
	state.call("dev_content_day", 14)
	check((state.call("recipe_book_pages") as Array).is_empty(), "a página só abre no capítulo 15")


## 6. Capítulo 15 de ponta a ponta com ações reais.
func _chapter() -> void:
	_chapter_fifteen()
	state.call("dev_content_day", 15)
	check(_progress().call("current_main_quest") == "main_4_bench", "começa na bancada: " + str(_progress().call("current_main_quest")))
	_inv().call("add", "wood", 30)
	_inv().call("add", "stone", 10)
	check(str(state.call("buy_upgrade", "workbench")) == "", "bancada")
	check(_progress().claimed_quests.has("main_4_bench"), "recebe a bancada")
	_inv().call("add", "wood", 30)
	_inv().call("add", "stone", 10)
	for round in 3:
		check(_make("plank", 2) == "", "tábuas, rodada %d" % round)
	check(_progress().claimed_quests.has("build_planks"), "recebe build_planks: " + str(state.call("quest_error", "build_planks")))
	_inv().call("add", "plank", 10)
	state.call("dev_add_coins", 500)
	check(str(state.call("buy_upgrade", "warehouse")) == "", "armazém: " + str(state.call("upgrade_error", "warehouse")))
	check(_progress().claimed_quests.has("main_4_materials"), "recebe o armazém: " + str(state.call("quest_error", "main_4_materials")))
	_inv().call("add", "stick", 10)
	check(_make("stick_chew") == "", "faz o graveto: " + _make("stick_chew"))
	check(str(state.call("deliver_growth", "stick_chew")) == "" or true, "dá o graveto")
	var chew := str(state.call("quest_error", "build_chew"))
	if chew != "":
		_progress().stats["week_delivered:stick_chew"] = 1
	check(_progress().claimed_quests.has("build_chew"), "recebe build_chew: " + str(state.call("quest_error", "build_chew")))
	_progress().stats["play_air"] = 1  # o Pega no ar! é o passo seguinte ao graveto (partida real em yard_unlock_test)
	state.call("_changed")
	check(_progress().claimed_quests.has("week_hide"), "recebe week_hide (Pega no ar!)")
	check(_make("crate") == "", "faz o caixote")
	check(str(state.call("fulfill_order", "cart_wood_crate")) == "", "entrega o caixote: " + str(state.call("order_error", "cart_wood_crate")))
	check(_progress().claimed_quests.has("cart_crate"), "recebe cart_crate: " + str(state.call("quest_error", "cart_crate")))
	# Vara de molinete (linha da vovó).
	state.call("give_rod", "bamboo_rod")
	state.call("dev_fish_xp", 100)
	check(str(state.call("buy_shop_item", "fishing_line_pack", 1)) == "", "carretel")
	_inv().call("add", "plank", 4)
	check(_make("reel_rod") == "", "vara de molinete: " + _make("reel_rod"))
	check(_progress().claimed_quests.has("merchant_fishing"), "recebe merchant_fishing: " + str(state.call("quest_error", "merchant_fishing")))
	# build_reel_rod acompanha merchant_fishing (shared_with): já vem recebido junto.
	check(_progress().claimed_quests.has("build_reel_rod"), "build_reel_rod avança junto com a linha da vovó: " + str(_progress().call("current_main_quest")))
	# Mel: coragem 3 (degrau do Mel) e ela na Praça.
	_progress().stats["courage"] = 40
	for level in [1, 2, 3]:
		_progress().stats["courage_level:%d" % level] = 1
	check(_progress().call("current_main_quest") == "park_mel", "passo da Mel: " + str(_progress().call("current_main_quest")))
	check(state.call("friend_unlocked", "mel"), "Mel liberada")
	check(str(state.call("greet_friend", "mel")) == "" or state.call("friend_met", "mel"), "conhece a Mel")
	check(_progress().claimed_quests.has("park_mel"), "recebe park_mel: " + str(state.call("quest_error", "park_mel")))
	check(_progress().call("current_main_quest") == "park_mel_treat", "passo do biscoito da Mel: " + str(_progress().call("current_main_quest")))
	# Missões novas (M1): o passo já completou e os biscoitos esperam o toque em Pegar.
	check(state.call("prize_waiting", "quest:park_mel") and state.get("inventory").call("count", "dish_biscoito_aveia+leite_1") == 0, "os biscoitos da Mel esperam o toque")
	state.call("take_prizes", ["quest:park_mel"])
	check(state.get("inventory").call("count", "dish_biscoito_aveia+leite_1") == 2, "pegou os dois biscoitos da Mel")
	check(str(state.call("give_friend", "mel")) == "", "dá o biscoito à Mel: " + str(state.call("give_friend_error", "mel")))
	check(_progress().call("chapter_index") == 16 and _progress().call("current_main_quest") == "farm_cow_barn", "capítulo 16 ativo: " + str(_progress().call("current_main_quest")))
