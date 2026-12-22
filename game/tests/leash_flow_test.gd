extends SceneTree
## Passear junto v3 (corrida sem paradas): o invariante da rodada. O robô de tempo perfeito passa TODO plano (rotas x níveis x
## sementes) sem nenhum "miss"; a cota de achados é exata; nunca há vão livre grande; o ritmo (ações por segundo) fica na meta
## de cada nível; e a tela de verdade nunca para o relógio por evento comum.
##   godot --headless --path game -s res://tests/leash_flow_test.gd [-- --seeds=25]

const T0 := 1791936000.0
const DT := 1.0 / 30.0
const ROUTES := ["park_loop", "flower_street", "forest_trail", "sunset_walk", "park_lookout"]

var failures := 0
var db: Node
var state: Node
var main: Control
var rules: Dictionary
var bot: GDScript
var seeds := 25
var families := {}  # famílias novas vistas nos planos: "wide", "fast_low", "fast_air"


func _initialize() -> void:
	_run.call_deferred()
	create_timer(900.0).timeout.connect(func() -> void:
		push_error("LEASH FLOW: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures <= 25:
			print("FALHA: ", message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seeds="):
			seeds = int(arg.trim_prefix("--seeds="))
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	db = root.get_node("Database")
	rules = db.get("leash")
	bot = load("res://tests/helpers/leash_bot.gd")
	_pure_flow()
	_physics_rules()
	_validate_scent()
	if not OS.get_cmdline_user_args().has("--pure"):
		await _screen_never_stops()
	print("LEASH FLOW: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _block(route: String, first: bool = false) -> Dictionary:
	var block: Dictionary = (db.get("walks").walks[route].leash as Dictionary).duplicate(true)
	if first and block.has("first"):
		block = block.merged(block.first as Dictionary, true)
	return block


func _plan(route: String, seed: int, level: int, first: bool = false, buddy: Dictionary = {}, friend: bool = false) -> Dictionary:
	return LeashRules.plan(_block(route, first), rules, seed * 7919 + level, {}, friend, buddy, false, route, 6, level)


## Ações por segundo (toque, agachar apertado e duplo = 1 ação) de um plano.
func _action_count(plan: Dictionary) -> int:
	var count := 0
	for act: Dictionary in bot.call("all_actions", plan, [], rules):
		if str(act.act) != "up":
			count += 1  # cada toque ou aperto de agachar conta (o duplo são dois toques)
	return count


func _pure_flow() -> void:
	var rates := {}
	var worst_gap := 0.0
	var plans := 0
	for route: String in ROUTES:
		for level in range(1, 11):
			for seed in seeds:
				var plan := _plan(route, seed, level, false, {}, true)
				plans += 1
				_check_plan(plan, route, level, seed, int(_block(route).scents))
				var dur := float(plan.duration)
				var last := 0.0
				var spans_list: Array = []  # [início, fim] de cada ação (o susto vai do "!" ao fim do segurar)
				for event: Dictionary in plan.events:
					var t := float(event.t) * dur
					if str(event.kind) in ["obstacle", "treat", "scent", "bone", "power"]:
						spans_list.append([t, t])
					elif str(event.kind) in ["scare", "story"]:
						spans_list.append([t - float(plan.get("warn_seconds", rules.warn_seconds)), t + float(rules.hold_seconds)])
				spans_list.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
				var times: Array = []
				var span := 0.0
				var reach := -99.0
				for entry: Array in spans_list:
					times.append(float(entry[0]))
					if reach > -90.0:
						span = maxf(span, float(entry[0]) - reach)
					reach = maxf(reach, float(entry[1]))
				worst_gap = maxf(worst_gap, span)
				if span > 2.5:
					check(false, "%s nv%d seed %d: vão livre de %.2f s" % [route, level, seed, span])
				rates[level] = float(rates.get(level, 0.0)) + float(_action_count(plan)) / (dur - 5.6)
				last = float(times[-1]) if not times.is_empty() else 0.0
				check(last > dur - 7.0, "%s nv%d seed %d: a rodada acaba cedo demais (último evento em %.1f s)" % [route, level, seed, last])
	for key: String in ["wide", "fast_low", "fast_air", "high", "air", "low"]:
		check(int(families.get(key, 0)) > 0, "a família %s aparece nos planos" % key)
	var line := "LEASH FLOW: ações por segundo por nível:"
	for level in range(1, 11):
		var rate := float(rates[level]) / float(ROUTES.size() * seeds)
		line += " %d=%.2f" % [level, rate]
	print(line, "  (maior vão livre %.2f s, %d planos)" % [worst_gap, plans])
	var r1 := float(rates[1]) / float(ROUTES.size() * seeds)
	var r10 := float(rates[10]) / float(ROUTES.size() * seeds)
	check(r1 >= 0.6 and r1 <= 0.95, "nível 1: ~1 ação a cada 1,2–1,4 s (%.2f/s)" % r1)
	check(r10 >= 0.8 and r10 <= 1.4, "nível 10: ~1 ação a cada 0,9–1,0 s (%.2f/s)" % r10)
	# O primeiro passeio da Praça é mais calmo e traz pular -> agachar -> duplo, em toda semente.
	for seed in 12:
		var plan := _plan("park_loop", seed, 1, true)
		_check_plan(plan, "park_loop(1ª)", 1, seed, 0)
		var needs: Array[String] = []
		for event: Dictionary in plan.events:
			if str(event.kind) == "obstacle":
				needs.append(str(event.need))
		var order: Array[String] = []
		for need: String in needs:
			if order.is_empty() or order[-1] != need:
				order.append(need)
		check(order.size() >= 3 and order[0] == "jump" and order[1] == "duck" and order[2] == "double", "primeira volta: pular, agachar e duplo nessa ordem (%s)" % [order])
		for event: Dictionary in plan.events:
			check(str(event.kind) not in ["scare", "scent", "friend"], "primeira volta sem susto, achado nem amigo")
	# Com parceiro (+1 achado) e com amigo na pista.
	for seed in 10:
		var plan := _plan("flower_street", seed, 3, false, {"id": "pipoca", "effect": "more_scents", "value": 1}, true)
		_check_plan(plan, "dupla", 3, seed, int(_block("flower_street").scents) + 1)
		plan = _plan("flower_street", seed, 5, false, {"id": "mel", "effect": "early_scents", "value": 0.15}, true)
		_check_plan(plan, "dupla cedo", 5, seed, int(_block("flower_street").scents))
	# Fred (achados logo no começo): nenhum achado depois de 75% do caminho, em todo nível.
	for route: String in ROUTES:
		for level in range(1, 11):
			for seed in 10:
				for event: Dictionary in _plan(route, seed, level, false, {"id": "fred", "effect": "early_scents", "value": 0.15}, true).events:
					if str(event.kind) == "scent":
						check(float(event.t) <= 0.751, "%s nv%d seed %d: achado do Fred em %.2f" % [route, level, seed, float(event.t)])


## Confere um plano com o robô perfeito: nenhuma nota "miss", cota de achados e famílias.
func _check_plan(plan: Dictionary, route: String, level: int, seed: int, scents: int) -> void:
	var inputs: Array = bot.call("all_actions", plan, [], rules)
	var hw := float(plan.hit_window)
	var dur := float(plan.duration)
	var found := 0
	for event: Dictionary in plan.events:
		match str(event.kind):
			"obstacle", "treat", "scent", "bone":
				var grade := LeashRules.grade_inputs(event, dur, inputs, hw, rules)
				if str(event.kind) == "scent":
					found += 1
				if grade == "miss" or (grade == "" and str(event.kind) != "bone"):
					check(false, "%s nv%d seed %d: %s %s/%s em %.2f s sai '%s'" % [route, level, seed, event.kind, event.get("fam", event.get("shape", "")), event.get("need", ""), float(event.t) * dur, grade])
		if str(event.kind) == "obstacle":
			check(str(event.fam) in ["low", "high", "air", "wide"], "família de obstáculo conhecida")
			var theme: Dictionary = rules.game.themes.get(route, {})
			var key := ("fast_" + str(event.fam)) if bool(event.get("fast", false)) else str(event.fam)
			families[key] = int(families.get(key, 0)) + 1
			if theme.has(key):
				check(str(event.id) in (theme[key] as Array), "%s: %s é do tema (%s)" % [route, event.id, key])
	if scents >= 0 and route != "park_loop(1ª)":
		check(found == scents, "%s nv%d seed %d: %d achados no plano, esperava %d" % [route, level, seed, found, scents])


func _physics_rules() -> void:
	var game: Dictionary = rules.game
	# Buffer: um toque rente ao chão (descendo) vale como pulo quando pousa; o duplo não é gasto.
	var m := LeashRules.motion_new()
	LeashRules.motion_tap(m, game)
	var guard := 0
	while float(m.vy) >= 0.0 and guard < 600:
		LeashRules.motion_step(m, LeashRules.MOTION_STEP, game)
		guard += 1
	while float(m.h) > 0.1 and guard < 1200:
		LeashRules.motion_step(m, LeashRules.MOTION_STEP, game)
		guard += 1
	check(LeashRules.motion_tap(m, game) and bool(m.buf) and int(m.air) == 0, "toque rente ao chão fica guardado e não gasta o duplo")
	var landed := false
	for n in 60:
		if LeashRules.motion_step(m, LeashRules.MOTION_STEP, game):
			landed = true
			break
	check(landed and float(m.vy) > 0.0 and not bool(m.buf), "ao pousar, o toque guardado vira pulo")
	# Pulo duplo já usado e longe do chão: o toque é ignorado (nada guardado).
	m = LeashRules.motion_new()
	LeashRules.motion_tap(m, game)
	for n in 20:
		LeashRules.motion_step(m, LeashRules.MOTION_STEP, game)
	LeashRules.motion_tap(m, game)
	check(not LeashRules.motion_tap(m, game) and not bool(m.buf), "duplo gasto e longe do chão: ignora")
	# Descida rápida: do pico ao chão em bem menos tempo que a queda normal.
	m = LeashRules.motion_new()
	LeashRules.motion_tap(m, game)
	for n in 51:
		LeashRules.motion_step(m, LeashRules.MOTION_STEP, game)
	LeashRules.motion_duck(m, game)
	var fall := 0.0
	while float(m.h) > 0.0 and fall < 2.0:
		LeashRules.motion_step(m, LeashRules.MOTION_STEP, game)
		fall += LeashRules.MOTION_STEP
	check(fall < 0.2, "agachar no ar desce rápido (%.2f s)" % fall)
	check(float(m.duck) > 0.0 or bool(m.held), "e pousa agachado")
	# Poça comprida: o pulo simples não passa, o duplo passa. Bola/pássaro rápidos seguem as regras do baixo/alto.
	var wide := {"kind": "obstacle", "fam": "wide", "need": "double", "t": 0.5}
	var simple: Array = [{"t": 20.0 - 0.425, "act": "tap"}]
	check(LeashRules.grade_inputs(wide, 40.0, simple, 0.18, rules) == "miss", "poça comprida: pulo simples não passa")
	var ideal: Dictionary = LeashRules.ideal(game)
	var both: Array = [{"t": 20.0 - float(ideal.double_first), "act": "tap"}, {"t": 20.0 - float(ideal.double_second), "act": "tap"}]
	check(LeashRules.grade_inputs(wide, 40.0, both, 0.18, rules) != "miss", "poça comprida: pulo duplo passa")
	# Achado: só agachado. Em pé ou no ar não pega, mas também não pune.
	var scent := {"kind": "scent", "need": "duck", "t": 0.5}
	check(LeashRules.grade_inputs(scent, 40.0, [], 0.18, rules) == "miss", "achado em pé: não pega")
	check(LeashRules.grade_inputs(scent, 40.0, [{"t": 20.0 - 0.1, "act": "duck"}, {"t": 20.0 + 0.3, "act": "up"}], 0.18, rules) != "miss", "achado agachado: pega")
	check(LeashRules.grade_inputs(scent, 40.0, [{"t": 20.0 - 0.425, "act": "tap"}], 0.18, rules) == "miss", "achado no ar: não pega")
	# Janela própria da poça comprida e do achado.
	check(LeashRules.event_hw(wide, 0.18, game) == 0.42 and LeashRules.event_hw(scent, 0.18, game) == 0.25 and LeashRules.event_hw({"kind": "obstacle", "fam": "low"}, 0.18, game) == 0.18, "janelas por tipo de evento")
	# Pulo simples e agachar: jump_seconds 0,85 e mesma altura em pulos.
	check(absf(float(game.jump_seconds) - 0.85) < 0.0001, "pulo mais firme: 0,85 s")


func _validate_scent() -> void:
	var plan := _plan("park_loop", 3, 3, false, {}, true)
	var scent := {}
	for event: Dictionary in plan.events:
		if str(event.kind) == "scent":
			scent = event
			break
	check(not scent.is_empty(), "o plano tem achado")
	var inputs: Array = bot.call("all_actions", plan, [], rules)
	var report: Dictionary = LeashRules.report_for(plan, rules, "perfect", 42.0)
	report["inputs"] = inputs
	check(LeashRules.validate(plan, report, rules) == "", "relatório do robô com toques vale (%s)" % LeashRules.validate(plan, report, rules))
	var no_duck: Array = []
	for act: Dictionary in inputs:
		if str(act.act) == "tap":
			no_duck.append(act)
	var lie := report.duplicate(true)
	lie["inputs"] = no_duck
	check(LeashRules.validate(plan, lie, rules) != "", "achado dito sem agachar nos toques é recusado")


## A tela de verdade: o relógio do passeio anda em TODO tick fora de dica/história e o Tiro não fica parado no ar.
func _screen_never_stops() -> void:
	Motion.reduced = true
	root.size = Vector2i(360, 780)
	await frames(2)
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "teething"
	for id: String in ["main_2_order", "nina_meet", "nina_walk", "park_leash", "park_first_walk"]:
		state.get("progress").claimed_quests[id] = true
	state.get("progress").stats["walk"] = 10
	state.get("progress").stats["leash_walk"] = 6
	state.get("progress").stats["leash_walk:flower_street"] = 3  # a primeira vez no caminho é sempre nível 1
	state.get("progress").stats["leash_training"] = 1
	state.call("dev_add_courage", 6)
	# A tela antiga é provada na Rua das flores (a Volta na praça virou percurso; a dela é o leash_run_test).
	for key: String in ["courage_level", "quests"]:
		(db.get("walks").walks.flower_street.requirements as Dictionary).erase(key)
	state.call("dev_skip_leash_hints")
	(db.get("walks").walks.flower_street.leash as Dictionary).erase("first")
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(4)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	var leash: GDScript = load("res://scripts/ui/leash_walk.gd")
	await _hold_becomes_duck(leash)
	for level in [1, 6, 10]:
		state.get("dog").needs["energy"] = 100.0
		state.get("dog").updated_at = float(state.get("test_time"))
		(state.get("park") as RefCounted).get("leash_level")["flower_street"] = level
		leash.call("open", main, "flower_street", {"manual": true})
		await frames(2)
		var walk := leash.call("running") as Control
		check(walk != null, "a rodada abre no nível %d" % level)
		if walk != null:
			check(int((walk.get("plan") as Dictionary).get("level", 0)) == level, "a rodada é mesmo do nível %d" % level)
		if walk == null:
			continue
		var done := {}
		var stuck := 0
		var air_stuck := 0.0
		var clock_before := 0.0
		var guard := 0
		while is_instance_valid(walk) and not bool(walk.get("finished")) and str(walk.get("state")) != "ending" and guard < 3000:
			guard += 1
			state.set("test_time", float(state.get("test_time")) + DT)
			bot.call("apply_due", walk, float(walk.get("_clock")), done, [], true, false)
			clock_before = float(walk.get("_clock"))
			walk.call("tick", DT)
			if not is_instance_valid(walk):
				break
			var st := str(walk.get("state"))
			if st not in ["walk", "ending"]:
				check(false, "nv%d: estado %s em %.2f s (nada deve parar o passeio)" % [level, st, clock_before])
				break
			if float(walk.get("_clock")) <= clock_before + 0.0001 and st == "walk":
				stuck += 1
			if float(walk.call("height")) > 0.0 and float(walk.get("_vy")) == 0.0:
				air_stuck += DT
		check(stuck == 0, "nv%d: o relógio parou em %d ticks" % [level, stuck])
		check(air_stuck < 0.1, "nv%d: o Tiro ficou parado no ar (%.2f s)" % [level, air_stuck])
		if is_instance_valid(walk):
			var misses := 0
			for key: Variant in (walk.get("_results") as Dictionary).keys():
				if str((walk.get("_results") as Dictionary)[key]) == "miss":
					misses += 1
			var miss_text := ""
			for key: Variant in (walk.get("_results") as Dictionary).keys():
				if str((walk.get("_results") as Dictionary)[key]) == "miss":
					var bad: Dictionary = (walk.get("_events") as Array)[int(key)]
					miss_text += " [%s %s/%s em %.2f]" % [bad.kind, bad.get("fam", bad.get("shape", "")), bad.get("need", ""), float(bad.t) * 40.0]
					for near: Dictionary in walk.get("_events"):
						if absf(float(near.t) - float(bad.t)) * 40.0 < 2.5:
							miss_text += " {%s %s %.2f}" % [near.kind, near.get("fam", ""), float(near.t) * 40.0]
			check(misses == 0, "nv%d: o robô errou %d vezes na tela%s" % [level, misses, miss_text])
			var planned := 0
			for event: Dictionary in walk.get("_events"):
				if str(event.kind) == "scent":
					planned += 1
			check((walk.get("_dug") as Array).size() == planned, "nv%d: pegou %d de %d achados" % [level, (walk.get("_dug") as Array).size(), planned])
			walk.call("cancel")
		await frames(2)

## Segurar no susto sem tirar o dedo: quando o susto acaba, o mesmo botão volta a ser Agachar (e soltar levanta).
func _hold_becomes_duck(leash: GDScript) -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))
	(state.get("park") as RefCounted).get("leash_level")["flower_street"] = 6
	leash.call("open", main, "flower_street", {"manual": true})
	await frames(2)
	var walk := leash.call("running") as Control
	var pressed := false
	var ducked := false
	for n in 1600:
		walk.call("tick", DT)
		if not pressed and bool(walk.call("_scare_open")):
			pressed = true
			walk.call("duck_press")
		elif pressed and not bool(walk.call("_scare_open")):
			walk.call("tick", DT)
			ducked = bool(walk.call("ducking"))
			break
	check(pressed and ducked, "dedo que segurou o susto e ficou no botão agacha o Tiro depois")
	walk.call("duck_release")
	for n in 15:
		walk.call("tick", DT)
	check(not bool(walk.call("ducking")), "soltar o botão levanta o Tiro")
	walk.call("cancel")
	await frames(2)
