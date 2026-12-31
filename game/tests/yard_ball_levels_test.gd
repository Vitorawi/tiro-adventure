extends "res://tests/yard_ball_test.gd"
## Níveis 6 a 10 (seção 18): alvos menores, dourado, pontos, prévia e replay; os níveis 1 a 5 têm objetivo próprio.


func _parts() -> Array[Callable]:
	return [_smaller, _worth, _gold, _double, _preview_hard, _replay_hard]


func _smaller() -> void:
	var sizes := [1.0, 1.0, 1.0, 1.0, 1.0, 0.98, 0.96, 0.94, 0.91, 0.88]
	for level in range(1, 11):
		var run: Object = motor.call("new_run", motor.call("plan", level, 5, {}))
		var size: float = sizes[level - 1]
		for o: Dictionary in run.objects:
			var target: bool = o.kind in motor.TARGET_KINDS
			check(is_equal_approx(float(o.size), size if target else 1.0) and o.has("gold"), "nível %d: tamanho de %s" % [level, o.kind])
		var bear := _drawn(run, "bear", 1, 0.0)
		var balloon := _drawn(run, "balloon", 2, 0.0)
		run._shrink(bear)
		run._shrink(balloon)
		var low: Dictionary = run.body(bear, run.time)
		var high: Dictionary = run.body(balloon, run.time)
		var b: Array = run.d.bodies.bear
		check(is_equal_approx(float(low.lo), float(bear.h) + float(b[1]) * size) and is_equal_approx(float(low.hi) - float(low.lo), (float(b[2]) - float(b[1])) * size)
				and is_equal_approx(float(low.half), float(b[0]) * size), "nível %d: o urso encolhe com o pé no chão" % level)
		check(is_equal_approx(float(high.half), float(run.d.bodies.balloon[0]) * size), "nível %d: o balão encolhe" % level)


## Nas fases de objetivo, longe vale mais; no trampolim cada quique vale 1 e o resto não conta.
func _worth() -> void:
	for pair: Array in [[1, "balloon"], [1, "party"], [2, "duck"], [2, "ducks"], [4, "bear"], [5, "train"], [5, "loco"]]:
		var got: Array = [1, 2, 3].map(func(lane: int) -> int: return motor.call("worth", pair[0], pair[1], lane))
		check(got == [1, 2, 3], "nível %d: %s vale mais longe %s" % [pair[0], pair[1], got])
	check(motor.call("worth", 2, "bear", 3) == 0 and motor.call("worth", 3, "bear", 3) == 0 and motor.call("worth", 7, "duck", 3) == 0, "o que não é da fase não conta")
	var run: Object = motor.call("new_run", motor.call("plan", 2, 5, {}))
	run.wish = {"kind": "duck", "need": 40, "have": 0, "done": false, "points": 0, "goal": true}
	for lane in [1, 3]:
		run._count_wish("duck", {"lane": lane})
	check(run.value() == 4, "perto 1 e longe 3 somam 4: %d" % run.value())


func _gold() -> void:
	for level in range(1, 11):
		var run: Object = motor.call("new_run", motor.call("plan", level, 40 + level, {}))
		var rng_plan: Dictionary = run.plan
		var state := {"made": 0, "worst": 0, "bad": 0, "soon": 0, "hidden": 0, "lost": -100.0, "id": -1, "since": 0.0, "front": [], "counted": -1.0}
		bot.call("run_match", rng_plan, "good", level, func(played: Object) -> void:
			var gold := 0
			var alive := false
			for o: Dictionary in played.objects:
				if bool(o.gold) and str(o.state) not in ["hit", "leave"]:
					gold += 1
				if int(o.id) == int(state.id) and str(o.state) not in ["hit", "leave"]:
					alive = true
					# 1,5 s sem nada do que já estava em campo passar por cima.
					if float(played.time) - float(state.since) < 1.45 and state.counted != state.since and played.objects.any(func(f: Dictionary) -> bool:
							return int(f.id) in (state.front as Array) and played.hides(f, o, played.time)):
						state.hidden += 1
						state.counted = state.since
			state.worst = maxi(int(state.worst), gold)
			if int(state.id) >= 0 and not alive:
				state.id = -1
				state.lost = played.time
			for e: Dictionary in played.take_events():
				if e.type != "gold_on":
					continue
				state.made += 1
				state.id = int(e.object)
				state.since = played.time
				state.front = played.objects.map(func(f: Dictionary) -> int: return int(f.id))
				if float(played.time) - float(state.lost) < float(played.d.gold.wait) - 0.05:
					state.soon += 1
				for o: Dictionary in played.objects:
					if int(o.id) == int(e.object) and (str(o.kind) not in (played.d.gold.kinds as Array) or float(o.speed) <= 0.0):
						state.bad += 1)
		if level < 6:
			check(int(state.made) == 0 and int(state.worst) == 0, "nível %d: sem dourado" % level)
		else:
			check(int(state.made) >= 2 and int(state.worst) == 1 and int(state.bad) == 0 and int(state.soon) == 0 and int(state.hidden) == 0,
					"nível %d: um dourado por vez, só quem anda, 2 s de intervalo, à vista (%d, %d escondidos)" % [level, int(state.made), int(state.hidden)])


func _double() -> void:
	var scores: Array = []
	for golden: bool in [false, true]:
		var run := _empty(6)
		run._gold_wait = 1.0e9
		var toy := _drawn(run, "bear", 2, 0.0)
		toy.gold = golden
		run.throw(_drag(0.0, 2.0))
		var said := {}
		for i in 90:
			run.step()
			for e: Dictionary in run.take_events():
				if e.type == "hit":
					said = e
		check(said.get("gold", null) == golden and run.hits == 1, "o evento hit diz se era dourado")
		scores.append(run.score)
	check(int(scores[0]) == int(motor.call("data").hard_points.bear) and int(scores[1]) == 2 * int(scores[0]), "urso %d, dourado vale o dobro %d" % scores)


func _preview_hard() -> void:
	_preview_levels([6, 7, 8, 9, 10])


func _replay_hard() -> void:
	for level: int in [6, 7, 8, 9, 10]:
		var plan: Dictionary = motor.call("plan", level, 4242 + level, {"duo": "pipoca"})
		var played: Object = bot.call("run_match", plan, "medium", 3)
		var report: Dictionary = JSON.parse_string(JSON.stringify(played.report()))
		var again: Object = motor.call("replay", plan, report)
		check(again.score == played.score and again.hits == played.hits and again.steps == played.steps,
				"nível %d: replay idêntico (%d x %d)" % [level, played.score, again.score])
