extends SceneTree
## Economia da primeira semana: silo no capítulo 2, Silo/Geladeira maior só com moedas, o que vale como prato para o
## Feirante e a linha da vovó. As contas da banca do Feirante estão no merchant_test.
## --headless --path game -s res://tests/week_economy_test.gd

const MerchantPlayer := preload("res://tests/helpers/merchant_player.gd")

var failures := 0
var state: Node
var db: Node
var rules: Object


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("ECONOMIA SEMANA: " + message)


func _progress() -> Object:
	return state.get("progress")


func _inv(id: String) -> int:
	return int(state.get("inventory").count(id))


func _coins() -> int:
	return int(state.get("coins"))


func _fresh(chapter: int) -> void:
	state.call("reset")
	state.set("unlimited_storage", true)
	state.get("inventory").counts.clear()
	state.call("dev_content_day", chapter)
	state.set("coins", 0)


func _r(fn: String, args: Array = []) -> Variant:
	return rules.callv(fn, args)


func _dish(type: String, ingredients: Array, stars: int, qty: int = 1) -> String:
	var item: String = _r("make_id", [type, ingredients, stars])
	state.get("inventory").add(item, qty)
	return item


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	rules = load("res://scripts/state/dish_rules.gd")
	_depots()
	_cart_schedule()
	_matching()
	_bloblo_line()
	print("ECONOMIA SEMANA: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# --- depósitos -------------------------------------------------------------------------------------

func _depots() -> void:
	var quests: Dictionary = db.get("quests")
	var upgrades: Dictionary = db.get("progression").upgrades
	check(not quests.has("bloblo_silo"), "a missão bloblo_silo saiu da linha da vovó")
	var step: Dictionary = quests.get("week_silo", {})
	check(not step.is_empty() and step.kind == "main" and int(step.chapter) == 2, "week_silo é passo da história no capítulo 2")
	check(step.goals[0].type == "owned" and step.goals[0].key == "silo" and (step.rewards as Dictionary).is_empty(), "week_silo: montar o silo, sem prêmio")
	check(int(quests.week_plots.order) < int(step.order) and int(step.order) < int(quests.lais_photo.order), "week_silo vem depois de week_plots e antes de lais_photo")
	check(int(upgrades.silo.cost) == 30 and not upgrades.silo.has("materials") and upgrades.silo.requirements.quests == ["week_plots"], "silo: 30 moedas, sem material, depois de week_plots")
	var silo_2: Dictionary = upgrades.silo_2
	var fridge_2: Dictionary = upgrades.fridge_2
	check(int(silo_2.cost) == 150 and not silo_2.has("materials"), "Silo maior: 150 moedas sem madeira")
	check(int(fridge_2.cost) == 120 and not fridge_2.has("materials"), "Geladeira maior: 120 moedas sem madeira")
	check(silo_2.requirements.owned == ["silo"] and int(silo_2.requirements.story_day) == 5 and not silo_2.requirements.has("quests"), "Silo maior: silo + capítulo 5")
	check(fridge_2.requirements.owned == ["fridge"] and int(fridge_2.requirements.story_day) == 6 and not fridge_2.requirements.has("quests"), "Geladeira maior: geladeira + capítulo 6")
	check(upgrades.silo_3.has("materials") and upgrades.fridge_3.has("materials"), "o _3 em diante continua com material")
	_fresh(4)
	state.set("coins", 500)
	_progress().owned["silo"] = true
	_progress().owned["fridge"] = true
	check(state.call("upgrade_error", "silo_2") != "" and state.call("upgrade_error", "fridge_2") != "", "capítulo 4: os maiores ainda fechados")
	state.call("dev_content_day", 5)
	check(state.call("upgrade_error", "silo_2") == "", "capítulo 5 libera o Silo maior só com moedas")
	check(state.call("upgrade_error", "fridge_2") != "", "capítulo 5 ainda não libera a Geladeira maior")
	state.call("dev_content_day", 6)
	check(state.call("upgrade_error", "fridge_2") == "", "capítulo 6 libera a Geladeira maior só com moedas")
	check(state.call("buy_upgrade", "silo_2") == "" and _coins() == 350 and int(state.call("storage_capacity", "silo")) == 56, "Silo maior: 150 moedas, 56 vagas")
	check(state.call("buy_upgrade", "fridge_2") == "" and _coins() == 230 and int(state.call("storage_capacity", "fridge")) == 40, "Geladeira maior: 120 moedas, 40 vagas")
	# O silo da semana: antes de week_plots fica fechado, depois custa 30.
	_fresh(2)
	state.set("coins", 100)
	check(state.call("upgrade_error", "silo") != "", "silo fechado antes de week_plots")
	_progress().claimed_quests["week_plots"] = true
	check(state.call("upgrade_error", "silo") == "" and state.call("buy_upgrade", "silo") == "" and _coins() == 70, "silo: 30 moedas depois de week_plots")


# --- quando a carroça abre ---------------------------------------------------------------------------------

func _cart_schedule() -> void:
	_fresh(2)
	check(state.call("shop_error", "week_cart") != "" and state.call("give_dish_error", "puppy_mash") != "", "capítulo 2: carroça fechada")
	state.call("dev_content_day", 3)
	check(state.call("shop_error", "week_cart") == "", "capítulo 3: carroça aberta")
	for chapter in range(3, 12):
		state.call("dev_content_day", chapter)
		check((state.call("cart_order_ids") as Array).is_empty(), "antes da madeira não há pedido por dia (cap. %d)" % chapter)
		for seed_value in [1, 7, 42, 99]:
			state.get("growth").taste_seed = seed_value
			var asks: Array = state.call("merchant_asks")
			check(asks == state.call("merchant_asks") and asks.size() == 2 and asks[0] != asks[1], "dois pedidos diferentes, sempre os mesmos (cap. %d): %s" % [chapter, str(asks)])
			for index in 2:
				check(not MerchantPlayer.plans(state, false, index).is_empty(), "dá para cozinhar o pedido no capítulo %d: %s" % [chapter, str(asks[index])])


# --- o que vale como prato --------------------------------------------------------------------------------

func _matching() -> void:
	_fresh(4)
	var papinha_egg: String = _r("make_id", ["papinha", ["cenoura", "ovo"], 2])
	var line_papinha := {"type": "papinha", "count": 1}
	var line_egg := {"with": "ovo", "count": 1}
	var line_soup_egg := {"type": "sopinha", "with": "ovo", "count": 1}
	var line_fruit := {"type": "petisco", "with": "fruta", "count": 1}
	check(state.call("cart_line_stars", line_papinha, papinha_egg) == 2, "prato do motor vale com as estrelas dele")
	check(state.call("cart_line_stars", line_egg, papinha_egg) == 2, "ingrediente-chave: ovo")
	check(state.call("cart_line_stars", line_soup_egg, papinha_egg) == 0, "tipo errado não vale")
	check(state.call("cart_line_stars", {"with": "peixe", "count": 1}, papinha_egg) == 0, "ingrediente-chave errado não vale")
	check(state.call("cart_line_stars", line_papinha, "puppy_mash") == 1, "receita fixa do mesmo tipo vale (1 estrela)")
	check(state.call("cart_line_stars", line_egg, "egg_mash") == 1, "receita fixa com ovo vale como prato com ovo")
	check(state.call("cart_line_stars", {"type": "mingau", "count": 1}, "puppy_mash") == 0, "receita fixa de outro tipo não vale")
	check(state.call("cart_line_stars", line_papinha, "gororoba") == 0, "Gororoba nunca vale")
	check(state.call("cart_line_stars", line_papinha, "dog_food") == 0, "ração nunca vale")
	check(state.call("cart_line_stars", line_papinha, "carrot") == 0, "ingrediente cru nunca vale")
	check(state.call("cart_line_stars", line_fruit, _r("make_id", ["petisco", ["banana"], 1])) == 1, "petisco de fruta vale como petisco com fruta")
	check(state.call("cart_line_stars", line_fruit, _r("make_id", ["petisco", ["cenoura"], 1])) == 0, "petisco sem fruta não vale")
	check(state.call("cart_line_label", {"type": "sopinha", "with": "ovo", "count": 1}) == "uma sopinha com ovo", "rótulo: uma sopinha com ovo")
	check(state.call("cart_line_label", {"with": "ovo", "count": 2}) == "dois pratos com ovo", "rótulo: dois pratos com ovo")
	check(state.call("cart_line_label", {"type": "biscoito", "count": 1}, 1) == "um biscoito", "rótulo no singular")


# --- Pedidos da vovó: a linha da primeira semana, na ordem --------------------------------------------------------

const LINE := [
	["bloblo_more_crops", 2], ["bloblo_sell_surplus", 2], ["bloblo_dig", 2], ["bloblo_stars", 3], ["bloblo_stew", 3],
	["bloblo_eggs", 4], ["bloblo_cart", 5], ["bloblo_three_fish", 6], ["bloblo_big_tilapia", 6], ["bloblo_fruit", 7],
	["farm_deed", 8], ["bloblo_special", 9], ["bloblo_chew_ring", 11],
]


func _active() -> String:
	return str(_progress().current_line_quest("bloblo"))


## Planta e colhe `times` vezes de verdade (cada colheita conta no objetivo).
func _harvest_times(times: int) -> void:
	for i in times:
		var index := i % 4
		check(state.call("plant", index, "carrot") == "", "planta cenoura %d" % i)
		state.call("dev_finish_timers")
		check(not (state.call("harvest", index) as Dictionary).is_empty(), "colhe cenoura %d" % i)


func _bloblo_line() -> void:
	var quests: Dictionary = db.get("quests")
	for removed: String in ["first_harvest", "bloblo_potato", "bloblo_rod", "bloblo_first_fish", "bloblo_worms", "bloblo_silo"]:
		check(not quests.has(removed), removed + " saiu da linha da vovó")
	var last_order := int(quests.bloblo_meet.order)
	for entry: Array in LINE:
		check(int(quests[entry[0]].order) > last_order, "ordem crescente: " + str(entry[0]))
		last_order = int(quests[entry[0]].order)
		check(int(quests[entry[0]].requirements.get("chapter", 0)) <= int(entry[1]) and quests[entry[0]].kind == "line", "%s: linha da vovó" % entry[0])
	check(last_order < int(quests.main_9_coop.order), "a linha da semana termina antes das missões pós-semana")
	_fresh(1)
	state.set("unlimited_storage", true)
	state.call("dev_grant_upgrade", "stove")
	state.call("dev_grant_upgrade", "fridge")
	_progress().claimed_quests["bloblo_meet"] = true
	_progress().claimed_quests["lais_farm"] = true
	_progress().owned["farm"] = true
	state.set("unlocked_plots", 4)
	state.call("_ensure_plots")
	state.set("coins", 1000)
	for entry: Array in LINE:
		var id: String = entry[0]
		var chapter: int = entry[1]
		# Antes do capítulo dele o passo não aparece (a linha espera).
		if id == "farm_deed":
			_progress().owned.erase("farm")  # com a escritura na mão o passo completaria sozinho ao abrir
		state.call("dev_content_day", chapter - 1)
		check(_active() != id, "%s não aparece antes do capítulo %d" % [id, chapter])
		state.call("dev_content_day", chapter)
		if id == "bloblo_big_tilapia":
			check(_active() != id, "a tilápia grande espera o prato com peixe da história")
			_progress().claimed_quests["week_fish_dish"] = true
			state.call("_changed")
		check(_active() == id, "%s é o passo ativo no capítulo %d (ativo: %s)" % [id, chapter, _active()])
		# Objetivo alcançável com ações reais.
		match id:
			"bloblo_more_crops":
				_harvest_times(8)
			"bloblo_sell_surplus":
				state.get("inventory").add("carrot", 6)
				for i in 6:
					check(state.call("sell", "carrot", 1, "farm") == "", "vende cenoura %d" % i)
			"bloblo_dig":
				for i in 2:
					state.call("dev_spawn_finds")
					check(not (state.call("dig", "farm") as Dictionary).is_empty(), "cava %d" % i)
			"bloblo_stars":
				state.get("inventory").add("carrot", 2)
				state.get("inventory").add("potato", 1)
				check(state.call("cook_many", "vegetable_soup", 1, 2, true) == "", "cozinha junto 2 estrelas")
				state.call("dev_finish_timers")
				state.call("collect", "stove")
			"bloblo_stew":
				state.get("inventory").add("vegetable_soup", 1)
			"bloblo_eggs":
				state.call("dev_grant_upgrade", "chicken_coop")
				state.call("buy_animal", "chicken_white")
				for i in 6:
					state.get("inventory").add("corn", 2)
					state.call("cook", "eggs")
					state.call("dev_finish_timers")
					state.call("collect", "chicken_coop")
				check(int(_progress().stat("produce:egg")) >= 6, "seis ovos pegos (%d)" % int(_progress().stat("produce:egg")))
			"bloblo_cart":
				for i in 3:
					check(MerchantPlayer.meet(state) == "", "atende pedido %d do Feirante" % i)
			"bloblo_three_fish":
				for key: String in ["fish:fish_lambari", "fish:fish_cara", "fish:fish_tilapia"]:
					state.call("_count", key)
			"bloblo_big_tilapia":
				state.call("_count", "fish_size:large:fish_tilapia")
			"bloblo_fruit":
				state.get("inventory").add("apple", 3)
				state.get("inventory").add("banana", 3)
			"farm_deed":
				_progress().owned.erase("farm")  # o Sítio vem aberto pela história; a escritura é a compra de ampliação
				for material: String in db.get("progression").upgrades.farm.get("materials", {}):
					state.get("inventory").add(material, int(db.get("progression").upgrades.farm.materials[material]))
				var deed: String = state.call("buy_upgrade", "farm")
				check(deed == "", "compra a escritura: " + deed)
			"bloblo_special":
				check(MerchantPlayer.solve(state) == "" and int(state.get("merchant_result").closed.stars) == 3, "acerta a encomenda de primeira: 3 estrelas")
			"bloblo_chew_ring":
				state.get("inventory").add("carrot", 6)
				state.get("inventory").add("strawberry", 3)
		var error := "" if _progress().claimed_quests.has(id) else str(state.call("claim_quest", id))  # as automáticas já entraram
		check(error == "", "%s se conclui: %s" % [id, error])
		check(_active() != id, "%s não reabre" % id)
