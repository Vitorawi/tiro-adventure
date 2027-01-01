extends SceneTree
## Etapa 03 do plano "Praça e mata": a história depois do Dentinhos foi reordenada (capítulos 12–17 novos,
## antigos viram 18–25) e o capítulo 12 joga do início ao fim com ações reais.
## --headless --path game -s res://tests/praca_story_test.gd

const T0 := 1791957600.0  # 08:00 UTC

var state: Node
var db: Node
var places: GDScript
var failures := 0

const NEW_STEPS := {
	12: ["park_leash", "park_training", "park_tour", "park_meet_nina", "park_first_walk", "park_chest", "park_photo"],
	13: ["park_goal", "park_pipoca", "park_duo", "park_treat", "park_talk", "park_flowers"],
	14: ["trail_fred", "trail_fred_treat", "trail_walk", "park_forest_tour", "trail_wood", "trail_pebbles"],
	15: ["main_4_bench", "build_planks", "main_4_materials", "build_chew", "week_hide", "cart_crate", "build_reel_rod", "park_mel", "park_mel_treat"],
	16: ["farm_cow_barn", "farm_first_cow", "farm_milk", "farm_run", "farm_milk_porridge", "farm_big_fish", "lais_fish_stew", "park_bolota"],
	17: ["lookout_roll", "lookout_walk", "park_check", "growth_6_explorer"],
}


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Praça e mata (E03): " + message)


func _progress() -> RefCounted:
	return state.get("progress")


func _stat(key: String) -> int:
	return int(_progress().call("stat", key))


