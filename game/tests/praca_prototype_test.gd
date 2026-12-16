extends SceneTree
## Atalho DEV "Protótipo: começar no cap. 12" (plano "Praça e mata"): o jogo fica como um jogador real no começo
## do capítulo 12 e dá para jogar o passo 1 e o primeiro Passear junto com ações reais.
## --headless --path game -s res://tests/praca_prototype_test.gd

const T0 := 1791957600.0  # 08:00 UTC

var state: Node
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Protótipo da Praça: " + message)


func _progress() -> RefCounted:
	return state.get("progress")


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.set("test_time", T0)
	state.set("unlimited_storage", false)

	state.call("dev_start_praca")
	_state_checks()
	_play_first_steps()
	_teething_checks()
	_guide_checks()
	print("PRACA PROTOTYPE TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _state_checks() -> void:
	var growth: RefCounted = state.get("growth")
	check(growth.phase == "teething", "fase Dentinhos: " + str(growth.phase))
	check(_progress().call("chapter_index") == 12 and _progress().call("current_main_quest") == "park_leash", "passo ativo = park_leash: " + str(_progress().call("current_main_quest")))
	check(state.get("inventory").call("count", "first_leash") == 1, "coleira na Mochila")
	check(not bool(state.get("unlimited_storage")), "sem armazenamento ilimitado")
	check(int(state.get("coins")) > 0 and int(state.get("coins")) <= 500, "moedas normais: %d" % int(state.get("coins")))
	check(not bool(state.get("dog").sleeping), "Tiro acordado")
	check(float(state.get("dog").needs["energy"]) >= 99.0, "Tiro com energia")
	check(float(state.get("dog").needs["hunger"]) >= 60.0, "Tiro alimentado: %s" % state.get("dog").needs)
	check(not bool(state.call("need_asking", "hunger")), "fome não está pedindo")
	check(bool(_progress().call("feature_unlocked", "bag")), "Mochila aberta")
	for id: String in ["puppy", "teething"]:
		check(growth.ceremonies.has(id) and bool(growth.ceremonies[id].seen), "cerimônia vista: " + id)
	check(str(growth.pending_reveal) == "", "sem revelação pendente")
	check((state.call("new_unlocks") as Array).is_empty(), "nenhum \"Novo!\" pendente: " + str(state.call("new_unlocks")))
	check(bool(state.call("food_lesson_done")) and bool(state.call("ato2_done")), "aulas da semana dadas")
	check(bool(state.get("week").tutorial.get("meal_day", {}).get("done", false)), "lições da semana dispensadas")
	check(not bool(state.get("week").tutorial.get("leash_first_walk", {}).get("done", false)), "lições da Praça continuam disponíveis")
	for id: String in ["dog_bed", "stove", "silo", "fridge", "chicken_coop"]:
		check(bool(state.call("has_upgrade", id)), "compra da semana: " + id)
	check(not bool(state.call("has_upgrade", "forest_open")) and not bool(state.call("has_upgrade", "workbench")), "nada além do capítulo 11")
	check(state.get("fishing").call("has_rod", "bamboo_rod"), "vara de bambu")
	check(state.call("quest_error", "park_leash") != "", "o passo da coleira pede o Dar")


func _play_first_steps() -> void:
	check(state.call("deliver_growth_error", "first_leash") == "", "a coleira pode ser dada")
	check(state.call("deliver_growth", "first_leash") == "", "Dar a coleira")
	check(_progress().claimed_quests.has("park_leash"), "passo 1 entregue sozinho")
	check(_progress().call("current_main_quest") == "park_training", "passo 2 = a ida até a Praça")
	check(state.call("finish_leash_training") == "", "ida feita (treino)")
	check(_progress().call("current_main_quest") == "park_tour", "passo 3 = conhecer a Praça")
	state.call("finish_park_tour")
	check(_progress().call("current_main_quest") == "park_meet_nina", "passo 4 = falar com a Nina")
	_progress().seen["ui:places_entered:park"] = true
	state.call("talk_to", "nina")
	check(_progress().call("current_main_quest") == "park_first_walk", "passo 4 aberto")
	check(state.call("leash_walk_error", "park_loop") == "", "Passear junto na Volta: " + str(state.call("leash_walk_error", "park_loop")))
	var plan: Dictionary = state.call("start_leash_walk", "park_loop")
	check(not plan.has("error"), "começa o primeiro Passear junto: " + str(plan.get("error", "")))


## Atalho "pronto para Dentinhos": para antes de crescer, com tudo cumprido; Crescer! e o prêmio levam ao capítulo 12.
func _teething_checks() -> void:
	state.call("dev_start_teething")
	var growth: RefCounted = state.get("growth")
	var info: Dictionary = state.call("growth_info")
	check(growth.phase == "puppy", "teething: fase Filhotinho: " + str(growth.phase))
	check(bool(info.ready), "teething: growth_info pronto")
	for row: Dictionary in info.requirements:
		check(bool(row.done), "teething: requisito feito: " + str(row.id))
	check(state.call("grow_error") == "", "teething: pode crescer: " + str(state.call("grow_error")))
	check(not growth.ceremonies.has("teething"), "teething: ainda não cresceu")
	check(_progress().call("current_main_quest") == "growth_3_teething", "teething: passo de crescer ativo: " + str(_progress().call("current_main_quest")))
	check(_progress().call("chapter_index") == 11, "teething: capítulo 11")
	check(state.call("quest_error", "growth_3_teething") != "", "teething: o prêmio só vale depois de crescer")
	check(state.call("food_lesson_done") and not (state.call("new_unlocks") as Array).size() > 0, "teething: aulas dadas, sem Novo!")
	check(not bool(state.get("dog").sleeping), "teething: Tiro acordado")
	check(state.call("grow") == "", "teething: Crescer!")
	check(growth.phase == "teething", "teething: virou Dentinhos")
	check(state.call("quest_error", "growth_3_teething") == "", "teething: prêmio pronto: " + str(state.call("quest_error", "growth_3_teething")))
	check(state.call("claim_quest", "growth_3_teething") == "", "teething: prêmio recebido")
	check(_progress().call("chapter_index") == 12, "teething: capítulo 12 começou")
	check(_progress().call("current_main_quest") == "park_leash", "teething: primeiro passo do 12 ativo: " + str(_progress().call("current_main_quest")))
	check(state.get("inventory").call("count", "first_leash") == 1, "teething: coleira veio pela história")


## Depois do Dentinhos: o Ir e o cartão da Praça levam ao Passear junto; texto humano; sem pedidos antigos.
func _guide_checks() -> void:
	var places: Script = load("res://scripts/ui/places.gd")
	var goal_target: Dictionary = places.call("goal_target", {"type": "stat", "key": "leash_walk:park_loop", "target": 1})
	check(str(goal_target.get("leash", "")) == "park_loop", "o Ir do passo leva ao Passear junto: " + str(goal_target))
	var quest_go: Dictionary = Database_quest("park_first_walk").get("go", {})
	check(str(quest_go.get("leash", "")) == "park_loop", "o passo da Praça tem Ir = Passear junto")
	check(str(places.call("world_error", "park")) != "", "a Praça espera a coleira")
	check(state.call("deliver_growth", "first_leash") == "" and _progress().claimed_quests.has("park_leash"), "coleira dada e passo 1 recebido sozinho")
	check(str(places.call("world_error", "park")) != "" and str(places.call("world_leash_route", "park")) == "training", "a coleira ainda não abre a Praça: falta a ida")
	check(state.call("finish_leash_training") == "", "ida feita (treino)")
	check(str(places.call("world_error", "park")) == "", "a ida abre a Praça")
	state.call("finish_park_tour")  # sem o passeio pela Praça a Nina não aparece
	state.call("talk_to", "nina")
	check(state.call("leash_walk_error", "park_loop") == "", "o passeio pode começar: " + str(state.call("leash_walk_error", "park_loop")))
	var reason := str(_progress().call("requirement_error", {"stats": {"leash_walk:forest_trail": 1}}))
	check(reason != "" and not ("leash_walk:" in reason), "texto do requisito sem chave crua: " + reason)
	for id: String in Database_all_worlds():
		var text := str(places.call("world_error", id))
		check(not ("leash_walk:" in text), "mundo %s: texto sem chave crua: %s" % [id, text])
	var lines: Array[String] = []
	var active: Dictionary = _progress().call("active_steps")
	for id: String in active.values():
		var quest := Database_quest(id)
		if quest.get("kind", "") == "line" and str(quest.line) in ["bloblo", "flavors"]:
			lines.append(id)
	check(lines.is_empty(), "sem missão antiga da vovó ativa: " + str(lines))
	check(_progress().claimed_quests.has("bloblo_meet") and _progress().claimed_quests.has("bloblo_stew"), "pedidos antigos recebidos")
	var lessons: Array = root.get_node("Database").get("week_tutorials")
	var ids: Array = lessons.map(func(row: Dictionary) -> String: return row.id)
	for id: String in ["leash_on", "leash_first_walk", "park_open", "walk_menu"]:
		check(ids.has(id), "lição " + id)


func Database_quest(id: String) -> Dictionary:
	return root.get_node("Database").get("quests").get(id, {})


func Database_all_worlds() -> Array:
	return root.get_node("Database").get("worlds").keys()
