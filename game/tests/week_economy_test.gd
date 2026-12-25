extends SceneTree
## Economia da primeira semana (etapa A): silo no capítulo 2, Silo/Geladeira maior só com moedas e a Carroça do Feirante
## que pede pratos (capítulo 4, 2 comuns + 1 especial por dia, estrelas pagam mais).
## --headless --path game -s res://tests/week_economy_test.gd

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


## Escolhe uma semente do Tiro em que o modelo sai nos pedidos de hoje.
func _show(id: String) -> bool:
	for seed_value in range(1, 400):
		state.get("growth").taste_seed = seed_value
		if id in (state.call("cart_order_ids") as Array):
			return true
	return false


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
	_payment()
	_prices()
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


# --- calendário da carroça --------------------------------------------------------------------------------

func _cart_schedule() -> void:
	var catalog: Dictionary = db.get("progression").cart_catalog
	_fresh(2)
	check(state.call("shop_error", "week_cart") != "" and (state.call("cart_order_ids") as Array).is_empty(), "capítulo 2: carroça fechada")
	state.call("dev_content_day", 3)
	check(state.call("shop_error", "week_cart") == "", "capítulo 3: carroça aberta")
	for seed_value in [1, 7, 42, 99]:
		state.get("growth").taste_seed = seed_value
		check("cart_soup" in (state.call("cart_order_ids") as Array), "a sopinha da primeira encomenda está no quadro em qualquer dia do capítulo 3")
	for chapter in range(3, 12):
		state.call("dev_content_day", chapter)
		for seed_value in [1, 7, 42, 99]:
			state.get("growth").taste_seed = seed_value
			var ids: Array = state.call("cart_order_ids")
			var again: Array = state.call("cart_order_ids")
			check(ids == again, "pedidos determinísticos (cap. %d, semente %d)" % [chapter, seed_value])
			check(ids.size() == 3, "três pedidos por dia (cap. %d): %s" % [chapter, str(ids)])
			if ids.size() != 3:
				continue
			check(not bool(catalog[ids[0]].special) and not bool(catalog[ids[1]].special) and bool(catalog[ids[2]].special), "dois comuns e um especial, nessa ordem")
			check(ids[0] != ids[1], "sem repetir no dia")
			for id: String in ids:
				check(state.call("requirement_error", catalog[id].requirements) == "", "pedido elegível no capítulo %d: %s" % [chapter, id])
	state.call("dev_content_day", 4)
	var seen := {}
	for seed_value in range(1, 60):
		state.get("growth").taste_seed = seed_value
		for id: String in state.call("cart_order_ids"):
			seen[id] = true
			check(int(catalog[id].requirements.story_day) <= 4, "capítulo 4 só traz modelos do capítulo 4: " + id)
	check(seen.size() >= 4, "a semente varia os pedidos do capítulo 4")
	state.get("growth").taste_seed = 5
	var day_ids: Array = state.call("cart_order_ids")
	var other_day: int = int(state.call("cart_day")) + 1
	state.get("week").high_day = other_day
	check(int(state.call("cart_day")) == other_day, "o dia da carroça avança")
	var next_ids: Array = state.call("cart_order_ids")
	check(next_ids.size() == 3, "o dia seguinte também tem três pedidos")
	var changed := day_ids != next_ids
	for extra in range(2, 12):
		state.get("week").high_day = int(state.call("cart_day")) + 1
		changed = changed or (state.call("cart_order_ids") as Array) != day_ids
	check(changed, "os pedidos mudam de um dia para o outro")
	# Cada linha de cada modelo é válida.
	for id: String in catalog:
		var def: Dictionary = catalog[id]
		if def.has("items"):
			check(int(def.coins) > 0 and not (def.items as Dictionary).is_empty(), id + ": moedas e itens")
			continue
		check(int(def.coins) > 0 and not (def.dishes as Array).is_empty(), id + ": moedas e pratos")
		for line: Dictionary in def.dishes:
			check(int(line.count) > 0, id + ": quantidade")
			var type_id := str(line.get("type", ""))
			var key := str(line.get("with", ""))
			check(type_id == "" or not _r("type_def", [type_id]).is_empty(), id + ": tipo " + type_id)
			check(key == "" or not _r("ingredient", [key]).is_empty() or db.get("dishes").categories.has(key), id + ": ingrediente-chave " + key)
			check(type_id != "" or key != "", id + ": a linha pede algo")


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


# --- entrega e pagamento ------------------------------------------------------------------------------------

