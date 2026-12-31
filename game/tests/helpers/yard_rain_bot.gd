extends RefCounted
## Robô da Chuva de petiscos: só olha o que a tela mostra (coisas no ar, coisa na mão do esquilo, avisos, torre, pote).
## Perfis: "careful" (medroso: entrega de 2 em 2), "medium", "good", "greedy" (guloso: só torre cheia).

## `lapse`: até quanto das coisas a pessoa simplesmente não vê; o dia de cada um varia (ver `_init`).
const SKILLS := {"wishing": false, 
	"careful": {"react": 0.24, "noise": 10.0, "speed": 600.0, "dodge": 0.75, "lapse": 0.2, "deliver": [2, 2]},
	"medium": {"react": 0.26, "noise": 11.0, "speed": 560.0, "dodge": 0.72, "lapse": 0.24, "deliver": [4, 6]},
	"good": {"react": 0.15, "noise": 6.0, "speed": 850.0, "dodge": 0.95, "lapse": 0.2, "deliver": [0, 0]},
	"greedy": {"react": 0.15, "noise": 6.0, "speed": 850.0, "dodge": 0.95, "lapse": 0.2, "deliver": [10, 10]},
}


class Brain extends RefCounted:
	var cfg: Dictionary
	var rng := RandomNumberGenerator.new()
	var target := 0.0
	var _seen: Dictionary = {}  # id -> {at, noise, dodge}
	var _threshold := 5
	var _going := false
	var _delivered := 0
	var _high := false
	var _goal_kind := ""
	var _bird_seen := -1.0
	var _bird_flee := false
	var _lapse := 0.0
	var _noise := 0.0
	var _keep := 7

	## `level`: quanto mais alto, mais coisas passam batido e mais o dia de cada um pesa.
	func _init(skill: Dictionary, seed: int, level: int = 1) -> void:
		cfg = skill
		rng.seed = seed * 7919 + 13
		_lapse = rng.randf() * float(skill.lapse) * (1.0 + 0.12 * (level - 1))
		_noise = float(skill.noise) * rng.randf_range(0.5, 2.0)
		_keep = rng.randi_range(6, 8)
		# Fase das torres altas: todo mundo tenta chegar a 7 antes de levar.
		var goal: Dictionary = load("res://scripts/state/yard_rain.gd").call("goal", level)
		_goal_kind = str(goal.get("kind", ""))
		_high = _goal_kind == "tower"
		_pick_threshold()

	func _pick_threshold() -> void:
		if _high:
			_threshold = rng.randi_range(6, 8)
			return
		var bounds: Array = cfg.deliver
		_threshold = rng.randi_range(int(bounds[0]), int(bounds[1]))

	func _memory(id: int, now: float) -> Dictionary:
		if not _seen.has(id):
			_seen[id] = {"at": now, "noise": rng.randfn(0.0, _noise), "dodge": rng.randf() < float(cfg.dodge),
					"lapse": rng.randf() < _lapse}
		return _seen[id]

	## Segundos até a coisa chegar na altura `line` (grande = já passou).
	func _eta(run: Object, item: Dictionary, line: float) -> float:
		var y := float(item.y)
		if str(item.state) == "scatter":
			var vy := float(item.vy)
			if y >= line and vy >= 0.0:
				return 1.0e9
			var gravity := float(run.d.topple.gravity)
			return (-vy + sqrt(maxf(0.0, vy * vy + 2.0 * gravity * (line - y)))) / gravity
		if y >= line:
			return 1.0e9
		return (line - y) / maxf(60.0, float(item.speed))

	func _where(run: Object, item: Dictionary, eta: float) -> float:
		var at_x := float(item.x)
		if str(item.state) == "scatter":
			var wall := float(run.d.spawn.free_limit)
			at_x = clampf(at_x + float(item.vx) * eta, -wall, wall)
		elif str(item.kind) == "bee":
			var period := float(run.d.hazard.bee_period)
			at_x = float(item.base) + float(run.d.hazard.bee_amp) * sin(TAU * (float(item.age) + eta) / period)
		if str(run.wind.state) == "blow":
			at_x += float(run.wind.dir) * float(run.d.wind.push) * minf(eta, 1.0)
		return at_x

	## Alvo deste passo (o dedo anda no máximo `speed` u/s).
	func think(run: Object) -> float:
		var now: float = run.time
		run.events.clear()
		var line: float = run.top_y()
		var half: float = run.half()
		var limit := float(run.d.move.limit)
		var goods: Array = []
		var bads: Array = []
		var full: bool = run.tower.size() >= int(run.d.lines.max_tower)
		for item: Dictionary in run.falls:
			if str(item.state) == "ground":
				continue
			var mem := _memory(int(item.id), now)
			var hazard: bool = item.kind in ["pinecone", "boot", "bee"]
			if now - float(mem.at) < float(cfg.react) or (mem.lapse and str(item.state) == "fall"):
				continue
			# O perigo só deixa de importar quando passa do cesto (a torre inteira é alvo).
			var eta := _eta(run, item, float(run.d.lines.mouth) if hazard else line)
			if eta > 5.0:
				continue
			if hazard:
				eta = minf(eta, _eta(run, item, line))
				if eta > 5.0:
					eta = 0.0
			var at_x := _where(run, item, eta) + float(mem.noise)
			if hazard:
				if mem.dodge and not run.umbrella:
					bads.append({"x": at_x, "eta": eta})
			elif not full or item.kind in ["magnet", "umbrella"]:
				goods.append({"x": at_x, "eta": eta, "kind": str(item.kind)})
		# A coisa na mão do esquilo: já dá para ir andando.
		if not full and str(run.phase) != "lesson":
			for thrower: Dictionary in run.throwers:
				if str(run.phase) != "end" and str(thrower.held) != "" and str(thrower.held) != "pinecone" and float(thrower.at) >= 0.0:
					goods.append({"x": float(thrower.x), "eta": maxf(0.0, float(thrower.at) - now) + 1.4, "kind": str(thrower.held)})
		goods.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.eta) < float(b.eta))
		var wanted := target
		var next := {}
		var want := str({"strawberry": "strawberry", "gold": "gold"}.get(_goal_kind, ""))
		if _goal_kind == "wish" and not run.wish.is_empty() and not bool(run.wish.done):
			want = str(run.wish.kind)
		for item: Dictionary in goods:
			if absf(float(item.x) - float(run.x)) <= float(cfg.speed) * maxf(0.0, float(item.eta)) + half * 0.8:
				# O que a fase pede vem primeiro; o resto só quando não há nada dele à mão.
				if next.is_empty():
					next = item
					if want == "" or not bool(cfg.get("wishing", true)):
						break
				if str(item.kind) == want:
					next = item
					break
		if not next.is_empty():
			wanted = float(next.x) - (float(run.top_x()) - float(run.x)) * 0.5
		_decide_delivery(run, next)
		if _going and not run.tower.is_empty():
			wanted = float(run.pot.side) * limit
		wanted = _flee_thief(run, wanted)
		wanted = _dodge(run, wanted, bads, half, limit)
		target = move_toward(target, clampf(wanted, -limit, limit), float(cfg.speed) / 60.0)
		return target

	func _decide_delivery(run: Object, next: Dictionary) -> void:
		var count: int = run.tower.size()
		if run.deliveries != _delivered:
			_delivered = run.deliveries
			_going = false
			_pick_threshold()
		if count == 0 or str(run.pot.state) != "in" or str(run.phase) == "end":
			_going = false
			return
		if int((cfg.deliver as Array)[0]) > 0:
			_going = count >= _threshold
			return
		if _going:
			return
		# O bom decide pela hora: torre que vale, pote perto ou uma folga; perigo no ar puxa a entrega mais cedo.
		var away := absf(float(run.pot.x) - float(run.x))
		var eta := float(next.get("eta", 9.0))
		var trip := maxf(0.0, away - float(run.d.pot.reach)) / float(cfg.speed)
		if _high:
			_going = count >= 7 or (count >= 4 and run.time_left() < 2.5)
			return
		var free := eta > trip * 2.0 + 0.15
		# Sem perigo no nível (ou na festa), a torre cheia vale mais; com perigo, não espera.
		var risk := float(run.cfg.danger) if str(run.phase) == "wave" and run.gold_rain <= 0.0 else 0.0
		if count >= _keep:
			_going = true
		elif risk > 0.0 and count >= 4 and (free or trip < 0.2) and (risk >= 0.12 or count >= 6):
			_going = true
		elif run.time_left() < 2.0:
			_going = false

	func _flee_thief(run: Object, wanted: float) -> float:
		var bird: Dictionary = run.magpie
		if bird.is_empty() or str(bird.kind) != "thief" or str(bird.state) == "leave":
			_bird_seen = -1.0
			return wanted
		if _bird_seen < 0.0:
			_bird_seen = run.time
			_bird_flee = rng.randf() < float(cfg.dodge)
		if run.tower.size() < 4 or run.umbrella or run.time - _bird_seen < float(cfg.react) or not _bird_flee:
			return wanted
		return -float(bird.side) * float(run.d.move.limit)

	func _dodge(run: Object, wanted: float, bads: Array, half: float, limit: float) -> float:
		var clear: float = run.hazard_half() + 12.0 + absf(float(run.sway)) * 0.5
		for bad: Dictionary in bads:
			if float(bad.eta) > 0.55:
				continue
			var at_x := float(bad.x)
			var near_goal := absf(wanted - at_x) < clear
			var crossing := (float(run.x) - at_x) * (wanted - at_x) < 0.0 and float(bad.eta) < 0.35
			if not near_goal and not crossing and absf(float(run.x) - at_x) >= clear:
				continue
			var side := 1.0 if float(run.x) >= at_x else -1.0
			var safe := at_x + side * (clear + 6.0)
			if absf(safe) > limit:
				safe = at_x - side * (clear + 6.0)
			wanted = safe
		return wanted


static func brain(skill: String, seed: int = 0, level: int = 1) -> Brain:
	return Brain.new(SKILLS[skill], seed, level)


## Joga a partida inteira e devolve a `Run`.
static func run_match(plan: Dictionary, skill: String, seed: int = 0) -> Object:
	var motor: GDScript = load("res://scripts/state/yard_rain.gd")
	var run: Object = motor.call("new_run", plan)
	var mind := brain(skill, seed, int(plan.level))
	while not run.done and run.steps < 6000:
		run.step(mind.think(run))
	return run


## Joga a rodada aberta no `GameState` e fecha (devolve o resultado).
static func play(state: Node, id: int, skill: String = "medium", seed: int = 0) -> Dictionary:
	var plan: Dictionary = state.call("yard_rain_plan", id)
	if plan.is_empty():
		return {}
	var run := run_match(plan, skill, seed)
	return state.call("yard_rain_finish", id, run.call("report"), run)
