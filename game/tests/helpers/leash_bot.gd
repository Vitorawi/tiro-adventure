extends RefCounted
## Jogador-robô do Passear junto v3 (só para testes e capturas). Lê o plano e devolve a linha do tempo de ações do jogador
## perfeito, já com os encaixes que um bom jogador faz: pulo simples = um toque com o pico no obstáculo; duplo = dois toques
## (`LeashRules.ideal`); agachar = aperta um pouco antes e solta depois; agachar logo depois de um pulo desce rápido (aperta só
## depois da janela do obstáculo); pulo logo depois de agachar espera o agachado acabar; achado = agachar ao passar.


static func _rules() -> Dictionary:
	return ((Engine.get_main_loop() as SceneTree).root.get_node("Database").get("leash") as Dictionary)


## Classe de ação de um evento: "jump", "double", "duck" ou "" (nada a fazer).
static func need_of(event: Dictionary, powers: bool = true) -> String:
	var kind := str(event.kind)
	if kind == "power" and not powers:
		return ""
	match kind:
		"obstacle", "treat", "power":
			var need := str(event.get("need", "jump"))
			return need if need in ["jump", "double", "duck"] else "jump"
		"bone":
			return "double"
		"scent":
			return "duck"
	return ""


## [{t, act: "tap"|"duck"|"up"}] de TODO o plano (relógio do plano). `skip` = índices de eventos que o robô ignora.
## Sustos e eventos de história não geram ações de movimento (o toque que segura é `hold_actions`).
static func all_actions(plan: Dictionary, skip: Array = [], rules: Dictionary = {}, powers: bool = false) -> Array:
	if rules.is_empty():
		rules = _rules()
	var game: Dictionary = rules.game
	var duration := float(plan.get("duration", 40))
	var hw := float(plan.get("hit_window", game.physics.hit_window))
	var ideal := LeashRules.ideal(game)
	var taps: Array = []
	var spans: Array = []
	var last_jump_end := -9.0
	var last_duck_end := -9.0
	for event: Dictionary in plan.get("events", []):
		if int(event.get("i", -1)) in skip:
			continue
		var need := need_of(event, powers)
		if need == "":
			continue
		var t := float(event.t) * duration
		var ehw := LeashRules.event_hw(event, hw, game)
		match need:
			"jump":
				_add_tap(taps, maxf(t - float(ideal.jump), last_duck_end + 0.01))
				last_jump_end = maxf(last_jump_end, t + ehw)
			"double":
				var first := maxf(t - float(ideal.double_first), last_duck_end + 0.01)
				_add_tap(taps, first)
				_add_tap(taps, first + float(ideal.double_first) - float(ideal.double_second))
				last_jump_end = maxf(last_jump_end, t + ehw)
			"duck":
				var begin := 0.0
				var end := 0.0
				if str(event.kind) == "scent":
					begin = maxf(t - 0.15, last_jump_end + 0.02)
					end = begin + 0.35
				else:
					begin = maxf(t - ehw - float(ideal.duck_before), last_jump_end + 0.02)
					end = t + ehw + float(ideal.duck_after)
				spans.append([begin, end])
				last_duck_end = maxf(last_duck_end, end)
	spans.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var merged: Array = []
	for span: Array in spans:
		if not merged.is_empty() and float(span[0]) <= float((merged[-1] as Array)[1]) + 0.4:
			(merged[-1] as Array)[1] = maxf(float((merged[-1] as Array)[1]), float(span[1]))
		else:
			merged.append(span.duplicate())
	var result: Array = taps.duplicate()
	for span: Array in merged:
		result.append({"t": span[0], "act": "duck"})
		result.append({"t": span[1], "act": "up"})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	return result


static func _add_tap(taps: Array, t: float) -> void:
	for other: Dictionary in taps:
		if absf(float(other.t) - t) < 0.02:
			return
	taps.append({"t": t, "act": "tap"})


## Segurar a guia nos sustos: aperta `lead` s antes e solta depois do tempo de segurar. [{t, act: "hold"|"release_hold"}]
static func hold_actions(plan: Dictionary, rules: Dictionary = {}) -> Array:
	if rules.is_empty():
		rules = _rules()
	var duration := float(plan.get("duration", 40))
	var result: Array = []
	for event: Dictionary in plan.get("events", []):
		if str(event.kind) in ["scare", "story"]:
			var t := float(event.t) * duration
			result.append({"t": t - 0.3, "act": "hold"})
			result.append({"t": t + float(rules.get("hold_seconds", 0.7)) + 0.08, "act": "release_hold"})
	return result