func _payment() -> void:
	var catalog: Dictionary = db.get("progression").cart_catalog
	check(is_equal_approx(float(db.get("progression").cart_star_bonus["2"]), 1.25) and is_equal_approx(float(db.get("progression").cart_star_bonus["3"]), 1.5), "bônus de estrelas 1,25 e 1,5")
	_fresh(4)
	check(_show("cart_soup"), "sorteia a sopinha comum")
	var soup3 := _dish("sopinha", ["cenoura", "batata", "abobora"], 3)
	var soup1 := _dish("sopinha", ["cenoura", "cenoura", "batata"], 1)
	var view: Dictionary = state.call("cart_order_view", "cart_soup")
	check(bool(view.ready) and int(view.coins_base) == 40 and int(view.coins_now) == 60 and is_equal_approx(float(view.mult), 1.5), "visão: sopinha de 3 estrelas paga 60 (40 × 1,5)")
	check(view.lines.size() == 1 and int(view.lines[0].have) == 1 and view.lines[0].icon == "vegetable_soup", "visão: linha com ícone do tipo e o que tem")
	var before := _coins()
	check(state.call("fulfill_order", "cart_soup") == "", "entrega a sopinha")
	check(_coins() == before + 60, "paga 40 × 1,5 = 60")
	check(_inv(soup3) == 0 and _inv(soup1) == 1, "gasta o prato de MAIS estrelas e guarda o outro")
	check(int(_progress().stat("cart_delivery")) == 1 and int(_progress().stat("cart_special")) == 0, "conta cart_delivery, não conta cart_special")
	check(state.call("fulfill_order", "cart_soup") == "Já entregue", "recibo: já entregue")
	# Pedido de dois pratos: o mesmo prato não vale duas vezes; erro não consome.
	_fresh(4)
	check(_show("cart_egg_pair"), "sorteia os dois pratos com ovo")
	var mash := "egg_mash"
	state.get("inventory").add(mash, 1)
	before = _coins()
	var error: String = state.call("fulfill_order", "cart_egg_pair")
	check(error == "Falta um prato com ovo", "um prato só: " + error)
	check(_coins() == before and _inv(mash) == 1 and int(_progress().stat("cart_delivery")) == 0, "erro não consome nem paga")
	var egg_papinha2 := _dish("papinha", ["batata", "ovo"], 2)
	check(state.call("fulfill_order", "cart_egg_pair") == "", "dois pratos distintos entregam")
	check(_coins() == before + roundi(65.0 * (1.0 + 1.25) / 2.0), "média das estrelas: (1★ + 2★) → 65 × 1,125")
	check(_inv(mash) == 0 and _inv(egg_papinha2) == 0, "os dois pratos saem do estoque")
	# A mesma unidade nunca paga duas linhas: pedido com duas linhas que só um prato atende.
	_fresh(7)
	check(_show("cart_special_breakfast"), "sorteia o café do Feirante")
	var porridge := _dish("mingau", ["aveia", "banana"], 1)
	check(state.call("fulfill_order", "cart_special_breakfast") == "Falta um prato com ovo", "falta o prato com ovo")
	_dish("papinha", ["batata", "ovo"], 3)
	before = _coins()
	check(state.call("fulfill_order", "cart_special_breakfast") == "", "mingau + prato com ovo")
	check(_coins() == before + roundi(110.0 * (1.0 + 1.5) / 2.0), "especial paga com a média das estrelas")
	check(int(_progress().stat("cart_special")) == 1 and int(_progress().stat("cart_delivery")) == 1, "especial conta cart_special e cart_delivery")
	check(_inv(porridge) == 0, "o mingau saiu")
	# Pedido que ficou para outro dia e interface do dia errado.
	_fresh(4)
	check(_show("cart_soup"), "sorteia a sopinha de novo")
	_dish("sopinha", ["cenoura", "batata", "abobora"], 1)
	var yesterday: int = state.call("cart_day")
	check(state.call("fulfill_order", "cart_soup", {}, yesterday + 1) == "As encomendas de hoje mudaram", "dia errado não entrega")
	var offered: Array = state.call("cart_order_ids")
	check("cart_papinha" in catalog and "cart_soup" in offered, "modelos existem")
	# Pedido fora de hoje.
	var absent := ""
	for id: String in catalog:
		if id not in offered and state.call("requirement_error", catalog[id].requirements) == "":
			absent = id
			break
	check(absent != "" and state.call("order_error", absent) == "Esse pedido ficou para outro dia", "fora dos três de hoje: outro dia")


# --- preço: a carroça paga mais que a banca -------------------------------------------------------------------

