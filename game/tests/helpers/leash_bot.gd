extends RefCounted
## Jogador-robô do Passear junto (só para testes e capturas): para cada evento diz QUANDO tocar ou deslizar, no relógio do plano.
##   pulo simples: toque em Pular em t-0,5 · pulo duplo: t-0,95 e de novo em t-0,5 · agachar: aperta em t-0,45 e solta em t+0,4.


## [{t, act: "tap"|"duck"|"up"}] para o evento (vazio se não pede nada).
static func actions(event: Dictionary, duration: float) -> Array:
	var t := float(event.t) * duration
	var kind := str(event.kind)
	if kind not in ["obstacle", "treat", "bone", "power"]:
		return []
	var need := str(event.get("need", "jump"))
	if kind == "bone":
		need = "double"
	match need:
		"double":
			return [{"t": t - 0.95, "act": "tap"}, {"t": t - 0.50, "act": "tap"}]
		"duck":
			return [{"t": t - 0.45, "act": "duck"}, {"t": t + 0.40, "act": "up"}]
	return [{"t": t - 0.50, "act": "tap"}]


# --- Bot probabilístico (só para medir os níveis): física idêntica à do jogo, com erro de tempo e esquecimentos ---------------

## Roda uma janela de evento com toques sorteados e devolve o resumo para `LeashRules.grade_window` (a física é a de `LeashRules`).
static func _window(event: Dictionary, duration: float, game: Dictionary, hw: float, sigma: float, lapse: float, rng: RandomNumberGenerator) -> Dictionary:
	var t := float(event.t) * duration
	var acts: Array = []
	if rng.randf() >= lapse:
		for act: Dictionary in actions(event, duration):
			acts.append({"t": float(act.t) - t + rng.randfn(0.0, sigma), "act": act.act})
	return LeashRules.simulate_window(acts, hw, game)


## Um passeio jogado pelo bot: devolve {paws, score, fraction}.
static func play(plan: Dictionary, rules: Dictionary, sigma0: float, lapse: float, rng: RandomNumberGenerator) -> Dictionary:
	var game: Dictionary = rules.game
	var duration := float(plan.duration)
	var speed: Array = plan.speed
	var sigma := sigma0 * pow(float(speed[0]) / 1.0, 1.2)
	var hw := float(plan.get("hit_window", game.physics.hit_window))
	sigma *= hw / 0.2
	var results := {}
	var dug: Array = []
	var held: Array = []
	var powers: Array = []
	var shield := false
	for event: Dictionary in plan.events:
		var i := int(event.i)
		match str(event.kind):
			"obstacle", "treat", "bone", "power":
				var sample := _window(event, duration, game, hw, sigma, lapse, rng)
				var grade := LeashRules.grade_window(event, sample, game.physics)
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


## Todas as ações de um plano numa linha do tempo só (o que um bom jogador de verdade faria): toques repetidos no mesmo
## instante viram um só e os agachares que se encostam viram um agachar contínuo.
static func all_actions(plan: Dictionary, skip: Array = []) -> Array:
	var duration := float(plan.get("duration", 40))
	var taps: Array = []
	var ducks: Array = []
	for event: Dictionary in plan.get("events", []):
		if int(event.get("i", -1)) in skip:
			continue
		var acts := actions(event, duration)
		var begin := -1.0
		for act: Dictionary in acts:
			match str(act.act):
				"tap":
					var dup := false
					for other: Dictionary in taps:
						if absf(float(other.t) - float(act.t)) < 0.02:
							dup = true
					if not dup:
						taps.append(act)
				"duck":
					begin = float(act.t)
				"up":
					ducks.append([begin, float(act.t)])
	ducks.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var merged: Array = []
	for span: Array in ducks:
		if not merged.is_empty() and float(span[0]) <= float((merged[-1] as Array)[1]) + 0.05:
			(merged[-1] as Array)[1] = maxf(float((merged[-1] as Array)[1]), float(span[1]))
		else:
			merged.append(span.duplicate())
	var result: Array = taps.duplicate()
	for span: Array in merged:
		result.append({"t": span[0], "act": "duck"})
		result.append({"t": span[1], "act": "up"})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t) < float(b.t))
	return result


## Aperta de verdade (nos botões da `LeashWalk` aberta) as ações do bom jogador que já venceram no relógio `clock` do passeio.
## `done` guarda o que já foi apertado (passe o mesmo dicionário a cada passo).
static func apply_due(walk: Control, clock: float, done: Dictionary, skip: Array = []) -> void:
	var plan := {"events": walk.get("_events"), "duration": float(walk.get("_duration"))}
	for act: Dictionary in all_actions(plan, skip):
		if float(act.t) > clock + 0.0005:
			break
		var key := "%s:%d" % [str(act.act), roundi(float(act.t) * 1000.0)]
		if done.has(key):
			continue
		done[key] = true
		match str(act.act):
			"duck":
				walk.call("duck_press")
			"up":
				walk.call("duck_release")
			_:
				walk.call("jump_press")
