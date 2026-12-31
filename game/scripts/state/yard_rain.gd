class_name YardRain
extends RefCounted
## Motor puro da Chuva de petiscos "A torre do Tiro" (docs/plans/chuva): plano por semente e partida em passo fixo (`Run`).
## Mundo em unidades `u` (px a 360 de largura): `x` de lado (0 no centro), `y` de tela (780 de altura, cresce para baixo).
## Conteúdo e números em `data/yard_rain.json`. Sem estado global e sem tela: a tela e o robô usam a MESMA `Run`.
## A tela só diz para onde o Tiro deve ir (`step(alvo_x)`); o controle relativo dedo -> alvo é dela.

const STEP := 1.0 / 60.0
const CONFIG := "res://data/yard_rain.json"
const MAX_STEPS := 6000
const QUANT := 0.25
const GOOD := ["bone", "apple", "carrot", "cheese", "strawberry", "gold"]
const HAZARDS := ["pinecone", "boot", "bee"]
const POWERS := ["magnet", "umbrella"]

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
		if parsed is Dictionary:
			_data = parsed
	return _data


static func level_cfg(level: int) -> Dictionary:
	var table: Array = data().levels
	return table[clampi(level, 1, table.size()) - 1]


## Patinhas (1 a 3) para esta pontuação no nível: 1 só por chegar ao fim.
static func paws_for(level: int, score: int) -> int:
	var cuts: Array = level_cfg(level).paws
	return 1 + (1 if score >= int(cuts[0]) else 0) + (1 if score >= int(cuts[1]) else 0)


## Objetivo da fase ({kind, need: [1ª, 2ª, 3ª estrela], icon, name, todo, left}); vazio = vale a pontuação.
static func goal(level: int) -> Dictionary:
	return level_cfg(level).get("goal", {})


## Quanto a fase pede para cada estrela (coisas do objetivo ou pontos). Por pontos, a 1ª é de quem jogou.
static func cuts(level: int) -> Array:
	var want := goal(level)
	return [0] + (level_cfg(level).paws as Array) if want.is_empty() else want.need


## Estrelas da partida: pelo objetivo da fase; sem objetivo, pela pontuação.
static func paws_of(run: Run) -> int:
	var need := cuts(run.level)
	var have := run.value()
	return need.filter(func(cut: Variant) -> bool: return have >= int(cut)).size()


## Cestinhos da coleção (só enfeite: nunca mudam regra, pontos ou semente).
static func skins() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for skin: Dictionary in data().get("skins", []):
		list.append({"id": str(skin.id), "name": str(skin.name), "how": str(skin.how), "trail": str(skin.trail)})
	return list


static func mult_for(count: int) -> float:
	var mult := 1.0
	for tier: Array in data().mult:
		if count >= int(tier[0]):
			mult = float(tier[1])
	return mult


## Velocidade de queda de quem sai da mão: nunca tão rápida que chegue à torre cheia em menos de `fall.min_air` s.
static func capped_speed(speed: float) -> float:
	var d := data()
	var lines: Dictionary = d.lines
	var full := float(lines.mouth) - float(lines.release) - float(lines.max_tower) * float(lines.item_h)
	return minf(speed, full / (float(d.fall.min_air) - float(d.fall.accel) * 0.5))


## Segundos para cair `dist` u a partir da mão (acelera em `accel` s, depois velocidade `speed`).
static func fall_time(dist: float, speed: float) -> float:
	var accel := float(data().fall.accel)
	var ramp := speed * accel * 0.5
	if dist <= ramp:
		return sqrt(2.0 * maxf(0.0, dist) * accel / speed)
	return accel + (dist - ramp) / speed


## Plano de uma partida. `opts`: {tutorial}. Tudo o mais nasce da semente dentro da `Run`.
static func plan(level: int, seed: int, opts: Dictionary = {}) -> Dictionary:
	var tutorial := bool(opts.get("tutorial", false))
	level = 1 if tutorial else clampi(level, 1, (data().levels as Array).size())
	return {"v": 1, "level": level, "seed": seed, "tutorial": tutorial}


static func tutorial_plan() -> Dictionary:
	return plan(1, 1, {"tutorial": true})


static func new_run(match_plan: Dictionary) -> Run:
	return Run.new(match_plan)


## Refaz a partida de um relatório ({inputs: [{s, x}]}). Relatório vazio ({}) = ninguém jogou: terminada com 0 ponto.
static func replay(match_plan: Dictionary, report: Dictionary) -> Run:
	var run := Run.new(match_plan)
	if report.is_empty():
		run.done = true
		run.phase = "done"
		return run
	var raw: Variant = report.get("inputs", [])
	var inputs: Array = raw if raw is Array else []
	var at := 0
	var goal := 0.0
	while not run.done and run.steps < MAX_STEPS:
		while at < inputs.size() and inputs[at] is Dictionary and int(inputs[at].get("s", -1)) <= run.steps:
			goal = float(inputs[at].get("x", 0.0))
			at += 1
		run.step(goal)
	return run


# --- Partida --------------------------------------------------------------------------------------------------------