func _advance(seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


## Passos do plano de uma rodada do Passear junto: tudo certo (o que a tela mandaria).
func _report(plan: Dictionary, elapsed: float) -> Dictionary:
	return (load("res://scripts/state/leash_rules.gd") as GDScript).call("report_for", plan, root.get_node("Database").get("leash"), "perfect", elapsed)


func _round(route: String) -> Dictionary:
	_rest()
	var plan: Dictionary = state.call("start_leash_walk", route)
	check(not plan.has("error"), "começa " + route + ": " + str(plan.get("error", "")))
	if plan.has("error"):
		return plan
	_advance(55.0)
	var result: Dictionary = state.call("leash_walk_finish", str(plan.id), _report(plan, 55.0))
	check(not result.has("error"), "termina " + route + ": " + str(result.get("error", "")))
	return result


func _world_error(world: String) -> String:
	return str(places.call("world_error", world))


## Save no fim do capítulo 11: capítulos 1–10 recebidos, o mordedor dado e o almoço servido.
func _chapter_eleven() -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	state.call("reset")
	for chapter in range(1, 11):
		for id: String in _progress().main_quests(chapter):
			_progress().claimed_quests[id] = true
	state.get("growth").phase = "teething"
	state.get("growth").delivered["teething"] = {"chew_ring": 1}
	_progress().stats["week_farewell"] = 1
	_rest()


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	places = load("res://scripts/ui/places.gd")

	_integrity()
	_chapter_eleven()
	_end_of_eleven()
	_chapter_twelve()
	_closed_things()
	print("PRACA STORY TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## 1. Integridade da lista de capítulos e dos passos.
func _integrity() -> void:
	var data: Dictionary = db.get("progression")
	var quests: Dictionary = db.get("quests")
	var progress: RefCounted = state.get("progress")
	check(data.chapters.size() == 25, "25 capítulos na lista")
	for chapter in range(1, 26):
		var ids: Array = progress.call("main_quests", chapter)
		check(not ids.is_empty(), "capítulo %d tem passo principal" % chapter)
		var last := 0
		for id: String in ids:
			var order := int(quests[id].order)
			check(order > last, "ordem única e crescente no capítulo %d: %s" % [chapter, id])
			last = order
	for chapter: int in NEW_STEPS:
		check(progress.call("main_quests", chapter) == NEW_STEPS[chapter], "capítulo %d tem exatamente os passos do desenho: %s" % [chapter, progress.call("main_quests", chapter)])
	check(progress.call("main_quests", 18) == ["lais_village", "first_sale", "main_2_order"], "capítulo 18 é a Vila")
	check(progress.call("main_quests", 19).has("main_5_pickaxe") and progress.call("main_quests", 22).has("growth_9_young") and (progress.call("main_quests", 25) as Array).back() == "growth_12_adult", "antigos 14–20 viram 19–25")
	check(not quests.has("lais_forest") and not quests.has("main_4_nina_chest"), "lais_forest e main_4_nina_chest saíram da história")
	var phases := {}
	for phase: Dictionary in db.get("growth").phases:
		phases[str(phase.id)] = int(phase.get("chapter", 0))
	check(phases.explorer == 17 and phases.young == 22 and phases.adult == 25, "crescimento acompanha os capítulos novos: %s" % phases)
	for id: String in quests:
		var q: Dictionary = quests[id]
		for ref: String in q.get("requirements", {}).get("quests", []):
			check(quests.has(ref), id + ": requirements.quests cita " + ref)
		if q.has("shared_with"):
			check(quests.has(str(q.shared_with)), id + ": shared_with cita " + str(q.shared_with))
		for goal: Dictionary in q.goals:
			if str(goal.type) == "quest":
				check(quests.has(str(goal.key)), id + ": objetivo quest cita " + str(goal.key))
	for chapter: int in range(12, 18):
		for id: String in NEW_STEPS[chapter]:
			var q: Dictionary = quests[id]
			check(int(q.get("requirements", {}).get("chapter", 0)) <= chapter, id + ": não pede capítulo maior que o dele")
			for goal: Dictionary in q.goals:
				if str(goal.type) == "owned":
					var needs := int(data.upgrades[str(goal.key)].get("requirements", {}).get("chapter", 0))
					check(needs <= chapter, "%s: %s pede o capítulo %d (> %d)" % [id, goal.key, needs, chapter])
	check(quests.nina_meet.requirements.quests == ["park_tour"] and quests.nina_walk.requirements.quests == ["nina_meet"] and quests.nina_pipoca.requirements.quests == ["park_meet_nina", "park_first_walk"] and int(quests.nina_pipoca.order) == 30 and int(quests.nina_sewing.order) == 110, "linha da Nina na ordem nova")
	check(quests.guide_pebbles.line == "guide" and int(quests.guide_pebbles.order) == 21, "guide_pebbles existe na linha do Guia")
	check(quests.merchant_fishing.npc == "bloblo" and quests.merchant_meet.requirements.chapter == 18, "angling é da vovó e o Feirante vem no capítulo 18")


## 2. Fim do capítulo 11 entrega a coleira; Praça, Vila e Natureza continuam fechadas.
func _end_of_eleven() -> void:
	check(_progress().call("chapter_index") == 11 and _progress().call("current_main_quest") == "teeth_3_ring", "começa no capítulo 11")
	state.call("_dev_box", "box_level", 4)  # o mordedor vem com a caixa do Feirante no nível 4
	state.call("_changed")  # já entregue e servido: os dois passos completam sozinhos
	check(state.progress.claimed_quests.has("teeth_3_ring"), "recebe o mordedor")
	check(state.progress.claimed_quests.has("growth_3_teething"), "recebe o Dentinhos")
	check(_progress().call("chapter_index") == 12 and _progress().call("current_main_quest") == "park_leash", "capítulo 12 começa pela coleira")
	state.call("take_prizes")  # o ossinho do mordedor sai antes da caixinha
	check(str(state.call("open_chapter_box").get("chapter", 0)) == "11", "caixinha do capítulo 11")
	check(state.get("inventory").call("count", "first_leash") == 1, "o fim do capítulo 11 entrega a coleira")
	check(_world_error("park") != "" and _world_error("village") != "" and _world_error("nature") != "", "Praça, Vila e Natureza fechadas")
	check(state.call("leash_walk_error", "park_loop") != "", "o primeiro passeio espera a coleira e a Nina")


## 3 a 5. Capítulo 12 de ponta a ponta (4 passos, todos entregues sozinhos).
func _chapter_twelve() -> void:
	# Passo 1: dar a coleira (Mochila → Para o Tiro → Dar).
	check(state.call("deliver_growth_error", "first_leash") == "", "a coleira pode ser dada ao Tiro")
	check(state.call("quest_error", "park_leash") != "", "o passo só conclui depois do Dar")
	check(state.call("deliver_growth", "first_leash") == "", "Dar a coleira")
	check(_progress().call("current_main_quest") == "park_training", "passo 1 se entregou sozinho; passo 2: a ida até a Praça")
	# A coleira NÃO abre a Praça: a ida a pé (o treino) é que abre.
	check(_world_error("park") != "", "a Praça segue fechada com só a coleira")
	check(state.call("finish_leash_training") == "", "a caminhada até a Praça (treino na coleira)")
	check(_progress().call("current_main_quest") == "park_tour", "ida entregue sozinha; passo 3: conhecer a Praça")
	state.call("finish_park_tour")
	check(_progress().call("current_main_quest") == "park_meet_nina", "passeio pela Praça entregue sozinho; passo 4: conhecer a Nina")
	check(_world_error("park") == "", "a Praça abriu com a ida")
	check(bool(_progress().call("npc_visible", "nina")), "a Nina aparece na Praça")
	check(not bool(_progress().call("npc_visible", "dog_pipoca")), "a Pipoca só aparece depois do primeiro passeio")
	check(state.call("leash_walk_error", "park_loop") != "", "o passeio espera a conversa com a Nina")
	# Passo 2: conversa com a Nina (a principal só orienta; o prêmio é da linha e entra sozinho).
	check(_progress().call("displayed_main_quest") == "nina_meet", "principal aponta para a linha da Nina")
	var coins: int = state.get("coins")
	state.call("talk_to", "nina")
	check(state.get("coins") == coins and str(state.call("claim_quest", "nina_meet")) == "" and state.get("coins") == coins + int(db.get("quests").nina_meet.rewards.coins), "o prêmio da Nina espera o toque")
	check(_progress().call("current_main_quest") == "park_first_walk", "a conversa entregou o passo; passo 4: o primeiro passeio")
	check(_progress().call("displayed_main_quest") == "nina_walk", "principal aponta para o passeio da linha da Nina")
	# Passo 4: o passeio junto (pedido pela Nina), sem treino no meio.
	check(state.call("leash_walk_error", "park_loop") == "", "Passear junto na Volta já vale")
	var chapter_coins := int(db.get("progression").chapters[11].rewards.coins)
	coins = state.get("coins")
	_round("park_loop")
	check(_stat("leash_walk:park_loop") == 1 and _stat("leash_walk") == 1, "o passeio conta leash_walk:park_loop e é o único")
	check(str(state.call("claim_quest", "nina_walk")) == "", "pegar o prêmio do passeio (os gravetos)")
	check(_progress().call("current_main_quest") == "park_chest" and str(state.call("buy_upgrade", "chest")) == "", "depois do passeio: o baú, com os gravetos do prêmio")
	check(_progress().call("current_main_quest") == "park_photo", "depois do passeio: a foto do passeio")
	check(state.call("open_photo_card", "h_first_walk") == "", "a carta do passeio abre (conta photo_open)")
	state.call("take_prizes")
	state.call("open_chapter_box")
	check(state.get("coins") >= coins + int(db.get("quests").nina_walk.rewards.coins) + chapter_coins, "prêmios do primeiro passeio e do capítulo 12")
	check(int(state.call("courage")) >= 6, "coragem chegou a Curioso: %d" % int(state.call("courage")))
	check(_progress().call("chapter_index") == 13 and _progress().call("current_main_quest") == "park_goal", "capítulo 13 ativo, pelo Para crescer")
	check(bool(_progress().call("npc_visible", "dog_pipoca")), "a Pipoca aparece depois do primeiro passeio")
	check(_world_error("village") != "" and _world_error("nature") != "", "Vila e Natureza seguem fechadas")


## 6. Nada da Vila no caminho; mapa só com Casa, Sítio e Praça.
func _closed_things() -> void:
	for id: String in ["mill", "dairy", "cow_barn", "workbench"]:
		check(str(state.call("upgrade_error", id)) != "", id + " ainda não pode ser comprado")
	check(str(state.call("requirement_error", db.get("crops").wheat.requirements)) != "", "trigo ainda fechado")
	check(str(state.call("requirement_error", db.get("recipes").milk.requirements)) != "", "leite ainda fechado")
	check(str(state.call("shop_item_locked", "reel_rod_pack")) != "", "a vara de molinete não está na loja")
	check(_world_error("house") == "" and _world_error("farm") == "" and _world_error("park") == "", "Casa, Sítio e Praça abertas")
	check(db.get("worlds").village.map_locked_hint == "Depois que o Tiro virar Aventureiro", "dica do mapa da Vila")
	check(db.get("worlds").nature.map_locked_hint == "Pela trilha atrás do mirante da Praça", "dica do mapa da Natureza")
	check(db.get("worlds").park.map_locked_hint == "Passeie com a Laís até lá", "dica do mapa da Praça")
	check(not db.get("worlds").village.places.has("gate") and db.get("worlds").nature.places.has("park"), "portão da Vila saiu e a Natureza volta pela Praça")
	check(not str(db.get("worlds").nature.places.park.panel).ends_with("village"), "a Natureza não leva mais à Vila")
	check(state.call("leash_walk_error", "forest_trail") != "", "a Trilha do Bosque espera a coragem e o petisco do Fred")
