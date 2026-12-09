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
	check(not bool(state.get("week").tutorial.get("leash_panel", {}).get("done", false)), "lições da Praça continuam disponíveis")
	for id: String in ["dog_bed", "stove", "silo", "fridge", "chicken_coop"]:
		check(bool(state.call("has_upgrade", id)), "compra da semana: " + id)
	check(not bool(state.call("has_upgrade", "forest_open")) and not bool(state.call("has_upgrade", "workbench")), "nada além do capítulo 11")
	check(state.get("fishing").call("has_rod", "bamboo_rod"), "vara de bambu")
	check(state.call("quest_error", "park_leash") != "", "o passo da coleira pede o Dar")


func _play_first_steps() -> void:
	check(state.call("deliver_growth_error", "first_leash") == "", "a coleira pode ser dada")
	check(state.call("deliver_growth", "first_leash") == "", "Dar a coleira")
	check(state.call("claim_quest", "park_leash") == "", "passo 1 concluído: " + str(state.call("quest_error", "park_leash")))
	check(_progress().call("current_main_quest") == "park_first_walk", "passo 2 aberto")
	check(state.call("leash_walk_error", "to_park") == "", "Passear junto até a Praça: " + str(state.call("leash_walk_error", "to_park")))
	var plan: Dictionary = state.call("start_leash_walk", "to_park")
	check(not plan.has("error"), "começa o primeiro Passear junto: " + str(plan.get("error", "")))
