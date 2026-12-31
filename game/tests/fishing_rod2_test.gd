extends SceneTree
## Pesca, etapa 07: vara de molinete no Feirante, massa de milho, baú da lagoa, ensopado de peixe, Aventureiro,
## missões e encomenda. Relógio injetado (friend_clock) e sem SaveManager: nada toca o disco.
## --headless --path game -s res://tests/fishing_rod2_test.gd

const LakePlay := preload("res://tests/helpers/lake_play.gd")
const MOTOR := "res://scripts/state/lake_fishing.gd"
const T0 := 1900000000.0

var failures := 0
var state: Node
var db: Node
var original_loot: Array = []
var original_chance := 0.0


func _initialize() -> void:
	_run.call_deferred()
	create_timer(150).timeout.connect(func() -> void: quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("VARA2: " + message)


func _p() -> RefCounted:
	return state.get("progress")


func _f() -> RefCounted:
	return state.get("fishing")


func _inv() -> RefCounted:
	return state.get("inventory")


func _fresh(day: int = 1) -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	state.call("reset")
	if day > 1:
		state.call("dev_week_goto", day)
		state.call("dev_content_day", 6 if day == 3 else day)
	state.set("coins", 500)
	db.get("fishing").chest["loot"] = original_loot.duplicate(true)
	load(MOTOR).call("data").plan["chest_chance"] = original_chance


## Mercado liberado (capítulo 18 e Pesca nível 3), sem dar a vara.
func _market_open() -> void:
	state.call("dev_jump_to_chapter", 17)
	_f().xp = 100


func _row(id: String) -> Dictionary:
	for row: Dictionary in state.call("growth_info").requirements:
		if str(row.id) == id:
			return row
	return {}


func _frames(n: int = 3) -> void:
	for i in n:
		await process_frame


func _find(node: Node, node_name: String) -> Node:
	return node.find_child(node_name, true, false)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	Motion.reduced = true
	original_loot = db.get("fishing").chest.loot.duplicate(true)
	original_chance = float(load(MOTOR).call("data").plan.chest_chance)
	_shop()
	_baits_and_rods()
	_chest()
	_stew_and_growth()
	_story()
	await _screen()
	print("FISHING ROD2 TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# 1/2. Pacote da vara: invisível antes, visível depois, cobra 180 + 4 fibras e entrega a vara uma vez.
func _shop() -> void:
	_fresh()
	var pack: Dictionary = db.get("progression").shop_items.reel_rod_pack
	check(pack.rods == ["reel_rod"] and int(pack.price) == 180 and int(pack.materials.fiber) == 4 and int(pack.max) == 1, "1: dados do pacote")
	check(str(pack.shop) == "market" and int(pack.requirements.chapter) == 18 and int(pack.requirements.fishing_level) == 3, "1: Feirante, capítulo 18 e pesca 3")
	check(state.call("shop_item_locked", "reel_rod_pack") != "", "1: bloqueado no começo")
	state.call("dev_jump_to_chapter", 17)
	check(state.call("shop_item_locked", "reel_rod_pack") != "", "1: sem pesca nível 3 ainda bloqueado")
	check(state.call("shop_item_locked", "reel_rod_pack") == "Pesca nível 3", "1: motivo 'Pesca nível 3': " + str(state.call("shop_item_locked", "reel_rod_pack")))
	_f().xp = 100
	check(state.call("shop_item_locked", "reel_rod_pack") == "", "1: capítulo 5 + nível 3 libera")
	_fresh()
	_f().xp = 100
	check(state.call("shop_item_locked", "reel_rod_pack") != "", "1: nível 3 sem o capítulo continua bloqueado")
	_market_open()
	state.call("give_rod", "bamboo_rod")
	check(not state.call("shop_items", "market").is_empty() and "reel_rod_pack" in state.call("shop_items", "market"), "1: o Feirante lista o pacote")
	state.set("coins", 100)
	_inv().add("fiber", 4)
	check(state.call("buy_shop_item_error", "reel_rod_pack").begins_with("Faltam"), "1: sem moedas: " + str(state.call("buy_shop_item_error", "reel_rod_pack")))
	state.set("coins", 500)
	_inv().remove("fiber", 4)
	check(state.call("buy_shop_item_error", "reel_rod_pack").begins_with("Falta"), "1: sem fibras: " + str(state.call("buy_shop_item_error", "reel_rod_pack")))
	check(state.get("coins") == 500 and not _f().has_rod("reel_rod"), "1: erro não cobra nem entrega")
	_inv().add("fiber", 5)
	check(int(state.call("shop_max_qty", "reel_rod_pack")) == 1, "1: dá para comprar 1")
	check(state.call("buy_shop_item", "reel_rod_pack") == "", "1: compra")
	check(state.get("coins") == 320 and _inv().count("fiber") == 1, "1: cobra 180 + 4 fibras")
	check(_f().has_rod("reel_rod") and _p().stat("rod:reel_rod") == 1 and _p().stat("buy:reel_rod_pack") == 1, "1: dá a vara e conta")
	check(state.call("buy_shop_item_error", "reel_rod_pack") == "Você já tem", "2: comprar de novo: Você já tem")
	check(int(state.call("shop_max_qty", "reel_rod_pack")) == 0, "2: máximo 0 depois de ter a vara")
	check(state.call("buy_shop_item", "reel_rod_pack") != "" and state.get("coins") == 320, "2: segunda compra não cobra")
	check(db.call("shop_problems").is_empty(), "1: shop_problems vazio: " + str(db.call("shop_problems")))


# 3/4. A isca escolhe o grupo de peixes; a massa pede a vara de molinete.
func _baits_and_rods() -> void:
	_fresh(3)
	state.call("dev_give_rod", "bamboo_rod")
	_inv().add("bait_dough", 2)
	check(state.call("choose_bait", "bait_dough") != "", "3: a vara de bambu não aceita massa")
	state.call("dev_give_rod", "reel_rod")
	check(state.call("choose_bait", "bait_dough") == "" and state.call("lake_cast_error", "") == "", "3: o molinete aceita massa")
	_f().places.assign(["juncos", "toca", "meio", "pedras"])  # as estrelas guardam a parte funda do Meio
	var seen := {}
	for n in 60:
		_inv().add("bait_dough", 1)
		state.set("test_time", T0 + 100.0 * n)
		var plan: Dictionary = state.call("start_lake_cast", "")
		for row: Dictionary in LakePlay.near(state, plan):
			if not bool(row.legend):
				seen[str(row.id)] = true
		state.call("cancel_lake")
	for id: String in ["fish_carp", "fish_pacu", "fish_tambaqui"]:
		check(seen.has(id), "3: a massa traz " + id)
	for id: String in seen:
		check(str(db.get("fishing").fish[id].bait) == "bait_dough", "3: com massa só morde quem gosta dela: " + id)


func _catch_chest(bait: String, caught: bool, chest: bool) -> Dictionary:
	_inv().add(bait, 2)
	var out: Dictionary = LakePlay.fish(state, {"bait": bait, "chest": chest, "force": {"caught": caught}})
	check(str(out.error) == "", "5: pescaria (%s): %s" % [bait, str(out.error)])
	if str(out.error) != "":
		out["chest"] = {}
	return out


# 5/6. Baú de vara: só da vara de molinete para cima, só com o peixe pego, pago uma vez.
func _chest() -> void:
	var motor: Dictionary = load(MOTOR).call("data")
	_fresh(3)
	motor.plan["chest_chance"] = 1.0
	state.call("dev_give_rod", "reel_rod")
	var coins_before: int = state.get("coins")
	var out := _catch_chest("bait_dough", true, true)
	check(str(out.error) == "" and not (out.chest as Dictionary).is_empty() and _p().stat("fish_chest") == 1, "5: baú pego com o peixe: " + str(out.get("chest")))
	check(state.get("coins") > coins_before or _inv().count("bolt") + _inv().count("carrot") + _inv().count("bait_lure") > 0, "5: o prêmio chegou")
	check(state.call("lake_finish") == {}, "5: o mesmo baú não paga duas vezes")
	out = _catch_chest("bait_dough", false, true)
	check(not (out.chest as Dictionary).is_empty() and _p().stat("fish_chest") == 2, "5: o baú pego na água fica, mesmo se o peixe escapar")
	out = _catch_chest("bait_dough", true, false)
	check((out.chest as Dictionary).is_empty() and _p().stat("fish_chest") == 2, "5: sem pegar a bolha não há baú")
	state.get("fishing").rods = ["bamboo_rod"] as Array[String]
	out = _catch_chest("bait_worm", true, true)
	check((out.chest as Dictionary).is_empty(), "5: vara 1 não vê baú")
	_fresh(3)
	motor.plan["chest_chance"] = 1.0
	state.call("give_rod", "reel_rod")  # tutorial ainda aberto
	out = _catch_chest("bait_worm", true, true)
	check((out.chest as Dictionary).is_empty(), "5: nunca no tutorial")

	# 6. Sem espaço: o item do baú vira recibo em 'Presentes para guardar'.
	_fresh(3)
	motor.plan["chest_chance"] = 1.0
	db.get("fishing").chest["loot"] = [{"weight": 1, "items": {"carrot": 3}}]
	state.call("dev_give_rod", "reel_rod")
	var depot := str(state.call("storage_of", "carrot"))
	_inv().add("carrot", int(state.call("storage_space", depot)))
	out = _catch_chest("bait_dough", true, true)
	var id := ""
	for key: String in state.get("economy").pending:
		if key.begins_with("fish_chest:"):
			id = key
	check(str(out.error) == "" and id != "", "6: o que não coube virou recibo " + str(out))
	if id != "":
		check(int(state.get("economy").pending[id].items.carrot) == 3, "6: recibo guarda as 3 cenouras")
	check(str(state.call("_receipt_label", "fish_chest:1")) != "", "6: recibo tem nome")


# 7. Ensopado de peixe e o Aventureiro.
func _stew_and_growth() -> void:
	_fresh()
	var recipes: Dictionary = db.get("recipes")
	for pair: Array in [["fish_stew_carp", "fish_carp"], ["fish_stew_pacu", "fish_pacu"], ["fish_stew_tambaqui", "fish_tambaqui"]]:
		var r: Dictionary = recipes[pair[0]]
		check(str(r.output) == "fish_stew" and int(r.qty) == 2 and int(r.seconds) == 480 and str(r.station) == "stove", "7: " + str(pair[0]) + " dados")
		check(_same(r.inputs, {pair[1]: 1, "carrot": 1, "potato": 1}), "7: " + str(pair[0]) + " ingredientes")
		check(str(r.requirements.rod) == "reel_rod", "7: " + str(pair[0]) + " pede o molinete")
	var dough: Dictionary = recipes.bait_dough
	check(_same(dough.inputs, {"corn": 2}) and int(dough.qty) == 4 and int(dough.seconds) == 300 and str(dough.requirements.rod) == "reel_rod", "7: massa de milho 2 → 4 em 5 min")
	var stew: Dictionary = db.get("items").fish_stew
	check(str(stew.category) == "food" and str(stew.storage) == "fridge" and int(stew.sell_price) == 35, "7: item fish_stew")
	check(int(stew.feed.hunger) == 45 and int(stew.feed.energy) == 15 and stew.growth.phases == ["explorer", "young"], "7: feed e fases")
	# Cozinhar de verdade com cada peixe.
	state.call("dev_grant_upgrade", "stove")
	state.call("dev_give_rod", "reel_rod")
	for pair: Array in [["fish_stew_carp", "fish_carp"], ["fish_stew_pacu", "fish_pacu"], ["fish_stew_tambaqui", "fish_tambaqui"]]:
		_inv().add(pair[1], 1)
		_inv().add("carrot", 1)
		_inv().add("potato", 1)
		var before: int = _inv().count("fish_stew")
		check(state.call("cook", pair[0]) == "", "7: cozinhar " + str(pair[0]) + ": " + str(state.call("cook_error", pair[0])))
		state.call("dev_finish_timers")
		state.call("collect", "stove")
		check(_inv().count("fish_stew") == before + 2, "7: " + str(pair[0]) + " entrega 2 ensopados")
	check(_p().stat("produce:fish_stew") >= 3, "7: conta produce:fish_stew")
	# Aventureiro: dois ensopados, Corpo intacto.
	_fresh()
	state.growth.phase = "teething"
	var row := _row("fish_meal")
	check(not row.is_empty() and int(row.need) == 1 and str(row.item) == "fish_stew", "7: o Aventureiro pede 1 ensopado (Praça e mata)")
	var meals := _row("meals")
	check(not meals.is_empty() and int(meals.need) == 3, "7: a ração de crescimento continua pedindo 3")
	check(not row.has("body_level") or int(row.get("body_level", 0)) == 0, "7: o ensopado não leva Corpo")
	state.call("dev_complete_growth_reqs")
	state.growth.done["explorer"]["fish_meal"] = false
	check(str(state.call("grow_error")).contains("Ensopado"), "7: falta o ensopado: " + str(state.call("grow_error")))
	var body_before: int = state.growth.body_level
	for i in 2:
		_inv().add("fish_stew", 1)
		state.dog.needs["hunger"] = 10.0
		check(state.call("feed", "fish_stew"), "7: dar o ensopado %d" % i)
	check(bool(_row("fish_meal").done), "7: 2 ensopados cumprem o passo")
	check(state.growth.body_level == body_before, "7: o Corpo não mudou")
	check(_p().stat("feed:fish_stew") == 2, "7: conta feed:fish_stew")


# 8. Missões e encomenda.
func _story() -> void:
	var q: Dictionary = db.get("quests")
	var vara: Dictionary = q.merchant_fishing
	check(str(vara.line) == "angling" and str(vara.npc) == "bloblo" and str(vara.goals[0].key) == "rod:reel_rod", "8: merchant_fishing compra a vara")
	check(vara.requirements.quests == ["cart_crate"], "8: merchant_fishing vem depois do caixote da carroça (Praça e mata, capítulo 15)")
	check(int(vara.rewards.coins) == 20 and int(vara.rewards.items.bait_dough) == 4, "8: prêmio 20 moedas + 4 massas")
	check(str(vara.go.place) == "recipe:reel_rod" and str(vara.go.spot) == "workbench", "8: Ir leva à receita da vara na bancada (a vara de molinete ainda é do pacote da Vila até a etapa da bancada)")
	check(str(q.merchant_regular.get("line")) == "merchant", "8: a linha do Feirante continua livre (sem travar o comércio)")
	var carp: Dictionary = q.bloblo_carp
	check(str(carp.npc) == "bloblo" and str(carp.goals[0].key) == "fish:fish_carp" and int(carp.rewards.coins) == 25, "8: bloblo_carp")
	check(carp.requirements.quests.has("merchant_fishing"), "8: a carpa vem depois da vara")
	var stew: Dictionary = q.lais_fish_stew
	check(str(stew.kind) == "main" and int(stew.chapter) == 16, "8: lais_fish_stew é do capítulo 16 (Praça e mata)")
	check(int(stew.chapter) < int(q.growth_6_explorer.chapter) and int(stew.order) > int(q.farm_milk_porridge.order), "8: depois do mingau e antes do crescer do Aventureiro")
	check(str(stew.goals[0].key) == "produce:fish_stew" and str(stew.goals[1].key) == "feed:fish_stew", "8: objetivos com os contadores reais")
	check(bool(stew.goals[0].fresh) and bool(stew.goals[1].fresh) and int(stew.rewards.coins) == 20, "8: fresh e 20 moedas (tabela da etapa 03)")
	var orders: Dictionary = db.get("progression").orders
	var lunch: Dictionary = orders.lais_fish_lunch
	check(_same(lunch.inputs, {"fish_pacu": 2, "fish_stew": 1}) and int(lunch.rewards.coins) == 90 and str(lunch.customer) == "lais", "8: encomenda Peixe para o almoço")
	_fresh()
	state.call("dev_grant_upgrade", "stove")
	_inv().add("fish_pacu", 2)
	_inv().add("fish_stew", 1)
	check(state.call("order_error", "lais_fish_lunch") != "", "8: sem a vara, a encomenda não aparece")
	state.call("dev_give_rod", "reel_rod")
	check(state.call("order_error", "lais_fish_lunch") == "", "8: com o molinete dá para entregar: " + str(state.call("order_error", "lais_fish_lunch")))
	var coins_before: int = state.get("coins")
	check(state.call("fulfill_order", "lais_fish_lunch") == "", "8: entrega")
	check(state.get("coins") == coins_before + 90 and _p().stat("order:lais_fish_lunch") == 1, "8: 90 moedas e contador")
	check(_inv().count("fish_pacu") == 0 and _inv().count("fish_stew") == 0, "8: consome os ingredientes")
	# Contadores das missões vindos das ações reais.
	_fresh()
	_market_open()
	state.call("give_rod", "bamboo_rod")
	_inv().add("fiber", 4)
	state.call("buy_shop_item", "reel_rod_pack")
	check(_p().stat("rod:reel_rod") >= 1, "8: comprar a vara cumpre merchant_fishing")
	state.call("_count", "fish:fish_carp")
	check(_p().stat("fish:fish_carp") >= 1, "8: pegar a carpa cumpre bloblo_carp")


## Feirante: o pacote da vara aparece na aba Comprar, com ícone da vara e sem "×N".
func _screen() -> void:
	_fresh()
	_market_open()
	state.call("give_rod", "bamboo_rod")
	var sell_ui: Script = load("res://scripts/ui/sell_ui.gd")
	sell_ui.set("last_tab", "buy")
	sell_ui.set("open_pack", "reel_rod_pack")
	sell_ui.set("open_tab", "buy")
	var live: Control = sell_ui.call("build", "village")
	root.add_child(live)
	await _frames(4)
	var card := _find(live, "Buy_reel_rod_pack") as Button
	check(card != null, "9: o Feirante mostra o pacote da vara")
	if card != null:
		check(not bool(card.get_meta("locked")), "9: pacote liberado")
		check(_find(card, "Pack") == null, "9: vara não mostra ×N")
		check(_find(card, "Picture") != null and (_find(card, "Picture") as TextureRect).texture != null, "9: ícone da vara")
	var buy := _find(live, "Locked_BuyItem")
	check(buy != null, "9: sem moedas/fibras o botão é bloqueado: " + str(state.call("buy_shop_item_error", "reel_rod_pack")))
	live.queue_free()
	await _frames()
	state.set("coins", 500)
	_inv().add("fiber", 4)
	var live2: Control = sell_ui.call("build", "village")
	root.add_child(live2)
	await _frames(4)
	(_find(live2, "Buy_reel_rod_pack") as Button).pressed.emit()
	await _frames(4)
	check(_find(live2, "BuyItem") != null, "9: com tudo em mãos o botão Comprar aparece")
	(_find(live2, "BuyItem") as Button).pressed.emit()
	await _frames(4)
	check(state.call("has_rod", "reel_rod") if state.has_method("has_rod") else _f().has_rod("reel_rod"), "9: Comprar entrega a vara")
	live2.queue_free()
	await _frames()


func _advance(seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)


## Compara dicionários de quantidades ignorando int × float (o JSON entrega números reais).
func _same(actual: Dictionary, expected: Dictionary) -> bool:
	if actual.size() != expected.size():
		return false
	for key: Variant in expected:
		if not actual.has(key) or int(actual[key]) != int(expected[key]):
			return false
	return true
