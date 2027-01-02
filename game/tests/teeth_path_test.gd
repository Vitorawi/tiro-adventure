extends SceneTree
## Da horta aos Dentinhos: a história prepara o que o crescimento pede, diz o que falta e todo passo dá alguma coisa.

var failures := 0
var state: Node
var db: Node
var board: GDScript
var offered: Array[String] = []


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("TEETH PATH · " + message)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	board = load("res://scripts/ui/quest_board.gd")
	root.get_node("Events").key_dish_ready.connect(func(group: String) -> void: offered.append(group))
	_prizes()
	_mingau()
	_offer()
	_missing()
	_old_save()
	_wheat()
	print("TEETH PATH TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _at(quest: String) -> void:
	state.reset()
	state.dev_set_phase("puppy")
	var guard := 0
	while state.progress.current_main_quest() != quest and guard < 90:
		guard += 1
		state.dev_complete_main_step()
	check(state.progress.current_main_quest() == quest, "chega a " + quest)


## Dos capítulos 2 a 11 só a foto e o crescer (que têm prêmio próprio) ficam sem nada.
func _prizes() -> void:
	for id: String in db.quests:
		var quest: Dictionary = db.quests[id]
		if str(quest.get("kind", "")) == "main" and int(quest.chapter) in range(2, 12) and id not in ["lais_photo", "growth_3_teething"]:
			check(not (quest.rewards as Dictionary).is_empty(), id + " dá alguma coisa")


func _make(item: String) -> void:
	var job: Dictionary = load("res://scripts/state/work_jobs.gd").batch(item, db.recipes, db.xp, db.stations, 1, {})
	state.station("stove").queue.append({"recipe": item, "ready_at": 0.0, "qty": 1, "job": job})
	state.collect("stove")


func _mingau() -> void:
	_at("week_fruit_dish")
	_make("egg_mash")
	check(state.progress.current_main_quest() == "week_fruit_dish", "papinha não é mingau")
	_make("banana_mash")
	check(state.progress.claimed_quests.has("week_fruit_dish"), "mingau de banana cumpre")


func _offer() -> void:
	_at("week_egg_dish")
	offered.clear()
	_make("egg_mash")
	check(offered == ["egg"], "prato com ovo pronto: lembra de dar (%s)" % str(offered))
	check(state.progress.claimed_quests.has("week_egg_dish"), "fazer já cumpre a missão")
	_make("egg_mash")
	check(offered == ["egg"], "lembra uma vez só")


func _missing() -> void:
	_at("growth_3_teething")
	state.take_prizes()
	check(str(board.story().steps[0].text) == "Servir o almoço", "primeiro o almoço")
	state.progress.stats["week_farewell"] = 1
	var seen := {}
	for row: Dictionary in state.growth_info().requirements:
		if not row.done:
			seen[str(row.id)] = true
			check(str(row.get("ask", row.label)).length() <= 26, "cabe na faixa: " + str(row.label))
	var entry: Dictionary = board.story()
	var step: Dictionary = entry.steps[entry.now]
	check(seen.has(str(step.goal.key)) and str(step.text) != "Virar Dentinhos", "diz o que falta (%s)" % str(step.text))
	check(not (board.target(entry) as Dictionary).is_empty(), "e o Ir leva lá")
	state.dev_set_phase("teething")
	check(state.goal_value({"type": "growth", "key": "teething"}) == 1, "cresceu")


## Quem salvou parado na ponte segue na pescaria; quem já tinha aberto o Livro não volta.
func _old_save() -> void:
	_at("week_fish")
	var saved: Dictionary = state.to_dict()
	saved.progression.claimed_quests.erase("week_bridge")
	state.from_dict(saved)
	check(state.progress.current_main_quest() == "week_fish", "a ponte não volta")
	_at("week_rope")
	state.from_dict(state.to_dict())
	check(state.progress.current_main_quest() == "week_rope", "capítulo 8 segue em frente")


func _wheat() -> void:
	_at("farm_milk")
	check(not state.has_upgrade("farm") and state.plant_error(0, "wheat") == "", "trigo sem escritura: " + state.plant_error(0, "wheat"))
