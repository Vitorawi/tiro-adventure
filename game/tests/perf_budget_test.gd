extends SceneTree
## Orçamento de desempenho (PC, limites generosos): avaliação de missões em cache, emissão de state_changed,
## telas escondidas sem reconstruir às escondidas. Não substitui medir no celular (tools/perf_report.py).
var failures := 0
var state: Node
var events: Node
var main: Control

func _initialize() -> void: _run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("PERF BUDGET: " + message)

func frames(n: int = 4) -> void:
	for i in n: await process_frame

func _ms(c: Callable, n: int = 5) -> float:
	var t := Time.get_ticks_usec()
	for i in n: c.call()
	return float(Time.get_ticks_usec() - t) / 1000.0 / n

func _run() -> void:
	OS.set_environment("TIRO_TEST_TAG", "perf_budget")
	state = root.get_node("GameState")
	events = root.get_node("Events")
	var db: Node = root.get_node("Database")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames(10)
	state.call("dev_jump_to_chapter", 10)
	for id in ["silo", "warehouse", "chicken_coop", "cow_barn", "workbench", "mill"]:
		state.call("dev_grant_upgrade", id)
	await frames(10)
	events.world_requested.emit("farm", "")
	await frames(40)
	var progress: Object = state.get("progress")
	_cache_matches_brute_force(progress, db)
	_ready_count_matches(db)
	_cache_invalidation(progress, db)
	var quests_ms := _ms(func(): state.call("ready_quest_count"))
	print("ready_quest_count %.2f ms" % quests_ms)
	check(quests_ms < 20.0, "ready_quest_count %.1f ms (limite 20)" % quests_ms)
	var t := Time.get_ticks_usec()
	state.call("_changed")
	var changed_ms := float(Time.get_ticks_usec() - t) / 1000.0
	print("_changed completo %.2f ms" % changed_ms)
	check(changed_ms < 80.0, "_changed completo %.1f ms (limite 80)" % changed_ms)
	t = Time.get_ticks_usec()
	events.state_changed.emit()
	var emit_ms := float(Time.get_ticks_usec() - t) / 1000.0
	print("state_changed %.2f ms" % emit_ms)
	check(emit_ms < 80.0, "state_changed %.1f ms (limite 80)" % emit_ms)
	await _hidden_screens_do_not_rebuild()
	if failures == 0: print("PERF BUDGET TEST: PASS")
	else: print("PERF BUDGET TEST: FAIL")
	quit(1 if failures > 0 else 0)

## As listas em cache dão o mesmo resultado da varredura direta, em vários pontos da história.
func _cache_matches_brute_force(progress: Object, db: Node) -> void:
	var quests: Dictionary = db.get("quests")
	var chapters: int = (db.get("progression") as Dictionary).chapters.size()
	var saved: Dictionary = (progress.get("claimed_quests") as Dictionary).duplicate()
	var main_ids: Array = []
	for chapter in range(1, chapters + 1):
		main_ids.append_array(_brute_main(quests, chapter))
	for step in range(0, main_ids.size() + 1, 7):
		var claimed := {}
		for i in step: claimed[main_ids[i]] = true
		progress.set("claimed_quests", claimed)
		for chapter in range(1, chapters + 1):
			check(progress.call("main_quests", chapter) == _brute_main(quests, chapter), "main_quests(%d) igual à varredura" % chapter)
		var expected_chapter := chapters + 1
		var expected_current := ""
		for chapter in range(1, chapters + 1):
			for id: String in _brute_main(quests, chapter):
				if not claimed.has(id) and expected_chapter > chapters:
					expected_chapter = chapter
					expected_current = id
		check(progress.call("chapter_index") == expected_chapter, "chapter_index em %d passos" % step)
		check(progress.call("current_main_quest") == expected_current, "current_main_quest em %d passos" % step)
	var lines: Array[String] = []
	for id: String in quests:
		if quests[id].get("kind", "side") == "line" and not lines.has(str(quests[id].line)):
			lines.append(str(quests[id].line))
	check(progress.call("lines") == lines, "lines() igual à varredura")
	for line in lines:
		var expected: Array[String] = []
		for id: String in quests:
			if quests[id].get("kind", "side") == "line" and str(quests[id].line) == line: expected.append(id)
		expected.sort_custom(func(a: String, b: String) -> bool: return int(quests[a].order) < int(quests[b].order))
		check(progress.call("line_quests", line) == expected, "line_quests(%s) igual à varredura" % line)
	progress.set("claimed_quests", saved)

func _brute_main(quests: Dictionary, chapter: int) -> Array[String]:
	var result: Array[String] = []
	for id: String in quests:
		if quests[id].get("kind", "side") == "main" and int(quests[id].get("chapter", 0)) == chapter: result.append(id)
	result.sort_custom(func(a: String, b: String) -> bool: return int(quests[a].order) < int(quests[b].order))
	return result

## A contagem otimizada de missões prontas é a mesma da definição direta (quest_error vazio).
func _ready_count_matches(db: Node) -> void:
	for chapter in [1, 4, 8, 10]:
		state.call("dev_jump_to_chapter", chapter)
		var brute := 0
		for id: String in db.get("quests"):
			if state.call("quest_error", id) == "": brute += 1
		check(state.call("ready_quest_count") == brute, "ready_quest_count no capítulo %d (%d)" % [chapter, brute])
	state.call("dev_jump_to_chapter", 10)

## Trocar Database.quests em memória (como os testes fazem) invalida o cache.
func _cache_invalidation(progress: Object, db: Node) -> void:
	var original: Dictionary = db.get("quests")
	var trimmed := original.duplicate(true)
	var removed := ""
	for id: String in trimmed:
		if trimmed[id].get("kind", "side") == "main" and int(trimmed[id].get("chapter", 0)) == 1:
			removed = id
			break
	trimmed.erase(removed)
	db.set("quests", trimmed)
	check(not (progress.call("main_quests", 1) as Array).has(removed), "cache invalida ao trocar Database.quests")
	db.set("quests", original)
	check((progress.call("main_quests", 1) as Array).has(removed), "cache volta ao restaurar Database.quests")

## Aba/folha escondida não reconstrói a cada state_changed; ao reaparecer, atualiza uma vez.
func _hidden_screens_do_not_rebuild() -> void:
	var counter := [0]
	var holder := Control.new()
	main.add_child(holder)
	var live: Control = (load("res://scripts/ui/sheet_builder.gd") as GDScript).get("LiveBox").new(func(box: VBoxContainer) -> void:
		counter[0] += 1
		box.add_child(Label.new()))
	holder.add_child(live)
	await frames(3)
	var base: int = counter[0]
	holder.visible = false
	for i in 5: events.state_changed.emit()
	await frames(3)
	check(counter[0] == base, "LiveBox escondida não reconstrói (%d → %d)" % [base, counter[0]])
	holder.visible = true
	await frames(3)
	check(counter[0] == base + 1, "LiveBox reconstrói uma vez ao reaparecer (%d → %d)" % [base, counter[0]])
	holder.queue_free()
	var pet: Node = main.find_child("PetScreen", true, false)
	main.call("show_screen", &"tasks")
	await frames(3)
	pet.set("_refresh_stale", false)
	events.state_changed.emit()
	check(pet.get("_refresh_stale") == true, "PetScreen escondida só marca para atualizar")
	main.call("show_screen", &"pet")
	await frames(3)
	check(pet.get("_refresh_stale") == false, "PetScreen atualiza ao reaparecer")
