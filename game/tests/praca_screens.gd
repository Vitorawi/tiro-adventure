extends SceneTree
## Medida (não é teste): quantas telas aparecem do dev_start_teething até o fim do capítulo 17, passo a passo.
## Completa cada passo pelo atalho DEV (o que vale aqui são as novidades, capítulos e lições que a interface mostraria,
## que dependem do estado e não de como o passo foi feito) e imita as decisões do `main.gd._announce`.
## Uso: godot --headless --path game -s res://tests/praca_screens.gd  → build/praca_screens.txt

var state: Node
var db: Node
var places: Script
var log: Array[String] = []
var counts := {}
var pending_quests: Array[String] = []
var pending_chapter := 0
var pending_grew := ""
var seen_lessons := {}
var current := ""
var per_chapter := {}
var manual_claims := 0
var auto_claims := 0


func _initialize() -> void:
	run.call_deferred()


func _add(kind: String, detail: String) -> void:
	counts[kind] = int(counts.get(kind, 0)) + 1
	var ch: int = state.progress.chapter_index()
	per_chapter[ch] = int(per_chapter.get(ch, 0)) + 1
	log.append("[cap %d · %s] TELA %s · %s" % [ch, current, kind, detail])


func run() -> void:
	root.get_node("SaveManager").free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	places = load("res://scripts/ui/places.gd")
	state.set_script(load("res://tests/friend_clock.gd"))
	state.set("test_time", 1791957600.0)
	state.set("unlimited_storage", false)
	var events := root.get_node("Events")
	events.quest_completed.connect(func(id: String) -> void: pending_quests.append(id))
	events.chapter_completed.connect(func(index: int) -> void: pending_chapter = index)
	events.grew.connect(func(phase: String) -> void: pending_grew = phase)
	state.call("dev_start_teething")
	state.call("mark_seen", state.call("new_unlocks"))
	pending_quests.clear()
	var guard := 0
	while state.progress.chapter_index() <= 17 and guard < 90:
		guard += 1
		var id: String = state.progress.current_main_quest()
		if id == "":
			break
		current = id
		_lessons()
		state.call("dev_complete_main_step")
		_flush()
		if state.progress.chapter_index() >= 18:
			break
	var lines: Array[String] = ["TELAS GRANDES, DO DEV_START_TEETHING AO FIM DO CAPÍTULO 17"]
	var total := 0
	for k: String in counts:
		total += int(counts[k])
	lines.append("Total: %d" % total)
	for k: String in counts:
		lines.append("  %3d  %s" % [int(counts[k]), k])
	lines.append("Por capítulo: " + str(per_chapter))
	lines.append("Prêmios entregues sozinhos: %d · à mão: %d" % [auto_claims, manual_claims])
	lines.append("")
	lines.append_array(log)
	var file := FileAccess.open(ProjectSettings.globalize_path("res://../build/praca_screens.txt"), FileAccess.WRITE)
	file.store_string("\n".join(lines))
	file.close()
	print("\n".join(lines))
	quit(0)


## Lições tardias que a `WeekTutorial` apresentaria agora (mesmas condições estáticas do `_pick`).
func _lessons() -> void:
	var day: int = state.call("content_day")
	for lesson: Dictionary in db.week_tutorials:
		if not bool(lesson.get("late", false)) or lesson.day > day or lesson.get("native", false):
			continue
		var rec: Dictionary = state.week.tutorial.get(lesson.id, {})
		if rec.get("done", false) or seen_lessons.has(lesson.id):
			continue
		var quest := str(lesson.get("quest", ""))
		if quest != "" and not state.call("quest_unlocked", quest):
			continue
		if lesson.has("after_quest") and not state.progress.claimed_quests.has(str(lesson.after_quest)):
			continue
		if lesson.has("after") and state.progress.stat(str(lesson.after)) < int(lesson.get("after_min", 1)):
			continue
		seen_lessons[lesson.id] = true
		_add("lição (mão/balão)", "%s: %s" % [lesson.id, str(lesson.get("title", ""))])


func _flush() -> void:
	for id: String in pending_quests:
		if bool(db.quests[id].get("auto_claim", false)):
			auto_claims += 1
		else:
			manual_claims += 1
			# Pegar à mão = tocar na pílula, abrir o cartão do passo e tocar em Pegar.
			_add("Pegar à mão (cartão do passo)", id)
	var unlocks: Array[String] = []
	unlocks.assign(state.new_unlocks())
	var views: Array[String] = []
	for key: String in unlocks:
		if not (places.call("unlock_view", key) as Dictionary).is_empty():
			views.append(key)
	var growth_waits := pending_grew != ""
	var praca: bool = state.growth.phase_index() >= state.growth.phase_index("teething")
	var growth_step := false
	for id: String in pending_quests:
		for goal: Dictionary in db.quests[id].get("goals", []):
			if goal.get("type", "") == "growth":
				growth_step = true
	if growth_waits:
		pass
	elif pending_chapter > 0 and not growth_step:
		var shown: Array[String] = state.call("chapter_unlock_list", views) if praca else views
		_add("capítulo completo", "%d (%d novidades: %s)" % [pending_chapter, shown.size(), ", ".join(shown)])
	elif not views.is_empty() and not praca:
		_add("Novo! (uma folha)", "%d: %s" % [views.size(), ", ".join(views)])
	if not growth_waits and not unlocks.is_empty() and (not praca or (pending_chapter > 0 and not growth_step)):
		state.call("mark_seen", unlocks)
	if pending_grew != "":
		_add("cerimônia de crescer", pending_grew)
		if pending_grew == "teething":
			pending_grew = ""
			pending_quests.clear()
			pending_chapter = 0
			return
		var after: Array[String] = []
		after.assign(state.new_unlocks())
		var after_views: Array[String] = []
		for key: String in after:
			if not (places.call("unlock_view", key) as Dictionary).is_empty():
				after_views.append(key)
		if not after_views.is_empty():
			_add("Novo! (uma folha)", "%d depois da cerimônia: %s" % [after_views.size(), ", ".join(after_views)])
		state.call("mark_seen", after)
		pending_grew = ""
	pending_quests.clear()
	pending_chapter = 0
