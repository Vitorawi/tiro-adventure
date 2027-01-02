extends SceneTree
## A caixa do Feirante (docs/plans/feirante): sempre dá para valer 6, aperta a cada nível, a dica conta um ingrediente e
## custa uma estrela, prato repetido vale menos, presente na caixa cheia e o mordedor uma vez só no nível 4.
## `-- --measure` mostra jeitos de fechar, tempo de montar e moedas por nível.

var failures := 0
var state: Node
var rules: GDScript
var dish_rules: GDScript


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Caixa do Feirante: " + message)


func _pantry(day: int) -> Dictionary:
	return {"have": dish_rules.call("available", day), "types": dish_rules.call("open_types", day), "day": day}


## Joga uma pilha de caixas só com as regras: toda caixa tem saída, e o número de jeitos desce com o nível.
func _levels() -> void:
	var days := [3, 7, 9, 11, 11, 12, 13, 14, 16, 16]
	var before := 1 << 20
	for level in range(1, 11):
		var rng := RandomNumberGenerator.new()
		var seen := {}
		var total := 0
		var slow := 0
		var pantry := _pantry(days[level - 1])
		var all: Array[int] = []
		for number in 12:
			rng.seed = hash("%d:%d" % [level, number])
			var start := Time.get_ticks_msec()
			var order: Dictionary = rules.call("order", level, pantry, seen, rng)
			slow = maxi(slow, Time.get_ticks_msec() - start)
			if order.is_empty():
				check(false, "nível %d não montou caixa" % level)
				return
			for key: String in order.forgot:
				seen.erase(key)
			var found: Variant = rules.call("plan", order, {}, {}, seen, int(pantry.day))
			check(found != null and (found as Array).size() == 3, "nível %d, caixa %d: tem saída valendo 6" % [level, number])
			check(int(order.ways) >= 1, "jeitos contados")
			all.append(int(order.ways))
			total += int(order.ways)
			for dish: Dictionary in found if found != null else []:
				seen[rules.call("key", dish.t, dish.it)] = number
			if order.one:
				check(order.limits.values().max() == 1, "um de cada")
		var mean := total / 12
		if "--measure" in OS.get_cmdline_user_args():
			print("nível %d: média %d jeitos %s, no máximo %d ms" % [level, mean, all, slow])
		check(mean <= before, "nível %d não pode ser mais folgado que o anterior (%d > %d)" % [level, mean, before])
		before = mean


## A primeira caixa aceita o que a pessoa acabou de inventar, seja o que for.
func _first() -> void:
	var pantry := _pantry(3)
	for type: String in pantry.types:
		for dish: Dictionary in rules.call("possible", type, {"cenoura": 2, "batata": 2, "abobora": 2, "aveia": 2}, 3):
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(str(dish.it))
			var order: Dictionary = rules.call("order", 1, pantry, {}, rng, [dish])
			check(type in order.types, "a primeira caixa pede %s" % type)
			check(rules.call("barred", order, {}, type, dish.it).is_empty(), "%s %s cabe na primeira caixa" % [type, dish.it])
			check(rules.call("plan", order, {type: dish.it}, {}, {}, 3) != null, "%s %s ainda deixa fechar com 6" % [type, dish.it])


func _item(dish: Dictionary) -> String:
	var id: String = dish_rules.call("make_id", dish.t, dish.it, 1)
	root.get_node("Database").ensure_dish(id)
	state.inventory.add(id)
	return id


## Um item de cada ingrediente do prato.
func _items(dish: Dictionary) -> Array:
	return dish.it.map(func(id: String) -> String: return str(dish_rules.call("ingredient", id)["items"][0]))


