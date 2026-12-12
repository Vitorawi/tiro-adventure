extends RefCounted
## Jogador-robô do Passear junto (só para testes e capturas): para cada evento diz QUANDO tocar ou deslizar, no relógio do plano.
##   pulo simples: toque em t-0,25 · pulo duplo: toque em t-0,55 e de novo em t-0,27 · abaixar: deslize em t-0,30.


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
			return [{"t": t - 0.55, "act": "tap"}, {"t": t - 0.27, "act": "tap"}]
		"duck":
			return [{"t": t - 0.30, "act": "swipe"}]
	return [{"t": t - 0.25, "act": "tap"}]


# --- Bot probabilístico (só para medir os níveis): física idêntica à do jogo, com erro de tempo e esquecimentos ---------------

## Roda uma janela de evento com toques sorteados e devolve o resumo para `LeashRules.grade_window`.
static func _window(event: Dictionary, duration: float, game: Dictionary, hw: float, sigma: float, lapse: float, rng: RandomNumberGenerator) -> Dictionary:
	var phys: Dictionary = game.physics
	var t := float(event.t) * duration
	var acts: Array = actions(event, duration)
	var jitter: Array = []
	for act: Dictionary in acts:
		jitter.append({"t": float(act.t) - t + rng.randfn(0.0, sigma), "act": act.act})
	var forget := rng.randf() < lapse
	var g := 8.0 / pow(float(game.jump_seconds), 2.0)
	var v0 := g * float(game.jump_seconds) * 0.5
	var h := 0.0
	var vy := 0.0
	var air := 0
	var duck := 0.0
	var since := 0.0
	var out := {"hmin": 99.0, "hmax": -1.0, "duck_all": true, "duck_any": false, "d_since": -1.0, "d_left": 0.0}
	var rel := -1.2
	var step := 1.0 / 60.0
	var taken: Array = []
	while rel <= hw:
		if not forget:
			for n in jitter.size():
				if not n in taken and rel >= float(jitter[n].t):
					taken.append(n)
					if str(jitter[n].act) == "swipe":
						if h > 0.0 or vy > 0.0:
							vy = -float(phys.fall_speed)
						elif duck <= 0.0:
							duck = float(phys.duck_seconds)
							since = 0.0
					elif h <= 0.0 and vy <= 0.0:
						vy = v0
						h = 0.0001
						air = 0
					elif air < 1:
						air += 1
						vy = v0 * float(phys.double_boost)
		if duck > 0.0:
			duck = maxf(0.0, duck - step)
			since += step
		if h > 0.0 or vy != 0.0:
			vy -= g * step
			h += vy * step
			if h <= 0.0 and vy <= 0.0:
				h = 0.0
				vy = 0.0
				air = 0
		if rel >= -hw:
			out.hmin = minf(float(out.hmin), h)
			out.hmax = maxf(float(out.hmax), h)
			out.duck_all = bool(out.duck_all) and duck > 0.0
			out.duck_any = bool(out.duck_any) or duck > 0.0
			if float(out.d_since) < 0.0 and rel <= -hw + step * 1.5:
				out.d_since = since if duck > 0.0 else -1.0
			out.d_left = duck
		rel += step
	return out


## Um passeio jogado pelo bot: devolve {paws, score, fraction}.
static func play(plan: Dictionary, rules: Dictionary, sigma0: float, lapse: float, rng: RandomNumberGenerator) -> Dictionary:
	var game: Dictionary = rules.game
	var duration := float(plan.duration)
	var speed: Array = plan.speed
	var sigma := sigma0 * pow(float(speed[0]) / 1.0, 1.2)
	var hw := float(plan.get("hit_window", game.physics.hit_window))
	sigma *= hw / 0.12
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
