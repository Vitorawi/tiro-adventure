extends SceneTree
## Etapa 05 do plano "Praça e mata": `auto_grant` (o Bosque abre sozinho pelo passeio da trilha), pedrinhas no Bosque,
## o capítulo 14 de ponta a ponta, mundos trancados e o lugar "Entrada da trilha" da Praça.
## --headless --path game -s res://tests/praca_trail_test.gd

const T0 := 1791957600.0  # 08:00 UTC

var state: Node
var db: Node
var failures := 0
var opened_notices: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Praça e mata (E05): " + message)


func _progress() -> RefCounted:
	return state.get("progress")


func _stat(key: String) -> int:
	return int(_progress().call("stat", key))


func _advance(seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func _report(plan: Dictionary, elapsed: float) -> Dictionary:
	var report := {"elapsed": elapsed, "green_ratio": 0.9, "sniffed": [], "held": [], "calmed": [], "greeted": []}
	for event: Dictionary in plan.events:
		match str(event.kind):
			"scent": report.sniffed.append(int(event.i))
			"story":
				report.calmed.append(int(event.i))
			"scare": report.held.append(int(event.i))
			"friend": report.greeted.append(str(event.id))
	return report


func _round(route: String) -> Dictionary:
	_advance(8.0 * 3600.0)
	_rest()
	var plan: Dictionary = state.call("start_leash_walk", route)
	check(not plan.has("error"), "começa " + route + ": " + str(plan.get("error", "")))
	if plan.has("error"):
		return plan
	_advance(55.0)
	var result: Dictionary = state.call("leash_walk_finish", str(plan.id), _report(plan, 55.0))
	check(not result.has("error"), "termina " + route + ": " + str(result.get("error", "")))
	return result


## Começo do capítulo 14: tudo até o 13 recebido, coragem degrau 2 (16 pontos), Praça aberta.
func _chapter_fourteen() -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	state.call("reset")
	for chapter in range(1, 14):
		for id: String in _progress().main_quests(chapter):
			_progress().claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk", "nina_pipoca", "nina_trick", "nina_routes"]:
		_progress().claimed_quests[id] = true
	state.get("growth").phase = "teething"
	_progress().stats["leash_walk:to_park"] = 1
	_progress().stats["leash_walk:park_loop"] = 2
	_progress().stats["courage"] = 16
	_progress().stats["courage_level:1"] = 1
	_progress().stats["courage_level:2"] = 1
	_progress().stats["week_farewell"] = 1
	state.get("park").routes["park_loop"] = 2
	state.get("park").routes["to_park"] = 1
	state.call("_changed")
	_rest()


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	var events: Node = root.get_node("Events")
	events.connect("notice_requested", func(kind: String, text: String, _icon: String) -> void:
		if text.begins_with("O Bosque") or text.begins_with("O Prado") or text.begins_with("A Caverna"):
			opened_notices.append(kind + ":" + text))

	_chapter_fourteen()
	_auto_grant()
	_pebbles()
	_chapter()
	_worlds()
	await _trail_place()
	print("PRACA TRAIL TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## 1. `auto_grant`: o Bosque não se compra, abre sozinho depois do passeio da trilha, com um aviso só.
func _auto_grant() -> void:
	var forest: Dictionary = db.get("progression").upgrades.forest_open
	check(forest.has("auto_grant") and int(forest.cost) == 0 and str(forest.auto_hint) != "", "forest_open tem auto_grant, custo 0 e dica")
	check(not state.call("has_upgrade", "forest_open"), "sem o passeio, o Bosque está fechado")
	var reason := str(state.call("upgrade_error", "forest_open"))
	check(reason.begins_with("Abre sozinho: ") and reason.ends_with(str(forest.auto_hint)), "não é comprável: " + reason)
	check(str(state.call("buy_upgrade", "forest_open")) != "" and not state.call("has_upgrade", "forest_open"), "comprar não abre")
	state.call("dev_add_coins", 500)
	check(str(state.call("buy_upgrade", "forest_open")).begins_with("Abre sozinho"), "nem com moedas")
	state.call("_sync_auto_grants")
	check(not state.call("has_upgrade", "forest_open"), "o tick sem o passeio não concede")
	check(str(state.call("start_next_gathering", "trees", "lane", "wood")) != "", "sem Bosque não coleta")
	for id in ["meadow_open", "cave_open"]:
		check(str(state.call("upgrade_error", id)).begins_with("Abre sozinho: "), id + " também abre sozinho")
		check(not state.call("has_upgrade", id), id + " segue fechado")
	check(str(db.get("progression").upgrades.meadow_open.auto_hint) == "Coragem 90 depois do Aventureiro", "dica do Prado")
	check(str(db.get("progression").upgrades.cave_open.auto_hint) == "Coragem 110 e uma lanterna", "dica da Caverna")
	# `items` nos requisitos: ter o item, sem consumir.
	check(str(state.call("requirement_error", {"items": {"wood": 1}})) != "", "item que falta trava")
	state.get("inventory").call("add", "wood", 1)
	check(str(state.call("requirement_error", {"items": {"wood": 1}})) == "" and state.get("inventory").call("count", "wood") == 1, "item que existe vale e não é consumido")
	state.get("inventory").call("remove", "wood", 1)
	# Passeio da trilha (precisa do Guia): a volta concede.
	check(str(state.call("walk_lock_error", "forest_trail")) != "", "a trilha pede a conversa com o Guia")
	_progress().claimed_quests["trail_guide"] = true
	_progress().claimed_quests["guide_meet"] = true
	check(str(state.call("walk_lock_error", "forest_trail")) == "", "com o Guia e a coragem, a trilha abre: " + str(state.call("walk_lock_error", "forest_trail")))
	opened_notices.clear()
	_round("forest_trail")
	check(_stat("leash_walk:forest_trail") == 1, "passeio da trilha contado")
	check(state.call("has_upgrade", "forest_open"), "o Bosque abre sozinho depois da volta")
	check(int(state.call("gathering_slots", "trees")) == 1, "Bosque com a primeira vaga")
	check(str(state.call("requirement_error", {"owned": ["forest_open"]})) == "", "a região do Bosque abre (requisito owned)")
	state.call("_sync_auto_grants")
	state.call("update_week")
	check(opened_notices == ["gold:O Bosque abriu!"], "um aviso só: " + str(opened_notices))
	check(not state.call("has_upgrade", "meadow_open") and not state.call("has_upgrade", "cave_open"), "Prado e Caverna seguem fechados")
	# Salvar e carregar mantém tudo, sem novo aviso.
	var saved: Dictionary = state.call("to_dict").duplicate(true)
	state.call("from_dict", saved)
	check(state.call("has_upgrade", "forest_open") and opened_notices.size() == 1, "carregar não repete o aviso")


## 2. Pedrinhas do riacho vêm do Bosque, sem a Caverna.
func _pebbles() -> void:
	check(not state.call("has_upgrade", "cave_open"), "sem Caverna")
	check("stone" in (db.get("progression").nature_sites.trees.resources as Array), "o Bosque lista a pedra")
	check(str(db.call("gathering_site", "pebbles")) == "trees", "pedrinhas ficam no Bosque")
	check(str(state.call("default_gathering_route", "stone", "trees")) == "pebbles", "rota padrão da pedra no Bosque")
	check(str(state.call("default_gathering_route", "stone", "rocks")) != "pebbles", "a Caverna não herda a rota do Bosque")
	check(str(state.call("gathering_error", "rocks", 0, "pebbles", "stone")) != "", "pedrinhas não rodam na Caverna")
	check(str(state.call("next_gathering_error", "trees", "pebbles", "stone")) == "", "pode buscar pedrinhas: " + str(state.call("next_gathering_error", "trees", "pebbles", "stone")))
	var before: int = state.get("inventory").call("count", "stone")
	check(str(state.call("start_next_gathering", "trees", "pebbles", "stone")) == "", "começa as pedrinhas")
	state.call("dev_finish_timers")
	check(str(state.call("collect_gathering", "trees", 0)) == "", "recolhe as pedrinhas")
	check(state.get("inventory").call("count", "stone") == before + 2, "dá 2 pedras")
	check(_stat("activity:pebbles") == 1, "conta activity:pebbles")
	var nature_ui: GDScript = load("res://scripts/ui/nature_ui.gd")
	check(str(nature_ui.call("best_route", "stone", "trees")) == "pebbles", "a bandeja do Bosque usa as pedrinhas")
	check(str(nature_ui.call("eligible_routes", "stone", "trees")) == '["pebbles"]', "só a rota do Bosque vale no Bosque")
	check((nature_ui.call("eligible_routes", "stone", "rocks") as Array).is_empty(), "sem Caverna, nenhuma rota de pedra na Caverna")


## 3. Capítulo 14 inteiro com ações reais.
func _chapter() -> void:
	_chapter_fourteen()
	opened_notices.clear()
	check(_progress().call("current_main_quest") == "trail_fred", "capítulo 14 começa em trail_fred: " + str(_progress().call("current_main_quest")))
	# Fred: visitante forçado; conhecer o Fred fecha o passo.
	check(state.call("friend_unlocked", "fred"), "Fred liberado (coragem 2)")
	check("fred" in state.call("friends_present"), "Fred aparece na Praça")
	check(str(state.call("greet_friend", "fred")) == "" and state.call("friend_met", "fred"), "conhece o Fred")
	check(str(state.call("quest_error", "trail_fred")) == "", "trail_fred pronto: " + str(state.call("quest_error", "trail_fred")))
	check(state.call("claim_quest", "trail_fred") == "", "recebe trail_fred")
	# Guia: conversa na Praça; trail_guide acompanha guide_meet (shared_with).
	check(_progress().call("current_main_quest") == "trail_guide", "passo 2: o Guia: " + str(_progress().call("current_main_quest")))
	check(str(db.call("npc_world", "guide")) == "park", "o Guia está na Praça (primeiro mundo aberto)")
	check("guide" in (db.get("worlds").park.npcs as Array) and "guide" in (db.get("worlds").nature.npcs as Array), "o Guia mora na Praça e na Natureza")
	check(_progress().call("npc_visible", "guide"), "o Guia aparece depois de conhecer o Fred")
	state.call("talk_to", "guide")
	check(_stat("talk:guide") == 1, "conversou com o Guia")
	check(str(state.call("quest_error", "guide_meet")) == "", "guide_meet pronto: " + str(state.call("quest_error", "guide_meet")))
	check(state.call("claim_quest", "guide_meet") == "", "recebe guide_meet")
	check(_progress().call("current_main_quest") == "trail_walk", "passo 3: a trilha: " + str(_progress().call("current_main_quest")))
	# Passeio da trilha: termina na mata e abre o Bosque.
	var result := _round("forest_trail")
	check(str(result.get("end_world", "")) == "nature", "o passeio termina na Natureza")
	check(state.call("has_upgrade", "forest_open"), "Bosque aberto pela volta")
	check(opened_notices == ["gold:O Bosque abriu!"], "aviso do Bosque uma vez: " + str(opened_notices))
	check(str(state.call("requirement_error", db.get("worlds").nature.requirements)) == "", "Natureza aberta pelo passeio")
	check(state.call("claim_quest", "trail_walk") == "", "recebe trail_walk: " + str(state.call("quest_error", "trail_walk")))
	# Madeira (Primeiro caminho, fresh).
	check(_progress().call("current_main_quest") == "trail_wood", "passo 4: madeira: " + str(_progress().call("current_main_quest")))
	check(str(state.call("start_next_gathering", "trees", "lane", "wood")) == "", "busca de madeira")
	state.call("dev_finish_timers")
	check(str(state.call("collect_gathering", "trees", 0)) == "", "recolhe a madeira")
	check(str(state.call("quest_error", "guide_wood")) == "", "guide_wood pronto: " + str(state.call("quest_error", "guide_wood")))
	check(state.call("claim_quest", "guide_wood") == "", "recebe guide_wood")
	# Pedrinhas + coragem 30 (Valente).
	check(_progress().call("current_main_quest") == "trail_pebbles", "passo 5: pedrinhas: " + str(_progress().call("current_main_quest")))
	check(str(state.call("start_next_gathering", "trees", "pebbles", "stone")) == "", "busca de pedrinhas")
	state.call("dev_finish_timers")
	check(str(state.call("collect_gathering", "trees", 0)) == "", "recolhe as pedrinhas")
	check(str(state.call("quest_error", "guide_pebbles")) != "", "faltam os pontos de coragem")
	var guard := 0
	while int(state.call("courage")) < 30 and guard < 8:
		guard += 1
		_round("park_loop")
	check(int(state.call("courage")) >= 30, "coragem 30: %d" % int(state.call("courage")))
	check(str(state.call("quest_error", "guide_pebbles")) == "", "guide_pebbles pronto: " + str(state.call("quest_error", "guide_pebbles")))
	check(state.call("claim_quest", "guide_pebbles") == "", "recebe guide_pebbles")
	check(_progress().call("chapter_index") == 15 and _progress().call("current_main_quest") == "main_4_bench", "capítulo 15 ativo: " + str(_progress().call("current_main_quest")))


## 4. Volta da Natureza, Vila fechada, Prado e Caverna com o motivo.
func _worlds() -> void:
	var worlds: Dictionary = db.get("worlds")
	var nature_places: Dictionary = worlds.nature.places
	check(nature_places.has("park") and str(nature_places.park.panel) == "travel:park", "a Natureza volta para a Praça")
	check(not nature_places.has("village"), "a Natureza não leva à Vila")
	check(str(state.call("requirement_error", worlds.village.requirements)) != "", "a Vila segue fechada no capítulo 15")
	check(str(state.call("upgrade_error", "meadow_open")) == "Abre sozinho: Coragem 90 depois do Aventureiro", "Prado: " + str(state.call("upgrade_error", "meadow_open")))
	check(str(state.call("upgrade_error", "cave_open")) == "Abre sozinho: Coragem 110 e uma lanterna", "Caverna: " + str(state.call("upgrade_error", "cave_open")))
	# Mesmo Aventureiro com coragem 110, sem lanterna a Caverna não abre; o Prado abre pela coragem 90.
	state.get("growth").phase = "explorer"
	_progress().stats["courage"] = 95
	state.call("_sync_auto_grants")
	check(state.call("has_upgrade", "meadow_open"), "Prado abre com Aventureiro e coragem 90")
	check(not state.call("has_upgrade", "cave_open"), "Caverna espera coragem 110 e a lanterna")
	_progress().stats["courage"] = 120
	state.call("_sync_auto_grants")
	check(not state.call("has_upgrade", "cave_open"), "sem a lanterna a Caverna continua fechada")
	state.get("inventory").call("add", "lantern", 1)
	state.call("_sync_auto_grants")
	check(state.call("has_upgrade", "cave_open"), "com a lanterna a Caverna abre")
	check(state.get("inventory").call("count", "lantern") == 1, "a lanterna não é consumida")
	check("O Prado abriu!" in str(opened_notices) and "A Caverna abriu!" in str(opened_notices), "avisos do Prado e da Caverna: " + str(opened_notices))
	# Na Caverna as pedras vêm das rotas dela, não das pedrinhas do Bosque.
	var nature_ui: GDScript = load("res://scripts/ui/nature_ui.gd")
	check(str(nature_ui.call("best_route", "stone", "rocks")) in ["quarry", "trail"], "a Caverna usa as rotas dela: " + str(nature_ui.call("best_route", "stone", "rocks")))
	check(str(nature_ui.call("best_route", "stone", "trees")) == "pebbles", "o Bosque segue nas pedrinhas")


## 5. Lugar "Entrada da trilha": bloqueado antes do degrau 2, cartão aberto depois, atalho depois do 1º passeio.
func _trail_place() -> void:
	_chapter_fourteen()
	var place: Dictionary = db.get("worlds").park.places.trail
	check(str(place.panel) == "trail" and not bool(place.get("hidden", false)), "lugar trail da Praça (visível, painel trail)")
	var visible_places := 0
	for id: String in db.get("worlds").park.places:
		if not bool(db.get("worlds").park.places[id].get("hidden", false)):
			visible_places += 1
	check(visible_places <= 4, "a Praça tem no máximo 4 lugares visíveis: %d" % visible_places)
	var objects := 0
	var room_json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms/park.json"))
	for sprite: Dictionary in room_json.objects:
		if str(sprite.get("action", "")) == "place:trail":
			objects += 1
	check(objects == 1 and room_json.points.has("npc_guide"), "a sala da Praça tem o portão da trilha e o ponto do Guia")
	var nature_json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms/nature.json"))
	check(nature_json.points.has("npc_guide") and nature_json.points.has("dog_start"), "a Natureza tem o ponto do Guia e o de chegada")
	# Antes do degrau 2 (coragem 6): bloqueado com o motivo.
	_progress().stats["courage"] = 6
	_progress().stats["courage_level:2"] = 0
	_progress().claimed_quests.erase("trail_guide")
	check(str(state.call("walk_lock_error", "forest_trail")) == "Coragem: Corajosinho", "bloqueio: " + str(state.call("walk_lock_error", "forest_trail")))
	var walks_ui: GDScript = load("res://scripts/ui/walks_ui.gd")
	var locked: Control = walks_ui.call("trail_panel")
	root.add_child(locked)
	for i in 4:
		await process_frame
	var lock := locked.find_child("Locked_LeashGo_forest_trail", true, false)
	check(lock != null and str(lock.get_meta("reason", "")) == "Coragem: Corajosinho", "painel da trilha mostra o botão bloqueado com o motivo")
	check(locked.find_child("LeashGo_forest_trail", true, false) == null, "sem botão verde antes do degrau 2")
	check(locked.find_child("WalkCard_forest_trail", true, false) != null and locked.find_child("WalkCard_park_loop", true, false) == null, "só o cartão da trilha")
	locked.queue_free()
	await process_frame
	# Liberado: coragem 2 e o Guia conhecido.
	_progress().stats["courage"] = 16
	_progress().stats["courage_level:2"] = 1
	_progress().claimed_quests["trail_guide"] = true
	_rest()
	var open: Control = walks_ui.call("trail_panel")
	root.add_child(open)
	for i in 4:
		await process_frame
	check(open.find_child("LeashGo_forest_trail", true, false) != null, "painel liberado oferece Passear junto")
	open.queue_free()
	await process_frame
	# Depois do 1º passeio: o painel não é mais o cartão (atalho de viagem para a Natureza).
	_round("forest_trail")
	check(_stat("leash_walk:forest_trail") >= 1 and str(state.call("requirement_error", db.get("worlds").nature.requirements)) == "", "Natureza aberta: a placa vira atalho de viagem")