func _play() -> void:
	state.dev_jump_to_chapter(2)
	state.progress.seen["npc_intro:merchant"] = true
	check(state.box_open(), "a caixa chega no capítulo 3, depois da conversa")
	var view: Dictionary = state.box_view()
	check(view.level == 1 and view.worth == 6 and view.types.size() == 3 and not view.full, "a caixa começa no nível 1, valendo 6")
	check(view.limits.keys().all(func(id: String) -> bool: return id in ["cenoura", "batata", "abobora", "aveia"]), "só pede o que já existe: %s" % [view.limits])
	# Dica: conta um ingrediente e tira uma estrela; todas as dicas juntas ainda fecham a caixa.
	var tip: Dictionary = state.box_tip()
	check(tip.has("i") and state.box_view().worth == 6, "a primeira dica de todas é de graça")
	check(state.box_tip_price() == 1, "a próxima já custa uma estrela")
	var next: String = state._box_order().types.filter(func(type: String) -> bool: return type != tip.t and not state.box_made().has(type))[0]
	var cooking: Dictionary = state.box_tip_cooking(next, [])
	check(cooking.get("t") == next and state.box_view().worth == 5, "no Inventar a dica é do prato da vez e custa uma estrela")
	check(cooking.i in state.box_view().tips[next], "e fica acesa no papel do pedido")
	var guard := 0
	while state.box_tip().has("i") and guard < 12:
		guard += 1
	var tips := guard + 1  # a do Inventar mais estas; a primeira não contou
	var worth: int = state.box_view().worth
	check(worth == maxi(1, 6 - tips), "cada dica tira uma; nunca vale menos de 1: %d com %d dicas" % [worth, tips])
	var solution: Array = rules.call("plan", state.week.box.order, {}, state.week.box.tips, {}, 3)
	check(solution.size() == 3, "com todas as dicas a caixa ainda fecha")
	# Um lugar só no fogão: na primeira caixa prato nenhum faz esperar; depois dela valem os tempos de sempre.
	check(state.dish_plan(solution[0].t, _items(solution[0])).seconds == 0.0, "primeira caixa: prato pronto na hora")
	for dish: Dictionary in solution:
		var item := _item(dish)
		check(state.box_put(item) == "", "o prato entra")
		check(state.inventory.count(item) == 1, "enquanto a caixa está aberta o prato continua na geladeira")
	check(state.box_view().full, "três pratos fecham")
	state.box_take(str(solution[0].t))
	check(not state.box_view().full, "dá para tirar")
	check(state.box_send().has("error"), "incompleta não vai")
	check(state.box_send_error(true) == "", "com dois pratos dá para mandar assim mesmo")
	check(rules.call("worth", 0, 0, 1) == 4, "dois pratos novos valem 4 estrelas")
	state.box_put(dish_rules.call("make_id", solution[0].t, solution[0].it, 1))
	var coins: int = state.coins
	var sent: Dictionary = state.box_send()
	check(sent.stars == worth and state.coins == coins + int(sent.coins) and sent.coins > 0, "mandou: as estrelas que a caixa valia e as moedas")
	check(state.progress.stat("box_closed") == 1 and state.progress.stat("box_full") == 0, "contou a caixa")
	check(state.dish_plan(solution[0].t, _items(solution[0])).seconds >= 60.0, "depois da primeira, o tempo de sempre")
	# Repetido: o mesmo prato vale menos. Caixa cheia: presente.
	var closed := 0
	while state.box_level() < 4 and closed < 12:
		_full_box()
		closed += 1
	check(state.progress.stat("box_level") == 4 and closed <= 5, "nível 4 em %d caixas de 6" % closed)
	check(state.inventory.count("chew_ring") == 1, "o mordedor chega no nível 4")
	state.week.box.stars = rules.call("stars_at", 3)
	state.economy.granted.erase("box:4")
	_full_box()
	_full_box()
	check(state.box_level() == 4 and state.inventory.count("chew_ring") == 1, "o mordedor é um só")
	# Salvar e abrir de novo mantém a caixa aberta.
	var now: Dictionary = state.box_view()
	var again: Dictionary = JSON.parse_string(JSON.stringify(state.week.to_dict()))
	state.week.from_dict(again)
	check(JSON.stringify(state.box_view().limits) == JSON.stringify(now.limits) and state.box_view().n == now.n, "a caixa aberta fica guardada")


func _full_box() -> void:
	var box: Dictionary = state.week.box
	state.box_view()
	var solution: Array = rules.call("plan", box.order, {}, {}, box.get("seen", {}), int(box.order.day))
	for dish: Dictionary in solution:
		check(state.box_put(_item(dish)) == "", "prato da solução entra")
	var sent: Dictionary = state.box_send()
	check(sent.stars == 6 and not sent.gift.is_empty(), "três pratos novos sem dica: 6 estrelas e presente")
	var again := _item(solution[0])
	for shelf: Dictionary in state.box_shelf():
		if shelf.item == again:
			check(shelf.old, "o prato que já foi vale menos")
	state.inventory.remove(again, 1)
	check(not state.box_open_gift().is_empty() and state.box_open_gift().is_empty(), "o presente abre uma vez")
	if "--measure" in OS.get_cmdline_user_args():
		print("caixa %d (nível %d): %d moedas, prêmio %s" % [box.n, sent.level, sent.coins, sent.rewards])


func _run() -> void:
	state = root.get_node("GameState")
	rules = load("res://scripts/state/box_rules.gd")
	dish_rules = load("res://scripts/state/dish_rules.gd")
	root.get_node("SaveManager").set("enabled", false)
	check(root.get_node("Database").merchant_box_problems().is_empty(), str(root.get_node("Database").merchant_box_problems()))
	state.reset()
	state.unlimited_storage = true
	rules.set("search_msec", 700)
	_levels()
	rules.set("search_msec", 220)
	_first()
	_play()
	if failures == 0:
		print("BOX_TEST: PASS")
	else:
		print("BOX_TEST: FAIL (%d)" % failures)
	quit(failures)
