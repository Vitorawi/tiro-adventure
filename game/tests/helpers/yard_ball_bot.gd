extends RefCounted
## Jogador-robô da Bolinha (só testes e medidas). Decide olhando o mesmo que a tela mostra (objetos e a mira `aim`),
## mira com erro (`sigma` em u de dedo), demora para agir (`think`) e solta um pouco depois do planejado (`jitter`).
## `think` conta a partir da bolinha anterior cair (a pessoa olha o resultado; na festa não espera).
## `bank` = quanto prefere arriscar o quique; `preview` = confia na previsão exata do quique também nos níveis altos.

const PROFILES := {
	"perfect": {"tap": true, "aware": 1, "cheer": 1, "sigma": 0.0, "think": 0.3, "jitter": 0.0, "bank": 1.0, "react": 0.2, "hopeful": 0.0},
	"good": {"tap": true, "aware": 0.6, "cheer": 0.6, "sigma": 4.0, "think": 0.9, "jitter": 0.07, "bank": 0.4, "react": 0.45, "hopeful": 0.05},
	# Joga bem, mas nunca tenta o trampolim.
	"direct": {"tap": true, "aware": 0.6, "cheer": 0.6, "sigma": 7.5, "think": 1.0, "jitter": 0.13, "bank": 0.0, "react": 0.8, "hopeful": 0.1, "straight": true},
	# Joga como o bom, mas ignora os perigos: não desvia nem toca neles.
	"careless": {"tap": false, "aware": 0.0, "cheer": 0.6, "sigma": 4.0, "think": 0.9, "jitter": 0.07, "bank": 0.4, "react": 0.45, "hopeful": 0.05},
	"medium": {"tap": true, "aware": 0.15, "cheer": 0.3, "sigma": 7.5, "think": 1.0, "jitter": 0.13, "bank": 0.6, "react": 0.8, "hopeful": 0.15},
	# Atira a cada chance, para qualquer lado, sem olhar nem tocar em nada.
	"spam": {"tap": false, "aware": 0, "cheer": 0, "sigma": 0.0, "think": 0.0, "jitter": 0.0, "bank": 0.0, "react": 1.0e9, "hopeful": 1.0},
	"bad": {"tap": true, "aware": 0.3, "cheer": 0.1, "sigma": 15.0, "think": 1.3, "jitter": 0.22, "bank": 0.3, "react": 1.3, "hopeful": 0.4},
}

static var _grid: Array = []


static func _motor() -> GDScript:
	return load("res://scripts/state/yard_ball.gd")


static func _candidates() -> Array:
	if _grid.is_empty():
		for length: float in [24.0, 36.0, 52.0, 66.0, 101.0, 112.0, 124.0]:
			var y := length
			for i in 27:
				var angle := deg_to_rad(-52.0 + 4.0 * i)
				_grid.append(Vector2(sin(angle), cos(angle)) * y)
	return _grid


