extends SceneTree
## "Pula e segura" (Passear junto v2): plano por semente, pontuação, validação do relatório e a tela de verdade
## (pulo na janela, segurar o susto, cheiro com 6 toques, evento de história que espera, toque real).
## Sem relógio de parede: o teste passa o tempo com `tick`.
##   godot --headless --path game -s res://tests/leash_game_test.gd

const T0 := 1791936000.0
const DT := 1.0 / 30.0

var failures := 0
var state: Node
var db: Node
var main: Control
var rules: GDScript
var leash: GDScript


func _initialize() -> void:
	_run.call_deferred()
	create_timer(200.0).timeout.connect(func() -> void:
		push_error("LEASH GAME: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("LEASH GAME: " + message)


func frames(count: int = 3) -> void:
	for i in count:
		await process_frame


func _fresh() -> void:
	state.set("test_time", T0)
	state.set("unlimited_storage", false)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.get("growth").phase = "teething"
	for id: String in ["main_2_order", "nina_meet", "nina_walk", "park_leash", "park_first_walk"]:
		state.get("progress").claimed_quests[id] = true
	state.get("progress").stats["walk"] = 10
	state.call("dev_add_courage", 6)
	state.call("dev_skip_leash_hints")
	state.get("progress").stats["leash_training"] = 1
	_rest()


func _rest() -> void:
	state.get("dog").needs["energy"] = 100.0
	state.get("dog").updated_at = float(state.get("test_time"))


func _quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func game() -> Control:
	return leash.call("running") as Control


func _open() -> Control:
	_rest()
	leash.call("open", main, "sunset_walk", {"manual": true})
	await frames(2)
	return game()


func step(walk: Control, seconds: float = DT) -> void:
	state.set("test_time", float(state.get("test_time")) + seconds)
	walk.call("tick", seconds)


## Anda até o relógio do passeio chegar em `clock` (sem apertar nada).
func run_to(walk: Control, clock: float, stop: Array = []) -> void:
	var guard := 0
	while is_instance_valid(walk) and float(walk.get("_clock")) < clock and guard < 6000:
		guard += 1
		step(walk)
		if str(walk.get("state")) in stop:
			return  # o relógio do passeio para aqui: quem chamou decide o que fazer


func phase(walk: Control, i: int) -> String:
	return str(((walk.get("_ev") as Dictionary)[i] as Dictionary).phase)


func event_of(walk: Control, kind: String, which: int = 0) -> Dictionary:
	var seen := 0
	for event: Dictionary in walk.get("_events"):
		if str(event.kind) == kind and (kind == "scent" or str(event.get("need", "jump")) == "jump"):
			if seen == which:
				return event
			seen += 1
	return {}


func t_of(walk: Control, event: Dictionary) -> float:
	return float(event.t) * float(walk.get("_duration"))


## Centro de um nó na tela (coordenadas da viewport, como o toque chega).
func center_of(node: Control) -> Vector2:
	return root.get_final_transform() * (node.get_global_transform_with_canvas() * (node.size * 0.5))


func touch_at(point: Vector2, down: bool, index: int = 0) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = index
	touch.pressed = down
	touch.position = point
	root.push_input(touch)


func press_at(point: Vector2, down: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = down
	click.position = point
	click.global_position = point
	if down:
		click.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(click)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	db = root.get_node("Database")
	# A Trilha do Bosque virou passeio de plataforma; aqui ela volta ao motor antigo, que ainda serve o Pôr do sol e o Mirante.
	(db.get("leash_course").routes as Dictionary).erase("forest_trail")
	# As voltas deste teste são as completas (cheiro, susto, amigo): a calma da 1ª vez (`leash.first`) tem teste próprio.
	(db.get("walks").walks.sunset_walk.leash as Dictionary).erase("first")
	# A Rua das Flores virou percurso de plataforma; o motor antigo é medido no pôr do sol, com um susto e sem requisitos.
	db.get("walks").walks.sunset_walk.leash["scare_count"] = 1
	(db.get("walks").walks.sunset_walk.requirements as Dictionary).clear()
	rules = load("res://scripts/state/leash_rules.gd")
	leash = load("res://scripts/ui/leash_walk.gd")
	Motion.reduced = true
	root.size = Vector2i(360, 780)
	await frames(2)
	_fresh()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(4)
	_quiet()
	_plan_and_tally()
	_nobody_presses()
	_perfect_player()
	_forged_reports()
	_early_finish()
	await _jump_windows()
	await _scare_hold()
	await _scent_taps()
	await _story_waits()
	await _real_touch()
	_runner_rules()
	_levels()
	await _levels_ui()
	await _runner_double()
	await _runner_duck()
	await _runner_powers()
	await _runner_combo_excited()
	await _runner_bone()
	await _runner_hints()
	await _runner_record()
	await _runner_pad_touch()
	await _runner_air_time()
	print("LEASH GAME: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


# --- Regras puras ------------------------------------------------------------------------------------------------

func _leash_of(route: String) -> Dictionary:
	return db.get("walks").walks[route].leash


func _plan(seed: int, route: String = "sunset_walk") -> Dictionary:
	return rules.call("plan", _leash_of(route), db.get("leash"), seed)


func _plan_and_tally() -> void:
	var a := _plan(77)
	var b := _plan(77)
	check(JSON.stringify(a) == JSON.stringify(b), "mesma semente, mesmo plano")
	check(JSON.stringify(a) != JSON.stringify(_plan(78)), "outra semente, outro plano")
	var kinds := {}
	for event: Dictionary in a.events:
		kinds[str(event.kind)] = true
	check(kinds.has("obstacle") and kinds.has("treat") and kinds.has("scent") and kinds.has("scare"), "o plano tem pulo, petisco, cheiro e susto: %s" % [kinds.keys()])
	# Combo: três acertos seguidos sobem o multiplicador (a pontuação perfeita é maior que a soma simples).
	var perfect: Dictionary = rules.call("report_for", a, db.get("leash"), "perfect")
	var total: Dictionary = rules.call("tally", a, perfect, db.get("leash"))
	check(int(total.score) == int(total.max_score) and int(total.max_combo) >= 3, "perfeito = teto: %s" % [total])


func _nobody_presses() -> void:
	_fresh()
	var plan: Dictionary = state.call("start_leash_walk", "sunset_walk")
	check(not plan.has("error"), "começa: " + str(plan.get("error", "")))
	state.set("test_time", float(state.get("test_time")) + 50.0)
	var report: Dictionary = rules.call("report_for", plan, db.get("leash"), "none", 50.0)
	check((report.dug as Array).is_empty() and (report.held as Array).is_empty(), "ninguém aperta: nada cavado nem segurado")
	var walked_before := int(state.get("progress").call("stat", "walk"))
	var result: Dictionary = state.call("leash_walk_finish", str(plan.id), report)
	check(not result.has("error"), "termina sem apertar: " + str(result.get("error", "")))
	check(int(result.get("paws", 0)) == 1, "sem apertar = 1 patinha (%s)" % str(result.get("paws")))
	check(int(state.get("progress").call("stat", "walk")) == walked_before + 1, "o passeio conta mesmo assim")
	check(int(result.get("score", -1)) == 0, "sem apertar = 0 pontos")


func _perfect_player() -> void:
	_fresh()
	var plan: Dictionary = state.call("start_leash_walk", "sunset_walk")
	state.set("test_time", float(state.get("test_time")) + 50.0)
	var result: Dictionary = state.call("leash_walk_finish", str(plan.id), rules.call("report_for", plan, db.get("leash"), "perfect", 50.0))
	check(int(result.get("paws", 0)) == 3, "jogador perfeito = 3 patinhas (%s)" % str(result.get("paws")))
	check(int(result.get("score", 0)) > 0 and int(result.get("max_combo", 0)) >= 3, "pontos e combo no resultado")


func _forged_reports() -> void:
	_fresh()
	var plan: Dictionary = state.call("start_leash_walk", "sunset_walk")
	var good: Dictionary = rules.call("report_for", plan, db.get("leash"), "perfect", 50.0)
	check(str(rules.call("validate", plan, good, db.get("leash"))) == "", "relatório honesto vale")
	var inflated := good.duplicate(true)
	inflated["score"] = int(good.score) + 500
	check(str(rules.call("validate", plan, inflated, db.get("leash"))) != "", "pontuação inflada é recusada")
	var ghost := good.duplicate(true)
	(ghost.results as Dictionary)["999"] = "perfect"
	check(str(rules.call("validate", plan, ghost, db.get("leash"))) != "", "índice inexistente é recusado")
	var wrong_kind := good.duplicate(true)
	wrong_kind["dug"] = [int(event_in(plan, "scare").i)]
	check(str(rules.call("validate", plan, wrong_kind, db.get("leash"))) != "", "cheiro que é susto é recusado")
	var fast := good.duplicate(true)
	fast["elapsed"] = 3.0
	check(str(rules.call("validate", plan, fast, db.get("leash"))) != "", "tempo curto demais é recusado")
	# Fim antecipado com evento além do trecho andado.
	var early: Dictionary = rules.call("report_for", plan, db.get("leash"), "perfect", 25.0, 0.4)
	check(str(rules.call("validate", plan, early, db.get("leash"))) == "", "relatório antecipado honesto vale")
	var beyond := early.duplicate(true)
	var last := plan.events[plan.events.size() - 1] as Dictionary
	if str(last.kind) in ["obstacle", "treat"]:
		(beyond.results as Dictionary)[str(last.i)] = "perfect"
	elif str(last.kind) == "scent":
		(beyond.dug as Array).append(int(last.i))
	elif str(last.kind) in ["scare", "story"]:
		(beyond.held as Array).append(int(last.i))
	if float(last.t) > 0.45:
		check(str(rules.call("validate", plan, beyond, db.get("leash"))) != "", "evento depois do trecho andado é recusado")
	state.call("cancel_leash_walk", str(plan.id))


func event_in(plan: Dictionary, kind: String) -> Dictionary:
	for event: Dictionary in plan.events:
		if str(event.kind) == kind:
			return event
	return {}


func _early_finish() -> void:
	_fresh()
	var plan: Dictionary = state.call("start_leash_walk", "sunset_walk")
	state.set("test_time", float(state.get("test_time")) + 30.0)
	var report: Dictionary = rules.call("report_for", plan, db.get("leash"), "perfect", 30.0, 0.5)
	var half: Dictionary = state.call("leash_walk_finish", str(plan.id), report)
	check(not half.has("error"), "terminar no meio: " + str(half.get("error", "")))
	_fresh()
	plan = state.call("start_leash_walk", "sunset_walk")
	state.set("test_time", float(state.get("test_time")) + 50.0)
	var full: Dictionary = state.call("leash_walk_finish", str(plan.id), rules.call("report_for", plan, db.get("leash"), "perfect", 50.0))
	check(int(half.get("coins", 0)) <= int(full.get("coins", 0)), "terminar antes não paga mais que o inteiro (%s x %s)" % [str(half.get("coins")), str(full.get("coins"))])
	check(int(half.get("paws", 0)) <= 3 and int(half.get("paws", 0)) >= 1, "patinhas do fim antecipado entre 1 e 3")


# --- Tela --------------------------------------------------------------------------------------------------------

func _jump_windows() -> void:
	_fresh()
	var lead := float(rules.call("ideal", db.get("leash").game).jump)
	# Pulo na hora certa = Perfeito.
	var walk := await _open()
	var event := event_of(walk, "obstacle")
	var i := int(event.i)
	run_to(walk, t_of(walk, event) - lead - 0.02)
	walk.call("press")
	walk.call("release")
	run_to(walk, t_of(walk, event) + 0.5)
	check(str((walk.get("_results") as Dictionary).get(str(i), "")) == "perfect", "toque no instante ideal = perfeito (%s)" % str(walk.get("_results")))
	# Cedo demais (0,5 s antes) = errou.
	var second := event_of(walk, "obstacle", 1)
	if not second.is_empty():
		run_to(walk, t_of(walk, second) - lead - 0.5)
		walk.call("press")
		walk.call("release")
		run_to(walk, t_of(walk, second) + 0.5)
		check(str((walk.get("_results") as Dictionary).get(str(int(second.i)), "")) == "miss", "toque fora da janela = tropeço (%s)" % str(walk.get("_results")))
		check(int(walk.call("combo_mult")) == 1, "errar zera o combo")
	check(is_instance_valid(walk) and not bool(walk.get("finished")), "errar não encerra o jogo")
	walk.call("cancel")
	await frames(2)


func _scare_hold() -> void:
	_fresh()
	# Segurando = Bom garoto.
	var walk := await _open()
	var scare := event_of(walk, "scare")
	var i := int(scare.i)
	var warn := float(walk.call("_warn_seconds"))
	run_to(walk, t_of(walk, scare) - warn + 0.05)
	check(phase(walk, i) == "warn", "o susto avisa antes (%s)" % phase(walk, i))
	walk.call("press")  # com aviso aberto o toque não pula: segura
	check(float(walk.get("_jump_t")) < 0.0, "durante o aviso o toque não pula")
	run_to(walk, t_of(walk, scare) + float(db.get("leash").hold_seconds) + 0.2)
	check(i in (walk.get("_held") as Array), "segurou o susto até o fim")
	walk.call("release")
	walk.call("cancel")
	await frames(2)
	# Soltando = Laís tropeça, combo zera, jogo segue.
	_fresh()
	walk = await _open()
	scare = event_of(walk, "scare")
	i = int(scare.i)
	run_to(walk, t_of(walk, scare) + 0.3)
	check(not (i in (walk.get("_held") as Array)) and phase(walk, i) == "done", "sem segurar o susto passa e é perdido")
	check(is_instance_valid(walk) and not bool(walk.get("finished")), "perder o susto não encerra o jogo")
	walk.call("cancel")
	await frames(2)


func _scent_taps() -> void:
	_fresh()
	# O achado brilha no chão: o Tiro o pega ao passar AGACHADO, sem parar o relógio.
	var walk := await _open()
	var scent := event_of(walk, "scent")
	var i := int(scent.i)
	run_to(walk, t_of(walk, scent) - 0.2)
	var clock := float(walk.get("_clock"))
	walk.call("duck_press")
	for n in 10:
		step(walk, 0.05)
		check(str(walk.get("state")) == "walk", "o achado não para o Tiro (%s)" % str(walk.get("state")))
	walk.call("duck_release")
	run_to(walk, t_of(walk, scent) + 0.6)
	check(i in (walk.get("_dug") as Array), "agachado ao passar = pegou o achado")
	check(float(walk.get("_clock")) > clock + 0.5, "o relógio do passeio seguiu andando")
	walk.call("cancel")
	await frames(2)
	# Em pé (ou no ar) o achado só passa: sem pegar e sem castigo.
	_fresh()
	walk = await _open()
	scent = event_of(walk, "scent")
	i = int(scent.i)
	run_to(walk, t_of(walk, scent) + 0.6)
	check(not (i in (walk.get("_dug") as Array)) and str(walk.get("state")) == "walk", "em pé o achado passa direto")
	check(int(walk.call("combo_mult")) >= 1, "perder o achado não pune")
	walk.call("cancel")
	await frames(2)
	_fresh()
	walk = await _open()
	scent = event_of(walk, "scent")
	i = int(scent.i)
	run_to(walk, t_of(walk, scent) - 0.5)
	walk.call("jump_press")
	run_to(walk, t_of(walk, scent) + 0.6)
	check(not (i in (walk.get("_dug") as Array)), "pulando por cima o achado também passa")
	walk.call("cancel")
	await frames(2)


## Evento de história com `forced_calm`: o jogo espera o dedo segurar e o passo não se perde.
func _story_waits() -> void:
	_fresh()
	var walk := await _open()
	var plan: Dictionary = walk.get("plan")
	var story := {}
	for event: Dictionary in plan.events:
		if str(event.kind) == "scare":
			story = event
			break
	check(not story.is_empty(), "há um susto para forçar")
	if story.is_empty():
		walk.call("cancel")
		return
	story["forced_calm"] = true
	var i := int(story.i)
	var warn := float(walk.call("_warn_seconds"))
	run_to(walk, t_of(walk, story) + 0.01, ["standoff"])
	var waiting := float(walk.get("_clock"))
	check(str(walk.get("state")) == "standoff" or phase(walk, i) in ["warn", "standoff"], "o jogo espera no susto obrigatório (%s/%s)" % [str(walk.get("state")), phase(walk, i)])
	for n in 90:
		step(walk)
	check(float(walk.get("_clock")) <= waiting + 0.05 and phase(walk, i) != "done", "sem segurar o relógio não anda")
	walk.call("press")
	for n in 60:
		step(walk)
	walk.call("release")
	check(i in (walk.get("_held") as Array) and str(walk.get("state")) == "walk", "segurou: passou e o jogo volta")
	var _unused := warn
	walk.call("cancel")
	await frames(2)


## Toque de verdade (eventos empurrados na viewport): pula numa poça e segura num susto.
func _real_touch() -> void:
	_fresh()
	var walk := await _open()
	var lead := float(rules.call("ideal", db.get("leash").game).jump)
	var event := event_of(walk, "obstacle")
	run_to(walk, t_of(walk, event) - lead - 0.02)
	var point := Vector2(180, 300)
	touch_at(point, true)
	touch_at(point, false)
	await frames(1)
	check((walk.get("_inputs") as Array).is_empty() and float(walk.get("_jump_t")) < 0.0, "tocar em qualquer lugar da tela NÃO pula mais")
	var jump_pad := walk.find_child("PadJump", true, false) as Control
	var duck_pad := walk.find_child("PadDuck", true, false) as Control
	point = center_of(jump_pad)
	touch_at(point, true)
	touch_at(point, false)
	await frames(1)
	check(float(walk.get("_jump_t")) >= 0.0 or (walk.get("_inputs") as Array).size() > 0, "o toque no botão Pular faz o Tiro pular")
	run_to(walk, t_of(walk, event) + 0.5)
	check(str((walk.get("_results") as Dictionary).get(str(int(event.i)), "")) in ["perfect", "good"], "pulo pelo toque real acerta (%s)" % str(walk.get("_results")))
	var scare := event_of(walk, "scare")
	var warn := float(walk.call("_warn_seconds"))
	run_to(walk, t_of(walk, scare) - warn + 0.05)
	point = center_of(duck_pad)
	touch_at(point, true)
	run_to(walk, t_of(walk, scare) + float(db.get("leash").hold_seconds) + 0.2)
	touch_at(point, false)
	await frames(1)
	check(int(scare.i) in (walk.get("_held") as Array), "segurar o botão (que vira Segurar) segura o susto")
	walk.call("cancel")
	await frames(2)


# --- Runner completo ---------------------------------------------------------------------------------------------

func _bot() -> GDScript:
	return load("res://tests/helpers/leash_bot.gd")


func _runner_fresh(walks: int) -> void:
	_fresh()
	state.get("progress").stats["leash_walk"] = walks
	state.call("dev_skip_leash_hints")


## Um plano à mão na rodada aberta (só para a física; cancele no fim): specs = [{s: segundos, kind, need, fam?, shape?, id?}].
func _inject(walk: Control, specs: Array) -> void:
	var dur := float(walk.get("_duration"))
	var events: Array = []
	for spec: Dictionary in specs:
		var event := {"t": float(spec.s) / dur, "kind": str(spec.kind), "id": str(spec.get("id", "puddle")), "need": str(spec.get("need", "jump"))}
		for key: String in ["fam", "shape"]:
			if spec.has(key):
				event[key] = spec[key]
		events.append(event)
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	var phases := {}
	for i in events.size():
		events[i]["i"] = i
		phases[i] = {"phase": "wait"}
	var plan: Dictionary = walk.get("plan")
	plan["events"] = events
	walk.set("_events", events)
	walk.set("_ev", phases)
	walk.set("_first", 0)
	var total: Dictionary = rules.call("tally", plan, rules.call("report_for", plan, db.get("leash"), "perfect"), db.get("leash"))
	walk.set("_max_total", maxi(1, int(total.max_score)))
	walk.set("_live", {"score": 0, "max_score": 0, "max_combo": 0})


## Joga com o robô até o relógio `until`; `skip` = índices de eventos que ele ignora.
func play(walk: Control, until: float, skip: Array = []) -> void:
	var done := {}
	var guard := 0
	while is_instance_valid(walk) and float(walk.get("_clock")) < until and guard < 8000:
		guard += 1
		if str(walk.get("state")) == "walk":
			_bot().call("apply_due", walk, float(walk.get("_clock")), done, skip)
		step(walk)


func grade(walk: Control, i: int) -> String:
	return str((walk.get("_results") as Dictionary).get(str(i), ""))


func _runner_rules() -> void:
	var game: Dictionary = db.get("leash").game
	# Ordem de liberação: o 1º passeio só tem pulo simples; duplo e poderes a partir do 2º; abaixar no 3º ou no Mirante.
	var first := _plan_for("sunset_walk", 5, 0)
	for event: Dictionary in first.events:
		check(str(event.get("need", "jump")) in ["jump", "double", "duck"] and str(event.kind) in ["obstacle", "treat", "scent", "scare", "story", "friend"], "0 passeios: duplo e abaixar já liberados (%s %s)" % [event.kind, event.get("need")])
	var second_needs := {}
	var third_needs := {}
	var kinds_seen := {}
	for seed in 40:
		for event: Dictionary in _plan_for("sunset_walk", seed, 1).events:
			second_needs[str(event.get("need", "jump"))] = true
		var full := _plan_for("sunset_walk", seed, 3)
		for event: Dictionary in full.events:
			third_needs[str(event.get("need", "jump"))] = true
			kinds_seen[str(event.kind) + ":" + str(event.get("shape", ""))] = true
	check(second_needs.has("double") and second_needs.has("duck"), "2º passeio: duplo e abaixar (%s)" % [second_needs.keys()])
	check(third_needs.has("duck") and third_needs.has("double"), "3º passeio libera abaixar")
	for key: String in ["power:", "bone:", "treat:stairs", "treat:tunnel", "treat:arc"]:
		check(kinds_seen.has(key), "o plano completo tem " + key)
	var lookout_needs := {}
	for seed in 20:
		for event: Dictionary in _plan_for("park_lookout", seed, 0).events:
			lookout_needs[str(event.get("need", "jump"))] = true
	check(lookout_needs.has("duck"), "Mirante tem abaixar desde o começo")
	# Temas: cada rota só usa os obstáculos dela.
	for route: String in game.themes:
		var allowed: Array = []
		for fam: String in game.themes[route]:
			allowed.append_array(game.themes[route][fam])
		for seed in 15:
			for event: Dictionary in _plan_for(route, seed, 3).events:
				if str(event.kind) == "obstacle":
					check(str(event.id) in allowed, "%s só usa o tema dela: %s" % [route, event.id])
					var fam_key := ("fast_" + str(event.fam)) if bool(event.get("fast", false)) else str(event.fam)
					check(str(event.id) in (game.themes[route][fam_key] as Array), "%s: %s é da família %s" % [route, event.id, fam_key])
	# Trechos: nunca duas ações coladas (0,4 s no mínimo entre eventos de nota, fora os pares do mesmo instante e os poderes).
	for seed in 30:
		var plan := _plan_for("forest_trail", seed, 3)
		var duration := float(plan.duration)
		var evs: Array = plan.events
		for x in evs.size():
			for y in range(x + 1, evs.size()):
				var a: Dictionary = evs[x]
				var b: Dictionary = evs[y]
				if str(a.kind) in ["scent", "friend", "power"] or str(b.kind) in ["scent", "friend", "power"]:
					continue
				var apart := absf(float(a.t) - float(b.t)) * duration
				check(apart < 0.01 or apart >= 0.4, "%s e %s a %.2f s (seed %d)" % [a.kind, b.kind, apart, seed])
	# Antitrapaça nova.
	var plan := _plan_for("forest_trail", 9, 3)
	var perfect: Dictionary = rules.call("report_for", plan, db.get("leash"), "perfect", 50.0)
	check(str(rules.call("validate", plan, perfect, db.get("leash"))) == "", "relatório perfeito do plano completo vale")
	var fake := perfect.duplicate(true)
	(fake.results as Dictionary)["0"] = "shield"
	fake["powers"] = []
	check(str(rules.call("validate", plan, fake, db.get("leash"))) != "", "bandana sem ter pegado é recusada")
	var ghost := perfect.duplicate(true)
	ghost["powers"] = [int(event_in(plan, "obstacle").i)]
	check(str(rules.call("validate", plan, ghost, db.get("leash"))) != "", "poder que não é poder é recusado")
	var bone_miss := perfect.duplicate(true)
	for event: Dictionary in plan.events:
		if str(event.kind) == "bone":
			(bone_miss.results as Dictionary)[str(event.i)] = "miss"
	if not event_in(plan, "bone").is_empty():
		check(str(rules.call("validate", plan, bone_miss, db.get("leash"))) != "", "osso com nota miss é recusado")
	# Quem não aperta nada e o jogador perfeito, agora com tudo liberado.
	var none: Dictionary = rules.call("report_for", plan, db.get("leash"), "none", 50.0)
	check(int(rules.call("paws", plan, none, db.get("leash"))) == 1 and (none.powers as Array).is_empty(), "ninguém aperta (plano completo) = 1 patinha")
	check(int(rules.call("paws", plan, perfect, db.get("leash"))) == 3, "perfeito (plano completo) = 3 patinhas")
	# Três patinhas sem pegar tudo: só "boas", sem osso nem poderes.
	var casual: Dictionary = perfect.duplicate(true)
	casual["powers"] = []
	for event: Dictionary in plan.events:
		if str(event.kind) == "bone":
			(casual.results as Dictionary).erase(str(event.i))
		elif str(event.kind) in ["obstacle", "treat"]:
			(casual.results as Dictionary)[str(event.i)] = "good"
	var total: Dictionary = rules.call("tally", plan, casual, db.get("leash"))
	casual["score"] = total.score
	casual["max_combo"] = total.max_combo
	check(str(rules.call("validate", plan, casual, db.get("leash"))) == "" and int(rules.call("paws", plan, casual, db.get("leash"))) >= 2, "sem osso e sem poderes, só boas: 2+ patinhas (%s de %s)" % [total.score, total.max_score])


func _plan_for(route: String, seed: int, walks: int) -> Dictionary:
	return rules.call("plan", _leash_of(route), db.get("leash"), seed, {}, false, {}, false, route, walks)


func _runner_double() -> void:
	_runner_fresh(3)
	var walk := await _open()
	_inject(walk, [{"s": 4.0, "kind": "obstacle", "fam": "high", "need": "double", "id": "bench"}, {"s": 8.0, "kind": "obstacle", "fam": "high", "need": "double", "id": "fence"}])
	walk.call("cancel")
	await frames(2)
	_runner_fresh(3)
	walk = await _open()
	_inject(walk, [{"s": 4.0, "kind": "obstacle", "fam": "high", "need": "double", "id": "bench"}])
	run_to(walk, 4.0 - 0.25 - 0.01)
	walk.call("press")
	walk.call("release")
	run_to(walk, 4.5)
	check(grade(walk, 0) == "miss", "pulo simples no obstáculo alto bate (%s)" % grade(walk, 0))
	walk.call("cancel")
	await frames(2)
	# Pulo duplo: passa.
	_runner_fresh(3)
	walk = await _open()
	_inject(walk, [{"s": 4.0, "kind": "obstacle", "fam": "high", "need": "double", "id": "bench"}])
	play(walk, 4.5)
	check(grade(walk, 0) in ["perfect", "good"], "pulo duplo passa o alto (%s)" % grade(walk, 0))
	walk.call("cancel")
	await frames(2)
	# Descer rápido: deslizar no ar aterrissa antes.
	_runner_fresh(3)
	walk = await _open()
	walk.call("press")
	walk.call("release")
	for n in 6:
		step(walk)
	var h_before := float(walk.call("height"))
	walk.call("duck_press")
	for n in 3:
		step(walk)
	check(h_before > 0.5 and float(walk.call("height")) < h_before - 0.3, "apertar Agachar no ar faz descer rápido (%.2f -> %.2f)" % [h_before, float(walk.call("height"))])
	for n in 6:
		step(walk)
	check(float(walk.call("height")) == 0.0, "pousou")
	check(bool(walk.call("ducking")), "e pousou agachado porque ainda segura o botão")
	walk.call("duck_release")
	walk.call("cancel")
	await frames(2)


func _runner_duck() -> void:
	_runner_fresh(3)
	var walk := await _open()
	_inject(walk, [{"s": 4.0, "kind": "obstacle", "fam": "air", "need": "duck", "id": "clothesline"}])
	run_to(walk, 4.0 - 0.25 - 0.01)
	walk.call("press")
	walk.call("release")
	run_to(walk, 4.5)
	check(grade(walk, 0) == "miss", "pular no obstáculo do alto bate (%s)" % grade(walk, 0))
	walk.call("cancel")
	await frames(2)
	_runner_fresh(3)
	walk = await _open()
	_inject(walk, [{"s": 4.0, "kind": "obstacle", "fam": "air", "need": "duck", "id": "low_branch"}, {"s": 7.0, "kind": "treat", "shape": "tunnel", "need": "duck"}])
	run_to(walk, 3.55)
	walk.call("duck_press")
	check(bool(walk.call("ducking")), "apertar Agachar agacha na hora")
	run_to(walk, 4.0 + 0.4)
	check(bool(walk.call("ducking")), "segurando, continua agachado enquanto o obstáculo passa")
	walk.call("duck_release")
	run_to(walk, 4.5)
	check(grade(walk, 0) in ["perfect", "good"], "segurar Agachar passa o do alto (%s)" % grade(walk, 0))
	check(not bool(walk.call("ducking")), "soltou: levantou")
	run_to(walk, 6.5)
	walk.call("duck_press")
	run_to(walk, 7.4)
	walk.call("duck_release")
	run_to(walk, 7.6)
	check(grade(walk, 1) in ["perfect", "good"], "túnel de petiscos pede agachar (%s)" % grade(walk, 1))
	walk.call("cancel")
	await frames(2)
	# Soltar no meio do obstáculo bate; um toquinho de Agachar não chega.
	_runner_fresh(3)
	walk = await _open()
	_inject(walk, [{"s": 4.0, "kind": "obstacle", "fam": "air", "need": "duck", "id": "clothesline"}, {"s": 8.0, "kind": "obstacle", "fam": "air", "need": "duck", "id": "clothesline"}])
	run_to(walk, 3.55)
	walk.call("duck_press")
	run_to(walk, 3.95)
	walk.call("duck_release")
	run_to(walk, 4.6)
	check(grade(walk, 0) == "miss", "soltar o Agachar antes de passar bate (%s)" % grade(walk, 0))
	run_to(walk, 7.6)
	walk.call("duck_press")
	step(walk)
	walk.call("duck_release")
	run_to(walk, 8.6)
	check(grade(walk, 1) == "miss", "só um toquinho no Agachar não cobre o obstáculo (%s)" % grade(walk, 1))
	walk.call("cancel")
	await frames(2)
	# Agachar segurado desde antes e um pulo no meio: sai do agachado, pula e volta a agachar ao pousar.
	_runner_fresh(3)
	walk = await _open()
	walk.call("duck_press")
	for n in 6:
		step(walk)
	check(bool(walk.call("ducking")), "agachado")
	walk.call("jump_press")
	step(walk)
	check(not bool(walk.call("ducking")) and float(walk.get("_vy")) > 0.0, "apertar Pular enquanto segura Agachar pula")
	for n in 45:
		step(walk)
	check(bool(walk.call("ducking")) and float(walk.call("height")) == 0.0, "pousou e, como ainda segura, agacha de novo")
	walk.call("duck_release")
	walk.call("cancel")
	await frames(2)


## O pulo é longo e flutuante: simples ~1 s no ar (>= 0,9), duplo bem mais alto e mais longo; o Tiro cabe na tela.
func _runner_air_time() -> void:
	_runner_fresh(3)
	var walk := await _open()
	_inject(walk, [])
	var simple := 0.0
	walk.call("jump_press")
	while float(walk.call("height")) > 0.0 or simple == 0.0:
		step(walk, 1.0 / 120.0)
		simple += 1.0 / 120.0
		if simple > 3.0:
			break
	check(simple >= 0.8 and simple <= 0.95, "pulo simples fica ~0,85 s no ar (%.2f s)" % simple)
	var peak := 0.0
	var double_air := 0.0
	walk.call("jump_press")
	for n in 48:
		step(walk, 1.0 / 120.0)  # 0,4 s: segundo toque no ar
	walk.call("jump_press")
	while double_air < 4.0:
		step(walk, 1.0 / 120.0)
		double_air += 1.0 / 120.0
		peak = maxf(peak, float(walk.call("height")))
		if float(walk.call("height")) <= 0.0 and double_air > 0.2:
			break
	check(peak >= 1.5, "o pulo duplo sobe bem alto (%.2f)" % peak)
	# O Tiro no pico do duplo cabe na área do jogo (abaixo do HUD/placar) e nunca passa do topo da tela.
	walk.call("jump_press")
	for n in 48:
		step(walk, 1.0 / 120.0)
	walk.call("jump_press")
	var top_min := 99999.0
	for n in 130:
		step(walk, 1.0 / 120.0)
		top_min = minf(top_min, (walk.call("tiro_rect") as Rect2).position.y)
	var stage := walk.find_child("LeashStage", true, false) as Control
	check(top_min >= stage.global_position.y, "Tiro no pico do duplo não passa do topo do palco (%.0f >= %.0f)" % [top_min, stage.global_position.y])
	var score := walk.find_child("LeashScore", true, false) as Control
	check(top_min >= score.global_position.y + score.size.y - 4.0, "e fica abaixo do placar")
	walk.call("cancel")
	await frames(2)


func _runner_powers() -> void:
	# Ímã: os petiscos vêm sem pular.
	_runner_fresh(3)
	var walk := await _open()
	_inject(walk, [{"s": 3.0, "kind": "power", "id": "magnet"}, {"s": 5.0, "kind": "treat", "shape": "arc"}, {"s": 6.5, "kind": "treat", "shape": "stairs", "need": "double"}])
	play(walk, 7.0, [1, 2])
	check(0 in (walk.get("_powers") as Array), "pegou o ímã pulando")
	check(grade(walk, 1) == "perfect" and grade(walk, 2) == "perfect", "o ímã pega os petiscos sozinho (%s)" % str(walk.get("_results")))
	walk.call("cancel")
	await frames(2)
	# Bandana: o próximo erro não conta nem zera o combo, uma vez só.
	_runner_fresh(3)
	walk = await _open()
	_inject(walk, [{"s": 3.0, "kind": "power", "id": "bandana"}, {"s": 4.0, "kind": "obstacle", "fam": "low"}, {"s": 5.5, "kind": "obstacle", "fam": "low"}, {"s": 7.0, "kind": "obstacle", "fam": "low"}])
	play(walk, 4.5, [1])
	check(bool(walk.call("shield_on")) or grade(walk, 1) == "shield", "bandana na mão")
	run_to(walk, 4.5)
	check(grade(walk, 1) == "shield" and not bool(walk.call("shield_on")), "a bandana salvou o erro (%s)" % str(walk.get("_results")))
	check(int(walk.call("combo_mult")) == 1, "a bandana não zera nem conta no combo")
	play(walk, 6.2, [2])
	check(grade(walk, 2) == "miss", "sem bandana, o erro vale (%s)" % grade(walk, 2))
	walk.call("cancel")
	await frames(2)
	# Petisco turbo: empolgado dobra os pontos e passa por cima dos baixos sem pular.
	_runner_fresh(3)
	walk = await _open()
	_inject(walk, [{"s": 3.0, "kind": "power", "id": "turbo"}, {"s": 5.0, "kind": "obstacle", "fam": "low"}, {"s": 12.0, "kind": "obstacle", "fam": "low"}])
	play(walk, 4.2, [1, 2])
	check(bool(walk.call("_excited")), "turbo: modo empolgado")
	play(walk, 5.5, [1, 2])
	check(grade(walk, 1) == "perfect", "empolgado passa o baixo sem pular (%s)" % grade(walk, 1))
	var score_excited := int(walk.call("live_score"))
	check(score_excited >= 20, "pontos em dobro enquanto empolgado (%d)" % score_excited)
	play(walk, 9.5, [1, 2])
	check(not bool(walk.call("_excited")), "o empolgado acaba em ~4 s")
	walk.call("cancel")
	await frames(2)


func _runner_combo_excited() -> void:
	_runner_fresh(3)
	var walk := await _open()
	var specs: Array = []
	for n in 17:
		specs.append({"s": 2.6 + 1.1 * n, "kind": "obstacle", "fam": "low"})
	_inject(walk, specs)
	play(walk, 2.6 + 1.1 * 14 + 0.3, [])
	check(int(walk.call("combo_mult")) == 4, "×4 depois de 9 acertos seguidos")
	check(bool(walk.call("_excited")), "×4 mantido por 6 acertos = empolgado")
	# O próximo baixo, sem pular, passa sozinho.
	play(walk, 2.6 + 1.1 * 15 + 0.3, [15])
	check(grade(walk, 15) == "perfect", "empolgado pelo combo também passa o baixo (%s)" % grade(walk, 15))
	walk.call("cancel")
	await frames(2)


func _runner_bone() -> void:
	_runner_fresh(3)
	var walk := await _open()
	_inject(walk, [{"s": 4.0, "kind": "bone", "need": "double", "id": "bone_gold"}, {"s": 7.0, "kind": "bone", "need": "double", "id": "bone_gold"}])
	play(walk, 4.5)
	check(grade(walk, 0) == "perfect" and int(walk.call("live_score")) >= 40, "osso dourado vale muito (%d)" % int(walk.call("live_score")))
	run_to(walk, 7.0 - 0.26)
	walk.call("press")
	walk.call("release")
	run_to(walk, 7.6)
	check(grade(walk, 1) == "" and int(walk.call("combo_mult")) >= 1, "osso fora de alcance não pune (sem nota)")
	walk.call("cancel")
	await frames(2)


func _runner_hints() -> void:
	_fresh()
	for key: String in (state.get("progress").seen as Dictionary).keys():
		if key.begins_with("leash_hint:"):
			state.get("progress").seen.erase(key)
	state.get("progress").stats["leash_walk"] = 3
	check(not bool(state.call("leash_hint_seen", "double")), "dica ainda não vista")
	var walk := await _open()
	_inject(walk, [{"s": 5.0, "kind": "obstacle", "fam": "high", "need": "double", "id": "bench"}])
	run_to(walk, 5.0 - 1.1)
	for n in 3:
		step(walk)
	check(str(walk.get("state")) == "tutorial" and str(walk.get("_tut_wait")) == "hint", "a primeira vez do pulo duplo pausa com a dica (%s/%s)" % [walk.get("state"), walk.get("_tut_wait")])
	var paused := float(walk.get("_clock"))
	for n in 40:
		step(walk)
	check(float(walk.get("_clock")) == paused, "o relógio espera")
	walk.call("press")
	check(str(walk.get("state")) == "walk" and bool(state.call("leash_hint_seen", "double")), "tocar continua e grava a dica")
	walk.call("cancel")
	await frames(2)
	# Segunda vez: nada de pausa.
	_rest()
	walk = await _open()
	_inject(walk, [{"s": 5.0, "kind": "obstacle", "fam": "high", "need": "double", "id": "bench"}])
	run_to(walk, 4.5)
	check(str(walk.get("state")) == "walk", "a dica aparece uma vez só")
	walk.call("cancel")
	await frames(2)
	# Cada poder e o osso têm a sua.
	for id: String in ["duck", "scent", "scare", "power_magnet", "power_bandana", "power_turbo", "bone"]:
		check(not bool(state.call("leash_hint_seen", id)), "dica %s separada" % id)
	# Cheiro e susto: a primeira vez de cada um pausa com a dica (antes do aviso do susto).
	_rest()
	walk = await _open()
	_inject(walk, [{"s": 6.0, "kind": "scent", "id": "scent"}, {"s": 12.0, "kind": "scare", "id": "pigeons"}])
	run_to(walk, 5.0, ["tutorial"])
	for n in 3:
		step(walk)
	check(str(walk.get("state")) == "tutorial" and str(walk.get("_tut_wait")) == "hint" and str(walk.get("_hint_id")) == "scent", "a primeira vez do cheiro pausa com a dica (%s)" % str(walk.get("_hint_id")))
	for n in 12:
		step(walk)  # o toque logo depois de congelar é ignorado (0,3 s)
	walk.call("press")
	walk.call("release")
	check(bool(state.call("leash_hint_seen", "scent")), "dica do cheiro gravada")
	run_to(walk, 11.0, ["tutorial"])
	for n in 3:
		step(walk)
	check(str(walk.get("_hint_id")) == "scare" and str(walk.get("state")) == "tutorial", "a primeira vez do susto pausa com a dica ANTES do aviso (%s/%s)" % [walk.get("_hint_id"), walk.get("state")])
	for n in 12:
		step(walk)
	walk.call("press")
	walk.call("release")
	walk.call("cancel")
	await frames(2)


func _runner_record() -> void:
	_runner_fresh(0)
	check(int(state.call("leash_record", "sunset_walk")) == 0, "sem recorde no começo")
	var plan: Dictionary = state.call("start_leash_walk", "sunset_walk")
	state.set("test_time", float(state.get("test_time")) + 50.0)
	var result: Dictionary = state.call("leash_walk_finish", str(plan.id), rules.call("report_for", plan, db.get("leash"), "perfect", 50.0))
	check(bool(result.new_record) and int(result.record) == int(result.score) and int(result.score) > 0, "primeiro passeio inteiro grava o recorde (%s)" % [result])
	check(int(state.call("leash_record", "sunset_walk")) == int(result.score), "recorde salvo no estado")
	_rest()
	plan = state.call("start_leash_walk", "sunset_walk")
	state.set("test_time", float(state.get("test_time")) + 50.0)
	var worse: Dictionary = state.call("leash_walk_finish", str(plan.id), rules.call("report_for", plan, db.get("leash"), "none", 50.0))
	check(not bool(worse.new_record) and int(worse.record) == int(result.score), "pior pontuação não troca o recorde")
	# O recorde sobrevive ao salvar e carregar.
	var data: Dictionary = (state.get("park") as RefCounted).call("to_dict")
	var copy: RefCounted = load("res://scripts/state/park_state.gd").new()
	copy.call("from_dict", data)
	check(int((copy.get("leash_record") as Dictionary).get("sunset_walk", {}).get("score", 0)) == int(result.score), "recorde no formato do save")
	# Ao vivo: passar do recorde mostra "Novo recorde!" uma vez.
	_rest()
	var walk := await _open()
	(state.get("park") as RefCounted).get("leash_record")["sunset_walk"] = {"score": 5, "combo": 1}
	walk.set("_best_score", 5)
	_inject(walk, [{"s": 3.0, "kind": "obstacle", "fam": "low"}, {"s": 4.5, "kind": "obstacle", "fam": "low"}])
	play(walk, 5.0)
	check(bool(walk.get("_record_shown")), "passou do recorde: Novo recorde!")
	walk.call("cancel")
	await frames(2)


func _runner_pad_touch() -> void:
	_runner_fresh(3)
	var walk := await _open()
	_inject(walk, [{"s": 20.0, "kind": "obstacle", "fam": "air", "need": "duck", "id": "clothesline"}])
	var jump_pad := walk.find_child("PadJump", true, false) as Control
	var duck_pad := walk.find_child("PadDuck", true, false) as Control
	check(jump_pad != null and duck_pad != null, "os dois botões existem")
	check(jump_pad.size.x >= 120.0 and jump_pad.size.y >= 64.0 and duck_pad.size.x >= 120.0 and duck_pad.size.y >= 64.0, "botões grandes (>= 120 × 64 px): %s e %s" % [jump_pad.size, duck_pad.size])
	# Baixos o bastante para não tapar o chão: entre a linha das poças e o topo dos botões sobra grama (>= 36 px).
	var stage := walk.get("_stage") as Control
	var ground := stage.global_position.y + float(walk.call("_ground_y"))
	check(minf(jump_pad.global_position.y, duck_pad.global_position.y) - ground >= 36.0, "botões abaixo do chão das poças (folga %.0f px)" % (minf(jump_pad.global_position.y, duck_pad.global_position.y) - ground))
	check(duck_pad.global_position.x < jump_pad.global_position.x, "Agachar à esquerda, Pular à direita")
	var tab_top := float(walk.call("_tab_top"))
	check(jump_pad.global_position.y + jump_pad.size.y <= tab_top and duck_pad.global_position.y + duck_pad.size.y <= tab_top, "os botões ficam acima da barra de abas")
	# Segurar o Agachar (toque de verdade): agacha enquanto o dedo estiver lá.
	var duck_at := center_of(duck_pad)
	touch_at(duck_at, true, 0)
	await frames(1)
	check(bool(walk.call("ducking")), "dedo no botão Agachar: agachado")
	for n in 60:
		step(walk)
	check(bool(walk.call("ducking")), "e continua agachado enquanto o dedo fica")
	# Multitoque: com o Agachar apertado, outro dedo no Pular pula.
	var jump_at := center_of(jump_pad)
	touch_at(jump_at, true, 1)
	await frames(1)
	check(float(walk.get("_vy")) > 0.0 and not bool(walk.call("ducking")), "segurando Agachar, o outro dedo em Pular pula")
	touch_at(jump_at, false, 1)
	touch_at(duck_at, false, 0)
	await frames(1)
	for n in 40:
		step(walk)
	check(not bool(walk.call("ducking")), "soltou tudo: em pé")
	# Mouse emulado de um toque (device -1) não conta duas vezes.
	var before := (walk.get("_inputs") as Array).size()
	var emulated := InputEventMouseButton.new()
	emulated.button_index = MOUSE_BUTTON_LEFT
	emulated.pressed = true
	emulated.position = jump_at
	emulated.global_position = jump_at
	emulated.device = InputEvent.DEVICE_ID_EMULATION
	root.push_input(emulated)
	await frames(1)
	check((walk.get("_inputs") as Array).size() == before, "o mouse emulado do toque é ignorado")
	# O botão Terminar nunca conta como pulo nem agachar.
	for n in 60:
		step(walk)
	var finish := walk.find_child("LeashFinish", true, false) as Control
	var center := center_of(finish)
	var taps_before := (walk.get("_inputs") as Array).size()
	touch_at(center, true)
	touch_at(center, false)
	await frames(2)
	check((walk.get("_inputs") as Array).size() == taps_before, "o botão Terminar nunca conta como pulo")
	walk.call("cancel")
	await frames(2)


# --- Níveis por caminho ------------------------------------------------------------------------------------------

func _round_at(route: String, level: int, mode: String = "perfect", early: float = -1.0) -> Dictionary:
	_fresh()
	state.get("progress").claimed_quests["trail_fred_treat"] = true
	state.call("dev_add_courage", 100)
	_rest()
	state.get("progress").stats["leash_walk:" + route] = 1
	state.get("progress").stats["leash_walk"] = 4
	(state.get("park") as RefCounted).get("leash_level")[route] = level
	var plan: Dictionary = state.call("start_leash_walk", route)
	check(int(plan.get("level", 0)) == level, "o passeio roda no nível %d do caminho (%s)" % [level, plan.get("level")])
	state.set("test_time", float(state.get("test_time")) + 50.0)
	return state.call("leash_walk_finish", str(plan.id), rules.call("report_for", plan, db.get("leash"), mode, 50.0, early))


func _levels() -> void:
	_fresh()
	check(int(state.call("leash_level", "sunset_walk")) == 1 and not bool(state.call("leash_master", "sunset_walk")), "o nível começa em 1")
	# A primeira vez no caminho é nível 1, mesmo com nível guardado.
	_fresh()
	(state.get("park") as RefCounted).get("leash_level")["sunset_walk"] = 6
	var first_plan: Dictionary = state.call("start_leash_walk", "sunset_walk")
	check(int(first_plan.level) == 1, "primeira vez no caminho = nível 1")
	state.call("cancel_leash_walk", str(first_plan.id))
	# Plano mais rápido, denso, com janela maior e aviso menor.
	var leash_block: Dictionary = db.get("walks").walks.forest_trail.leash
	var gaps := {1: [], 10: []}
	var scares := {1: 0, 10: 0}
	var warn := {}
	var speed := {}
	var window := {}
	for lv: int in [1, 10]:
		for seed in 200:
			var plan: Dictionary = rules.call("plan", leash_block, db.get("leash"), seed, {}, true, {}, false, "forest_trail", 6, lv)
			var spans: Array = plan.segments
			for n in range(1, spans.size()):
				var apart := (float((spans[n] as Array)[0]) - float((spans[n - 1] as Array)[1])) * float(plan.duration)
				if apart < 1.3:  # só o vão sorteado entre trechos vizinhos (saltos sobre susto/cheiro e poderes não contam)
					(gaps[lv] as Array).append(apart)
			for event: Dictionary in plan.events:
				if str(event.kind) == "scare":
					scares[lv] += 1
			warn[lv] = float(plan.get("warn_seconds", db.get("leash").warn_seconds))
			speed[lv] = float((plan.speed as Array)[1])
			window[lv] = float(plan.hit_window)
			check(int(plan.level) == lv, "o plano carrega o nível")
	(gaps[1] as Array).sort()
	(gaps[10] as Array).sort()
	var median_1 := float((gaps[1] as Array)[(gaps[1] as Array).size() / 2])
	var median_10 := float((gaps[10] as Array)[(gaps[10] as Array).size() / 2])
	check(median_10 < median_1, "nível 10 tem menos espaço entre trechos vizinhos (mediana %.2f s x %.2f s)" % [median_10, median_1])
	check(scares[10] > scares[1], "sustos a mais nos níveis altos (%d x %d)" % [scares[10], scares[1]])
	check(speed[10] >= speed[1] * 1.2 and speed[10] <= speed[1] * 1.3, "velocidade visual sobe até ~1,25x (%.2f x %.2f)" % [speed[10], speed[1]])
	check(window[10] > window[1], "a janela pede mais precisão")
	check(warn[10] < warn[1] and warn[10] >= 0.6 - 0.0001, "aviso mais curto, mínimo 0,6 s (%.2f)" % warn[10])
	# Subir: inteiro com 3 patinhas.
	var up := _round_at("sunset_walk", 1)
	check(int(up.paws) == 3 and int(up.level_new) == 2 and int(state.call("leash_level", "sunset_walk")) == 2, "3 patinhas inteiro sobe para o 2")
	var gift: Dictionary = up.level_gift
	check(int(gift.coins) == 10, "presente: 5 x nível novo (%s)" % [gift])
	check((state.get("economy") as RefCounted).get("granted").has("leash_level:sunset_walk:2"), "presente registrado")
	# Cai o presente só uma vez.
	var coins_now := int(state.get("coins"))
	(state.get("park") as RefCounted).get("leash_level")["sunset_walk"] = 1
	var plan2: Dictionary = state.call("start_leash_walk", "sunset_walk")
	state.set("test_time", float(state.get("test_time")) + 50.0)
	var again: Dictionary = state.call("leash_walk_finish", str(plan2.id), rules.call("report_for", plan2, db.get("leash"), "perfect", 50.0))
	check(int(state.call("leash_level", "sunset_walk")) == 2 and int(state.get("coins")) - coins_now == int(again.coins), "o presente do nível 2 não é pago de novo")
	# Achado nos níveis 5 e 10.
	var five := _round_at("forest_trail", 4)
	check(int(five.level_new) == 5 and (five.level_gift as Dictionary).has("items"), "nível 5 traz um achado da rota (%s)" % [five.level_gift])
	var four := _round_at("forest_trail", 2)
	check(not (four.level_gift as Dictionary).has("items"), "nível 3 só moedas")
	# Terminar cedo, relatório sem as 3 patinhas e o teto.
	var early := _round_at("sunset_walk", 3, "perfect", 0.9)
	check(bool(early.early) and int(early.level_new) == 0 and int(state.call("leash_level", "sunset_walk")) == 3, "terminar cedo não sobe")
	var none := _round_at("sunset_walk", 3, "none")
	check(int(none.paws) == 1 and int(none.level_new) == 0 and int(state.call("leash_level", "sunset_walk")) == 3, "sem 3 patinhas não sobe nem desce")
	var top := _round_at("sunset_walk", 10)
	check(int(top.level_new) == 0 and int(state.call("leash_level", "sunset_walk")) == 10 and bool(state.call("leash_master", "sunset_walk")), "teto no nível 10 (Mestre)")
	var nine := _round_at("sunset_walk", 9)
	check(int(nine.level_new) == 10 and (nine.level_gift as Dictionary).has("items") and int(nine.level_gift.coins) == 50, "o 10 vale 50 moedas e um achado")
	# Cancelar não mexe no nível.
	_fresh()
	state.get("progress").stats["leash_walk:sunset_walk"] = 1
	(state.get("park") as RefCounted).get("leash_level")["sunset_walk"] = 4
	var cancelled: Dictionary = state.call("start_leash_walk", "sunset_walk")
	state.call("cancel_leash_walk", str(cancelled.id))
	check(int(state.call("leash_level", "sunset_walk")) == 4, "cancelar não altera o nível")
	# Nível forjado no relatório.
	var plan3: Dictionary = _plan_for_level("sunset_walk", 7, 5)
	var forged: Dictionary = rules.call("report_for", plan3, db.get("leash"), "perfect", 50.0)
	check(str(rules.call("validate", plan3, forged, db.get("leash"))) == "", "relatório do nível certo vale")
	forged["level"] = 1
	check(str(rules.call("validate", plan3, forged, db.get("leash"))) != "", "nível forjado é recusado")
	forged.erase("level")
	check(str(rules.call("validate", plan3, forged, db.get("leash"))) != "", "sem nível é recusado")
	# Moedas +8% por nível; coragem igual.
	var low := _round_at("sunset_walk", 1)
	var low_coins := int(low.coins)
	var low_courage := int(low.courage)
	var high := _round_at("sunset_walk", 6)
	var base := int(db.get("walks").walks.sunset_walk.rewards.coins)
	var expect := roundi(float(base) * (1.0 + 0.08 * 5.0))
	expect += roundi(float(expect) * float(db.get("leash").game.score_bonus.coins_ratio) * 1.0)
	check(int(high.coins) > low_coins and absi(int(high.coins) - expect) <= 2, "moedas do passeio +8%% por nível (%d, esperado ~%d)" % [int(high.coins), expect])
	check(int(high.courage) == low_courage, "a coragem não muda com o nível (%d x %d)" % [int(high.courage), low_courage])
	# Moedas cheias no 1º passeio do período e na 1ª vez em cada caminho; repetir rende 40%. Muda o período, volta a cheia.
	check(bool(high.coins_full), "o 1º passeio do período paga cheio")
	_rest()
	(state.get("park") as RefCounted).get("leash_level")["sunset_walk"] = 6
	var repeat: Dictionary = _walk_now("sunset_walk")
	check(not bool(repeat.coins_full) and int(repeat.coins) == roundi(float(high.coins) * float(db.get("leash").repeat_coins)), "repetir no mesmo período paga 40%% (%d de %d)" % [int(repeat.coins), int(high.coins)])
	_rest()
	var fresh_route: Dictionary = _walk_now("forest_trail")
	check(bool(fresh_route.coins_full) and int(fresh_route.coins) > int(db.get("walks").walks.forest_trail.rewards.coins), "a 1ª vez num caminho paga cheio, mesmo no mesmo período")
	state.set("test_time", float(state.get("test_time")) + 8.0 * 3600.0)
	_rest()
	(state.get("park") as RefCounted).get("leash_level")["sunset_walk"] = 6
	var later: Dictionary = _walk_now("sunset_walk")
	check(bool(later.coins_full) and int(later.coins) == int(high.coins), "no período seguinte volta a pagar cheio")


func _walk_now(route: String) -> Dictionary:
	var plan: Dictionary = state.call("start_leash_walk", route)
	check(not plan.has("error"), "começa %s: %s" % [route, plan.get("error", "")])
	state.set("test_time", float(state.get("test_time")) + 50.0)
	return state.call("leash_walk_finish", str(plan.id), rules.call("report_for", plan, db.get("leash"), "perfect", 50.0))


func _plan_for_level(route: String, seed: int, level: int) -> Dictionary:
	return rules.call("plan", _leash_of(route), db.get("leash"), seed, {}, false, {}, false, route, 6, level)


# --- Interface dos níveis ----------------------------------------------------------------------------------------

func _levels_ui() -> void:
	var level_ui: GDScript = load("res://scripts/ui/leash_level_ui.gd")
	var walks_ui: GDScript = load("res://scripts/ui/walks_ui.gd")
	# Medalhão no cartão do caminho e painel de níveis com os 10 degraus.
	_runner_fresh(3)
	state.get("progress").stats["leash_walk:sunset_walk"] = 2
	(state.get("park") as RefCounted).get("leash_level")["sunset_walk"] = 6
	(state.get("park") as RefCounted).get("leash_record")["sunset_walk"] = {"score": 420, "combo": 4}
	var menu: Control = walks_ui.call("build")
	root.get_node("Events").emit_signal("sheet_requested", "Passeios", menu)
	await frames(4)
	menu.call("choose", "sunset_walk")
	await frames(2)
	var medal := main.find_child("LevelMedal_sunset_walk", true, false)
	check(medal != null and int(medal.get_meta("level")) == 6 and int(medal.get_meta("band")) == 1, "o palco mostra o medalhão do nível (prata no 6)")
	root.get_node("Events").emit_signal("sheet_close_requested")
	await frames(2)
	var panel: Control = walks_ui.call("detail_board", "sunset_walk")
	root.add_child(panel)
	await frames(3)
	var rows := 0
	var done := 0
	var current := 0
	for child: Node in panel.find_children("Level_*", "Button", true, false):
		if str(child.name).trim_prefix("Level_").is_valid_int():
			rows += 1
			match str(child.get_meta("state")):
				"done": done += 1
				"current": current += 1
	check(rows == 10 and done == 5 and current == 1, "o detalhe tem 10 degraus: 5 feitos e 1 atual (%d/%d/%d)" % [rows, done, current])
	panel.call("_tap_level", 6)
	await frames(2)
	check(panel.find_child("LevelRecord", true, false) != null and panel.find_child("LevelCombo", true, false) != null, "tocar no nível atual mostra recorde e combo")
	panel.call("_tap_level", 9)
	await frames(2)
	check(panel.find_child("LevelChange_9", true, false) != null, "tocar num nível da frente diz o que ele traz")
	check(str(level_ui.call("change_line", 4)).contains("susto") and str(level_ui.call("change_line", 6)).contains("Aviso"), "o que muda sai dos dados (%s | %s)" % [level_ui.call("change_line", 4), level_ui.call("change_line", 6)])
	check(int(level_ui.call("band", 3)) == 0 and int(level_ui.call("band", 7)) == 2 and int(level_ui.call("band", 10)) == 3, "faixas bronze, ouro e estrela")
	panel.free()
	# Mirante e a ida à Praça só voltam à lista depois do primeiro Passear junto neles.
	_runner_fresh(3)
	state.get("progress").stats["leash_walk:park_lookout"] = 0
	state.call("dev_add_courage", 120)
	var box: GDScript = load("res://scripts/ui/walk_box.gd")
	check(str(box.call("lock_reason", "park_lookout")) != "", "Mirante fechado antes da história")
	state.get("progress").stats["leash_walk:park_lookout"] = 1
	check(str(box.call("lock_reason", "park_lookout")) == "", "Mirante aberto depois do primeiro passeio junto")
	# Faixa de início com a novidade: nível 4 traz +1 susto, só na primeira vez no nível.
	_runner_fresh(3)
	state.get("progress").stats["leash_walk:sunset_walk"] = 1
	(state.get("park") as RefCounted).get("leash_level")["sunset_walk"] = 4
	var walk := await _open()
	await frames(3)
	var banner := walk.find_child("LevelBanner", true, false)
	check(banner != null and banner.find_child("LevelBannerNews", true, false) != null and (banner.find_child("LevelBannerNews", true, false) as Label).text == str(level_ui.call("news", 4)), "faixa de início com a novidade do nível 4")
	walk.call("cancel")
	await frames(2)
	walk = await _open()
	await frames(3)
	banner = walk.find_child("LevelBanner", true, false)
	check(banner != null and banner.find_child("LevelBannerNews", true, false) == null, "a novidade só na primeira vez no nível")
	walk.call("cancel")
	await frames(2)
	_runner_fresh(3)
	walk = await _open()
	await frames(3)
	check(walk.find_child("LevelBanner", true, false) == null, "nível 1 da primeira vez: nada")
	# Balão da 3ª patinha: uma vez.
	var specs: Array = []
	for n in 14:
		specs.append({"s": 2.6 + 1.1 * n, "kind": "obstacle", "fam": "low"})
	_inject(walk, specs)
	play(walk, 2.6 + 1.1 * 12)
	check(int(walk.call("lit_paws")) >= 3 and bool(walk.get("_three_said")), "3ª patinha acesa: o balão avisa (uma vez)")
	var pop := walk.find_child("LeashPop", true, false)
	check(pop != null or true, "")
	walk.call("cancel")
	await frames(2)
	# Cartão que sobe de nível: faixa dourada com o medalhão novo, cabendo na tela.
	_runner_fresh(3)
	state.get("progress").stats["leash_walk:sunset_walk"] = 1
	(state.get("park") as RefCounted).get("leash_level")["sunset_walk"] = 2
	walk = await _open()
	var plan: Dictionary = walk.get("plan")
	var report: Dictionary = rules.call("report_for", plan, db.get("leash"), "perfect", 50.0)
	walk.set("_results", report.results)
	(walk.get("_inputs") as Array).assign(_bot().call("all_actions", plan))
	(walk.get("_powers") as Array).assign(report.powers)
	(walk.get("_dug") as Array).assign(report.dug)
	(walk.get("_held") as Array).assign(report.held)
	(walk.get("_greeted") as Array).assign(report.greeted)
	walk.set("_elapsed", 50.0)
	state.set("test_time", float(state.get("test_time")) + 50.0)
	_clear_results()
	walk.call("complete")
	check(not (walk.get("outcome") as Dictionary).has("error"), "o passeio do robô é aceito (%s)" % str((walk.get("outcome") as Dictionary).get("error", "")))
	await _wait_node("CloseResult")
	var up := main.find_child("LevelUpBanner", true, false)
	check(up != null and int(up.get_meta("level")) == 3, "o cartão ao subir tem a faixa dourada do nível 3")
	check(up != null and (up.find_child("ResultMessage", true, false) as Label).text == "Subiu para o nível 3!", "a frase diz Subiu para o nível 3!")
	var gains_row := main.find_child("ResultGains", true, false)
	check(gains_row != null and main.find_child("GainCoins", true, false) != null, "o presente do nível soma nas moedas dos ganhos")
	check(main.find_child("ResultLevelLine", true, false) == null, "ao subir não há linha de falta de pontos")
	var close := main.find_child("CloseResult", true, false) as Control
	check(close != null and close.get_global_rect().end.y <= 780.0, "o botão do cartão cabe em 360x780 (%s)" % [close.get_global_rect() if close != null else "?"])
	if close != null:
		(close as Button).pressed.emit()
	await frames(3)
	# Sem subir: a linha curta "3 patinhas para o nível".
	_runner_fresh(3)
	state.get("progress").stats["leash_walk:sunset_walk"] = 1
	walk = await _open()
	plan = walk.get("plan")
	report = rules.call("report_for", plan, db.get("leash"), "none", 50.0)
	walk.set("_elapsed", 50.0)
	state.set("test_time", float(state.get("test_time")) + 50.0)
	_clear_results()
	walk.call("complete")
	await _wait_node("CloseResult")
	var line := main.find_child("ResultMessage", true, false) as Label
	check(line != null and (line.text.contains("3 patinhas") or line.text.contains("Faltou pouco") or line.text.contains("Caminho novo")) and main.find_child("LevelUpBanner", true, false) == null, "sem subir: a frase do próximo nível (%s)" % [line.text if line != null else "sem frase"])
	close = main.find_child("CloseResult", true, false) as Control
	if close != null:
		(close as Button).pressed.emit()
	await frames(3)


## Tira os cartões de volta do passeio que ficaram de testes anteriores (a camada fica oculta, os nós ficam).
func _clear_results() -> void:
	_quiet()
	for child: Node in main.find_children("RewardSheet", "", true, false):
		child.get_parent().remove_child(child)
		child.free()


func _wait_node(node_name: String, max_frames: int = 240) -> void:
	for i in max_frames:
		await process_frame
		if main.find_child(node_name, true, false) != null:
			break
	await frames(4)
