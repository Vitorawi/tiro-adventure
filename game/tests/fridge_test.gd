extends SceneTree
## Etapa 06 do plano de economia: a despensa ligada à cozinha (Despensa → Geladeira).
## Cobre: capacidades 12/24/40/64, preço e requisito da geladeira, classificação dos itens, cozinha inicial
## inteira num jogo novo, lote que não cabe (sem XP nem contador), saldo pós-entrega das missões, alimentar
## libera espaço, snapshot de comida pendente, farinha/leite, presente de nível com a despensa cheia e persistência atual.
## --headless --path game -s res://tests/fridge_test.gd

var failures := 0
var state: Node
var database: Node
var toasts: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FRIDGE: " + message)


func _inv(id: String) -> int:
	return int(state.get("inventory").count(id))


func _progress() -> Object:
	return state.get("progress")


## Jogo novo logo depois de conhecer a vovó: sítio aberto, sem geladeira nem fogão.
func _fresh() -> void:
	state.call("reset")
	state.set("unlimited_storage", false)
	state.get("inventory").counts.clear()
	_progress().owned["farm"] = true
	state.set("unlocked_plots", 4)
	state.call("_ensure_plots")


func _materials(upgrade: Dictionary) -> String:
	var keys: Array = (upgrade.get("materials", {}) as Dictionary).keys()
	keys.sort()
	var text := ""
	for key: String in keys:
		text += "%s%d" % [key, int(upgrade.materials[key])]
	return text


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	database = root.get_node("Database")
	root.get_node("Events").toast_requested.connect(func(text: String) -> void: toasts.append(text))
	_capacities()
	_classification()
	_kitchen_from_scratch()
	_batch_does_not_fit()
	_quest_balance()
	_feeding_frees_space()
	_pending_snapshot()
	_flour_and_milk()
	_level_gift_full()
	print("FRIDGE TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# --- capacidades e dados ------------------------------------------------------------------------------

func _capacities() -> void:
	_fresh()
	check(bool(state.call("storage_active", "fridge")), "jogo novo: a despensa já limita")
	check(int(state.call("storage_capacity", "fridge")) == 12, "provisório = 12")
	check(state.call("storage_name", "fridge") == "Despensa", "nome antes da geladeira")
	check(int(state.call("storage_floor", "fridge")) == 0, "jogo novo não tem piso legado")
	_progress().owned["fridge"] = true
	check(int(state.call("storage_capacity", "fridge")) == 24 and state.call("storage_name", "fridge") == "Geladeira", "geladeira = 24 e nome novo")
	_progress().owned["fridge_2"] = true
	check(int(state.call("storage_capacity", "fridge")) == 40, "fridge_2 = 40")
	_progress().owned["fridge_3"] = true
	check(int(state.call("storage_capacity", "fridge")) == 64, "fridge_3 = 64")
	state.call("_changed")
	check(int(state.call("storage_floor", "fridge")) == 0, "comprar não cria piso legado")
	var upgrades: Dictionary = database.get("progression").upgrades
	check(int(upgrades.fridge_2.storage_capacity) == 16 and int(upgrades.fridge_3.storage_capacity) == 24, "ampliações somam só a diferença (16 e 24)")
	check(int(upgrades.fridge_2.cost) == 120 and _materials(upgrades.fridge_2) == "", "fridge_2: 120 moedas, sem material")
	check(int(upgrades.fridge_3.cost) == 240 and _materials(upgrades.fridge_3) == "bolt1brick2plank4", "fridge_3: 240, tábua 4, tijolo 2, parafuso 1")
	check(int(upgrades.fridge_2.requirements.story_day) == 6 and upgrades.fridge_2.requirements.owned == ["fridge"], "fridge_2: capítulo 6 + geladeira")
	check(upgrades.fridge_3.requirements.quests == ["own_business"] and upgrades.fridge_3.requirements.owned == ["fridge_2"], "fridge_3: negócio + fridge_2")
	check(upgrades.has("fridge_4") and not upgrades.fridge_3.materials.has("iron_band"), "o _3 não pede aro; o _4 é da etapa 18")
	var fridge: Dictionary = upgrades.fridge
	check(int(fridge.cost) == 40 and not fridge.has("materials") and fridge.requirements.quests == ["first_meal"], "geladeira: 40 moedas, sem material, capítulo 2 (first_meal)")
	check(not upgrades.stove.requirements.has("owned") and int(upgrades.stove.cost) == 0 and upgrades.stove.materials.stove_gift == 1, "o fogão é o presente da vovó (F03), sem geladeira")
	var main: Dictionary = database.get("quests")
	check(int(main.lais_first_crops.rewards.items.stove_gift) == 1 and main.first_kitchen.goals[0].key == "together:puppy_mash", "A primeira horta entrega o fogãozinho para a papinha")
	var preview: Dictionary = state.call("storage_upgrade_preview", "fridge_2")
	check(int(preview.depot == "fridge") == 1, "prévia aponta a geladeira")
	# Armazém (etapa 07) e baú (etapa 08) já limitam, cada um com a própria capacidade.
	_fresh()
	check(bool(state.call("storage_active", "chest")) and int(state.call("storage_capacity", "chest")) == 12, "o baú tem a sacola de 12")


# --- classificação -------------------------------------------------------------------------------------

func _classification() -> void:
	_fresh()
	for id: String in ["carrot_snack", "pumpkin_mash", "vegetable_soup", "apple_biscuit", "cheese", "strawberry_pop", "strawberry_juice", "mashed_potato", "sweet_potato_chips", "mint_snack", "egg", "milk", "flour"]:
		check(state.call("storage_of", id) == "fridge", "%s mora na geladeira" % id)
	for id: String in ["dog_food", "bolt", "iron_band", "bed_gift", "map_piece_1"]:
		check(state.call("storage_of", id) == "", "%s é isento" % id)
	for id: String in ["herbs", "blueberry", "apple", "carrot"]:
		check(state.call("storage_of", id) == "silo", "%s continua no silo" % id)
	# Cada item pertence a um depósito só (a pergunta é por id, nunca duas contas).
	var counted := 0
	for id: String in database.get("items"):
		var depots := 0
		for depot: String in database.get("progression").storage:
			if state.call("storage_of", id) == depot:
				depots += 1
		counted += depots
		check(depots <= 1, "%s conta em um depósito só" % id)
	check(counted > 0, "há itens classificados")
	# Os alimentos estão classificados de forma explícita no JSON (não só pela categoria).
	for id: String in database.get("items"):
		var item: Dictionary = database.get("items")[id]
		if str(item.get("category", "")) == "food" and id != "dog_food":
			check(str(item.get("storage", "")) == "fridge", "%s tem storage explícito" % id)


# --- cozinha inicial inteira ----------------------------------------------------------------------------

func _ready_all(station_id: String) -> void:
	for entry: Dictionary in state.call("station", station_id).queue:
		entry["ready_at"] = 0.0


func _kitchen_from_scratch() -> void:
	_fresh()
	# Sem geladeira e sem fogão: comprar na ordem do jogo, sem ferramentas de dev além de concluir a missão.
	state.set("coins", 40 + 60 + 40)
	check(state.call("upgrade_error", "fridge") != "", "geladeira espera first_meal")
	state.call("dev_complete_quest", "first_meal")
	state.get("progress").owned["stove"] = true  # o fogãozinho da vovó já foi colocado (passo 12)
	state.get("inventory").counts.erase("puppy_mash")  # a papinha da caixinha (Ato 1) não conta no teste da despensa
	check(state.call("upgrade_error", "fridge") == "", "first_meal libera a geladeira")
	# Inventário 12 → 24: com a despensa cheia, comprar amplia sem perder nada.
	state.get("inventory").add("carrot_snack", 12)
	check(state.call("storage_error", {"carrot_snack": 1}) != "", "12 cheio na despensa")
	var coins := int(state.get("coins"))
	check(state.call("buy_upgrade", "fridge") == "" and int(state.get("coins")) == coins - 40, "geladeira por 40, sem material")
	check(_inv("carrot_snack") == 12 and int(state.call("storage_capacity", "fridge")) == 24 and int(state.call("storage_space", "fridge")) == 12, "comprar cheio: 12 → 24 sem perder itens")
	state.get("inventory").remove("carrot_snack", 12)
	# Fogão e o primeiro petisco: tudo pelas ações reais.
	check(state.call("has_upgrade", "stove"), "o fogão da vovó está colocado")
	state.get("inventory").add("carrot", 4)
	check(state.call("cook", "carrot_snack") == "", "primeiro lote de petisco")
	_ready_all("stove")
	check(int((state.call("collect", "stove") as Dictionary).get("carrot_snack", 0)) == 1, "coleta o primeiro petisco")
	check(state.call("cook", "carrot_snack") == "", "segundo lote de petisco")
	_ready_all("stove")
	check(int((state.call("collect", "stove") as Dictionary).get("carrot_snack", 0)) == 1 and _inv("carrot_snack") == 2, "coleta o segundo petisco")
	check(state.call("cook_error", "vegetable_soup") != "", "sopa pede ingredientes (cozinha segue acessível)")
	state.get("inventory").add("carrot", 2)
	state.get("inventory").add("potato", 1)
	check(state.call("cook", "vegetable_soup") == "", "sopa de legumes")
	_ready_all("stove")
	check(int((state.call("collect", "stove") as Dictionary).get("vegetable_soup", 0)) == 1, "coleta a sopa")


# --- lote que não cabe ------------------------------------------------------------------------------------

func _batch_does_not_fit() -> void:
	_fresh()
	state.get("progress").owned["fridge"] = true
	state.get("progress").owned["stove"] = true
	state.get("progress").owned["workbench"] = true
	state.get("inventory").add("carrot_snack", 23)  # 23/24: sobra 1 vaga
	state.get("inventory").add("apple", 2)
	state.get("inventory").add("carrot_snack", 1)  # precisa de 1 para a receita: 24/24
	check(state.call("cook", "apple_biscuit") == "", "biscoito começa (gasta ingredientes)")
	check(_inv("carrot_snack") == 23, "o petisco foi usado (23/24)")
	_ready_all("stove")
	var cooking := int(_progress().skills.get("cooking", 0))
	var produced := int(_progress().stat("produce"))
	var xp := int(state.get("player_xp")) if state.get("player_xp") != null else 0
	toasts.clear()
	var got: Dictionary = state.call("collect", "stove")
	check(int(got.get("apple_biscuit", 0)) == 1 and _inv("apple_biscuit") == 1, "lote de 2 em 1 vaga: entra 1")
	var queue: Array = state.call("station", "stove").queue
	check(queue.size() == 1 and bool(queue[0].job.get("partial", false)) and int(queue[0].job.qty) == 1, "o resto continua como lote pronto na fila")
	var cooking_first := int(_progress().skills.get("cooking", 0))
	check(cooking_first > cooking, "o XP de habilidade do lote saiu na primeira retirada")
	check(int(_progress().stat("produce")) == produced + 1, "a produção conta o que entrou")
	check(toasts.size() == 1 and str(toasts[0]).begins_with("Pegou 1 de 2"), "um aviso curto da retirada parcial (%s)" % str(toasts))
	# Geladeira cheia de novo: nada entra e nada muda.
	toasts.clear()
	got = state.call("collect", "stove")
	check(got.is_empty() and _inv("apple_biscuit") == 1 and state.call("station", "stove").queue.size() == 1, "sem nenhum lugar nada entra")
	check(toasts.size() == 1 and toasts[0] == "Geladeira sem espaço", "um aviso com o motivo (%s)" % str(toasts))
	# Liberar espaço (vender não é automático): o jogador usa um petisco e o resto entra.
	state.get("inventory").remove("carrot_snack", 1)
	got = state.call("collect", "stove")
	check(int(got.get("apple_biscuit", 0)) == 1 and _inv("apple_biscuit") == 2, "com espaço, o resto entra")
	check(int(_progress().stat("produce")) == produced + 2 and int(_progress().skills.get("cooking", 0)) == cooking_first, "o lote não pagou XP de novo")
	# Nada de vender nem iniciar receita sozinho para abrir espaço.
	check(_inv("carrot_snack") == 22, "nada foi vendido nem gasto sozinho")


# --- missões que entregam comida --------------------------------------------------------------------------

func _quest_balance() -> void:
	_fresh()
	state.get("progress").owned["fridge"] = true
	var quests: Dictionary = database.get("quests")
	quests["__fr_quest"] = {"kind": "side", "name": "x", "goals": [{"type": "deliver", "key": "carrot_snack", "target": 2}], "rewards": {"items": {"cheese": 3}}, "requirements": {}, "requires": []}
	state.get("inventory").add("carrot_snack", 22)
	state.get("inventory").add("egg", 2)  # 24/24
	# Missões novas (M1): o prêmio nunca bloqueia por espaço. A entrega sai primeiro e abre 2 vagas; o que ainda não
	# coube espera em "Presentes para guardar" e entra sozinho quando abre lugar.
	check(state.call("quest_error", "__fr_quest") == "", "geladeira cheia não bloqueia a entrega")
	check(state.call("claim_quest", "__fr_quest") == "" and _inv("carrot_snack") == 20 and _inv("cheese") == 2, "entrega 2 e guarda os 2 queijos que cabem")
	check(int(state.call("storage_space", "fridge")) == 0 and int(state.call("storage_excess", "fridge")) == 0, "a geladeira não passa do limite")
	check(int(state.get("economy").pending.get("quest:__fr_quest", {}).get("items", {}).get("cheese", 0)) == 1, "o 3º queijo espera em Presentes para guardar")
	check(state.call("claim_quest", "__fr_quest") != "" and _inv("carrot_snack") == 20 and _inv("cheese") == 2, "não entrega nem paga duas vezes")
	state.get("inventory").remove("egg", 1)
	state.call("_auto_store_baggage")
	check(_inv("cheese") == 3 and state.get("economy").pending.is_empty(), "com 1 vaga o queijo que faltava entra sozinho")
	# Com 1 vaga desde o começo, tudo cabe na hora e nada fica esperando.
	quests["__fr_quest_2"] = (quests["__fr_quest"] as Dictionary).duplicate(true)
	state.get("inventory").remove("cheese", 1)
	check(state.call("claim_quest", "__fr_quest_2") == "" and _inv("carrot_snack") == 18 and _inv("cheese") == 5 and state.get("economy").pending.is_empty(), "entrega 2 e recebe 3 cabe com 1 vaga")
	quests.erase("__fr_quest")
	quests.erase("__fr_quest_2")


# --- alimentar libera espaço ------------------------------------------------------------------------------

func _feeding_frees_space() -> void:
	_fresh()
	state.get("inventory").add("carrot_snack", 12)  # despensa cheia, sem geladeira
	check(state.call("storage_error", {"carrot_snack": 1}) != "", "despensa cheia")
	check(bool(state.call("feed", "carrot_snack")) and _inv("carrot_snack") == 11, "alimentar tira o item")
	check(state.call("storage_error", {"carrot_snack": 1}) == "", "e libera a vaga")
	# O Tiro continua comendo mesmo acima do teto.
	_fresh()
	state.get("inventory").add("carrot_snack", 40)
	check(int(state.call("storage_excess", "fridge")) == 28 and bool(state.call("feed", "carrot_snack")), "estoque acima do teto não impede alimentar")


# --- snapshot de comida pendente --------------------------------------------------------------------------

func _pending_snapshot() -> void:
	_fresh()
	state.get("progress").owned["fridge"] = true
	state.get("progress").owned["stove"] = true
	state.get("inventory").add("carrot", 2)
	check(state.call("cook", "carrot_snack") == "", "começa o petisco")
	var recipes: Dictionary = database.get("recipes")
	var saved: Dictionary = (recipes.carrot_snack as Dictionary).duplicate(true)
	recipes.carrot_snack["output"] = "cheese"
	recipes.carrot_snack["qty"] = 5
	_ready_all("stove")
	state.call("from_dict", JSON.parse_string(JSON.stringify(state.call("to_dict"))))
	var got: Dictionary = state.call("collect", "stove")
	check(int(got.get("carrot_snack", 0)) == 1 and _inv("cheese") == 0, "o lote pendente mantém a saída de quando começou")
	recipes.carrot_snack = saved


# --- farinha e leite ---------------------------------------------------------------------------------------

func _flour_and_milk() -> void:
	_fresh()
	state.call("dev_unlock_everything")
	for upgrade: String in ["fridge", "fridge_2", "fridge_3", "fridge_4", "fridge_5"]:
		state.get("progress").owned.erase(upgrade)
	state.get("economy").storage_floor.clear()
	state.get("inventory").counts.clear()
	var recipes: Dictionary = database.get("recipes")
	for recipe_id: String in ["flour", "milk", "eggs", "cheese"]:
		var output := str(recipes[recipe_id].output)
		check(state.call("storage_of", output) == "fridge", "%s sai na geladeira" % output)
	_progress().owned["fridge"] = true
	_progress().owned["mill"] = true
	state.get("inventory").add("egg", 23)  # 23/24
	state.get("inventory").add("wheat", 3)
	check(state.call("cook_error", "flour") == "", "farinha começa")
	check(state.call("cook", "flour") == "", "farinha começa de verdade")
	_ready_all("mill")
	state.get("inventory").add("milk", 1)  # 24/24
	var got: Dictionary = state.call("collect", "mill")
	check(got.is_empty() and state.call("station", "mill").queue.size() == 1, "farinha espera sem espaço")
	state.get("inventory").remove("egg", 2)
	got = state.call("collect", "mill")
	check(int(got.get("flour", 0)) >= 1, "farinha entra quando abre espaço")
	check(state.call("storage_error", {"milk": 1}) != "", "leite divide a mesma geladeira")


# --- presente de nível ---------------------------------------------------------------------------------------

func _level_gift_full() -> void:
	_fresh()
	state.get("inventory").add("carrot_snack", 12)  # despensa cheia
	var coins := int(state.get("coins"))
	var reward := {"coins": 20, "items": {"carrot_snack": 2}}
	state.call("_grant_automatic", "level:4", reward)
	state.call("_grant_automatic", "level:4", reward)
	check(int(state.get("coins")) == coins + 20, "moedas do nível pagas uma vez")
	check(_inv("carrot_snack") == 12 and int(state.call("pending_reward_total")) == 2, "a comida espera no recibo")
	check(str(state.call("pending_reward_hint")).contains("Despensa"), "o aviso fala em Despensa (%s)" % str(state.call("pending_reward_hint")))
	state.get("inventory").remove("carrot_snack", 2)
	var moved: Dictionary = state.call("claim_pending_rewards")
	check(int(moved.get("carrot_snack", 0)) == 2 and _inv("carrot_snack") == 12, "guarda quando abre espaço")
