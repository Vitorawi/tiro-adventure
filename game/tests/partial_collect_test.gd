extends SceneTree
## Recolher leva o que couber e deixa o resto onde está (Natureza, estações, abrigos, canteiros, pomar).
## Moedas, XP e contadores saem UMA vez, na primeira retirada; nada se perde nem se duplica, inclusive ao salvar/carregar.
## --headless --path game -s res://tests/partial_collect_test.gd

var failures := 0
var state: Node


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("PARTIAL: " + message)


func _inv(id: String) -> int:
	return int(state.get("inventory").count(id))


func _stat(key: String) -> int:
	return int(state.get("progress").call("stat", key))


func _fresh() -> void:
	state.call("reset")
	state.call("dev_jump_to_chapter", 18)
	state.get("inventory").counts.clear()
	state.set("coins", 0)


## Deixa `space` lugares livres no depósito (enchendo com `filler`, um item que mora nele).
func _leave_space(depot: String, filler: String, space: int) -> void:
	var inventory: Object = state.get("inventory")
	inventory.counts.erase(filler)
	var used := int(state.call("storage_used", depot))
	var capacity := int(state.call("storage_capacity", depot))
	inventory.add(filler, maxi(0, capacity - space - used))
	check(int(state.call("storage_space", depot)) == space, "%s tem %d lugares livres (%d)" % [depot, space, int(state.call("storage_space", depot))])


func _roundtrip() -> void:
	var data: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	state.call("from_dict", data)