class Run extends RefCounted:
	var plan: Dictionary
	var d: Dictionary
	var cfg: Dictionary
	var level := 1

	var steps := 0
	var time := 0.0
	var done := false
	## "wave" (ondas), "party", "end" (entrega final), "done"; na aula "lesson".
	var phase := "wave"
	var wave := 1
	var score := 0

	## Cabeça e cesto do Tiro. `prev_*` = passo anterior (a tela interpola).
	var x := 0.0
	var prev_x := 0.0
	var vx := 0.0
	var target := 0.0
	var stun := 0.0
	var sway := 0.0
	var prev_sway := 0.0
	var _sway_v := 0.0

	## De baixo para cima: {id, kind}.
	var tower: Array = []
	## Coisas no ar ou no chão: {id, kind, good, x, y, prev (Vector2), vx, vy, spin, age, state: "fall"|"scatter"|"ground",
	## pair, thrower (-1 = do céu), speed, base (x da abelha)}.
	var falls: Array[Dictionary] = []
	## Esquilos: {id, x, prev_x, dir, pose: "idle"|"run"|"ready"|"drop", held (kind ou ""), held2 e pair (segunda coisa de
	## um par e a distância dela), drop_x, at (instante de soltar; -1 = parado), aim (erro da mira da pinha)}.
	var throwers: Array[Dictionary] = []
	## {} ou {kind: "boot"|"thief", state: "warn"|"fly"|"leave", x, y, prev_x, dir, side, t, target}.
	var magpie: Dictionary = {}
	## {state: ""|"warn"|"blow", dir, t}.
	var wind: Dictionary = {"state": "", "dir": 1.0, "t": 0.0}
	## {side (-1|1), x, state: "in"|"out"|"enter", t}.
	var pot: Dictionary = {}
	var pot_count := 0
	var umbrella := false
	var magnet := 0.0
	var gold_rain := 0.0
	## Pedido do Tiro: {kind, have, need, done, points, index}. Só troca quando cumprido (vazio na aula). Depois de cumprido
	## fica `done` por `wish.pause` s antes do próximo; são no máximo `wish.max` por partida (o último fica `done`).
	var wish: Dictionary = {}
	## Na aula: {step: "walk"|"catch"|"deliver"|"go"|"done", have, need}.
	var lesson: Dictionary = {}
	## Coisas indo para o pote (uma a cada 0,05 s).
	var delivering: Array = []
	var events: Array[Dictionary] = []
	var inputs: Array = []

	# Medidas (desafio do dia, teste e calibração).
	var stars_lit := 0
	var pot_items := 0
	var deliveries := 0
	var towers7 := 0
	var fulls := 0
	var golds := 0
	var berries := 0
	var saves := 0
	var wishes_done := 0
	var catches := 0
	var topples := 0
	var steals := 0
	var blocks := 0
	var delivered_score := 0

	var _rng := RandomNumberGenerator.new()
	var _serial := 0
	var _cursor: Array = []  # por esquilo: {steps, i, mirror, x}
	var _chain := Vector2(-9.0, -9.0)  # chegada (boca vazia, torre cheia) da última coisa planejada
	var _lure := NAN
	var _chain_bad := false
	var _good := {}  # última coisa boa planejada: {x, at}
	var _hazard_at := -9.0
	var _boot_at := -9.0
	var _sky: Array = []  # perigos do alto esperando: {kind, x, at, warned}
	var _powers: Array = []  # {kind, at}
	var _thief_at := 0.0
	var _wind_at := 0.0
	var _wish_bag: Array = []
	var _wish_drops := 0
	var _wish_at := 0.0
	var _drops := 0
	var _gold_drops := 0
	var _delivery := {}
	var _delivery_wait := 0.0
	var _extra_power := false
	## Coisas boas planejadas em cada terço do campo (os padrões usam a largura toda).
	var thirds: Array[int] = [0, 0, 0]
	var _lesson_t := 0.0
	var _walked := 0.0

	func _init(match_plan: Dictionary) -> void:
		plan = match_plan
		d = YardRain.data()
		level = int(plan.level)
		cfg = YardRain.level_cfg(level)
		stars_lit = 1 if YardRain.goal(level).is_empty() else 0
		_rng.seed = hash("rain:%d:%d" % [int(plan.seed), level])
		var side := 1.0
		if level >= int(d.pot.switch_from) and _rng.randf() < 0.5:
			side = -1.0
		pot = {"side": side, "x": side * float(d.pot.x), "state": "in", "t": 0.0}
		if bool(plan.get("tutorial", false)):
			phase = "lesson"
			lesson = {"step": "walk", "have": 0, "need": int(d.lesson.walk)}
			throwers.append(_new_thrower(0, 0.0))
			return
		_new_wish()
		throwers.append(_new_thrower(0, -60.0))
		_cursor.append({})
		_plan_drop(0, 0.4)
		if bool(cfg.two):
			_add_thrower()
		var window: Array = d.powers.window
		for kind: String in YardRain.POWERS:
			if level >= int(d.powers[kind].from):
				_powers.append({"kind": kind, "at": _rng.randf_range(float(window[0]), float(window[1]))})
		if _has("thief"):
			_thief_at = _rng.randf_range(float(d.thief.first[0]), float(d.thief.first[1]))
		if _has("wind"):
			_wind_at = _rng.randf_range(float(d.wind.first[0]), float(d.wind.first[1]))

	func _has(hazard: String) -> bool:
		return (cfg.hazards as Array).has(hazard)

	func _new_thrower(id: int, at_x: float) -> Dictionary:
		return {"id": id, "x": at_x, "prev_x": at_x, "dir": 1.0, "pose": "idle", "held": "", "drop_x": at_x, "at": -1.0,
				"pair": 0.0, "held2": "", "shown": 0.0, "aim": 0.0}

	func _add_thrower() -> void:
		if throwers.size() > 1:
			return
		throwers.append(_new_thrower(1, 90.0))
		_cursor.append({})
		_plan_drop(1, 0.5)

	# --- Consultas ---

	func duration() -> float:
		return float(d.match.waves) * float(d.match.wave_seconds) + float(d.match.party_seconds)

	func time_left() -> float:
		return maxf(0.0, duration() - time)

	## Deslocamento (balanço) da coisa `i` da torre, 0 = a de baixo.
	func tower_offset(i: int, lean: float = INF) -> float:
		var s := sway if lean == INF else lean
		return s * pow(float(i + 1) / float(d.lines.max_tower), 1.5)

	## Altura (y) da boca: do cesto vazio ou do alto da torre.
	func top_y() -> float:
		return float(d.lines.mouth) - tower.size() * float(d.lines.item_h)

	## Onde o alto está desenhado (é onde a batida vale).
	func top_x() -> float:
		return x + (tower_offset(tower.size() - 1) if not tower.is_empty() else 0.0)

	## Meia boca para pegar: aperta quando a torre fica alta.
	func half() -> float:
		return float(cfg.half) - float(d.tall.shrink) * _extra()

	## Meia largura em que um perigo acerta a torre (ou o cesto); não muda com a altura.
	func hazard_half() -> float:
		return float(cfg.half) * float(d.hazard.hit)

	## Coisas acima da altura segura (`tall.from`).
	func _extra() -> int:
		return maxi(0, tower.size() - int(d.tall.from))

	## Chance de perigo de agora: sobe com a torre alta (do nível `tall.level` em diante).
	func danger() -> float:
		var base := float(cfg.danger)
		var boost: Array = d.tall.danger
		if level < int(d.tall.level) or _extra() == 0:
			return base
		return base * float(boost[mini(_extra(), boost.size()) - 1])

	## Quanto a torre de agora valeria no pote: {count, mult, points}.
	func tower_value() -> Dictionary:
		var sum := 0
		for item: Dictionary in tower:
			sum += int(d.points[item.kind])
		var mult := YardRain.mult_for(tower.size())
		return {"count": tower.size(), "mult": mult, "points": roundi(sum * mult)}

	func in_party() -> bool:
		return phase == "party"

	## Acontecimentos desde a última chamada (efeitos e sons).
	func take_events() -> Array[Dictionary]:
		var result := events.duplicate()
		events.clear()
		return result

	## O que a fase conta: as coisas do objetivo ou, sem objetivo, os pontos.
	func value() -> int:
		var kind := str(YardRain.goal(level).get("kind", ""))
		return score if kind == "" or bool(plan.get("tutorial", false)) else int(tally().get(kind, 0))

	## Contagens da partida (desafio do dia).
	func tally() -> Dictionary:
		return {"pot": pot_items, "tower": towers7, "full": fulls, "gold": golds, "save": saves, "wish": wishes_done,
				"strawberry": berries}

	func report() -> Dictionary:
		return {"v": 1, "seed": int(plan.seed), "level": level, "steps": steps, "inputs": inputs.duplicate(true)}

	func _emit(type: String, extra: Dictionary = {}) -> void:
		var event := {"type": type, "t": time}
		event.merge(extra)
		events.append(event)

	# --- Passo ---

	## Um passo de 1/60 s perseguindo `target_x` (quantizado a 0,25 u antes de valer, para o replay ser igual).
	func step(target_x: float) -> void:
		if done:
			return
		var limit := float(d.move.limit)
		var goal := clampf(snappedf(target_x, YardRain.QUANT), -limit, limit)
		if goal != target:
			target = goal
			inputs.append({"s": steps, "x": goal})
		steps += 1
		time = steps * YardRain.STEP
		_step_tiro()
		if not wish.is_empty() and bool(wish.done) and wishes_done < int(cfg.get("wish_max", d.wish.max)) and time >= _wish_at and phase != "end":
			_new_wish()
			_emit("wish_new", {"kind": wish.kind})
		_step_phase()
		if done:
			return
		if phase == "lesson":
			_step_lesson()
		elif phase != "end":
			_step_throwers()
			_step_sky()
			_step_powers()
			_step_thief()
			_step_wind()
		_step_magpie()
		_step_falls()
		_step_pot()
		_step_delivery()
		magnet = maxf(0.0, magnet - YardRain.STEP)
		gold_rain = maxf(0.0, gold_rain - YardRain.STEP)
		# No fim, o que ainda está na cabeça (pego no meio de uma entrega) também vai.
		if phase == "end" and delivering.is_empty():
			_start_delivery()
		if phase == "end" and delivering.is_empty():
			done = true
			phase = "done"
			_emit("done", {"score": score})

	func _step_tiro() -> void:
		var dt := YardRain.STEP
		prev_x = x
		prev_sway = sway
		var top := float(d.move.stun_speed if stun > 0.0 else d.move.speed)
		stun = maxf(0.0, stun - dt)
		var diff := target - x
		var speed := clampf(diff / float(d.move.tau), -top, top)
		x += speed * dt
		if absf(target - x) < 0.1:
			x = target
		vx = (x - prev_x) / dt
		var rules: Dictionary = d.sway
		var reach := float(rules.max) + float(d.tall.sway_add) * _extra()
		var lean := clampf(-vx * float(rules.from_v) * (1.0 + float(d.tall.sway_gain) * _extra()), -reach, reach)
		_sway_v += (-(sway - lean) * float(rules.k) - _sway_v * float(rules.c)) * dt
		sway = clampf(sway + _sway_v * dt, -reach, reach)

	func _step_phase() -> void:
		if phase == "lesson" or phase == "end":
			return
		var seconds := float(d.match.wave_seconds)
		var waves := int(d.match.waves)
		if time >= duration():
			_finish_match()
		elif phase == "wave" and time >= seconds * waves:
			_start_party()
		elif phase == "wave" and wave < waves and time >= seconds * wave:
			wave += 1
			_emit("wave", {"index": wave})

	func _start_party() -> void:
		phase = "party"
		wave = int(d.match.waves) + 1
		_calm()
		_add_thrower()
		_emit("party")

	## Tira todo perigo do ar (festa e chuva dourada).
	func _calm() -> void:
		_sky.clear()
		falls = falls.filter(func(f: Dictionary) -> bool: return not (f.kind in YardRain.HAZARDS))
		magpie = {}
		wind = {"state": "", "dir": float(wind.dir), "t": 0.0}
		# Quem estava com pinha na mão joga outra coisa.
		for i in _cursor.size():
			if str(throwers[i].held) in YardRain.HAZARDS:
				_plan_drop(i)

	func _finish_match() -> void:
		phase = "end"
		falls.clear()
		magpie = {}
		wind = {"state": "", "dir": float(wind.dir), "t": 0.0}
		for thrower: Dictionary in throwers:
			thrower.held = ""
			thrower.pose = "idle"
			thrower.at = -1.0
		if delivering.is_empty():
			_start_delivery()

	# --- Esquilos ---

	func _interval() -> float:
		var value := float(cfg.interval)
		if phase == "party":
			value *= float(d.match.party_factor)
		elif gold_rain > 0.0:
			value *= float(d.wish.rain_factor)
		if throwers.size() > 1:
			value *= float(d.spawn.two_factor)
		return value

	## Tipo da próxima coisa boa: o pedido é sempre pelo menos `wish_share` do que cai.
	func _pick_good() -> String:
		_drops += 1
		var wanted := "" if bool(wish.get("done", true)) else str(wish.kind)
		if wanted != "" and float(_wish_drops) < float(cfg.get("wish_share", d.spawn.wish_share)) * _drops:
			_wish_drops += 1
			return wanted
		# Na fase dos dourados eles vêm em conta certa: a estrela não depende de sorte.
		if cfg.has("gold_share"):
			if float(_gold_drops) < float(cfg.gold_share) * _drops:
				_gold_drops += 1
				return "gold"
		elif _rng.randf() < float(d.spawn.gold_chance):
			return "gold"
		# Fase de uma coisa só (os morangos): ela cai bem mais que as outras.
		if cfg.has("favorite") and _rng.randf() < float(cfg.favorite_share):
			return str(cfg.favorite)
		var kinds: Array = d.wish.kinds
		var pick := str(kinds[_rng.randi() % kinds.size()])
		if pick == wanted:
			_wish_drops += 1
		return pick

	func _next_step(i: int) -> Dictionary:
		var cursor: Dictionary = _cursor[i]
		if cursor.is_empty() or int(cursor.i) >= (cursor.steps as Array).size():
			var pool: Array = []
			for pattern: Dictionary in d.patterns:
				if level >= int(pattern.from) and str(pattern.id) != str(cursor.get("id", "")):
					pool.append(pattern)
			var chosen: Dictionary = pool[_rng.randi() % pool.size()]
			cursor = {"id": str(chosen.id), "steps": chosen.steps, "i": 0, "mirror": 1.0 if _rng.randf() < 0.5 else -1.0, "x": 0.0,
					"fixed": bool(chosen.get("fixed", false))}
			_cursor[i] = cursor
		var entry: Dictionary = (cursor.steps as Array)[int(cursor.i)]
		cursor.i = int(cursor.i) + 1
		return entry

	## Faixa onde coisa boa pode nascer: o campo todo menos a faixa do pote (a do lado para onde ele vai, se saiu).
	func _good_range() -> Vector2:
		var near := float(d.spawn.good_limit)
		var free := float(d.spawn.free_limit)
		var side := -float(pot.side) if str(pot.state) == "out" else float(pot.side)
		return Vector2(-free, near) if side > 0.0 else Vector2(-near, free)

	func _third(at_x: float) -> int:
		var edge := float(d.spawn.free_limit) / 3.0
		return 0 if at_x < -edge else (2 if at_x > edge else 1)

	## Um lugar no terço do campo que recebeu menos coisas até agora.
	func _spot_in_need(bounds: Vector2) -> float:
		var least: Array[int] = [0]
		for i in range(1, 3):
			if thirds[i] < thirds[least[0]]:
				least = [i]
			elif thirds[i] == thirds[least[0]]:
				least.append(i)
		var pick := least[_rng.randi() % least.size()]
		var free := float(d.spawn.free_limit)
		var width := free * 2.0 / 3.0
		return _rng.randf_range(maxf(bounds.x, -free + pick * width), minf(bounds.y, -free + (pick + 1) * width))

	## Planeja a próxima jogada do esquilo `i` (ele a mostra na mão enquanto corre até o lugar).
	func _plan_drop(i: int, extra: float = 0.0) -> void:
		var thrower := throwers[i]
		var rules: Dictionary = d.spawn
		var bounds := _good_range()
		for attempt in 4:
			var entry := _next_step(i)
			var cursor: Dictionary = _cursor[i]
			var mirror := float(cursor.mirror)
			var at_x := float(cursor.x)
			if int(cursor.i) == 1 and not bool(cursor.fixed):
				# Começa onde o campo está pedindo, andando para o meio.
				at_x = _spot_in_need(bounds)
				if absf(at_x) > float(d.spawn.free_limit) / 3.0:
					cursor.mirror = -signf(at_x)
			elif entry.has("x"):
				var fraction := float(entry.x) * mirror
				at_x = lerpf(bounds.x, bounds.y, (fraction + 1.0) * 0.5)
			else:
				at_x += float(entry.dx) * mirror
				if at_x < bounds.x or at_x > bounds.y:
					cursor.mirror = -mirror
					at_x -= float(entry.dx) * mirror * 2.0
			at_x = clampf(at_x, bounds.x, bounds.y)
			# Depois de um perigo vem um petisco na mesma coluna: é esperar passar e então entrar.
			var lured := not is_nan(_lure) and level >= int(d.tall.level) \
					and thirds[_third(_lure)] <= int(mini(thirds[0], mini(thirds[1], thirds[2])) * float(d.tall.even)) + 2
			if lured:
				at_x = clampf(_lure + _rng.randf_range(-float(d.tall.lure), float(d.tall.lure)), bounds.x, bounds.y)
			var release := time + maxf(float(rules.move_min), float(entry.get("dt", 1.0)) * _interval()) + extra
			var kind := ""
			var bad := false
			if phase != "party" and gold_rain <= 0.0 and not entry.has("pair") and float(cfg.danger) > 0.0 \
					and _rng.randf() < danger():
				var options: Array = YardRain.HAZARDS.filter(func(h: String) -> bool: return _has(h))
				if not options.is_empty():
					kind = str(options[_rng.randi() % options.size()])
					# A gralha que rouba está no ar: nada de bota agora.
					if kind == "boot" and str(magpie.get("kind", "")) == "thief":
						kind = "pinecone"
					bad = true
			var factor := 1.0
			if bad:
				factor = float(d.fall.boot_factor) if kind == "boot" else (float(d.fall.bee_factor) if kind == "bee" else 1.0)
			else:
				kind = _pick_good()
				factor = float(d.fall.gold_factor) if kind == "gold" else 1.0
			var speed := YardRain.capped_speed(float(cfg.speed) * factor)
			var reach := _reach_times(speed, float(d.magpie.boot_y if kind == "boot" else d.lines.release))
			if kind == "boot" or kind == "bee":
				release = maxf(release, time + float(d.hazard.warn) + 0.05)
			# Encadeia: cada coisa chega um tempo depois da anterior, com a torre baixa ou cheia.
			var gap := float(rules.hazard_gap) if bad or _chain_bad else float(rules.min_gap)
			var late := maxf(0.0, maxf(_chain.x + gap - (release + reach.x), _chain.y + gap - (release + reach.y)))
			release += late
			if bad:
				release = maxf(release, _hazard_at + float(rules.hazard_apart) - reach.x)
			if kind == "boot":
				release = maxf(release, _boot_at + float(d.hazard.warn) + 0.15)
			# Longe demais da coisa boa anterior: o esquilo demora um pouco mais, para dar tempo de chegar.
			if not bad and not _good.is_empty():
				var window := minf(release + reach.x - float((_good.at as Vector2).x), release + reach.y - float((_good.at as Vector2).y))
				release += maxf(0.0, absf(at_x - float(_good.x)) / float(rules.reach_rate) - window)
			var arrive := Vector2(release + reach.x, release + reach.y)
			if arrive.x > duration() - 0.1:
				thrower.held = ""
				thrower.at = -1.0
				return
			_chain = arrive
			_chain_bad = bad
			if bad:
				_hazard_at = arrive.x
				if kind == "boot":
					_boot_at = release
				var spread := float(rules.bad_limit)
				# O perigo é mirado no Tiro (com um erro): é preciso ver o aviso e sair de baixo.
				var aim := _rng.randf_range(-float(d.hazard.aim), float(d.hazard.aim))
				if level >= int(d.tall.level) and _extra() > 0:
					aim *= float(d.tall.aim_factor)
				# Sem nada antes, mira no Tiro; logo depois de uma coisa boa, mira onde ele a pegou.
				var near := not _good.is_empty() and arrive.x - float((_good.at as Vector2).x) <= float(d.tall.window)
				var spot := clampf((float(_good.x) if near else x) + aim, -spread, spread)
				if kind != "pinecone":
					_sky.append({"kind": kind, "x": spot, "aim": aim, "at": release, "warned": false})
					_lure = spot
					continue
				thrower.aim = aim
				at_x = spot
			else:
				_good = {"x": at_x, "at": arrive}
				_lure = NAN
				cursor.x = at_x
				thirds[_third(at_x)] += 1
			thrower.held = kind
			thrower.drop_x = at_x
			thrower.at = release
			thrower.pair = 0.0
			thrower.held2 = ""
			if entry.has("pair") and not bad:
				var offset := float(entry.pair) * float(cursor.mirror)
				if at_x + offset < bounds.x or at_x + offset > bounds.y:
					offset = -offset
				var other := clampf(at_x + offset, bounds.x, bounds.y)
				thrower.pair = other - at_x
				thrower.held2 = _pick_good()
				thirds[_third(other)] += 1
			return
		thrower.held = ""
		thrower.at = time + _interval()

	## Segundos de queda até a boca vazia (x) e até o alto da torre cheia (y).
	func _reach_times(speed: float, from: float) -> Vector2:
		var lines: Dictionary = d.lines
		var empty := float(lines.mouth) - from
		var full := empty - float(lines.max_tower) * float(lines.item_h)
		return Vector2(YardRain.fall_time(empty, speed), YardRain.fall_time(full, speed))

	func _step_throwers() -> void:
		var dt := YardRain.STEP
		var crouch := float(d.spawn.crouch)
		for i in throwers.size():
			var thrower := throwers[i]
			thrower.prev_x = thrower.x
			thrower.shown = maxf(0.0, float(thrower.shown) - dt)
			var at := float(thrower.at)
			if at < 0.0:
				thrower.pose = "idle"
				continue
			var left := at - time
			# Com a pinha na mão o esquilo acompanha o Tiro, até se agachar para soltar.
			if left > crouch and str(thrower.held) == "pinecone":
				var spread := float(d.spawn.bad_limit)
				thrower.drop_x = clampf(x + float(thrower.aim), -spread, spread)
			var goal := float(thrower.drop_x)
			if left > crouch:
				var speed := absf(goal - float(thrower.x)) / maxf(dt, left - crouch)
				thrower.x = move_toward(float(thrower.x), goal, speed * dt)
				thrower.pose = "drop" if float(thrower.shown) > 0.0 else "run"
			else:
				thrower.x = goal
				thrower.pose = "ready"
			if float(thrower.x) != float(thrower.prev_x):
				thrower.dir = signf(float(thrower.x) - float(thrower.prev_x))
			if left > 0.0 or str(thrower.held) == "":
				if left <= 0.0:
					_plan_drop(i)
				continue
			_throw(str(thrower.held), goal, i, false)
			if str(thrower.held) in YardRain.HAZARDS:
				_lure = goal
			if float(thrower.pair) != 0.0:
				_throw(str(thrower.held2), goal + float(thrower.pair), i, true)
			thrower.shown = 0.1
			thrower.pose = "drop"
			_plan_drop(i)

	func _throw(kind: String, at_x: float, thrower: int, pair: bool) -> Dictionary:
		_serial += 1
		var factor := 1.0
		if kind == "gold":
			factor = float(d.fall.gold_factor)
		elif kind == "boot":
			factor = float(d.fall.boot_factor)
		elif kind == "bee":
			factor = float(d.fall.bee_factor)
		elif kind in YardRain.POWERS:
			factor = float(d.fall.power_factor)
		var speed := float(d.lesson.speed) if phase == "lesson" else YardRain.capped_speed(float(cfg.speed) * factor)
		# A bota sai das patas da gralha, abaixo do galho.
		var y := float(d.magpie.boot_y if kind == "boot" else d.lines.release)
		var item := {"id": _serial, "kind": kind, "good": kind in YardRain.GOOD, "x": at_x, "base": at_x, "y": y,
				"prev": Vector2(at_x, y), "vx": 0.0, "vy": 0.0, "spin": 0.0, "age": 0.0, "state": "fall", "pair": pair,
				"thrower": thrower, "speed": speed}
		falls.append(item)
		_emit("throw", {"id": _serial, "kind": kind, "x": at_x, "thrower": thrower, "pair": pair, "speed": speed,
				"arrive": time + YardRain.fall_time(float(d.lines.mouth) - y, speed)})
		return item

	# --- Do alto: bota (gralha), abelha, ajudas, gralha ladra, ventania ---

	func _step_sky() -> void:
		var warn := float(d.hazard.warn)
		for entry: Dictionary in _sky.duplicate():
			if not bool(entry.warned) and time >= float(entry.at) - warn:
				if str(entry.kind) == "boot" and not magpie.is_empty() and str(magpie.state) != "leave":
					entry.at = float(entry.at) + 0.1
					continue
				entry.warned = true
				var spread := float(d.spawn.bad_limit)
				var side := -1.0 if float(entry.x) > 0.0 else 1.0
				if str(entry.kind) == "boot":
					var edge := float(d.magpie.edge)
					magpie = {"kind": "boot", "state": "warn", "side": side, "dir": -side, "x": side * edge, "prev_x": side * edge,
							"y": float(d.magpie.boot_y), "t": 0.0, "target": float(entry.x), "lead": maxf(YardRain.STEP, float(entry.at) - time)}
				_emit("warn", {"what": str(entry.kind), "x": float(entry.x), "side": side})
			if bool(entry.warned) and time >= float(entry.at):
				_sky.erase(entry)
				_throw(str(entry.kind), float(entry.x), -1, false)

	func _step_powers() -> void:
		for entry: Dictionary in _powers.duplicate():
			if time < float(entry.at):
				continue
			_powers.erase(entry)
			var bounds := _good_range()
			_throw(str(entry.kind), _rng.randf_range(bounds.x, bounds.y), -1, false)

	func _step_thief() -> void:
		if not _has("thief") or phase != "wave" or gold_rain > 0.0 or time < _thief_at:
			return
		if not magpie.is_empty() or _sky.any(func(e: Dictionary) -> bool: return str(e.kind) == "boot") or tower.size() < int(d.thief.from_tower) or not delivering.is_empty():
			return
		# A gralha prefere torre alta: com torre média ela ainda espera um pouco.
		if tower.size() < int(d.thief.prefer) and time < _thief_at + float(d.thief.patience):
			return
		var side := 1.0 if x >= 0.0 else -1.0
		var edge := float(d.magpie.edge)
		magpie = {"kind": "thief", "state": "warn", "side": side, "dir": -side, "x": side * edge, "prev_x": side * edge,
				"y": top_y() + float(d.lines.item_h), "t": 0.0, "target": -side * float(d.thief.past)}
		_thief_at = time + _rng.randf_range(float(d.thief.every[0]), float(d.thief.every[1]))
		_emit("warn", {"what": "thief", "x": side * float(d.move.limit), "side": side})

	func _step_magpie() -> void:
		if magpie.is_empty():
			return
		var dt := YardRain.STEP
		magpie.prev_x = magpie.x
		magpie.t = float(magpie.t) + dt
		var dir := float(magpie.dir)
		if str(magpie.kind) == "boot":
			var lead := float(magpie.lead)
			# Passa por cima do lugar da bota no instante em que a solta.
			magpie.x = float(magpie.target) + dir * float(d.magpie.boot_speed) * (float(magpie.t) - lead)
			magpie.state = "warn" if float(magpie.t) < lead else "leave"
			if float(magpie.x) * dir > float(d.magpie.edge):
				magpie = {}
			return
		var speed := float(d.thief.speed)
		if str(magpie.state) == "warn":
			if float(magpie.t) >= float(d.thief.warn):
				magpie.state = "fly"
				magpie.y = top_y() + float(d.lines.item_h)
			return
		magpie.x = float(magpie.x) + dir * speed * dt
		if str(magpie.state) == "leave":
			magpie.y = float(magpie.y) - 180.0 * dt
			if absf(float(magpie.x)) > float(d.magpie.edge) or float(magpie.y) < 60.0:
				magpie = {}
			return
		if tower.size() >= int(d.thief.from_tower) and absf(float(magpie.x) - top_x()) <= float(d.thief.reach):
			magpie.state = "leave"
			if umbrella:
				umbrella = false
				blocks += 1
				_emit("block", {"kind": "thief", "x": top_x(), "y": top_y()})
				return
			var taken: Array = []
			for n in mini(int(d.thief.take), tower.size()):
				taken.append(tower.pop_back())
			steals += 1
			_emit("steal", {"count": taken.size(), "items": taken, "x": top_x(), "y": top_y()})
		elif float(magpie.x) * dir >= float(d.thief.past):
			magpie.state = "leave"

	func _step_wind() -> void:
		var rules: Dictionary = d.wind
		match str(wind.state):
			"":
				if _has("wind") and phase == "wave" and gold_rain <= 0.0 and time >= _wind_at:
					var dir := 1.0 if _rng.randf() < 0.5 else -1.0
					wind = {"state": "warn", "dir": dir, "t": 0.0}
					_wind_at = time + _rng.randf_range(float(rules.every[0]), float(rules.every[1]))
					_emit("warn", {"what": "wind", "x": -dir * float(d.move.limit), "side": dir})
			"warn":
				wind.t = float(wind.t) + YardRain.STEP
				if float(wind.t) >= float(rules.warn):
					wind.state = "blow"
					wind.t = 0.0
			"blow":
				wind.t = float(wind.t) + YardRain.STEP
				if float(wind.t) >= float(rules.seconds):
					wind.state = ""

	# --- Queda ---

	func _step_falls() -> void:
		var dt := YardRain.STEP
		var lines: Dictionary = d.lines
		var line := top_y()
		var head := top_x()
		var keep: Array[Dictionary] = []
		for item: Dictionary in falls.duplicate():
			# Uma batida neste passo pode ter trocado a lista (torre caindo).
			# (`prev` é um Vector2 de 32 bits, só para a tela: a travessia compara com o `float` de antes.)
			var before := float(item.y)
			item.prev = Vector2(float(item.x), before)
			item.age = float(item.age) + dt
			var state := str(item.state)
			if state == "ground":
				if float(item.age) < float(d.fall.ground_life):
					keep.append(item)
				continue
			item.spin = float(item.spin) + dt * (3.0 if state == "scatter" else 1.4)
			if state == "scatter":
				var rules: Dictionary = d.topple
				item.vy = minf(float(item.vy) + float(rules.gravity) * dt, float(rules.fall))
				item.x = float(item.x) + float(item.vx) * dt
				var walls := _good_range()
				if (float(item.x) < walls.x and float(item.vx) < 0.0) or (float(item.x) > walls.y and float(item.vx) > 0.0):
					item.vx = -float(item.vx)
			else:
				item.vy = float(item.speed) * minf(1.0, float(item.age) / float(d.fall.accel))
				if str(wind.state) == "blow":
					var walls := _good_range() if item.good else Vector2(-float(d.spawn.bad_limit), float(d.spawn.bad_limit))
					var from := float(item.base)
					item.base = clampf(from + float(wind.dir) * float(d.wind.push) * dt, minf(walls.x, from), maxf(walls.y, from))
				item.x = item.base
				if str(item.kind) == "bee":
					var amp := float(d.hazard.bee_amp)
					item.x = float(item.base) + amp * sin(TAU * float(item.age) / float(d.hazard.bee_period))
				if magnet > 0.0 and bool(item.good):
					var pull: Dictionary = d.powers.magnet
					var above := line - float(item.y)
					if above >= 0.0 and above <= float(pull.height) and absf(float(item.x) - head) <= float(pull.radius):
						item.base = move_toward(float(item.base), head, float(pull.pull) * dt)
						item.x = item.base
			item.y = float(item.y) + float(item.vy) * dt
			if float(item.vy) > 0.0 and str(item.kind) in YardRain.HAZARDS and not tower.is_empty():
				# A torre inteira é alvo: o perigo que errou o alto ainda pode bater mais embaixo.
				var at := _struck(item, before)
				if at >= 0:
					# No alto, vai tudo; mais embaixo, cai dali para cima.
					_hit(str(item.kind), 0 if at == tower.size() - 1 else at)
					line = top_y()
					head = top_x()
					continue
			elif float(item.vy) > 0.0 and before < line and float(item.y) >= line:
				if _touch(item, head, state == "scatter"):
					continue
			if float(item.y) >= float(lines.ground):
				item.y = float(lines.ground)
				item.state = "ground"
				item.age = 0.0
				_emit("ground", {"id": item.id, "kind": item.kind, "x": item.x})
			keep.append(item)
		# Coisas que nasceram de uma queda da torre neste passo entram no fim.
		for item: Dictionary in falls:
			if str(item.state) == "scatter" and float(item.age) == 0.0:
				keep.append(item)
		falls = keep

	## Coisa da torre em que o perigo bateu neste passo (-1 = passou).
	func _struck(item: Dictionary, before: float) -> int:
		var mouth := float(d.lines.mouth)
		var height := float(d.lines.item_h)
		var y := float(item.y)
		for i in range(tower.size() - 1, -1, -1):
			var at_y := mouth - (i + 1) * height
			if before < at_y and y >= at_y and absf(float(item.x) - (x + tower_offset(i))) <= hazard_half():
				return i
		return -1

	## A coisa chegou na altura da boca: pegou, apanhou ou passou. True = sai do ar.
	func _touch(item: Dictionary, head: float, saved: bool) -> bool:
		var kind := str(item.kind)
		var dx := absf(float(item.x) - head)
		if kind in YardRain.HAZARDS:
			if dx > hazard_half():
				return false
			_hit(kind)
			return true
		if dx > half():
			return false
		if kind in YardRain.POWERS:
			if kind == "magnet":
				magnet = float(d.powers.magnet.seconds)
			else:
				umbrella = true
			_emit("power", {"what": kind, "x": item.x, "y": item.y})
			return true
		if tower.size() >= int(d.lines.max_tower):
			return false
		tower.append({"id": item.id, "kind": kind})
		catches += 1
		if saved:
			saves += 1
		_emit("land_on_tower", {"id": item.id, "kind": kind, "saved": saved, "index": tower.size() - 1, "x": item.x, "y": item.y})
		if tower.size() == int(d.lines.max_tower):
			fulls += 1
			_emit("full")
		return true

	func _hit(kind: String, from: int = 0) -> void:
		if umbrella:
			umbrella = false
			blocks += 1
			_emit("block", {"kind": kind, "x": top_x(), "y": top_y()})
		elif tower.is_empty():
			stun = float(d.move.stun)
			_emit("stun", {"by": kind, "x": x})
		else:
			_topple(kind, from)

	## Da coisa `from` para cima, a torre voa em leque e cai devagar: dá para repegar.
	func _topple(by: String, from: int = 0) -> void:
		var rules: Dictionary = d.topple
		var count := tower.size() - from
		var height := top_y()
		var walls := _good_range()
		for i in range(from, tower.size()):
			var item: Dictionary = tower[i]
			var at_x := clampf(x + tower_offset(i), walls.x, walls.y)
			var at_y := float(d.lines.mouth) - (i + 1) * float(d.lines.item_h)
			var side := -1.0 if i % 2 == 0 else 1.0
			falls.append({"id": item.id, "kind": item.kind, "good": true, "x": at_x, "base": at_x, "y": at_y,
					"prev": Vector2(at_x, at_y), "vx": side * _rng.randf_range(float(rules.vx[0]), float(rules.vx[1])),
					"vy": float(rules.vy) - _rng.randf_range(0.0, 60.0), "spin": 0.0, "age": 0.0, "state": "scatter",
					"pair": false, "thrower": -1, "speed": float(rules.fall)})
		tower.resize(from)
		topples += 1
		_emit("topple", {"by": by, "count": count, "from": from, "x": x, "y": height})

	# --- Pote ---

	func _step_pot() -> void:
		if str(pot.state) == "in":
			return
		var rules: Dictionary = d.pot
		var halfway := float(rules.switch_seconds) * 0.5
		pot.t = float(pot.t) + YardRain.STEP
		if str(pot.state) == "out":
			pot.x = float(pot.side) * (float(rules.x) + float(rules.away) * minf(1.0, float(pot.t) / halfway))
			# Só volta pela outra beirada quando não há coisa boa caindo na faixa onde vai parar.
			if float(pot.t) >= halfway and not _crowded(-float(pot.side)):
				pot.side = -float(pot.side)
				pot.state = "enter"
				pot.t = 0.0
				pot.x = float(pot.side) * (float(rules.x) + float(rules.away))
				_emit("pot_enter", {"side": pot.side})
		else:
			pot.x = float(pot.side) * (float(rules.x) + float(rules.away) * (1.0 - minf(1.0, float(pot.t) / halfway)))
			if float(pot.t) >= halfway:
				pot.state = "in"
				pot.x = float(pot.side) * float(rules.x)

	func _crowded(side: float) -> bool:
		var near := float(d.spawn.good_limit)
		for thrower: Dictionary in throwers:
			if float(thrower.at) >= 0.0 and not (str(thrower.held) in YardRain.HAZARDS) and str(thrower.held) != "" \
					and maxf(float(thrower.drop_x) * side, (float(thrower.drop_x) + float(thrower.pair)) * side) > near + 0.5:
				return true
		return falls.any(func(f: Dictionary) -> bool: return bool(f.good) and str(f.state) != "ground" and float(f.x) * side > near + 0.5)

	func _step_delivery() -> void:
		if delivering.is_empty():
			if phase != "end" and str(pot.state) == "in" and not tower.is_empty() \
					and absf(x - float(pot.x)) <= float(d.pot.reach):
				_start_delivery()
			return
		_delivery_wait -= YardRain.STEP
		if _delivery_wait > 0.0:
			return
		_delivery_wait += float(d.pot.item_every)
		var item: Dictionary = delivering.pop_back()
		var kind := str(item.kind)
		pot_items += 1
		pot_count += 1
		if kind == "gold":
			golds += 1
		elif kind == "strawberry":
			berries += 1
		_delivery.sum = int(_delivery.sum) + int(d.points[kind])
		_note_star()
		_emit("deliver_item", {"kind": kind, "points": int(d.points[kind]), "index": int(_delivery.n)})
		_delivery.n = int(_delivery.n) + 1
		_count_wish(kind)
		if delivering.is_empty():
			_end_delivery()

	func _start_delivery() -> void:
		if tower.is_empty():
			return
		delivering = tower.duplicate()
		tower.clear()
		_delivery = {"sum": 0, "n": 0, "count": delivering.size(), "mult": YardRain.mult_for(delivering.size())}
		_delivery_wait = 0.0

	func _end_delivery() -> void:
		var count := int(_delivery.count)
		var mult := float(_delivery.mult)
		var points := roundi(int(_delivery.sum) * mult)
		score += points
		delivered_score += points
		deliveries += 1
		if count >= 7:
			towers7 += 1
		_note_star()
		_emit("deliver_end", {"count": count, "mult": mult, "points": points})
		if phase != "end" and phase != "lesson" and level >= int(d.pot.switch_from) and count >= int(d.pot.switch_min):
			pot.state = "out"
			pot.t = 0.0
			# Quem está na mão dos esquilos já vai para a faixa nova.
			var walls := _good_range()
			for thrower: Dictionary in throwers:
				if str(thrower.held) != "" and not (str(thrower.held) in YardRain.HAZARDS):
					var goal := clampf(float(thrower.drop_x), walls.x, walls.y)
					if float(thrower.pair) != 0.0:
						thrower.pair = clampf(goal + float(thrower.pair), walls.x, walls.y) - goal
					thrower.drop_x = goal
			_emit("pot_leave", {"side": pot.side})

	## Passou de uma estrela para outra? A tela comemora na hora.
	func _note_star() -> void:
		var now := YardRain.paws_of(self)
		if now > stars_lit and not bool(plan.get("tutorial", false)):
			stars_lit = now
			_emit("star_up", {"stars": now})

	# --- Pedido ---

	func _new_wish() -> void:
		if str(YardRain.goal(level).get("kind", "wish")) != "wish":
			return   # fase com outro objetivo: o Tiro só fala dele
		if _wish_bag.is_empty():
			_wish_bag = (d.wish.kinds as Array).duplicate()
			_wish_bag.erase(str(wish.get("kind", "")))
		var kind := str(_wish_bag.pop_at(_rng.randi() % _wish_bag.size()))
		var points: Array = d.wish.points
		wish = {"kind": kind, "have": 0, "need": int(d.wish.need), "done": false, "index": wishes_done,
				"points": int(points[mini(wishes_done, points.size() - 1)])}
		_wish_drops = 0
		_drops = 0

	func _count_wish(kind: String) -> void:
		if wish.is_empty() or bool(wish.done) or str(wish.kind) != kind:
			return
		wish.have = int(wish.have) + 1
		_emit("wish_progress", {"kind": kind, "have": wish.have, "need": wish.need})
		if int(wish.have) < int(wish.need):
			return
		var points := int(wish.points)
		score += points
		wishes_done += 1
		wish.done = true
		_note_star()
		_wish_at = time + float(cfg.get("wish_pause", d.wish.pause))
		_emit("wish_done", {"kind": kind, "points": points})
		if phase == "wave":
			gold_rain = float(cfg.get("wish_gold_rain", d.wish.gold_rain))
			_calm()
			_emit("gold_rain", {"seconds": gold_rain})
		if not _extra_power and phase != "end":
			_extra_power = true
			var options: Array = YardRain.POWERS.filter(func(k: String) -> bool: return level >= int(d.powers[k].from))
			if not options.is_empty():
				_powers.append({"kind": str(options[_rng.randi() % options.size()]), "at": time + 3.0})

	# --- Primeira vez ---

	func _lesson_to(step_name: String, need: int) -> void:
		lesson = {"step": step_name, "have": 0, "need": need}
		_lesson_t = 0.0
		_emit("lesson", {"step": step_name})

	## Arraste, pegue, leve ao pote: sem relógio e sem prender (cada passo também passa sozinho).
	func _step_lesson() -> void:
		var rules: Dictionary = d.lesson
		var thrower := throwers[0]
		_lesson_t += YardRain.STEP
		thrower.prev_x = thrower.x
		match str(lesson.step):
			"walk":
				_walked += absf(x - prev_x)
				lesson.have = mini(int(rules.walk), int(_walked))
				if _walked >= float(rules.walk) or _lesson_t >= float(rules.walk_seconds):
					_lesson_to("catch", int(rules.catch))
					_drops = 0
					thrower.held = "bone"
			"catch":
				lesson.have = tower.size()
				var busy := falls.any(func(f: Dictionary) -> bool: return str(f.state) != "ground")
				if tower.size() >= int(rules.catch) or (_drops >= int(rules.drops) and not busy):
					thrower.held = ""
					thrower.at = -1.0
					_lesson_to("deliver", 1)
				elif not busy and _drops < int(rules.drops):
					if float(thrower.at) < 0.0:
						var side := -1.0 if _drops % 2 == 0 else 1.0
						var reach := float(rules.limit)
						thrower.drop_x = clampf(x + side * float(rules.spread), -reach, reach)
						thrower.at = time + 0.7
						thrower.held = "bone"
					var left := float(thrower.at) - time
					thrower.x = move_toward(float(thrower.x), float(thrower.drop_x), float(rules.thrower_speed) * YardRain.STEP)
					thrower.pose = "run" if left > 0.12 else "ready"
					if left <= 0.0:
						thrower.x = thrower.drop_x
						_throw("bone", float(thrower.drop_x), 0, false)
						_drops += 1
						thrower.at = -1.0
						thrower.pose = "drop"
			"deliver":
				thrower.pose = "idle"
				if deliveries > 0 or _lesson_t >= float(rules.deliver_seconds) or (tower.is_empty() and delivering.is_empty() and _lesson_t >= 3.0):
					_lesson_to("go", 0)
			"go":
				if _lesson_t >= float(rules.go_seconds) and delivering.is_empty():
					lesson.step = "done"
					done = true
					phase = "done"
					_emit("done", {"score": score})
