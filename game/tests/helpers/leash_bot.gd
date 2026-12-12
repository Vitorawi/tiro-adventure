extends RefCounted
## Jogador-robô do Passear junto (só para testes e capturas): para cada evento diz QUANDO tocar ou deslizar, no relógio do plano.
##   pulo simples: toque em t-0,36 · pulo duplo: toque em t-0,70 e de novo em t-0,34 · abaixar: deslize em t-0,32.


## [{t, act: "tap"|"swipe"}] para o evento (vazio se não pede nada).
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
			return [{"t": t - 0.70, "act": "tap"}, {"t": t - 0.34, "act": "tap"}]
		"duck":
			return [{"t": t - 0.32, "act": "swipe"}]
	return [{"t": t - 0.36, "act": "tap"}]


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