# --- Bot probabilístico (só para medir os níveis): a mesma física, com erro de tempo e esquecimentos ----------------------

## Um passeio jogado pelo bot: cada ação do jogador perfeito ganha um erro gaussiano (`sigma0` s) e some com probabilidade
## `lapse` (esquecimento). As notas saem de `LeashRules.grade_inputs`, a mesma conta da tela.
## Devolve {paws, score, fraction, report}.
static func play(plan: Dictionary, rules: Dictionary, sigma0: float, lapse: float, rng: RandomNumberGenerator) -> Dictionary:
	var game: Dictionary = rules.game
	var duration := float(plan.duration)
	var hw := float(plan.get("hit_window", game.physics.hit_window))
	var inputs: Array = []
	var dropping_duck := false
	var last_tap_t := -9.0
	var last_tap_dropped := false
	for act: Dictionary in all_actions(plan, [], rules):
		var kind := str(act.act)
		if kind == "up":
			if dropping_duck:
				dropping_duck = false
				continue
		elif kind == "tap" and float(act.t) - last_tap_t < 0.45:
			# O segundo toque do pulo duplo é a mesma decisão do primeiro: esquece os dois ou nenhum.
			last_tap_t = float(act.t)
			if last_tap_dropped:
				continue
		elif rng.randf() < lapse:
			dropping_duck = kind == "duck"
			if kind == "tap":
				last_tap_t = float(act.t)
				last_tap_dropped = true
			continue
		else:
			if kind == "tap":
				last_tap_t = float(act.t)
				last_tap_dropped = false
		inputs.append({"t": float(act.t) + rng.randfn(0.0, sigma0), "act": kind})
	inputs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	var results := {}
	var dug: Array = []
	var held: Array = []
	var powers: Array = []
	var shield := false
	for event: Dictionary in plan.events:
		var i := int(event.i)
		match str(event.kind):
			"obstacle", "treat", "bone", "power":
				var grade := LeashRules.grade_inputs(event, duration, inputs, hw, rules)
				if str(event.kind) == "power":
					if grade != "":
						powers.append(i)
						if str(event.id) == "bandana":
							shield = true
				elif grade != "":
					if grade == "miss" and shield and str(event.kind) == "obstacle":
						results[str(i)] = "shield"
						shield = false
					else:
						results[str(i)] = grade
			"scent":
				if LeashRules.grade_inputs(event, duration, inputs, hw, rules) != "miss":
					dug.append(i)
			"scare", "story":
				held.append(i)
	var greeted: Array = []
	for id: String in LeashRules.plan_friends(plan):
		greeted.append(id)
	var report := {"elapsed": duration + 2.0, "results": results, "dug": dug, "held": held, "powers": powers, "greeted": greeted, "level": int(plan.get("level", 1))}
	var total := LeashRules.tally(plan, report, rules)
	report["score"] = total.score
	report["max_combo"] = total.max_combo
	return {"paws": LeashRules.paws(plan, report, rules), "score": int(total.score), "fraction": float(total.score) / maxf(1.0, float(total.max_score)), "report": report}


## Aperta de verdade (nos botões da `LeashWalk` aberta) o que o jogador perfeito faria até o relógio `clock` do passeio.
## `done` guarda o que já foi apertado (passe o mesmo dicionário a cada passo). `holds` = também segura os sustos.
static func apply_due(walk: Control, clock: float, done: Dictionary, skip: Array = [], holds: bool = false, powers: bool = true) -> void:
	var plan := {"events": walk.get("_events"), "duration": float(walk.get("_duration")), "hit_window": float(walk.call("_hit_window"))}
	var acts := all_actions(plan, skip, {}, powers)
	if holds:
		acts.append_array(hold_actions(plan))
		acts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	for act: Dictionary in acts:
		if float(act.t) > clock + 0.0005:
			break
		var key := "%s:%d" % [str(act.act), roundi(float(act.t) * 1000.0)]
		if done.has(key):
			continue
		done[key] = true
		match str(act.act):
			"duck", "hold":
				walk.call("duck_press")
			"up", "release_hold":
				walk.call("duck_release")
			_:
				walk.call("jump_press")