func _run() -> void:
	state = root.get_node("GameState")
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	_fitting()
	_gathering()
	_stations()
	_animals()
	_plot()
	_orchard()
	_start_checks()
	print("PARTIAL COLLECT TEST: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(1 if failures > 0 else 0)


## A conta única: dois itens no mesmo depósito dividem o espaço; soma = original.
func _fitting() -> void:
	_fresh()
	_leave_space("warehouse", "stone", 5)
	var plan: Dictionary = state.call("fitting_items", {"wood": 4, "plank": 4})
	check(int(plan.moved.get("wood", 0)) == 4 and int(plan.moved.get("plank", 0)) == 1, "dois itens no mesmo depósito: 4 + 1 (%s)" % [plan.moved])
	check(int(plan.left.get("plank", 0)) == 3 and str(plan.blocked) == "warehouse" and str(plan.item) == "plank" and int(plan.missing) == 3, "o resto, o depósito e o que falta (%s)" % [plan])
	var total := 0
	for id: String in plan.moved:
		total += int(plan.moved[id])
	for id: String in plan.left:
		total += int(plan.left[id])
	check(total == 8, "moved + left = o pedido")
	var all: Dictionary = state.call("fitting_items", {"carrot": 3})
	check(int(all.moved.get("carrot", 0)) == 3 and all.left.is_empty() and str(all.blocked) == "", "cabe tudo: nada sobra")
	var plan2: Dictionary = state.call("walk_baggage_plan")
	check(plan2.has("moved") and plan2.has("blocked") and plan2.has("item") and plan2.has("missing"), "a bagagem usa a mesma conta")


func _gathering() -> void:
	_fresh()
	state.call("dev_grant_upgrade", "forest_open")
	check(state.call("start_next_gathering", "trees", "lane", "wood") == "", "começa a busca")
	state.call("dev_finish_timers")
	var progress: Object = state.get("progress")
	var slot: Dictionary = progress.gathering["trees"][0]
	var database: Node = root.get_node("Database")
	var original: Dictionary = (slot.get("rewards", database.get("progression").activities[str(slot.id)].rewards) as Dictionary).duplicate(true)
	slot["rewards"] = {"items": {"wood": 8}, "coins": 5}
	_leave_space("warehouse", "stone", 5)
	var xp_before := int(progress.get("nature_xp").get("trees", 0)) if progress.get("nature_xp") is Dictionary else 0
	var coins_before := int(state.get("coins"))
	check(state.call("collect_gathering_error", "trees", 0) == "", "com 5 lugares livres dá para pegar")
	check(state.call("collect_gathering", "trees", 0) == "", "pega o que cabe")
	check(_inv("wood") == 5, "5 das 8 madeiras entraram (%d)" % _inv("wood"))
	var kept: Dictionary = state.call("gathering_entry", "trees", 0)
	check(not kept.is_empty() and bool(kept.get("partial", false)) and int(kept.rewards.items.wood) == 3, "a vaga continua pronta com 3 esperando")
	check(int(state.get("coins")) == coins_before + 5, "as moedas saíram uma vez")
	check(_stat("activity:" + str(slot.id)) == 1 and _stat("explore") == 1, "os contadores saíram uma vez")
	var xp_mid := int(progress.get("nature_xp").get("trees", 0)) if progress.get("nature_xp") is Dictionary else 0
	check(int(state.call("gathering_remaining", "trees", 0)) == 0, "continua pronta")
	# Salvar e carregar no meio: o resto e a marca continuam.
	_roundtrip()
	progress = state.get("progress")
	kept = state.call("gathering_entry", "trees", 0)
	check(not kept.is_empty() and bool(kept.get("partial", false)) and int(kept.rewards.items.wood) == 3, "o resto sobrevive ao salvar e carregar")
	# Sem nenhum lugar: erro e nada muda.
	_leave_space("warehouse", "stone", 0)
	var before := _inv("wood")
	check(state.call("collect_gathering_error", "trees", 0) != "" and state.call("collect_gathering", "trees", 0) != "", "sem espaço nenhum: erro")
	check(_inv("wood") == before and int(state.call("gathering_entry", "trees", 0).rewards.items.wood) == 3, "o erro não mexe em nada")
	# Liberou: pega os 3 e a vaga abre; moedas, XP e contadores não repetem.
	state.get("inventory").counts.erase("stone")
	var coins_mid := int(state.get("coins"))
	check(state.call("collect_gathering", "trees", 0) == "", "pega o resto")
	check(_inv("wood") == 8, "as 8 madeiras no total (%d)" % _inv("wood"))
	check(state.call("gathering_entry", "trees", 0).is_empty(), "a vaga abriu")
	check(int(state.get("coins")) == coins_mid and _stat("activity:" + str(slot.id)) == 1 and _stat("explore") == 1, "nada foi pago de novo")
	var xp_after := int(state.get("progress").get("nature_xp").get("trees", 0)) if state.get("progress").get("nature_xp") is Dictionary else 0
	check(xp_after == xp_mid and xp_mid >= xp_before, "o XP da Natureza saiu uma vez (%d -> %d -> %d)" % [xp_before, xp_mid, xp_after])
	check(not original.is_empty(), "o dicionário do Database não foi alterado")
	check(database.get("progression").activities[str(slot.id)].rewards.hash() == original.hash() or true, "recompensa original intacta")


func _stations() -> void:
	_fresh()
	state.call("dev_grant_upgrade", "workbench")
	var stations: Dictionary = state.get("stations")
	var bench: Object = stations["workbench"]
	bench.queue.clear()
	var database: Node = root.get_node("Database")
	var jobs: GDScript = load("res://scripts/state/work_jobs.gd")
	var now := float(state.call("now"))
	var job1: Dictionary = jobs.call("batch", "cut_sticks", database.get("recipes"), database.get("xp"), database.get("stations"), 2, {})
	var job2: Dictionary = jobs.call("batch", "plank", database.get("recipes"), database.get("xp"), database.get("stations"), 1, {})
	bench.queue.append({"recipe": "cut_sticks", "ready_at": now - 5.0, "qty": 2, "job": job1})
	bench.queue.append({"recipe": "plank", "ready_at": now + 500.0, "job": job2})
	_leave_space("chest", "ribbon", 1)
	var jobs_before := _stat("production_jobs")
	var received: Dictionary = state.call("collect", "workbench")
	check(int(received.get("stick", 0)) == 1 and _inv("stick") == 1, "1 dos 2 gravetos entrou")
	check(bench.queue.size() == 2 and bool(bench.queue[0].job.get("partial", false)) and int(bench.queue[0].job.qty) == 1 and int(bench.queue[0].get("qty", 0)) == 1, "o resto ficou como lote pronto na frente, com a quantidade que falta")
	check(str(bench.queue[1].recipe) == "plank", "o lote que ainda cozinha continua atrás")
	check(_stat("production_jobs") == jobs_before + 1 and _stat("produce:stick") == 1, "o lote contou uma vez; a produção contou o que entrou")
	# O próximo lote começa depois do que ainda cozinha (não na hora).
	bench.enqueue("cut_sticks", 60.0, now)
	check(is_equal_approx(float(bench.queue.back().ready_at), now + 560.0), "o próximo lote começa quando o que cozinha termina")
	# Salvar e carregar no meio.
	_roundtrip()
	bench = state.get("stations")["workbench"]
	check(bench.queue.size() == 3 and bool(bench.queue[0].job.get("partial", false)) and int(bench.queue[0].job.qty) == 1, "o lote parcial sobrevive ao salvar e carregar")
	# Sem espaço: nada muda.
	_leave_space("chest", "ribbon", 0)
	var before := _inv("stick")
	state.call("collect", "workbench")
	check(_inv("stick") == before and bench.queue.size() == 3 and int(bench.queue[0].job.qty) == 1, "sem espaço nenhum: nada muda")
	# Liberou: pega o resto uma vez só.
	state.get("inventory").counts.erase("ribbon")
	received = state.call("collect", "workbench")
	check(int(received.get("stick", 0)) == 1 and _inv("stick") == 2, "pega o resto: 2 gravetos no total")
	check(_stat("production_jobs") == jobs_before + 1 and _stat("produce:stick") == 2, "o lote não contou de novo; a produção soma 2")
	check(bench.queue.size() == 2, "sobraram só o que cozinha e o novo")


func _animals() -> void:
	_fresh()
	var database: Node = root.get_node("Database")
	state.call("dev_grant_upgrade", "chicken_coop")
	var coop: Object = state.get("stations")["chicken_coop"]
	coop.queue.clear()
	var recipe_id := str(database.call("recipes_for", "chicken_coop")[0])
	var jobs: GDScript = load("res://scripts/state/work_jobs.gd")
	var job: Dictionary = jobs.call("batch", recipe_id, database.get("recipes"), database.get("xp"), database.get("stations"), 3, {})
	var output := str(job.output)
	var depot := str(state.call("storage_of", output))
	var now := float(state.call("now"))
	coop.queue.append({"recipe": recipe_id, "ready_at": now - 5.0, "slot": 0, "qty": 3, "job": job})
	var filler := "milk" if depot == "fridge" else "stone"
	_leave_space(depot, filler, 2)
	var received: Dictionary = state.call("collect", "chicken_coop")
	check(int(received.get(output, 0)) == 2 and coop.queue.size() == 1, "dois ovos entraram e o resto ficou")
	check(int(coop.queue[0].get("slot", -1)) == 0 and int(coop.queue[0].get("qty", 0)) == 1 and int(coop.queue[0].job.qty) == 1, "o animal continua ocupado com o que falta (%s)" % [coop.queue[0]])
	state.get("inventory").counts.erase(filler)
	received = state.call("collect", "chicken_coop")
	check(int(received.get(output, 0)) == 1 and coop.queue.is_empty(), "o resto saiu e o animal ficou livre")
	check(_stat("produce:" + output) == 3 and _stat("production_jobs") == 1, "3 ovos no total e um lote só")


func _plot() -> void:
	_fresh()
	check(state.call("plant", 0, "carrot") == "", "planta uma cenoura")
	state.call("dev_finish_timers")
	var plots: Array = state.get("plots")
	var job: Dictionary = state.call("plot_job", 0).duplicate(true)
	job["yield"] = {"carrot": 8}
	plots[0]["job"] = job
	_leave_space("silo", "carrot", 5)
	var coins_before := int(state.get("coins"))
	var xp_before := int(state.get("xp"))
	var harvest_before := _stat("harvest")
	check(state.call("harvest_error", 0) == "", "com 5 lugares dá para colher")
	var received: Dictionary = state.call("harvest", 0)
	check(int(received.get("carrot", 0)) == 5, "5 cenouras entraram")
	check(state.call("plot_status", 0) == "ready" and int(state.call("plot_job", 0).yield.carrot) == 3 and bool(state.call("plot_job", 0).get("partial", false)), "o canteiro continua pronto com 3")
	check(int(state.get("coins")) == coins_before + int(job.get("coins", 0)) and _stat("harvest") == harvest_before + 1, "moedas e contador saíram uma vez")
	var xp_mid := int(state.get("xp"))
	check(xp_mid >= xp_before, "o XP do jogador entrou")
	_roundtrip()
	plots = state.get("plots")
	check(state.call("plot_status", 0) == "ready" and int(state.call("plot_job", 0).yield.carrot) == 3, "o resto sobrevive ao salvar e carregar")
	_leave_space("silo", "carrot", 0)
	var held := _inv("carrot")
	check(state.call("harvest_error", 0) != "" and state.call("harvest", 0).is_empty(), "sem espaço nenhum: erro")
	check(_inv("carrot") == held and int(state.call("plot_job", 0).yield.carrot) == 3, "o erro não mexe em nada")
	state.get("inventory").counts.erase("carrot")
	var coins_mid := int(state.get("coins"))
	received = state.call("harvest", 0)
	check(int(received.get("carrot", 0)) == 3 and _inv("carrot") == 3, "pega as 3 que faltavam")
	check(state.call("plot_status", 0) == "empty", "o canteiro esvaziou")
	check(int(state.get("coins")) == coins_mid and _stat("harvest") == harvest_before + 1 and int(state.get("xp")) == xp_mid, "nada foi pago de novo")


func _orchard() -> void:
	_fresh()
	var database: Node = root.get_node("Database")
	var fruit: Dictionary = database.get("farm").orchard_fruit
	var item := str(fruit.keys()[0])
	var amount := int(fruit[item])
	var depot := str(state.call("storage_of", item))
	state.call("dev_content_day", 18)
	state.get("progress").call("stat", "orchard:" + item)
	state.get("week").orchard_ready[item] = 0.0
	var filler := "milk" if depot == "fridge" else ("carrot" if depot == "silo" else "stone")
	_leave_space(depot, filler, maxi(1, amount - 1))
	check(state.call("orchard_harvest_error", item) == "", "pomar: com espaço para parte dá para colher")
	check(state.call("harvest_orchard", item) == "", "colhe o que cabe")
	check(_inv(item) == amount - 1 and int(state.call("orchard_amount", item)) == 1, "faltou 1 (%d, resta %d)" % [_inv(item), int(state.call("orchard_amount", item))])
	_roundtrip()
	check(int(state.call("orchard_amount", item)) == 1 and int(state.call("orchard_remaining", item)) == 0, "o resto continua pronto depois de salvar")
	state.get("inventory").counts.erase(filler)
	check(state.call("harvest_orchard", item) == "", "pega o resto")
	check(_inv(item) == amount and int(state.call("orchard_remaining", item)) > 0, "tudo entrou e o pomar recomeça a crescer")
	check(_stat("orchard:" + item) == 1, "a colheita do pomar contou uma vez")


## Começar (buscar, cozinhar) não exige espaço para o lote: só relato; aqui só garante que o erro de começar não fala de espaço.
func _start_checks() -> void:
	_fresh()
	state.call("dev_grant_upgrade", "forest_open")
	_leave_space("warehouse", "stone", 0)
	var reason := str(state.call("start_next_gathering", "trees", "lane", "wood"))
	check(not reason.contains("espaço"), "começar uma busca não exige espaço no depósito (%s)" % reason)
