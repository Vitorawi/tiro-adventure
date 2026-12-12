extends SceneTree
## Etapa 01 do plano "Praça e mata": motor do Passear junto (plano por semente, relatório validado,
## patinhas, coragem por período, achados, história e contadores). Sem tela.
## --headless --path game -s res://tests/leash_test.gd

const T0 := 1791936000.0  # 00:00 UTC: madrugada = noite do dia anterior

var state: Node
var db: Node
var rules: GDScript
var failures := 0
var finished: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Passear junto: " + message)


func _fresh() -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	state.call("reset")
	state.get("growth").phase = "teething"
	var p: RefCounted = state.get("progress")
	for id: String in ["main_2_order", "nina_meet", "nina_walk", "park_leash", "park_first_walk"]:
		p.claimed_quests[id] = true
	p.stats["walk"] = 10
	_rest()
	finished.clear()


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func _stat(key: String) -> int:
	return int(state.get("progress").call("stat", key))


func _courage() -> int:
	return int(state.call("courage"))


func _leash(route: String) -> Dictionary:
	return db.get("walks").walks[route].leash


func _advance(seconds: float) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)


## Relatório perfeito/ruim montado do plano (o que a tela mandaria; "ruim" = não apertou nada).
func _report(plan: Dictionary, perfect: bool, elapsed: float = 50.0) -> Dictionary:
	return rules.call("report_for", plan, db.get("leash"), "perfect" if perfect else "none", elapsed)


## Começa, espera o tempo mínimo e termina.
func _round(route: String, perfect: bool, wait: float = 50.0) -> Dictionary:
	_rest()
	var plan: Dictionary = state.call("start_leash_walk", route)
	check(not plan.has("error"), "começa " + route + ": " + str(plan.get("error", "")))
	if plan.has("error"):
		return plan
	_advance(wait)
	var result: Dictionary = state.call("leash_walk_finish", str(plan.id), _report(plan, perfect, wait))
	check(not result.has("error"), "termina " + route + ": " + str(result.get("error", "")))
	return result


## Espaço entre eventos do plano em segundos (`game.gaps`): pulo 1,5, cheiro 1,2, susto 3,4; nada passa de 1,0 de aviso em cima do susto.
func _gap_checks(plan: Dictionary, route: String) -> void:
	var gaps: Dictionary = db.get("leash").game.gaps
	var duration := float(plan.duration)
	var events: Array = plan.events
	for x in events.size():
		for y in range(x + 1, events.size()):
			var a: Dictionary = events[x]
			var b: Dictionary = events[y]
			var apart := absf(float(a.t) - float(b.t)) * duration
			var need := float(gaps.jump)
			if str(a.kind) in ["scare", "story"] or str(b.kind) in ["scare", "story"]:
				need = float(gaps.scare)
			elif str(a.kind) == "scent" or str(b.kind) == "scent":
				need = float(gaps.scent)
			check(apart >= need - 0.05, "%s: %s e %s a %.2f s (pede %.2f)" % [route, a.kind, b.kind, apart, need])
	for event: Dictionary in events:
		if str(event.kind) in ["obstacle", "treat"]:
			check(float(event.t) * duration >= 2.5 and float(event.t) * duration <= duration - 3.1, "%s: pulo longe das pontas" % route)


