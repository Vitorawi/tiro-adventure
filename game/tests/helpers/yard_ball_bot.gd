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
	"medium": {"wishing": 1.0, "tap": true, "aware": 0.15, "cheer": 0.3, "sigma": 7.5, "think": 1.0, "jitter": 0.13, "bank": 0.6, "react": 0.8, "hopeful": 0.15},
	# Atira a cada chance, para qualquer lado, sem olhar nem tocar em nada.
	"spam": {"tap": false, "aware": 0, "cheer": 0, "sigma": 0.0, "think": 0.0, "jitter": 0.0, "bank": 0.0, "react": 1.0e9, "hopeful": 1.0},
	# Jogador novo: põe o anel no MEIO do desenho do alvo na tela, com o dedo do médio.
	"naive": {"draw": true, "tap": true, "aware": 0.15, "cheer": 0.3, "sigma": 7.5, "think": 1.0, "jitter": 0.13, "bank": 0.0, "react": 0.8, "hopeful": 0.0},
	# Só atira no alvo mais fácil (parado, grande, perto), com o dedo do bom.
	"easy": {"easy": true, "tap": true, "aware": 0.6, "cheer": 0.6, "sigma": 4.0, "think": 0.9, "jitter": 0.07, "bank": 0.0, "react": 0.45, "hopeful": 0.0},
	"bad": {"tap": true, "aware": 0.3, "cheer": 0.1, "sigma": 15.0, "think": 1.3, "jitter": 0.22, "bank": 0.3, "react": 1.3, "hopeful": 0.4},
}

## Quanto a pessoa prefere o que a fase pede (em pontos de um alvo).
const GOAL_PULL := 60.0

static var _grid: Array = []


static func _motor() -> GDScript:
	return load("res://scripts/state/yard_ball.gd")


static func _candidates() -> Array:
	if _grid.is_empty():
		for step in 20:
			var length := 14.0 + 6.0 * step
			for i in 23:
				var angle := deg_to_rad(-44.0 + 4.0 * i)
				_grid.append(Vector2(sin(angle), cos(angle)) * length)
	return _grid