## Melhor puxão agora: {drag, value}. Vale pontos do alvo previsto × quique × folga (vizinhos também acertam).
static func choose(run: Object, profile: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var d: Dictionary = run.d
	var options := {}  # alvo+quiques -> [drags]
	var values := {}
	var aware := rng.randf() < float(profile.get("aware", 1.0))
	var blind := float(profile.get("aware", 1.0)) <= 0.0
	for drag: Vector2 in _candidates():
		var path: Dictionary = run.aim(drag, false, blind)
		if bool(path.ok) and aware and not (path.danger as Dictionary).is_empty():
			continue
		if not bool(path.ok) or int(path.target) < 0 or (bool(profile.get("straight", false)) and int(path.bounces) > 0):
			continue
		var key := int(path.target) * 10 + int(path.bounces)
		if not options.has(key):
			options[key] = []
			var kind := ""
			for o: Dictionary in run.objects:
				if int(o.id) == int(path.target):
					kind = str(o.kind)
					break
			var value: float = float(d.targets[kind].points) if d.targets.has(kind) else 20.0
			if not run.wish.is_empty() and not bool(run.wish.done) and str(run.wish.kind) == kind:
				value += 25.0
			var bank := 1.0 + float(path.bounces) * float(profile.bank)
			values[key] = value * bank
		(options[key] as Array).append(drag)
	var best := {}
	var best_value := 0.0
	for key: int in options:
		var list: Array = options[key]
		# Quanto mais puxões diferentes acertam, mais fácil: quem erra muito prefere o alvo largo.
		var ease := clampf(float(list.size()) / (1.0 + float(profile.sigma) * 3.0), 0.1, 1.0)
		var value: float = float(values[key]) * ease * rng.randf_range(0.8, 1.2)
		if value > best_value:
			best_value = value
			var centre := Vector2.ZERO
			for drag: Vector2 in list:
				centre += drag
			centre /= float(list.size())
			var near: Vector2 = list[0]
			for drag: Vector2 in list:
				if drag.distance_squared_to(centre) < near.distance_squared_to(centre):
					near = drag
			best = {"drag": near, "value": value}
	return best


## Joga a partida inteira do plano e devolve a `Run` no fim. `log` (opcional) recebe medidas a cada passo.
static func run_match(plan: Dictionary, skill: String = "good", seed: int = 1) -> Object:
	var profile: Dictionary = PROFILES[skill]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + int(plan.seed)
	var run: Object = _motor().call("new_run", plan)
	var wait := 0.6
	var pending := {}
	var release := 0.0
	var seen := 0.0
	var called := false
	while not run.done and run.steps < 6000:
		# Toca no Tiro distraído e no gatinho depois de reagir.
		var cat: Dictionary = run._one("cat")
		var hen: Dictionary = run._one("hen")
		var careful := bool(profile.get("tap", true))
		var target := {}
		if str(run.dog.distract) != "":
			target = run.dog
		elif careful and not cat.is_empty() and str(cat.state) in ["warn", "run", "carry"]:
			target = cat
		elif careful and not hen.is_empty() and str(hen.state) in ["walk", "sit", "carry"] and run.time >= run._hen_tap_at:
			target = hen
		if target.is_empty():
			seen = 0.0
		else:
			seen += 1.0 / 60.0
			if seen >= float(profile.react) * (2.0 if str(target.get("kind", "")) == "hen" and int(target.ball) < 0 else 1.0):
				var point: Vector2 = _motor().call("project", float(target.x), float(target.z), 20.0)
				run.tap(point.x, point.y)
				seen = 0.0
		# Às vezes chama o Tiro no caminho ("Vem!").
		if run.phase != "festa" and int(run.dog.ball) >= 0 and not bool(run.dog.cheered):
			if not called:
				called = true
				if rng.randf() < float(profile.cheer):
					var at: Vector2 = _motor().call("project", float(run.dog.x), float(run.dog.z), 25.0)
					run.tap(at.x, at.y)
		else:
			called = false
		# Fora da festa, quem joga olha a bolinha cair antes de mirar a próxima.
		var flying: bool = run.phase != "festa" and run.balls.any(func(b: Dictionary) -> bool: return b.state == "fly")
		if not flying or skill in ["perfect", "spam"]:
			wait -= 1.0 / 60.0
		if not pending.is_empty():
			release -= 1.0 / 60.0
			if release <= 0.0 and run.can_throw():
				var drag: Vector2 = pending.drag
				drag += Vector2(rng.randfn(0.0, float(profile.sigma)), rng.randfn(0.0, float(profile.sigma)))
				run.throw(drag)
				pending = {}
				wait = float(profile.think) * rng.randf_range(0.7, 1.4)
		elif wait <= 0.0 and run.can_throw():
			if rng.randf() < float(profile.hopeful):
				pending = {"drag": Vector2(rng.randf_range(-45.0, 45.0), rng.randf_range(24.0, 120.0))}
			else:
				pending = choose(run, profile, rng)
			release = absf(rng.randfn(0.0, float(profile.jitter)))
			if pending.is_empty():
				wait = 0.2
		run.step()
	return run


## Joga a partida de uma rodada aberta no `GameState` e fecha com `yard_ball_finish`.
static func play(state: Object, id: int, skill: String = "good") -> Dictionary:
	var plan: Dictionary = state.call("yard_ball_plan", id)
	if plan.is_empty():
		return {}
	var run: Object = run_match(plan, skill, id)
	return state.call("yard_ball_finish", id, run.report())