func _fixed_dishes(day: int) -> Array[String]:
	var result: Array[String] = []
	for recipe_id: String in db.get("recipes"):
		var recipe: Dictionary = db.get("recipes")[recipe_id]
		if str(recipe.get("dish_type", "")) == "":
			continue
		var requirements: Dictionary = recipe.get("requirements", {})
		if requirements.has("chapter") or int(requirements.get("story_day", 0)) > day:
			continue
		var open := true
		for input: Variant in recipe.inputs:
			var ingredient_id: String = _r("ingredient_of_item", [str(input)])
			if ingredient_id != "" and int(_r("ingredient", [ingredient_id]).get("opens", 1)) > day:
				open = false
		if open:
			result.append(str(db.call("recipe_output", recipe)))
	return result


## Menor preço de banca (1 estrela) entre os pratos que atendem a linha e já dá para fazer no capítulo `day`.
func _cheapest(line: Dictionary, day: int) -> int:
	var best := 1000000
	for combo: Dictionary in _r("combinations", [day]):
		var item: String = _r("make_id", [str(combo.type), combo.ingredients, 1])
		if int(state.call("cart_line_stars", line, item)) > 0:
			best = mini(best, _r("sell_price", [str(combo.type), combo.ingredients, 1]))
	for item: String in _fixed_dishes(day):
		if int(state.call("cart_line_stars", line, item)) > 0:
			best = mini(best, int(state.call("sale_price", item, "farm")))
	return best


func _prices() -> void:
	_fresh(4)
	var catalog: Dictionary = db.get("progression").cart_catalog
	var commons := 0
	var specials := 0
	for id: String in catalog:
		var def: Dictionary = catalog[id]
		if def.has("items"):
			check(int(def.coins) % 5 == 0 and int(def.coins) > 0, id + ": pedido de madeira com moedas em múltiplo de 5")
			continue  # pedido de itens (etapa 06 da Praça e mata): sem pratos, sem banca de comparação
		var day := int(def.requirements.story_day)
		var total := 0
		for line: Dictionary in def.dishes:
			var cheapest := _cheapest(line, day)
			check(cheapest < 1000000, id + ": existe prato que atende a linha")
			total += cheapest * int(line.get("count", 1))
		var ratio := float(def.coins) / float(maxi(1, total))
		var floor_ratio := 2.3 if bool(def.special) else 1.6
		check(ratio >= floor_ratio, "%s: paga %.2f× a banca (mínimo %.1f×; %d moedas, banca %d)" % [id, ratio, floor_ratio, int(def.coins), total])
		check(int(def.coins) % 5 == 0, id + ": moedas em múltiplo de 5")
		if bool(def.special):
			specials += 1
		else:
			commons += 1
	check(commons >= 2 and specials >= 1, "catálogo com comuns e especiais")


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
				state.call("dev_content_day", 5)
				var done := 0
				for order: String in state.call("cart_order_ids"):
					if bool(db.get("progression").cart_catalog[order].special) or done >= 2:
						continue
					for line: Dictionary in db.get("progression").cart_catalog[order].dishes:
						for combo: Dictionary in rules.call("combinations", 11):
							var item: String = rules.call("make_id", str(combo.type), combo.ingredients, 1)
							if int(state.call("cart_line_stars", line, item)) > 0:
								state.get("inventory").add(item, int(line.count))
								break
					check(state.call("fulfill_order", order) == "", "entrega pedido " + order)
					done += 1
				while int(_progress().stat("cart_delivery")) < 3:
					state.call("_count", "cart_delivery")  # só a contagem do terceiro: o dia da carroça tem dois comuns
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
				for order: String in state.call("cart_order_ids"):
					var def: Dictionary = db.get("progression").cart_catalog[order]
					if not bool(def.special) or def.has("items"):
						continue
					for line: Dictionary in def.dishes:
						for combo: Dictionary in rules.call("combinations", 11):
							var item: String = rules.call("make_id", str(combo.type), combo.ingredients, 3)
							if int(state.call("cart_line_stars", line, item)) > 0:
								state.get("inventory").add(item, int(line.count))
								break
					check(state.call("fulfill_order", order) == "", "entrega o especial com 3 estrelas")
			"bloblo_chew_ring":
				state.get("inventory").add("carrot", 6)
				state.get("inventory").add("strawberry", 3)
		var error := "" if _progress().claimed_quests.has(id) else str(state.call("claim_quest", id))  # as automáticas já entraram
		check(error == "", "%s se conclui: %s" % [id, error])
		check(_active() != id, "%s não reabre" % id)
