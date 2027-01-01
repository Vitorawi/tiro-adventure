extends SceneTree
## Economia da primeira semana: silo no capítulo 2, Silo/Geladeira maior só com moedas e a linha de pedidos da vovó.
## A caixa do Feirante (quanto paga, o que pede) é do box_test.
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


# --- Pedidos da vovó: a linha da primeira semana, na ordem --------------------------------------------------------

const LINE := [
	["bloblo_more_crops", 2], ["bloblo_sell_surplus", 2], ["bloblo_dig", 2], ["bloblo_stars", 3], ["bloblo_stew", 3],
	["bloblo_eggs", 4], ["bloblo_cart", 5], ["bloblo_three_fish", 6], ["bloblo_fruit", 7],
	["farm_deed", 8], ["bloblo_special", 9],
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
				for i in 3:
					state.call("_count", "box_closed")  # a caixa do Feirante tem teste próprio
			"bloblo_three_fish":
				for key: String in ["fish:fish_lambari", "fish:fish_cara", "fish:fish_tilapia"]:
					state.call("_count", key)
			"bloblo_big_tilapia":
				state.call("_count", "fish_size:giant:fish_tilapia")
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
				state.call("_count", "box_full")
		var error := "" if _progress().claimed_quests.has(id) else str(state.call("claim_quest", id))  # as automáticas já entraram
		check(error == "", "%s se conclui: %s" % [id, error])
		check(_active() != id, "%s não reabre" % id)
