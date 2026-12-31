extends SceneTree
## A banca do Feirante: pedidos simples, encomenda fechada, estrelas, níveis, moedas e o save.
## `--sim` joga muitas partidas inteiras e imprime o ritmo (quantos pratos por nível e por encomenda).

const DISHES := {
	"soup": "dish_sopinha_cenoura+batata+abobora_1",
}

var failures := 0
var state: Node
var db: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("BANCA: " + message)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	if "--sim" in OS.get_cmdline_user_args():
		_sim()
		quit()
		return
	_first_request()
	_closed()
	_levels()
	_save()
	_wood()
	_reach()
	# A pista mora embaixo da tampa: tem de caber em duas linhas na tampa mais estreita (três ingredientes).
	for hint: String in (rules().call("data") as Dictionary).hints.values():
		var plan: Dictionary = load("res://scripts/ui/home_text.gd").call("_solve", hint, 61.0, [13, 12] as Array[int], 2)
		check(int(plan.lines) <= 2 and float(plan.width) <= 61.0, "a pista cabe embaixo da tampa: " + hint)
	print("merchant_test: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


func rules() -> GDScript:
	return load("res://scripts/state/merchant_rules.gd")


func dishes() -> GDScript:
	return load("res://scripts/state/dish_rules.gd")


func open_at(chapter: int) -> void:
	state.reset()
	state.call("dev_week_goto", chapter)
	for id: String in db.quests:
		var quest: Dictionary = db.quests[id]
		if str(quest.get("kind", "")) == "main" and int(quest.get("chapter", 99)) < chapter:
			state.progress.claimed_quests[id] = true


func cook(type_id: String, items: Array, stars := 1) -> String:
	var id: String = dishes().call("make_id", type_id, items, stars)
	state.inventory.add(id, 1)
	return id


func give(id: String) -> Dictionary:
	check(state.call("give_dish", id) == "", "ele aceita " + id)
	return state.merchant_result


## Sem encomenda fechada antes da primeira entrega; o primeiro pedido da história é a sopinha.
func _first_request() -> void:
	open_at(3)
	state.progress.claimed_quests["lais_first_wish"] = true
	state.progress.claimed_quests["cart_meet"] = true
	check(state.progress.current_main_quest() == "week_cart_order", "passo da primeira encomenda: " + state.progress.current_main_quest())
	check(state.call("shop_error", "week_cart") == "", "carroça aberta")
	var asks: Array = state.call("merchant_asks")
	check(asks.size() == 2 and asks[0] == {"kind": "type", "key": "sopinha"}, "a sopinha é o primeiro pedido")
	check(state.call("merchant_closed").is_empty(), "encomenda fechada só depois da primeira entrega")
	check(state.call("give_dish_error", "carrot") != "", "cenoura solta não é prato")
	check(state.call("give_dish_error", "puppy_mash") != "", "sem o prato não dá")
	state.inventory.add("vegetable_soup", 1)
	var before := int(state.coins)
	var shelf: Array = state.call("merchant_shelf")
	check(shelf.size() == 1 and 0 in shelf[0].asks, "a prateleira mostra o que ele pediu")
	var result := give("vegetable_soup")
	check(state.inventory.count("vegetable_soup") == 0 and state.coins == before + int(result.coins) and result.coins >= 28, "paga na hora, nunca menos que a venda")
	check(0 in result.met and result.gain >= 4, "pedido atendido")
	check(state.progress.stat("cart_delivery") >= 1, "a história anda")
	check(state.call("merchant_asks").size() == 2, "chega outro pedido no lugar")
	check(state.call("merchant_asks")[0] != asks[0], "o pedido novo é diferente")
	var closed: Dictionary = state.call("merchant_closed")
	check(not closed.is_empty() and closed.lids.size() == 2, "a encomenda fechada chega")
	for lid: Dictionary in closed.lids:
		check(lid.id == "" and lid.hint != "", "no começo toda tampa tem dica, sem entregar o segredo")


func _closed() -> void:
	open_at(9)
	check(state.call("invent_open"), "Inventar aberto no 9")
	state.week.merchant = {"stars": 15, "asks": [{"kind": "ing", "key": "milho"}, {"kind": "group", "key": "doce"}],
		"closed": {"client": "nina", "items": ["ovo", "banana"], "open": [], "misses": [], "tries": 0, "hints": ["ovo"]}}
	state.progress.stats["cart_delivery"] = 3
	var specials := int(state.progress.stat("cart_special"))
	var result := give(cook("papinha", ["cenoura", "batata"]))
	check(result.closed.opened.is_empty() and result.closed.missed.size() == 2 and result.closed.hint == 1, "errou: anota o que não tem e dá mais uma dica")
	var view: Dictionary = state.call("merchant_closed")
	check(view.misses.size() == 2 and view.lids[1].hint != "" and view.lids[0].id == "", "a tela sabe o que não tem")
	result = give(cook("papinha", ["abobora", "ovo"]))
	check(result.closed.opened == [0] and not result.closed.solved, "abriu a tampa do ovo")
	view = state.call("merchant_closed")
	check(view.lids[0].id == "ovo" and view.lids[1].id == "", "só a tampa certa se mostra")
	result = give(cook("petisco", ["ovo", "banana"], 3))
	check(result.closed.solved and result.closed.stars == 3 and result.closed.coins == 40, "acertou em três: 3 estrelas")
	check(state.progress.stat("cart_special") == specials + 1, "conta para a história")
	view = state.call("merchant_closed")
	check(not view.is_empty() and view.tries == 0 and view.client != "", "chega outra")
	# Repetido vale menos do que novo.
	var first := give(cook("papinha", ["batata", "abobrinha"]))
	var again := give(cook("papinha", ["batata", "abobrinha"]))
	check(int(again.gain) < int(first.gain), "repetido vale menos")
	# Junto (3 estrelas) vale mais.
	check(total(["ovo", "batata"], 3) == total(["ovo", "batata"], 1) + 1, "feito junto vale uma estrela a mais")


func total(items: Array, quality: int) -> int:
	return rules().call("total", rules().call("rate", items, quality, false))


func _levels() -> void:
	open_at(9)
	state.progress.stats["cart_delivery"] = 3
	state.week.merchant = {"stars": 9}
	var coins := int(state.coins)
	var eggs := int(state.inventory.count("potato"))
	var result := give(cook("papinha", ["batata", "ovo"]))
	check(int(result.gain) == int(rules().call("total", result.reasons)) and state.call("merchant_stars") == 9 + int(result.gain), "as estrelas de cada motivo somam o total")
	check(result.levels.size() == 1 and state.call("merchant_level").level == 1, "subiu de nível")
	check(state.coins == coins + int(result.coins) + int(result.levels[0].rewards.coins), "prêmio do nível pago uma vez")
	check(state.inventory.count("potato") == eggs + 3 or not state.economy.pending.is_empty(), "ingredientes do nível")
	check(state.progress.stat("merchant_level") == 2, "contador do nível como se lê: 2")
	state.week.merchant = {"hearts": 60}
	var info: Dictionary = state.call("merchant_level")
	check(info.stars == 20 and info.level == 2 and info.have == 0 and info.need == 20, "corações do primeiro jeito viram estrelas")
	state.week.merchant = {"stars": 9}
	coins = int(state.coins)
	result = give(cook("papinha", ["batata", "ovo", "milho"]))
	check(state.coins == coins + int(result.coins), "o mesmo prêmio não sai de novo")
	state.week.merchant.stars = 5000
	check(state.call("merchant_level").last and state.call("merchant_level").level == 9, "no fim é o nível 10")


func _save() -> void:
	var data: Dictionary = state.week.to_dict()
	var copy: RefCounted = load("res://scripts/state/week_state.gd").new()
	copy.call("from_dict", JSON.parse_string(JSON.stringify(data)))
	check(int(copy.merchant.stars) == 5000, "o save guarda a banca")
	data.erase("merchant")
	copy.call("from_dict", data)
	check(copy.merchant.is_empty(), "save antigo começa do zero")
	state.week.merchant = {"asks": "estragado", "stars": 7}
	check(state.call("merchant_asks").size() == 2, "save estragado não trava a banca")


## Só pede o que a pessoa já consegue: abobrinha depende da semente, peixe grande de ter pescado um.
func _reach() -> void:
	open_at(15)
	var pantry: Dictionary = state.call("_merchant_pantry")
	check("batata" in pantry.ingredients and "peixe_grande" not in pantry.ingredients, "peixe grande só depois de pescar um")
	state.call("_count", "fish:fish_carp")
	check("peixe_grande" in state.call("_merchant_pantry").ingredients, "pescou: ele já pode pedir")
	check(("abobrinha" in state.call("_merchant_pantry").ingredients) == (state.progress.stat("buy:week_zucchini_seed") > 0), "abobrinha segue a semente")


func _wood() -> void:
	open_at(9)
	check(state.call("cart_order_ids").is_empty(), "sem bancada não há pedido de madeira")
	state.progress.claimed_quests["main_4_bench"] = true
	check(state.call("cart_order_ids") == ["cart_wood_sticks"], "depois da bancada vem a madeira")


## Um jogador que dá pratos sem pensar muito: usa o que já sabe da encomenda e varia o resto.
func _sim() -> void:
	for chapter: int in [4, 6, 8, 11, 16]:
		var made := [0, 0, 0, 0, 0, 0, 0, 0, 0]
		var solved: Array[int] = []
		var stars := [0, 0, 0, 0]
		var coins := 0
		var total := 0
		var fails := 0
		for run in 20:
			open_at(chapter)
			state.growth.taste_seed = run * 77 + 5
			state.progress.stats["cart_delivery"] = 1
			var rng := RandomNumberGenerator.new()
			rng.seed = run
			var start := int(state.coins)
			for step in 40:
				var pantry: Dictionary = state.call("_merchant_pantry")
				var closed: Dictionary = state.call("merchant_closed")
				if closed.is_empty(): fails += 1
				var pick := _choose(pantry, closed, rng)
				state.inventory.add(pick, 1)
				var before := int(state.call("merchant_level").level)
				var error: String = state.call("give_dish", pick)
				if error != "": print(error, pick); break
				total += 1
				var result: Dictionary = state.merchant_result
				if bool(result.closed.get("solved", false)):
					stars[int(result.closed.stars)] += 1
				var after := int(state.call("merchant_level").level)
				for level in range(before, after):
					made[level] += step + 1
			coins += int(state.coins) - start
		print("cap %d  pratos até os níveis 2..10: %s  encomendas por partida %.1f estrelas %s  moedas/prato %.1f  sem encomenda %d" % [
			chapter, made.map(func(sum: int) -> String: return "%.1f" % (sum / 20.0)), (stars[1] + stars[2] + stars[3]) / 20.0, stars, float(coins) / total, fails])


func _choose(pantry: Dictionary, closed: Dictionary, rng: RandomNumberGenerator) -> String:
	var known: Array = []
	var bad: Array = closed.get("misses", [])
	for lid: Dictionary in closed.get("lids", []):
		if lid.open: known.append(lid.id)
	if not bool(pantry.free):
		var options: Array[String] = []
		for id: String in db.recipes:
			if str(db.recipes[id].get("dish_type", "")) != "" and state.call("requirement_error", db.recipes[id].get("requirements", {})) == "":
				options.append(str(db.recipes[id].output))
		var best := options[rng.randi_range(0, options.size() - 1)]
		for id: String in options:
			var dish: Dictionary = state.call("dish_of_item", id)
			if known.size() == closed.get("lids", []).size() and known.all(func(k: String) -> bool: return k in dish.ingredients): return id
		return best
	for attempt in 200:
		var items := known.duplicate()
		var pool: Array = pantry.ingredients.filter(func(id: String) -> bool: return id not in bad and id not in items)
		var type_id: String = pantry.types[rng.randi_range(0, pantry.types.size() - 1)]
		var size := maxi(items.size(), int(dishes().call("max_count", type_id, state.call("content_day"))))
		while items.size() < size and not pool.is_empty():
			items.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
		if dishes().call("evaluate", type_id, items).state == "dish":
			return dishes().call("make_id", type_id, items, 1)
	return "puppy_mash"
