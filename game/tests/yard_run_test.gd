extends SceneTree
## Regras da Corrida de três pistas (`YardRun`): gestos, batida, todos os níveis com saída, replay igual, estrelas,
## relatório que não é daquela partida e o lugar dela no caminho do quintal.

var failures := 0
var checks := 0
var motor: GDScript
var bot: GDScript


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FALHOU: " + what)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	motor = load("res://scripts/state/yard_run.gd")
	bot = load("res://tests/helpers/yard_run_bot.gd")
	_moves()
	_hits()
	_levels()
	_replay()
	_game_state()
	print("YARD RUN: ", "PASS (%d)" % checks if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _new(level: int = 1, match_seed: int = 3) -> Object:
	return motor.call("new_run", motor.call("plan", level, match_seed))


func _wait(run: Object, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		run.call("step", [])


func _empty() -> Object:
	var run := _new()
	(run.get("things") as Array).clear()
	(run.get("goods") as Array).clear()
	(run.get("bales") as Array).clear()
	return run


func _moves() -> void:
	var run := _empty()
	run.call("step", ["right"])
	check(int(run.get("lane")) == 1, "direita troca de pista na hora")
	_wait(run, 0.5)
	check(is_equal_approx(float(run.get("x")), float(run.call("lane_x", 1))), "chega ao meio da pista")
	run.call("step", ["right"])
	check(int(run.get("lane")) == 1, "não sai da terceira pista")
	run.call("step", ["jump"])
	_wait(run, 0.15)
	check(float(run.get("y")) > 10.0 and not run.get("grounded"), "pular tira do chão")
	run.call("step", ["duck"])
	_wait(run, 0.25)
	check(bool(run.get("grounded")) and float(run.get("duck")) > 0.0, "abaixar no ar desce e sai abaixado")
	_wait(run, 1.5)
	check(float(run.get("duck")) == 0.0, "levanta sozinho")


## Cada obstáculo bate em quem não faz nada e deixa passar quem faz o gesto dele.
func _hits() -> void:
	for kind: String in ["log", "gate"]:
		for act: String in ["", "jump" if kind == "log" else "duck"]:
			var run := _empty()
			var at := float(run.get("dist")) + 600.0
			(run.get("things") as Array).append({"id": 1, "kind": kind, "lane": 0, "d": at, "hit": false, "gone": false, "side": 1})
			var acted := false
			while float(run.get("dist")) < at + 200.0:
				var near: bool = at - float(run.get("dist")) < float(run.call("speed")) * 0.3
				run.call("step", [act] if near and not acted and act != "" else [])
				acted = acted or near
			check(int(run.get("hits")) == (1 if act == "" else 0), "%s com gesto '%s'" % [kind, act])
			check(int(run.get("hearts")) == int((motor.call("level_cfg", 1) as Dictionary).hearts) - (1 if act == "" else 0), "coração de " + kind)


## Nenhum nível prende: quem faz tudo certo chega sem bater.
func _levels() -> void:
	var count: int = (motor.call("data") as Dictionary).levels.size()
	check(count == 10, "dez níveis")
	for level in range(1, count + 1):
		for match_seed in [11, 42, 90]:
			var run: Object = bot.call("run_match", motor.call("plan", level, match_seed), "perfect", 1)
			check(int(run.get("hits")) == 0 and int(run.get("hearts")) > 0, "nível %d semente %d tem saída (%d batidas)" % [level, match_seed, run.get("hits")])
			check(float(run.get("time")) < 48.0, "nível %d dura pouco: %.1f s" % [level, run.get("time")])
			check(int(motor.call("paws_of", run)) >= 2, "nível %d sem batida = pelo menos 2 estrelas" % level)


func _replay() -> void:
	var plan: Dictionary = motor.call("plan", 5, 77)
	var run: Object = bot.call("run_match", plan, "medium", 4)
	var again: Object = motor.call("replay", plan, JSON.parse_string(JSON.stringify(run.call("report"))))
	for field: String in ["score", "hearts", "treats", "bones", "steps", "hits", "best_combo"]:
		check(again.get(field) == run.get(field), "replay igual em " + field)
	var none: Object = motor.call("replay", plan, {})
	check(bool(none.get("done")) and int(none.get("score")) == 0, "relatório vazio vale 0")


func _game_state() -> void:
	var state: Node = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "puppy"
	state.call("dev_content_day", 10)
	# O lugar no caminho: depois do primeiro portão ela aparece; depois do segundo os três se misturam.
	var stages: Array = ((state.call("yard_rules") as Dictionary).path as Dictionary).stages
	var kinds := stages.map(func(stage: Array) -> String: return str(stage[0]))
	check(not kinds.slice(0, 5).has("run"), "antes do 1º portão não há Corrida")
	check(kinds.slice(5, 10).count("run") == 2, "no segundo trecho ela aparece duas vezes")
	for part in [2, 3]:
		for kind: String in ["ball", "catch", "run"]:
			check(kinds.slice(part * 5, part * 5 + 5).has(kind), "trecho %d tem %s" % [part + 1, kind])
	check(state.call("start_yard_round", "run").has("error"), "fechada antes do portão")
	state.call("_dev_path", "path_gate", 1)
	var before := int(state.get("progress").stat("play_run"))
	seed(3)   # a partida é sorteada: a mesma sempre, senão o robô às vezes faz 2 estrelas
	var result: Dictionary = bot.call("play", state, "perfect")
	check(int(result.get("paws", 0)) >= 2, "duas ou três estrelas (a pista é sorteada): %s" % [result.get("paws")])
	check(int(state.get("progress").stat("play_run")) == before + 1, "conta uma partida")
	# Relatório de outra partida não vale, e a mesma partida não paga duas vezes.
	var round: Dictionary = state.call("start_yard_round", "run")
	check(not round.has("error"), "joga de novo")
	var other: Object = bot.call("run_match", motor.call("plan", int(round.level), int(round.seed) + 1), "good", 1)
	check((state.call("yard_run_finish", int(round.id), other.call("report")) as Dictionary).is_empty(), "outra semente é recusada")
	var own: Object = bot.call("run_match", round.plan, "good", 1)
	check(not (state.call("yard_run_finish", int(round.id), own.call("report")) as Dictionary).is_empty(), "a partida certa vale")
	check((state.call("yard_run_finish", int(round.id), own.call("report")) as Dictionary).is_empty(), "não paga duas vezes")