## Melhor puxão agora: {drag, value}. Vale pontos do alvo previsto × quique × folga (vizinhos também acertam).
static func choose(run: Object, profile: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var d: Dictionary = run.d
	if bool(profile.get("draw", false)):
		return choose_drawn(run, rng)
	var options := {}  # alvo+quiques -> [drags]
	var meta := {}
	var values := {}
	var aware := rng.randf() < float(profile.get("aware", 1.0))
	var blind := float(profile.get("aware", 1.0)) <= 0.0
	for drag: Vector2 in _candidates():
		var path: Dictionary = run.aim(drag, false, blind)
		if bool(path.ok) and aware and not (path.danger as Dictionary).is_empty():
			continue
		if not bool(path.ok) or int(path.target) < 0 or (bool(profile.get("straight", false)) and bool(path.bonus)):
			continue
		var key := int(path.target) * 10 + int(path.bounces)
		if not options.has(key):
			options[key] = []
			var kind := ""
			var target := {}
			for o: Dictionary in run.objects:
				if int(o.id) == int(path.target):
					kind = str(o.kind)
					target = o
					break
			var value: float = float(run._points(kind, int(target.lane)))
			if bool(target.gold):
				value *= float(d.gold.mult)
			if not run.wish.is_empty() and not bool(run.wish.done) and str(run.wish.kind) == ("train" if kind == "loco" else kind):
				value += (GOAL_PULL * float(_motor().call("worth", run.level, kind, int(target.lane))) if run.wish.has("goal") else float(run.wish.points)) * float(profile.get("wishing", 1.5))
			if str(_motor().call("goal", run.level).get("kind", "")) == "bonus" and bool(path.bonus):
				value += GOAL_PULL * 3.0 * float(profile.get("wishing", 1.5))
			var bank := 1.0 + (float(profile.bank) if bool(path.bonus) else 0.0)
			values[key] = value * bank
			if bool(profile.get("easy", false)):
				# Facilidade: perto e parado primeiro; os pontos não contam.
				values[key] = (4.0 - float(target.lane)) + (2.0 if float(target.speed) <= 0.0 else 0.0) + float(target.size)
			meta[key] = kind
		(options[key] as Array).append(drag)
	var rows := {}  # fileira -> melhor opção dela
	for key: int in options:
		var list: Array = options[key]
		var centre := Vector2.ZERO
		for drag: Vector2 in list:
			centre += drag
		centre /= float(list.size())
		var near: Vector2 = list[0]
		for drag: Vector2 in list:
			if drag.distance_squared_to(centre) < near.distance_squared_to(centre):
				near = drag
		# Chance de acertar com o próprio erro de dedo (sorteios em volta do melhor puxão).
		var chance := 1.0
		if float(profile.sigma) > 0.0:
			var got := 0
			for i in 10:
				var off := near + Vector2(rng.randfn(0.0, float(profile.sigma)), rng.randfn(0.0, float(profile.sigma)))
				var path: Dictionary = run.aim(off, false, true)
				if bool(path.ok) and int(path.target) >= 0:
					got += 1
			chance = got / 10.0
		# Errar zera o combo: quanto maior a sequência, mais vale o seguro.
		var risk := float(run.combo_mult()) - 1.0
		if bool(profile.get("easy", false)):
			risk = 0.0
		var value: float = (float(values[key]) * chance - (1.0 - chance) * risk * 90.0) * rng.randf_range(0.8, 1.2)
		var row := _row_of(run, key / 10)
		if not rows.has(row) or value > float(rows[row].value):
			rows[row] = {"drag": near, "value": value, "row": row + 1, "kind": str(meta.get(key, ""))}
	if rows.is_empty():
		return {}
	# Gente não joga sempre no que vale mais: sorteia a fileira pelo quadrado do valor (o robô perfeito pega o maior).
	var top := {}
	var total := 0.0
	for row: int in rows:
		total += pow(maxf(1.0, float(rows[row].value)), 2.0)
		if top.is_empty() or float(rows[row].value) > float(top.value):
			top = rows[row]
	if float(profile.sigma) <= 0.0 or bool(profile.get("easy", false)):
		return top
	var roll := rng.randf() * total
	for row: int in rows:
		roll -= pow(maxf(1.0, float(rows[row].value)), 2.0)
		if roll <= 0.0:
			return rows[row]
	return top


## Puxão que põe o anel em `point` (u de tela): a mesma conta de `spot`, ao contrário.
static func drag_to(run: Object, point: Vector2) -> Vector2:
	var motor := _motor()
	var rules: Dictionary = run.d.aim
	var z: float = clampf(run._z_at(point.y), float(rules.z[0]), float(rules.z[1]))
	var y: float = motor.call("lane_y", z)
	var angle := atan((point.x - float(run.d.screen.width) * 0.5) / (float(motor.call("lane_y", 0.0)) - y))
	var limit := deg_to_rad(float(rules.max_angle))
	angle = clampf(angle, -limit, limit)
	var low: float = float(rules.pull[0])
	var near_y: float = motor.call("lane_y", float(rules.z[0]))
	var slope: float = minf((near_y - float(motor.call("lane_y", float(rules.z[1])))) / (float(rules.pull[1]) - low), float(rules.max_rate) * cos(angle))
	var length: float = clampf(low + (near_y - y) / slope, low, float(rules.pull[1]))
	return Vector2(-sin(angle), cos(angle)) * length


## Meio do desenho (altura sobre o chão) de um alvo em campo.
static func drawn_middle(run: Object, o: Dictionary) -> float:
	var bodies: Dictionary = run.d.bodies
	var kind := str(o.kind)
	if kind == "balloon":
		return float(o.h)
	if kind == "party":
		return float(o.h) + 46.0
	if kind == "star":
		return float(o.h)
	if kind == "blocks":
		return float(bodies.block_tops[clampi(int(o.hp), 1, 3)]) * 0.5 * float(o.size)
	var key: String = kind if kind != "train" else ("train_blue" if int(o.id) % 2 == 0 else "train_pink")
	return (float(bodies[key][1]) + float(bodies[key][2])) * 0.5 * float(o.size)


## O jogador novo: escolhe um alvo à vista (mais os que valem mais) e põe o anel em cima do desenho dele.
static func choose_drawn(run: Object, rng: RandomNumberGenerator) -> Dictionary:
	var list: Array = []
	var total := 0.0
	for o: Dictionary in run.objects:
		if not run.hittable(o) or str(o.kind) == "loco" or absf(float(o.x)) > 170.0:
			continue
		var weight := float(o.lane) + 1.0
		list.append([o, weight])
		total += weight
	if list.is_empty():
		return {}
	var roll := rng.randf() * total
	for entry: Array in list:
		roll -= float(entry[1])
		if roll <= 0.0 or entry == list[-1]:
			var o: Dictionary = entry[0]
			var x: float = run._object_x(o, run.time + 0.55)
			var point: Vector2 = _motor().call("project", x, float(o.lane), drawn_middle(run, o))
			return {"drag": drag_to(run, point), "row": int(o.lane), "kind": str(o.kind), "object": int(o.id)}
	return {}


static func _row_of(run: Object, id: int) -> int:
	for o: Dictionary in run.objects:
		if int(o.id) == id:
			return int(o.lane) - 1
	return 0


## Joga a partida inteira do plano e devolve a `Run` no fim. `log` (opcional) recebe medidas a cada passo.
static func run_match(plan: Dictionary, skill: String = "good", seed: int = 1, watch: Callable = Callable()) -> Object:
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
				if run.throw(drag):
					var intents: Array = run.get_meta("intents", [])
					intents.append({"row": int(pending.get("row", 0)), "kind": str(pending.get("kind", ""))})
					run.set_meta("intents", intents)
				pending = {}
				wait = float(profile.think) * rng.randf_range(0.7, 1.4)
		elif wait <= 0.0 and run.can_throw():
			if rng.randf() < float(profile.hopeful):
				# A metralhadora puxa sempre com a mesma força, para qualquer lado.
				var angle := deg_to_rad(rng.randf_range(-40.0, 40.0))
				var length := 70.0 if skill == "spam" else rng.randf_range(20.0, 130.0)
				pending = {"drag": Vector2(sin(angle), cos(angle)) * length}
			else:
				pending = choose(run, profile, rng)
			release = absf(rng.randfn(0.0, float(profile.jitter)))
			if pending.is_empty():
				wait = 0.2
		run.step()
		if watch.is_valid():
			watch.call(run)
	return run


## Joga a partida de uma rodada aberta no `GameState` e fecha com `yard_ball_finish`.
static func play(state: Object, id: int, skill: String = "good") -> Dictionary:
	var plan: Dictionary = state.call("yard_ball_plan", id)
	if plan.is_empty():
		return {}
	var run: Object = run_match(plan, skill, id)
	return state.call("yard_ball_finish", id, run.report())
