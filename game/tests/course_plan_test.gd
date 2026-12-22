extends SceneTree
## Passeio de plataforma, plano e contrato: cota e ordem dos trechos, 1ª vez calma, determinismo, quem não aperta nada
## leva 1 patinha, relatório da corrida pago pelo `GameState` e número inventado recusado.
##   godot --headless --path game -s res://tests/course_plan_test.gd

const T0 := 1791936000.0

var course: GDScript
var rules: GDScript
var bot: GDScript
var db: Node
var state: Node
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("COURSE PLANO: " + message)


func _block() -> Dictionary:
	return db.get("walks").walks.park_loop.leash


func _plan(seed: int, level: int, friend: String = "pipoca", buddy: Dictionary = {}, walks: int = 5) -> Dictionary:
	return course.call("plan", "park_loop", _block(), seed, level, {}, friend, buddy, walks)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	course = load("res://scripts/state/leash_course.gd")
	rules = load("res://scripts/state/leash_rules.gd")
	bot = load("res://tests/helpers/course_bot.gd")
	state.set_script(load("res://tests/friend_clock.gd"))
	check((db.call("leash_course_problems") as Array).is_empty(), "leash_course.json coerente")
	_plans()
	_first()
	_determinism_and_idle()
	_contract()
	_aids()
	print("COURSE PLANO: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(mini(1, failures))


func _plans() -> void:
	var levels: Dictionary = db.get("leash_course").levels[0]
	var low := 99.0
	var high := 0.0
	var plays := 99
	for seed in range(1, 13):
		for level in [1, 5, 10]:
			for buddy: Dictionary in [{}, {"id": "pipoca", "effect": "more_scents", "value": 1}, {"id": "fred", "effect": "early_scents", "value": 0.15}]:
				var p := _plan(seed * 97, level, "pipoca" if buddy.get("id", "") != "pipoca" else "", buddy)
				var tag := "semente %d L%d %s" % [seed, level, buddy.get("effect", "")]
				var chunks: Array = p.course.chunks
				var ids: Array = chunks.map(func(c: Dictionary) -> String: return str(c.id))
				var roles: Array = ids.map(func(id: String) -> String: return str((course.call("chunk_def", id) as Dictionary).role))
				var scents := int(_block().scents) + (1 if buddy.get("effect", "") == "more_scents" else 0)
				var scares := 2 if level >= 5 else 1
				check(roles.count("find") == scents, "%s: %d cheiros" % [tag, roles.count("find")])
				check(roles.count("scare") == scares, "%s: %d sustos" % [tag, roles.count("scare")])
				check(roles.count("bone") == 3, "%s: 3 trechos de osso" % tag)
				check(roles.count("friend") == 1 and roles[0] == "start" and roles[-1] == "final", "%s: amigo, começo e fim %s" % [tag, roles])
				check(roles.count("play") >= 1 or buddy.get("effect", "") == "more_scents", "%s: tem brincadeira" % tag)
				plays = mini(plays, roles.count("play"))
				var finds := {}
				for i in ids.size():
					if roles[i] == "find":
						check(not finds.has(ids[i]), "%s: cheiro repetido %s" % [tag, ids[i]])
						finds[ids[i]] = true
					if i > 0:
						check(ids[i] != ids[i - 1], "%s: trecho repetido seguido %s" % [tag, ids[i]])
						check(not (roles[i] == "find" and roles[i - 1] == "find"), "%s: dois cheiros seguidos %s" % [tag, ids])
				low = minf(low, float(p.course.seconds))
				high = maxf(high, float(p.course.seconds))
				check(float(p.course.seconds) >= 38.0 and float(p.course.seconds) <= 48.0, "%s: duração %.1f s %s" % [tag, p.course.seconds, ids])
				check(int(p.duration) == int(floorf(float(p.course.seconds))), "duração inteira")
				var last := -1.0
				var kinds: Array = []
				for i in p.events.size():
					var event: Dictionary = p.events[i]
					check(int(event.i) == i and float(event.t) >= last, "%s: eventos ordenados" % tag)
					last = float(event.t)
					kinds.append(str(event.kind))
				check(kinds.count("scent") == scents and kinds.count("scare") == scares and kinds.count("bone") == 3, "%s: eventos %s" % [tag, kinds])
				check(kinds.count("friend") == (1 if buddy.get("id", "") != "pipoca" else 0), "%s: cumprimento do amigo" % tag)
				var w: Dictionary = course.call("world", p)
				check(w.bones.size() == 3 and w.digs.size() == scents, "%s: mundo com 3 ossos" % tag)
	check(_plan(5, 1, "", {}, 1).course.powers.is_empty(), "sem poderes antes de 2 passeios")
	check(_plan(5, 1, "", {}, 2).course.powers.size() == 2, "2 poderes depois")
	print("planos: %.1f a %.1f s, no mínimo %d trecho(s) de brincadeira" % [low, high, plays])


func _first() -> void:
	var block := _block().merged(_block().first as Dictionary, true)
	var p: Dictionary = course.call("plan", "park_loop", block, 77, 3, {}, "pipoca", {}, 0)
	var ids: Array = p.course.chunks.map(func(c: Dictionary) -> String: return str(c.id))
	check(ids == db.get("leash_course").routes.park_loop.first, "1ª vez é a lista fixa: %s" % [ids])
	check(p.level == 1 and p.events.all(func(e: Dictionary) -> bool: return e.kind == "bone"), "1ª vez sem cheiro, susto nem amigo")
	check(float(p.speed[0]) < 165.0 * 0.93, "1ª vez em ritmo mais calmo")
	check(float(p.duration) >= 24.0, "1ª vez passa do tempo mínimo (%d)" % p.duration)


func _determinism_and_idle() -> void:
	check(JSON.stringify(_plan(1234, 4)) == JSON.stringify(_plan(1234, 4)), "mesma semente, mesmo plano")
	check(JSON.stringify(_plan(1234, 4)) != JSON.stringify(_plan(1235, 4)), "semente diferente muda")
	var p := _plan(1234, 4)
	var inputs: Array = []
	for i in 20:
		inputs.append_array([{"s": 40 + i * 110, "a": "pj"}, {"s": 40 + i * 110 + 20, "a": "rj"}])
	var a: Object = bot.call("replay", p, inputs)
	var b: Object = bot.call("replay", p, inputs)
	check(a.score == b.score and a.y == b.y and a.hurts == b.hurts and a.treats == b.treats, "mesmas entradas, mesmo resultado")
	# O plano guardado no save (JSON: números viram float) dá a mesma corrida.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(p))
	var c: Object = bot.call("replay", saved, inputs)
	check(c.score == a.score and c.treats == a.treats, "plano relido do save dá o mesmo")
	for seed in [3, 9, 21]:
		for level in [1, 5, 10]:
			var idle_plan := _plan(seed, level)
			var run: Object = bot.call("replay", idle_plan, [])
			var report: Dictionary = course.call("report_of", idle_plan, run)
			var paws: int = rules.call("paws", idle_plan, report, db.get("leash"))
			check(run.done and paws == 1, "parado leva 1 patinha (semente %d L%d: %d, %d/%d)" % [seed, level, paws, run.score, course.call("par", idle_plan)])
			check(rules.call("validate", idle_plan, report, db.get("leash")) == "", "relatório parado válido: %s" % rules.call("validate", idle_plan, report, db.get("leash")))
	# Custo de um passo.
	var world: Dictionary = course.call("world", p)
	var usec := 0
	var count := 0
	for round_index in 4:
		var run: Object = course.call("new_run", p, world)
		var start := Time.get_ticks_usec()
		while not run.done:
			run.step()
			count += 1
		usec += Time.get_ticks_usec() - start
	var per := float(usec) / float(count)
	print("step: %.1f us" % per)
	check(per < 60.0, "step barato (%.1f us)" % per)


func _fresh() -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	state.call("reset")
	state.get("growth").phase = "teething"
	var p: RefCounted = state.get("progress")
	for id: String in ["main_2_order", "nina_meet", "nina_walk", "park_leash", "park_first_walk"]:
		p.claimed_quests[id] = true
	p.stats["walk"] = 10
	p.stats["leash_walk:park_loop"] = 3
	p.stats["leash_walk"] = 3
	_rest()


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func _contract() -> void:
	_fresh()
	var plan: Dictionary = state.call("start_leash_walk", "park_loop")
	check(plan.has("course") and not plan.has("error"), "o passeio da Praça é um percurso: %s" % plan.get("error", ""))
	var world: Dictionary = course.call("world", plan)
	var run: Object = (bot.call("solve", plan, world) as Dictionary).run
	var report: Dictionary = course.call("report_of", plan, run)
	state.set("test_time", T0 + float(plan.duration) + 3.0)
	var leash: Dictionary = db.get("leash")
	check(rules.call("validate", plan, report, leash) == "", "relatório da corrida válido: %s" % rules.call("validate", plan, report, leash))
	for change: Array in [["score", 999999], ["bones", 9], ["treats", 9999], ["dug", [0, 1, 2, 3, 4, 5, 6, 7]], ["greeted", ["mel"]], ["level", 7], ["results", {"999": "perfect"}]]:
		var fake := report.duplicate(true)
		if change[0] in ["bones", "treats"]:
			fake.course[change[0]] = change[1]
		elif change[0] == "score":
			fake.score = change[1]
			fake.course.score = change[1]
		else:
			fake[change[0]] = change[1]
		check(rules.call("validate", plan, fake, leash) != "", "número inventado recusado: %s" % change[0])
		check(state.call("leash_walk_finish", str(plan.id), fake).has("error"), "o GameState recusa: %s" % change[0])
	var coins := int(state.get("progress").coins) if "coins" in state.get("progress") else 0
	var result: Dictionary = state.call("leash_walk_finish", str(plan.id), report)
	check(not result.has("error"), "paga: %s" % result.get("error", ""))
	if not result.has("error"):
		check(result.bones == run.bones and result.bones_total == 3 and result.treats == run.treats, "cartão com ossos e biscoitos: %s/%s" % [result.bones, result.bones_total])
		check(int(result.coins) > 0 and int(result.paws) == 3 and int(result.level_new) == 2, "3 patinhas, moedas e nível (%s, %s, %s; %d/%d)" % [result.coins, result.paws, result.level_new, result.score, result.max_score])
	# report_for (DEV, robôs de história): coerente e aceito, inteiro, parado e terminado cedo.
	for case: Array in [["perfect", -1.0, 3], ["none", -1.0, 1], ["story", -1.0, 1], ["perfect", 0.5, 2]]:
		_rest()
		var again: Dictionary = state.call("start_leash_walk", "park_loop")
		var made: Dictionary = rules.call("report_for", again, leash, case[0], -1.0, case[1])
		check(rules.call("validate", again, made, leash) == "", "report_for %s %s válido: %s" % [case[0], case[1], rules.call("validate", again, made, leash)])
		state.set("test_time", float(state.get("test_time")) + float(again.duration) + 3.0)
		var done: Dictionary = state.call("leash_walk_finish", str(again.id), made)
		check(not done.has("error") and int(done.get("paws", 0)) <= int(case[2]) and (case[0] != "perfect" or int(done.paws) >= 2), "report_for %s %s: %s" % [case[0], case[1], done.get("error", done.get("paws", ""))])
	# Rodada antiga (sem percurso) guardada num save: é desfeita e a energia volta.
	_rest()
	var old: Dictionary = state.call("start_leash_walk", "park_loop")
	var before := float(state.get("dog").needs.energy)
	state.get("park").leash_open.plan.erase("course")
	state.call("_migrate_leash_training")
	check(state.get("park").leash_open.is_empty() and float(state.get("dog").needs.energy) > before, "rodada antiga desfeita: %s" % old.id)


## Ajudas dos amigos de ♥♥ dentro da corrida: a Nuvem segura o combo de um susto perdido e a Mel aumenta os petiscos.
func _aids() -> void:
	var plan: Dictionary = course.call("plan_from_ids", "park_loop", ["aquecimento", "pombos", "aquecimento"], 1, {"frac": 0.0})
	var bare: Object = bot.call("replay", plan, [])
	var helped := plan.duplicate(true)
	helped["aids"] = {"forgive_scare": 1, "treat_mult": 1.5}
	var kind: Object = bot.call("replay", helped, [])
	check(bare.held.is_empty() and kind.score > bare.score and kind.max_chain > bare.max_chain, "Nuvem e Mel valem na corrida (%d x %d)" % [kind.score, bare.score])
