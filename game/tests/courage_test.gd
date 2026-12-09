extends SceneTree
## Etapa 00 do plano "Praça e mata": régua de coragem.
## --headless --path game -s res://tests/courage_test.gd

const T0 := 1791936000.0

var state: Node
var db: Node
var failures := 0
var level_ups: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Coragem: " + message)


func _fresh() -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	state.call("reset")
	state.get("growth").phase = "teething"
	var p: RefCounted = state.get("progress")
	p.claimed_quests["main_2_order"] = true
	p.claimed_quests["park_leash"] = true
	p.claimed_quests["park_first_walk"] = true
	p.stats["leash_walk:to_park"] = 1
	p.claimed_quests["nina_meet"] = true
	p.claimed_quests["nina_walk"] = true
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = T0
	level_ups.clear()


func _courage() -> int:
	return int(state.call("courage"))


func _stat(key: String) -> int:
	return int(state.get("progress").call("stat", key))


func _leave_and_return(id: String = "park_loop") -> void:
	var error: String = state.call("start_walk", id)
	check(error == "", "sai para " + id + ": " + error)
	state.set("test_time", float(state.get("test_time")) + float(db.get("walks").walks[id].seconds))
	state.call("return_due_walk")


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	state.set_script(load("res://tests/friend_clock.gd"))
	root.get_node("Events").connect("courage_level_up", func(n: int) -> void: level_ups.append(n))

	# 1. Save novo
	_fresh()
	check(_courage() == 0 and int(state.call("courage_level")) == 0, "save novo: 0 pontos, degrau 0")
	check(str(state.call("courage_name", 0)) == "Medroso", "degrau 0 é Medroso")

	# 2. Deixar passear: 1 de coragem + route + routes + route_first (3)
	_fresh()
	_leave_and_return()
	check(_stat("route:park_loop") == 1, "route:park_loop = 1")
	check(_stat("routes") == 1, "routes = 1")
	check(_courage() == 4, "primeira volta dá 1 + 3 = 4 (veio %d)" % _courage())
	_leave_and_return()
	check(_courage() == 5, "segunda volta do mesmo caminho dá só +1 (veio %d)" % _courage())
	check(_stat("routes") == 1 and _stat("route:park_loop") == 2, "contadores da segunda volta")

	# 3. Dois degraus de uma vez
	_fresh()
	state.call("dev_add_courage", 4)
	level_ups.clear()
	state.call("dev_add_courage", 16)
	check(_courage() == 20 and int(state.call("courage_level")) == 2, "20 pontos = degrau 2")
	check(level_ups == [1, 2], "dois degraus anunciados: %s" % str(level_ups))
	check(int(state.get("growth").moments.get("brave", 0)) >= 1, "momento de coragem entrou")

	# 4. level_seen impede repetição e vai no save
	var points: int = _courage()
	state.call("from_dict", JSON.parse_string(JSON.stringify(state.call("to_dict"))))
	check(_courage() == points, "pontos sobrevivem ao save")
	check(int(state.get("park").level_seen) == 2, "level_seen sobrevive ao save")
	level_ups.clear()
	state.call("dev_add_courage", 1)
	check(level_ups.is_empty(), "sem degrau novo, sem aviso")

	# 5. Requisitos
	_fresh()
	var low: String = state.call("requirement_error", {"courage": 6})
	check(low == "Coragem: faltam 6", "bloqueia com o que falta (veio '%s')" % low)
	check(str(state.call("requirement_error", {"courage_level": 1})) == "Coragem: Curioso", "bloqueia por degrau")
	state.call("dev_add_courage", 6)
	check(str(state.call("requirement_error", {"courage": 6})) == "", "libera por pontos")
	check(str(state.call("requirement_error", {"courage_level": 1})) == "", "libera por degrau")

	# 6. Objetivo courage
	_fresh()
	check(int(state.call("goal_value", {"type": "courage", "key": "", "target": 6})) == 0, "objetivo começa em 0")
	state.call("dev_add_courage", 7)
	check(int(state.call("goal_value", {"type": "courage", "key": "", "target": 6})) == 7, "objetivo lê os pontos")

	# 7. Truque: 2 em Dentinhos, 0 em Filhotinho
	_fresh()
	state.call("_record_trick_learned", "sit")
	check(_courage() == 2, "truque em Dentinhos dá 2 (veio %d)" % _courage())
	_fresh()
	state.get("growth").phase = "puppy"
	state.call("_record_trick_learned", "sit")
	check(_courage() == 0, "truque em Filhotinho dá 0")

	# 8. Régua
	_fresh()
	var ui: GDScript = load("res://scripts/ui/courage_ui.gd")
	for width in [300.0, 340.0, 380.0]:
		var bar: Control = ui.call("bar", width)
		root.add_child(bar)
		bar.size = Vector2(width, bar.get_combined_minimum_size().y)
		check(bar.find_child("CourageMedal_1", true, false) != null, "régua %d tem medalhão" % int(width))
		var medal: Control = bar.find_child("CourageMedal_5", true, false)
		check(medal != null, "régua %d tem o último medalhão" % int(width))
		bar.queue_free()

	print("COURAGE TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