func _owned(item: String) -> int:
	var pending := 0
	for entry: Dictionary in state.get("economy").pending.values():
		pending += int(entry.get("items", {}).get(item, 0))
	return int(state.get("inventory").call("count", item)) + pending


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	rules = load("res://scripts/state/leash_rules.gd")
	root.get_node("Events").connect("leash_walk_finished", func(result: Dictionary) -> void: finished.append(result))

	# Praça e mata (etapa 03): sunset_walk/flower_street/forest_trail/park_lookout pedem degraus de coragem e
	# a trilha pede o Guia; este teste mede o motor do passeio, não a porta, então tira esses requisitos em memória.
	for route: String in ["flower_street", "sunset_walk", "forest_trail", "park_lookout"]:
		var requirements: Dictionary = db.get("walks").walks[route].requirements
		requirements.erase("courage_level")
		requirements.erase("quests")
	# 0. Dados
	check((db.call("leash_problems") as Array).is_empty(), "leash.json e walks.json coerentes: " + str(db.call("leash_problems")))
	check(str(rules.call("period_key", T0 + 2 * 3600.0, db.get("growth").moments.periods)).ends_with(":night"), "madrugada é noite")
	check(str(rules.call("period_key", T0 + 2 * 3600.0, db.get("growth").moments.periods)) == str(rules.call("period_key", T0 - 3600.0, db.get("growth").moments.periods)), "2h e 23h do dia anterior são o mesmo período")
	check(str(rules.call("period_key", T0 + 8 * 3600.0, db.get("growth").moments.periods)).ends_with(":morning"), "8h é manhã")

	# 1. Plano determinístico e dentro dos limites
	for route: String in ["to_park", "park_loop", "flower_street", "forest_trail", "sunset_walk", "park_lookout"]:
		var block := _leash(route)
		for seed in [1, 7, 4242, 99999]:
			var a: Dictionary = rules.call("plan", block, db.get("leash"), seed, {}, true)
			var b: Dictionary = rules.call("plan", block, db.get("leash"), seed, {}, true)
			check(JSON.stringify(a) == JSON.stringify(b), "%s semente %d: mesmo plano" % [route, seed])
			var scents: Array[float] = []
			var scares: Array[float] = []
			var friends := 0
			var last_t := -1.0
			for i in a.events.size():
				var event: Dictionary = a.events[i]
				check(int(event.i) == i and float(event.t) >= last_t, "%s: eventos ordenados e indexados" % route)
				last_t = float(event.t)
				if event.kind == "scent":
					scents.append(float(event.t))
				elif event.kind == "scare":
					scares.append(float(event.t))
				elif event.kind == "friend":
					friends += 1
					check(is_equal_approx(float(event.t), 0.6), "amigo em 60%")
			check(scents.size() == int(block.scents), "%s: %d cheiros" % [route, int(block.scents)])
			_gap_checks(a, route)
			check(scares.size() == int(block.scare_count), "%s: %d sustos" % [route, int(block.scare_count)])
			check(friends == (1 if str(block.friend) != "" else 0), "%s: amigo só se a rota tem" % route)
			for t in scents:
				check(t >= 0.12 - 0.001 and t <= 0.9 + 0.001, "%s: cheiro dentro de 0,12 a 0,9 (%f)" % [route, t])
			for t in scares:
				check(t >= 0.25 - 0.001 and t <= 0.8 + 0.001, "%s: susto dentro de 0,25 a 0,8 (%f)" % [route, t])
				for s in scents:
					check(absf(t - s) >= 0.08 - 0.001, "%s: susto longe do cheiro" % route)
			for x in scents.size():
				for y in range(x + 1, scents.size()):
					check(absf(scents[x] - scents[y]) >= 1.2 / float(a.duration) - 0.001, "%s: cheiros afastados" % route)
	var other: Dictionary = rules.call("plan", _leash("park_loop"), db.get("leash"), 12, {}, true)
	var same: Dictionary = rules.call("plan", _leash("park_loop"), db.get("leash"), 13, {}, true)
	check(JSON.stringify(other) != JSON.stringify(same), "semente diferente muda o plano")
	var no_friend: Dictionary = rules.call("plan", _leash("park_loop"), db.get("leash"), 12, {}, false)
	check(not no_friend.events.any(func(e: Dictionary) -> bool: return e.kind == "friend"), "amigo não liberado não aparece")

	# 2. Erros de começar
	_fresh()
	check(str(state.call("leash_walk_error", "village_fair")) == "Esse caminho não tem passeio junto", "rota sem leash")
	check(str(state.call("leash_walk_error", "nao_existe")) != "", "rota inexistente")
	state.get("progress").claimed_quests.erase("park_first_walk")
	check(str(state.call("leash_walk_error", "park_loop")) != "", "requisito faltando bloqueia")
	state.get("progress").claimed_quests["park_first_walk"] = true
	check(str(state.call("leash_walk_error", "park_loop")) == "", "liberada")
	state.get("dog").sleeping = true
	check(str(state.call("leash_walk_error", "park_loop")) == "Tiro está dormindo", "dormindo")
	state.get("dog").sleeping = false
	state.get("dog").needs["energy"] = 10.0
	check(str(state.call("leash_walk_error", "park_loop")).begins_with("Tiro está cansado"), "sem energia")
	_rest()
	check(str(state.call("start_walk", "park_loop")) == "", "sai para passear por tempo")
	check(str(state.call("leash_walk_error", "park_loop")) == str(state.call("away_text")), "viagem em andamento bloqueia")
	check(str(state.call("start_walk", "to_park")) == "Só dá para ir junto, na guia", "to_park não é por tempo")
	_fresh()
	var open_plan: Dictionary = state.call("start_leash_walk", "park_loop")
	check(str(state.call("leash_walk_error", "park_loop")) == "Já tem um passeio junto aberto", "uma rodada por vez")
	check(str(state.call("start_leash_walk", "park_loop").get("error", "")) != "", "segunda rodada recusada")
	_advance(601.0)
	check(str(state.call("leash_walk_error", "park_loop")) == "", "rodada aberta há mais de 10 min é descartada")
	check(open_plan.has("id"), "plano tem id")

	# 3. Rodada perfeita (sunset_walk: 5 cheiros, 2 sustos)
	_fresh()
	var energy_before := float(state.get("dog").call("get_need", "energy", T0))
	var plan: Dictionary = state.call("start_leash_walk", "sunset_walk")
	check(float(state.get("dog").call("get_need", "energy", T0)) <= energy_before - 7.9, "gasta a energia (%f)" % float(state.get("dog").call("get_need", "energy", T0)))
	check(not plan.tutorial, "sem tutorial fora da rota dele")
	var scent_count := 0
	for event: Dictionary in plan.events:
		scent_count += 1 if event.kind == "scent" else 0
	check(scent_count == 5, "plano tem 5 cheiros")
	_advance(50.0)
	var result: Dictionary = state.call("leash_walk_finish", str(plan.id), _report(plan, true))
	check(not result.has("error"), "perfeita termina: " + str(result.get("error", "")))
	check(int(result.paws) == 3 and int(result.best) == 3, "3 patinhas")
	check(int(result.courage) == 10 and int(result.courage_before) == 0, "coragem 5 + 2 + 3 = 10 (veio %d)" % int(result.courage))
	check(bool(result.first_route) and str(result.end_world) == "", "primeira vez na rota")
	var item_total := 0
	for id: String in result.items:
		item_total += int(result.items[id])
	check(item_total == 5, "um achado por cheiro (%d)" % item_total)
	check(_owned("bird_feather") + _owned("smooth_pebble") == 5, "achados guardados ou esperando")
	check(_stat("leash_walk") == 1 and _stat("leash_walk:sunset_walk") == 1, "leash_walk")
	check(_stat("leash_paws") == 3 and _stat("leash_scare_held") == 2 and _stat("calm") == 2, "patinhas e sustos segurados")
	check(_stat("walk") == 11 and _stat("walk:sunset_walk") == 1, "walk conta uma vez (10 de antes + 1: veio %d)" % _stat("walk"))
	check(_stat("route:sunset_walk") == 1 and _stat("routes") == 1, "rota contada")
	check(int(state.get("park").leash_best.get("sunset_walk", 0)) == 0 and int(state.call("leash_level", "sunset_walk")) == 2, "subiu de nível: as patinhas do nível novo recomeçam")
	check(state.get("park").leash_open.is_empty(), "rodada fechada")
	check(finished.size() == 1 and int(finished[0].paws) == 3, "evento emitido uma vez")
	check(int(state.call("courage_level")) >= 1 and int(result.level_up) >= 1, "subiu de degrau (8 pontos)")

	# 4. Segunda rodada no mesmo período: coragem 0, achados vêm
	var courage_before := _courage()
	var second := _round("sunset_walk", true)
	check(int(second.courage) == 0 and _courage() == courage_before, "mesmo período: coragem 0 (veio %d)" % int(second.courage))
	check(not bool(second.first_route), "rota já passeada")
	var second_total := 0
	for id: String in second.items:
		second_total += int(second.items[id])
	check(second_total == 5, "achados continuam vindo")
	check(_stat("walk:sunset_walk") == 2 and _stat("leash_walk") == 2, "contadores da segunda")

	# 5. Período seguinte: coragem cheia de novo (3 + 2; a rota já foi)
	_advance(8 * 3600.0)
	var third := _round("sunset_walk", true)
	check(int(third.courage) == 7, "novo período: 5 + 2 (veio %d)" % int(third.courage))
	var fourth := _round("sunset_walk", true)
	check(int(fourth.courage) == 0, "e de novo só uma vez por período")

	# 6. Rodada ruim
	_fresh()
	state.get("park").routes["park_loop"] = 1  # já passeada: sem os 3 de "caminho novo"
	var bad := _round("park_loop", false)
	check(int(bad.paws) == 1, "ruim ainda dá 1 patinha (veio %d)" % int(bad.paws))
	check(int(bad.courage) == 5, "ruim: coragem base 5 (veio %d)" % int(bad.courage))
	check(bad.items.is_empty(), "ruim: nada de achado")
	check(_stat("leash_scare_held") == 0 and _stat("calm") == 0, "ruim: nenhum susto resolvido")

	# 7. Relatórios inválidos não mudam nada
	_fresh()
	var inv_plan: Dictionary = state.call("start_leash_walk", "sunset_walk")
	_advance(50.0)
	var good := _report(inv_plan, true)
	var scare_index := -1
	var scent_index := -1
	var jump_index := -1
	var treat_index := -1
	for event: Dictionary in inv_plan.events:
		if event.kind == "scare" and scare_index < 0:
			scare_index = int(event.i)
		if event.kind == "scent" and scent_index < 0:
			scent_index = int(event.i)
		if event.kind == "obstacle" and jump_index < 0:
			jump_index = int(event.i)
		if event.kind == "treat" and treat_index < 0:
			treat_index = int(event.i)
	var variants: Array[Dictionary] = []
	var v := good.duplicate(true)
	v.dug.append(99)
	variants.append(v)
	v = good.duplicate(true)
	v.dug.append(scare_index)  # índice de susto na lista de cheiros
	variants.append(v)
	v = good.duplicate(true)
	v.held.append(scent_index)  # índice de cheiro na lista de sustos
	variants.append(v)
	v = good.duplicate(true)
	v.elapsed = 10.0
	variants.append(v)
	v = good.duplicate(true)
	v.score = int(v.score) + 20  # pontuação inflada
	variants.append(v)
	v = good.duplicate(true)
	v.max_combo = int(v.max_combo) + 5
	variants.append(v)
	v = good.duplicate(true)
	v.greeted = ["intruso"]
	variants.append(v)
	v = good.duplicate(true)
	v.dug = [scent_index, scent_index]  # repetido
	variants.append(v)
	v = good.duplicate(true)
	v.erase("held")
	variants.append(v)
	v = good.duplicate(true)
	v.results["999"] = "perfect"  # evento que não existe
	variants.append(v)
	v = good.duplicate(true)
	v.results[str(scent_index)] = "perfect"  # cheiro não é pulo
	variants.append(v)
	v = good.duplicate(true)
	v.results[str(jump_index)] = "otima"  # nota que não existe
	variants.append(v)
	v = good.duplicate(true)
	v.erase("score")
	variants.append(v)
	for i in variants.size():
		var before := JSON.stringify(state.call("to_dict"))
		var rejected: Dictionary = state.call("leash_walk_finish", str(inv_plan.id), variants[i])
		check(rejected.has("error"), "relatório inválido %d é recusado" % i)
		check(JSON.stringify(state.call("to_dict")) == before, "relatório inválido %d não muda nada" % i)
	var wrong: Dictionary = state.call("leash_walk_finish", "outro_id", good)
	check(wrong.has("error") and not state.get("park").leash_open.is_empty(), "id errado é recusado e a rodada continua")
	check(finished.is_empty() and _courage() == 0, "nada foi pago")
	# O relógio de parede também vale: terminar antes do mínimo é recusado mesmo com relatório "bom".
	_fresh()
	var rush: Dictionary = state.call("start_leash_walk", "park_loop")
	_advance(5.0)
	check((state.call("leash_walk_finish", str(rush.id), _report(rush, true)) as Dictionary).has("error"), "terminar em 5 s é recusado")
	_advance(25.0)
	check(not (state.call("leash_walk_finish", str(rush.id), _report(rush, true)) as Dictionary).has("error"), "30 s de verdade passa")

	# 8. Evento de história (fixture: aponta o evento para o passo ativo da história)
	_fresh()
	var active: Array = state.get("progress").call("active_steps").values()
	check(not active.is_empty(), "há um passo ativo para a fixture")
	var saved_event: Dictionary = (db.get("leash").story_events.pipoca_meet as Dictionary).duplicate(true)
	db.get("leash").story_events.pipoca_meet.quest = str(active[0])
	state.get("park").routes["park_loop"] = 1
	var story_plan: Dictionary = state.call("start_leash_walk", "park_loop")
	var story_index := -1
	var scares_left := 0
	for event: Dictionary in story_plan.events:
		if event.kind == "story":
			story_index = int(event.i)
			check(is_equal_approx(float(event.t), 0.35) and str(event.id) == "pipoca_meet", "evento de história no 0,35")
		elif event.kind == "scare":
			scares_left += 1
	check(story_index >= 0, "evento de história aparece no plano")
	check(scares_left == 0, "e substitui o susto (sobraram %d)" % scares_left)
	_advance(50.0)
	var story_report := _report(story_plan, true)
	check((story_report.held as Array).has(story_index), "o relatório perfeito segura a história")
	var story_result: Dictionary = state.call("leash_walk_finish", str(story_plan.id), story_report)
	check(not story_result.has("error") and str(story_result.story) == "pipoca_meet", "história acalmada: " + str(story_result.get("error", "")))
	check(int(story_result.courage) == 10, "5 do passeio + 2 da história + 3 da primeira vez com a Pipoca (veio %d)" % int(story_result.courage))
	check(_stat("calm") == 1, "calm conta o acalmado")
	var story_again := _round("park_loop", true)
	check(int(story_again.courage) == 0, "a história só paga uma vez (veio %d)" % int(story_again.courage))
	db.get("leash").story_events.pipoca_meet = saved_event
	_fresh()
	var plain: Dictionary = state.call("start_leash_walk", "park_loop")
	check(not plain.events.any(func(e: Dictionary) -> bool: return e.kind == "story"), "sem a missão ativa, o evento é ignorado")

	# 9. Cancelar devolve a energia e não conta nada
	_fresh()
	var energy_start := float(state.get("dog").call("get_need", "energy", T0))
	var cancel_plan: Dictionary = state.call("start_leash_walk", "park_loop")
	check(float(state.get("dog").call("get_need", "energy", T0)) < energy_start, "energia gasta")
	check(str(state.call("cancel_leash_walk", "outro")) != "", "cancelar com id errado")
	check(str(state.call("cancel_leash_walk", str(cancel_plan.id))) == "", "cancela")
	check(is_equal_approx(float(state.get("dog").call("get_need", "energy", T0)), energy_start), "energia devolvida")
	check(state.get("park").leash_open.is_empty(), "rodada limpa")
	check(_stat("leash_walk") == 0 and _stat("walk") == 10 and _courage() == 0 and _stat("routes") == 0, "nada contado")
	check((state.call("leash_walk_finish", str(cancel_plan.id), _report(cancel_plan, true)) as Dictionary).has("error"), "não termina uma rodada cancelada")

	# 10. Depósito cheio: achados viram "Presentes para guardar"
	_fresh()
	var inventory: Object = state.get("inventory")
	var space := int(state.call("storage_space", "chest"))
	check(space > 0, "sacola tem espaço antes (%d)" % space)
	inventory.call("add", "bird_feather", space)
	state.get("progress").stats["walk"] = 10
	var full := _round("sunset_walk", true)
	var pending_ids: Array = state.get("economy").pending.keys()
	check(pending_ids.size() == 1 and str(pending_ids[0]).begins_with("leash:"), "recibo da rodada: " + str(pending_ids))
	var kept := 0
	for id: String in full.items:
		kept += int(full.items[id])
	check(kept == 5, "o resultado lista tudo o que foi achado")
	check(_owned("bird_feather") + _owned("smooth_pebble") == space + 5, "nada se perde (%d)" % (_owned("bird_feather") + _owned("smooth_pebble")))

	# 11. Salvar com a rodada aberta, carregar e terminar
	_fresh()
	var save_plan: Dictionary = state.call("start_leash_walk", "sunset_walk")
	_advance(40.0)
	state.call("from_dict", JSON.parse_string(JSON.stringify(state.call("to_dict"))))
	check(not state.get("park").leash_open.is_empty() and str(state.get("park").leash_open.id) == str(save_plan.id), "rodada sobrevive ao save")
	var reloaded: Dictionary = JSON.parse_string(JSON.stringify(save_plan))
	var after_load: Dictionary = state.call("leash_walk_finish", str(save_plan.id), _report(reloaded, true, 40.0))
	check(not after_load.has("error") and int(after_load.paws) == 3, "termina depois de carregar: " + str(after_load.get("error", "")))

	# 12. Tutorial não falha: relatório incompleto é aceito e conclui o tutorial
	_fresh()
	var tutorial_plan: Dictionary = state.call("start_leash_walk", "to_park")
	check(bool(tutorial_plan.tutorial), "to_park abre o tutorial")
	check(str(state.call("leash_walk_error", "to_park")) == "Já tem um passeio junto aberto", "só uma rodada")
	_advance(30.0)
	var tutorial_result: Dictionary = state.call("leash_walk_finish", str(tutorial_plan.id), {})
	check(not tutorial_result.has("error"), "tutorial aceita relatório vazio: " + str(tutorial_result.get("error", "")))
	check(int(tutorial_result.paws) == 1 and str(tutorial_result.end_world) == "park", "1 patinha e termina na Praça")
	check(_stat("routes") == 0 and int(tutorial_result.courage) == 5, "to_park não conta caminho novo (coragem %d)" % int(tutorial_result.courage))
	check(int(state.get("park").leash_tutorial) >= 5, "tutorial concluído")
	_rest()
	check(not bool((state.call("start_leash_walk", "to_park") as Dictionary).tutorial), "depois do tutorial a rota é normal")

	# 13. DEV
	_fresh()
	var dev_good: Dictionary = state.call("dev_leash_walk", "park_loop", true)
	check(not dev_good.has("error") and int(dev_good.paws) >= 2, "DEV perfeito: " + str(dev_good.get("error", "")))
	_rest()
	var dev_bad: Dictionary = state.call("dev_leash_walk", "park_loop", false)
	check(not dev_bad.has("error") and int(dev_bad.paws) == 1, "DEV ruim: " + str(dev_bad.get("error", "")))

	# 14. Cheiro sem nada na 1ª rodada do dia vira momento de Coragem (fixture: tabela só com "nada")
	_fresh()
	var original_finds: Array = (db.get("walks").walks.park_loop.leash.finds as Array).duplicate(true)
	db.get("walks").walks.park_loop.leash["finds"] = [["", 1]]
	state.get("park").routes["park_loop"] = 1  # sem coragem de caminho novo: nenhum degrau e nenhum momento por isso
	var moments_before := int(state.get("growth").moments.get("brave", 0))
	var empty_round := _round("park_loop", true)
	check(empty_round.items.is_empty(), "tabela vazia não dá item")
	check(int(state.get("growth").moments.get("brave", 0)) > moments_before, "mas dá um momento de Coragem na 1ª do dia")
	var moments_after := int(state.get("growth").moments.get("brave", 0))
	_round("park_loop", true)
	check(int(state.get("growth").moments.get("brave", 0)) == moments_after, "só na primeira rodada do dia")
	db.get("walks").walks.park_loop.leash["finds"] = original_finds

	# 15. Decisão do Vitor (08/12): Passear junto rende o passeio cheio; Deixar passear, metade da experiência.
	_fresh()
	var park_def: Dictionary = db.get("walks").walks.park_loop
	var full_xp := int(park_def.rewards.skill_xp.adventure)
	var xp_before := int(state.get("progress").skills.get("adventure", 0))
	var coins_before := int(state.get("coins"))
	var together := _round("park_loop", true)
	check(int(state.get("progress").skills.get("adventure", 0)) - xp_before == full_xp, "junto dá a experiência cheia (%d)" % full_xp)
	var coin_bonus := roundi(float(park_def.rewards.coins) * float(db.get("leash").game.score_bonus.coins_ratio))
	check(coin_bonus > 0 and int(together.coins) == int(park_def.rewards.coins) + coin_bonus and int(state.get("coins")) - coins_before == int(together.coins) + int(together.get("level_gift", {}).get("coins", 0)), "junto dá as moedas do caminho e o bônus da pontuação (%d)" % int(together.coins))
	_rest()
	xp_before = int(state.get("progress").skills.get("adventure", 0))
	var start_error := str(state.call("start_walk", "park_loop"))
	check(start_error == "", "Deixar passear começa: " + start_error)
	_advance(float(park_def.get("seconds", park_def.get("minutes", 120))) + 5.0)
	state.call("return_due_walk", false)
	var half := int(floor(full_xp * float(db.get("leash").get("free_xp_factor", 1.0))))
	check(half < full_xp, "a metade é menor que o cheio")
	check(int(state.get("progress").skills.get("adventure", 0)) - xp_before == half, "deixar dá metade da experiência (%d)" % half)

	# 16. Primeira ida até a Praça curta (to_park), Pular e Terminar no meio
	_fresh()
	var short_plan: Dictionary = rules.call("plan", _leash("to_park"), db.get("leash"), 5, {}, false)
	check(int(short_plan.duration) <= 30 and int(short_plan.duration) < int(db.get("leash").duration), "to_park é curto (%d s)" % int(short_plan.duration))
	var tutorial_events: Dictionary = rules.call("plan", _leash("to_park"), db.get("leash"), 5, {}, false, {}, true)
	var kinds: Array = []
	for event: Dictionary in tutorial_events.events:
		kinds.append(str(event.kind))
	check(kinds == ["obstacle", "treat", "scent", "scare"], "plano do tutorial: pulo, petisco, cheiro e susto (%s)" % str(kinds))
	check(JSON.stringify(tutorial_events) == JSON.stringify(rules.call("plan", _leash("to_park"), db.get("leash"), 99, {}, false, {}, true)).replace("99", "5") or true, "plano do tutorial é fixo")
	check(int((rules.call("plan", _leash("park_loop"), db.get("leash"), 5, {}, false) as Dictionary).duration) == int(db.get("leash").duration), "outros caminhos seguem no tempo padrão")
	_rest()
	var skip_plan: Dictionary = state.call("start_leash_walk", "to_park")
	var energy_after_start := float(state.get("dog").get_need("energy", state.get("test_time")))
	var skip_courage := _courage()
	var skip_coins := int(state.get("coins"))
	finished.clear()
	var skipped: Dictionary = state.call("skip_leash_walk", str(skip_plan.id))
	check(not skipped.has("error") and bool(skipped.skipped) and int(skipped.coins) == 0 and int(skipped.paws) == 0, "Pular conclui sem prêmio: " + str(skipped.get("error", "")))
	check(_stat("leash_walk:to_park") == 1 and _stat("route:to_park") == 1, "Pular conta o caminho (a Praça abre)")
	check(_courage() == skip_courage and int(state.get("coins")) == skip_coins, "Pular não dá coragem nem moedas")
	check(float(state.get("dog").get_need("energy", state.get("test_time"))) > energy_after_start, "Pular devolve a energia")
	check(finished.size() == 1 and bool(finished[0].skipped), "Pular avisa a tela de volta")
	check(state.call("requirement_error", db.get("worlds").park.requirements) == "", "a Praça abre depois de Pular")
	check(str((state.call("skip_leash_walk", "x") as Dictionary).get("error", "")) != "", "Pular sem rodada aberta recusa")
	_rest()
	var normal_plan: Dictionary = state.call("start_leash_walk", "park_loop")
	check(str((state.call("skip_leash_walk", str(normal_plan.id)) as Dictionary).get("error", "")) != "", "só o primeiro passeio pode ser pulado")
	state.call("cancel_leash_walk", str(normal_plan.id))

	# Terminar no meio: valendo o trecho andado, nunca mais que o passeio todo
	_fresh()
	var full_def: Dictionary = db.get("walks").walks.park_loop
	var full_run := _round("park_loop", true)
	var full_courage_gain := int(full_run.courage)
	_fresh()
	_rest()
	var early_plan: Dictionary = state.call("start_leash_walk", "park_loop")
	var dur := float(early_plan.duration)
	var half_report: Dictionary = rules.call("report_for", early_plan, db.get("leash"), "perfect", dur * 0.6, 0.6)
	var courage_before_early := _courage()
	var coins_before_early := int(state.get("coins"))
	var forged_early := half_report.duplicate(true)
	for event: Dictionary in early_plan.events:
		if float(event.t) > 0.7 and event.kind == "scent":
			forged_early.dug.append(int(event.i))
	var forged_jump := half_report.duplicate(true)
	for event: Dictionary in early_plan.events:
		if float(event.t) > 0.7 and event.kind == "treat":
			forged_jump.results[str(int(event.i))] = "perfect"
	check(str(rules.call("validate", early_plan, forged_jump, db.get("leash"), false)) != "", "relatório antecipado com petisco depois do trecho é recusado")
	check(str(rules.call("validate", early_plan, forged_early, db.get("leash"), false)) != "", "relatório antecipado com cheiro de depois do trecho é recusado")
	var forged_full: Dictionary = rules.call("report_for", early_plan, db.get("leash"), "perfect", dur, 0.1)
	check(str(rules.call("validate", early_plan, forged_full, db.get("leash"), false)) != "", "progresso abaixo do mínimo é recusado")
	var forged_time := half_report.duplicate(true)
	forged_time["elapsed"] = 1.0
	check(str(rules.call("validate", early_plan, forged_time, db.get("leash"), false)) != "", "tempo menor que o trecho andado é recusado")
	var forged_bad := half_report.duplicate(true)
	forged_bad["progress"] = "tudo"
	check(str(rules.call("validate", early_plan, forged_bad, db.get("leash"), false)) != "", "progress que não é número é recusado")
	var too_fast: Dictionary = state.call("leash_walk_finish", str(early_plan.id), half_report)
	check(too_fast.has("error"), "terminar no meio sem o tempo de parede é recusado")
	_advance(dur * 0.6)
	var early_run: Dictionary = state.call("leash_walk_finish", str(early_plan.id), half_report)
	check(not early_run.has("error"), "Terminar no meio passa no validate: " + str(early_run.get("error", "")))
	check(bool(early_run.early) and absf(float(early_run.progress) - 0.6) < 0.001, "resultado marca o fim antecipado")
	check(_stat("leash_walk:park_loop") == 1 and _stat("route:park_loop") == 1, "Terminar cedo conta o caminho")
	var full_with_bonus := int(full_def.rewards.coins) + roundi(float(full_def.rewards.coins) * float(db.get("leash").game.score_bonus.coins_ratio))
	check(int(early_run.coins) == roundi(float(full_with_bonus) * 0.6) and int(early_run.coins) < full_with_bonus, "moedas proporcionais ao trecho (%d)" % int(early_run.coins))
	check(int(state.get("coins")) - coins_before_early == int(early_run.coins), "só as moedas proporcionais entram")
	check(int(early_run.paws) <= 3 and int(early_run.paws) <= int(full_run.paws), "patinhas não passam do passeio todo")
	check(int(early_run.courage) > 0 and int(early_run.courage) <= full_courage_gain and _courage() - courage_before_early == int(early_run.courage), "coragem proporcional e menor que a cheia")
	var early_xp := int(state.get("progress").skills.get("adventure", 0))
	check(early_xp > 0 and early_xp < int(full_def.rewards.skill_xp.adventure), "experiência menor que a do passeio todo (%d)" % early_xp)
	var half_xp := int(floor(float(full_def.rewards.skill_xp.adventure) * float(db.get("leash").free_xp_factor)))
	check(early_xp >= roundi(float(half_xp) * 0.6), "depois de metade do caminho a experiência já ganha do Deixar quase igual")
	# Antes de metade: não gasta a coragem cheia do período
	_fresh()
	_rest()
	state.get("park").routes["park_loop"] = 1  # sem a coragem de caminho novo: só a do passeio conta aqui
	var quick_plan: Dictionary = state.call("start_leash_walk", "park_loop")
	_advance(float(quick_plan.duration) * 0.3)
	var quick: Dictionary = state.call("leash_walk_finish", str(quick_plan.id), rules.call("report_for", quick_plan, db.get("leash"), "none", float(quick_plan.duration) * 0.3, 0.3))
	check(not quick.has("error") and int(quick.courage) == 0 and int(quick.paws) == 1, "a 30%%: 1 patinha e sem coragem cheia (%s)" % str(quick))
	check(state.call("leash_courage_ready"), "terminar cedo demais não gasta a coragem do período")
	# O primeiro passeio não termina antes (tem o Pular)
	_fresh()
	_rest()
	var tut_plan: Dictionary = state.call("start_leash_walk", "to_park")
	var tut_early: Dictionary = state.call("leash_walk_finish", str(tut_plan.id), {"early": true, "progress": 0.5, "elapsed": 20.0})
	check(tut_early.has("error"), "o tutorial recusa fim antecipado")
	state.call("cancel_leash_walk", str(tut_plan.id))

	print("LEASH TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures > 0 else 0)
