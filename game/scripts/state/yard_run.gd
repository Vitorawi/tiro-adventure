class_name YardRun
extends RefCounted
## Motor puro da Corrida do quintal (docs/plans/corrida): três pistas, trocar de pista, pular e abaixar.
## Mundo em unidades `u`: `x` de lado (0 no meio, pistas a `lane.width`), `d` ao longo do caminho, `y` altura do chão.
## Conteúdo e números em `data/yard_run.json`. Sem estado global e sem tela: a tela e o robô usam a MESMA `Run`,
## e o `GameState` refaz a partida pelos gestos (`replay`). Os trechos são escritos à mão; a semente só escolhe a ordem.

const STEP := 1.0 / 60.0
const CONFIG := "res://data/yard_run.json"
const MAX_STEPS := 6000
const ACTS := ["left", "right", "jump", "duck"]
## Letra do trecho -> o que fica na pista.
const PIECES := {"L": "log", "F": "fence", "P": "puddle", "G": "gate", "V": "line", "O": "roll", "B": "barrel",
		"C": "crates", "W": "barrow", "S": "scare", "h": "hen", "w": "roller", "g": "bird"}
const JUMPS := ["log", "fence", "puddle", "hen"]
const DUCKS := ["gate", "line", "bird"]
## O que vem ao encontro dele em vez de esperar parado.
const COMERS := ["roller", "bird"]
## Poderes da pista: nome -> letra na linha do trecho. Cada nível diz os seus, em ordem, em `toys`.
const TOYS := {"magnet": "m", "fly": "f", "bubble": "u", "double": "d", "spring": "e", "turbo": "z"}
const WORD := ["t", "i", "r", "o"]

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


## Objetivo da fase ({kind, need, icon, name, how, todo, left}); vazio = vale a pontuação.
static func goal(level: int) -> Dictionary:
	return level_cfg(level).get("goal", {})


## Quanto a fase pede para cada estrela. Por pontos, a 1ª é de quem jogou.
static func cuts(level: int) -> Array:
	var want := goal(level)
	return [0] + (level_cfg(level).paws as Array) if want.is_empty() else want.need


static func paws_of(run: Run) -> int:
	var have := run.value()
	return cuts(run.level).filter(func(cut: Variant) -> bool: return have >= int(cut)).size()


static func plan(level: int, seed: int, opts: Dictionary = {}) -> Dictionary:
	var tutorial := bool(opts.get("tutorial", false))
	level = 1 if tutorial else clampi(level, 1, (data().levels as Array).size())
	return {"v": 1, "level": level, "seed": seed, "tutorial": tutorial}


static func tutorial_plan() -> Dictionary:
	return plan(1, 1, {"tutorial": true})


static func new_run(match_plan: Dictionary) -> Run:
	return Run.new(match_plan)


## Refaz a partida de um relatório ({inputs: [[passo, gesto]]}). Relatório vazio = ninguém jogou: terminada com 0 ponto.
static func replay(match_plan: Dictionary, report: Dictionary) -> Run:
	var run := Run.new(match_plan)
	if report.is_empty():
		run.done = true
		run.phase = "done"
		return run
	var raw: Variant = report.get("inputs", [])
	var inputs: Array = raw if raw is Array else []
	var last := mini(MAX_STEPS, int(report.get("steps", MAX_STEPS)))
	var at := 0
	while not run.done and run.steps < last:
		var acts: Array[String] = []
		while at < inputs.size():
			var row: Variant = inputs[at]
			if not (row is Array) or (row as Array).size() < 2:
				at += 1
				continue
			if int(row[0]) > run.steps:
				break
			acts.append(str(row[1]))
			at += 1
		run.step(acts)
	return run


# --- Partida --------------------------------------------------------------------------------------------------------

class Run extends RefCounted:
	var plan: Dictionary
	var d: Dictionary
	var cfg: Dictionary
	var level := 1
	var tutorial := false

	var steps := 0
	var time := 0.0
	var done := false
	## "run" (correndo), "home" (passou da chegada), "out" (acabaram os corações), "done".
	var phase := "run"
	var score := 0
	var combo := 0
	var best_combo := 0
	var hearts := 3
	var treats := 0
	var bones := 0
	var hits := 0
	var jumps := 0
	var ducks := 0
	var passed := 0
	var words := 0
	var letters: Array[bool] = [false, false, false, false]

	var dist := 0.0
	var total := 0.0
	var x := 0.0
	var y := 0.0
	var vy := 0.0
	var floor_y := 0.0
	var grounded := true
	var lane := 0
	var last_lane := 0
	var duck := 0.0
	var safe := 0.0      ## tempo sem poder bater de novo
	var slow := 0.0      ## tropeço
	var magnet := 0.0
	var fly := 0.0       ## distância que falta no ar (balões ou trampolim)
	var spring := 0.0    ## distância do salto inteiro do trampolim; 0 = são os balões
	var double := 0.0    ## petisco vale dois
	var turbo := 0.0     ## dispara e derruba o que estiver na frente
	var bubble := false  ## a próxima batida não conta
	var found := 0       ## letras pegas
	var smashed := 0     ## coisas derrubadas no turbo

	## {id, kind, lane, d, hit, gone}; em ordem de `d`.
	var things: Array[Dictionary] = []
	## {id, kind, x, d, y, got}; em ordem de `d`.
	var goods: Array[Dictionary] = []
	## {lane, from, to, ramp}: fardos em fila (com ou sem rampa na frente).
	var bales: Array[Dictionary] = []
	## Distância de cada linha de trecho, para a tela e o robô.
	var rows: Array[float] = []

	var inputs: Array = []
	var events: Array[Dictionary] = []
	var _rng := RandomNumberGenerator.new()
	var _from_x := 0.0
	var _slide := 1.0
	var _jump_wait := 0.0
	var _duck_land := false
	var _thing_at := 0
	var _good_at := 0
	var _home := 0.0
	var _base := 0.0
	var _wide := 105.0

	func _init(match_plan: Dictionary) -> void:
		plan = match_plan
		d = YardRun.data()
		level = int(plan.get("level", 1))
		tutorial = bool(plan.get("tutorial", false))
		cfg = YardRun.level_cfg(level)
		hearts = int(cfg.hearts)
		_base = float(d.lesson.speed if tutorial else cfg.speed)
		_wide = float(d.lane.width)
		_rng.seed = hash("run:%d:%d" % [int(plan.get("seed", 0)), level])
		_build()

	# --- leitura ---

	func lane_x(which: int) -> float:
		return which * _wide

	func speed() -> float:
		var pace := _base * lerpf(1.0 - float(d.match.ramp), 1.0 + float(d.match.ramp), clampf(dist / total, 0.0, 1.0))
		if slow > 0.0:
			pace *= lerpf(1.0, float(d.hit.slow), clampf(slow / float(d.hit.slow_seconds), 0.0, 1.0))
		if turbo > 0.0:
			pace *= lerpf(1.0, float(d.turbo.pace), clampf(turbo / 0.35, 0.0, 1.0))
		if phase == "out":
			pace *= maxf(0.0, 1.0 - _home * 1.6)
		elif phase == "home":
			pace *= maxf(0.25, 1.0 - _home * 0.45)
		return pace

	func progress() -> float:
		return clampf(dist / total, 0.0, 1.0)

	func mult() -> int:
		return 1 + mini(int(d.points.max_mult) - 1, combo / int(d.points.combo_step))

	## O que a fase conta: as coisas do objetivo ou os pontos.
	func value() -> int:
		match str(YardRun.goal(level).get("kind", "")):
			"treats": return treats
			"bones": return bones
			"letters": return found
			"smash": return smashed
		return score

	func tally() -> Dictionary:
		return {"treats": treats, "bones": bones, "words": words, "hits": hits, "jumps": jumps, "ducks": ducks,
				"combo": best_combo}

	func report() -> Dictionary:
		return {"v": 1, "seed": int(plan.get("seed", 0)), "level": level, "steps": steps, "inputs": inputs.duplicate(true)}

	func take_events() -> Array[Dictionary]:
		var out := events
		events = []
		return out

	## Onde a coisa está agora: a galinha atravessa e o fardo rolando vem ao encontro. As duas chegam à pista da linha
	## junto com o Tiro, então o lugar de desviar é sempre o que se vê.
	func thing_d(thing: Dictionary) -> float:
		var gap := float(thing.d) - dist
		return float(thing.d) + maxf(0.0, gap) * float(d.roller.rush) if thing.kind in YardRun.COMERS else float(thing.d)

	func thing_x(thing: Dictionary) -> float:
		var at := lane_x(int(thing.lane))
		if thing.kind != "hen":
			return at
		var gap := clampf(float(thing.d) - dist, -200.0, float(d.hen.reach))
		return at - float(thing.side) * gap * float(d.hen.pace)

	## Altura do chão naquele ponto (em cima dos fardos ou na rampa).
	func floor_at(px: float, pd: float) -> float:
		var top := 0.0
		for bale: Dictionary in bales:
			if pd < float(bale.from) - float(d.bale.ramp) or pd > float(bale.to):
				continue
			if absf(px - lane_x(int(bale.lane))) > _wide * 0.5:
				continue
			if pd >= float(bale.from):
				top = maxf(top, float(d.bale.height))
			elif bale.ramp:
				top = maxf(top, float(d.bale.height) * (1.0 - (float(bale.from) - pd) / float(d.bale.ramp)))
		return top

	# --- passo ---

	func step(acts: Array = []) -> void:
		if done:
			return
		for act: Variant in acts:
			if str(act) in YardRun.ACTS:
				if inputs.size() < 2000:
					inputs.append([steps, str(act)])
				if phase == "run":
					_act(str(act))
		var dt := YardRun.STEP
		steps += 1
		time += dt
		safe = maxf(0.0, safe - dt)
		slow = maxf(0.0, slow - dt)
		magnet = maxf(0.0, magnet - dt)
		double = maxf(0.0, double - dt)
		if turbo > 0.0:
			turbo = maxf(0.0, turbo - dt)
			if turbo <= 0.0:
				safe = maxf(safe, 1.3)
				_emit("turbo_end")
		_jump_wait = maxf(0.0, _jump_wait - dt)
		if duck > 0.0:
			duck = maxf(0.0, duck - dt)
		var before := dist
		dist += speed() * dt
		if _slide < 1.0:
			_slide = minf(1.0, _slide + dt / float(d.lane.seconds))
			x = lerpf(_from_x, lane_x(lane), _slide * _slide * (3.0 - 2.0 * _slide))
		_move_up(dt, dist - before)
		if phase == "run":
			_meet_things()
			_meet_goods()
			if hearts <= 0:
				phase = "out"
				_home = 0.0
				_emit("out")
			elif dist >= total:
				phase = "home"
				_home = 0.0
				_emit("home")
		else:
			_home += dt
			if _home >= float(d.match.home_seconds if phase == "home" else d.match.out_seconds):
				phase = "done"
				done = true
		if steps >= YardRun.MAX_STEPS:
			done = true

	func _act(act: String) -> void:
		match act:
			"left", "right":
				var to := clampi(lane + (-1 if act == "left" else 1), -1, 1)
				if to == lane:
					_emit("edge", {"side": -1 if act == "left" else 1})
					return
				last_lane = lane
				lane = to
				_from_x = x
				_slide = 0.0
				_emit("lane", {"side": -1 if act == "left" else 1})
			"jump":
				if fly > 0.0:
					return
				if grounded:
					_jump()
				else:
					_jump_wait = float(d.jump.buffer)
			"duck":
				if fly > 0.0:
					return
				if grounded:
					_duck()
				else:
					vy = minf(vy, -float(d.jump.drop))
					_duck_land = true

	func _jump() -> void:
		grounded = false
		duck = 0.0
		_jump_wait = 0.0
		_duck_land = false
		vy = 4.0 * float(d.jump.height) / float(d.jump.seconds)
		jumps += 1
		_emit("jump")

	func _duck() -> void:
		duck = float(d.duck.seconds)
		_duck_land = false
		ducks += 1
		_emit("duck")

	func _move_up(dt: float, gone: float) -> void:
		if fly > 0.0:
			fly -= gone
			grounded = false
			vy = 0.0
			if spring > 0.0:
				y = sin(PI * clampf(1.0 - fly / spring, 0.0, 1.0)) * float(d.spring.height)
			else:
				y = move_toward(y, float(d.fly.height), dt * 420.0)
			if fly <= 0.0:
				fly = 0.0
				spring = 0.0
				y = maxf(y, floor_at(x, dist))
				safe = maxf(safe, 0.9)
				_emit("fly_end")
			return
		var ground := floor_at(x, dist)
		if ground - y > float(d.bale.step):
			if turbo > 0.0:      # no turbo ele sobe no fardo de um salto
				y = ground
				floor_y = ground
				vy = 0.0
				grounded = true
				return
			# Bateu de frente ou de lado num fardo.
			if safe <= 0.0:
				_bump()
			if _slide < 1.0 or absf(x - lane_x(last_lane)) > 1.0 and floor_at(lane_x(last_lane), dist) < ground:
				lane = last_lane
				_from_x = x
				_slide = 0.0
			else:
				y = ground      # de frente: sobe aos tropeços, para não atravessar o fardo
				vy = 0.0
				grounded = true
			floor_y = ground
			return
		floor_y = ground
		if grounded:
			if y - ground > 3.0 and y - ground > gone:
				grounded = false
				vy = 0.0
			else:
				y = ground
				return
		vy -= 8.0 * float(d.jump.height) / pow(float(d.jump.seconds), 2.0) * dt
		y += vy * dt
		if y <= ground:
			y = ground
			vy = 0.0
			grounded = true
			_emit("land")
			if _jump_wait > 0.0:
				_jump()
			elif _duck_land:
				_duck()

	func _meet_things() -> void:
		while _thing_at < things.size() and float(things[_thing_at].d) < dist - 30.0:
			var gone := things[_thing_at]
			if not gone.hit and absf(x - lane_x(int(gone.lane))) < _wide * 0.5:
				passed += 1
				_emit("clear", {"thing": gone})
			_thing_at += 1
		for i in range(_thing_at, things.size()):
			var thing := things[i]
			var gap := float(thing.d) - dist
			if gap > 24.0:
				break
			if thing.hit or absf(gap) > float(d.hit.depth) or fly > 0.0:
				continue
			if absf(x - thing_x(thing)) > float(d.hit.side):
				continue
			if turbo > 0.0:
				if y < 80.0:
					thing.hit = true
					smashed += 1
					var gain := int(d.points.smash) * mult() * (2 if double > 0.0 else 1)
					score += gain
					_emit("smash", {"thing": thing, "gain": gain})
				continue
			if thing.kind in YardRun.JUMPS:
				if y > float(d.hit.low):
					continue
			elif thing.kind in YardRun.DUCKS:
				if duck > 0.0:   # só por baixo: são mais altos que o pulo
					continue
			thing.hit = true
			if safe <= 0.0:
				_bump(thing)

	func _bump(thing: Dictionary = {}) -> void:
		if phase != "run":
			return
		if bubble:
			bubble = false
			safe = float(d.hit.safe_seconds)
			_emit("pop", {"thing": thing})
			return
		hits += 1
		combo = 0
		safe = float(d.hit.safe_seconds)
		slow = float(d.hit.slow_seconds)
		# Petiscos caem no tropeço (só os que ele carrega; os pontos ficam).
		var lost := mini(treats, int(d.hit.drop))
		treats -= lost
		if not tutorial:
			hearts -= 1
		_emit("hit", {"thing": thing, "lost": lost})

	func _meet_goods() -> void:
		while _good_at < goods.size() and float(goods[_good_at].d) < dist - 40.0:
			if not goods[_good_at].got and goods[_good_at].kind == "treat" and absf(float(goods[_good_at].x) - x) < 20.0:
				_emit("miss")
			_good_at += 1
		for i in range(_good_at, goods.size()):
			var good := goods[i]
			var gap := float(good.d) - dist
			if gap > float(d.magnet.reach):
				break
			if good.got:
				continue
			var near := absf(gap) < 26.0 and absf(float(good.x) - x) < 50.0 and absf(float(good.y) - y - 18.0) < 62.0
			if near or magnet > 0.0 and good.kind in ["treat", "bone"] and absf(gap) < float(d.magnet.reach):
				good.got = true
				_take(good)

	func _take(good: Dictionary) -> void:
		combo += 1
		best_combo = maxi(best_combo, combo)
		var points: Dictionary = d.points
		var gain := 0
		match str(good.kind):
			"treat":
				treats += 2 if double > 0.0 else 1
				gain = int(points.treat) * mult()
			"bone":
				bones += 1
				gain = int(points.bone) * mult()
			"magnet":
				magnet = float(d.magnet.seconds)
			"fly":
				fly = float(good.length)
				spring = 0.0
				duck = 0.0
				grounded = false
			"spring":
				fly = float(good.length)
				spring = fly
				duck = 0.0
				grounded = false
			"bubble":
				bubble = true
			"double":
				double = float(d.double.seconds)
			"turbo":
				turbo = float(d.turbo.seconds)
			"letter":
				letters[int(good.letter)] = true
				found += 1
				gain = int(points.letter) * mult()
				if not letters.has(false):
					letters = [false, false, false, false]
					words += 1
					gain += int(points.word)
					_emit("word")
		if double > 0.0:
			gain *= 2
		score += gain
		_emit("take", {"good": good, "gain": gain, "combo": combo})

	func _emit(type: String, extra: Dictionary = {}) -> void:
		var event := {"type": type}
		event.merge(extra)
		events.append(event)

	# --- caminho ---

	func _build() -> void:
		var beat := _base * float(d.lesson.beat if tutorial else cfg.beat)
		var at := _base * float(d.match.lead)
		if tutorial:
			for raw: String in d.lesson.rows:
				at = _lay(raw, at, beat, false)
			total = at + beat
		else:
			total = _base * float(d.match.seconds)
			var bag: Array[Dictionary] = []
			var last := ""
			var toys: Array = cfg.get("toys", [])
			var toy := 0
			var toy_at := _base * float(cfg.get("toy_first", 4.0))
			var fresh: Array = d.segments.filter(func(seg: Dictionary) -> bool: return int(seg.min) == level)
			while true:
				# Entre um trecho e outro, uma linha livre com o próximo poder da fase.
				if at >= toy_at and not toys.is_empty() and at < total - _base * (float(d.match.tail) + 3.0):
					var spot := ["%s..", ".%s.", "..%s"][_rng.randi_range(0, 2)] as String
					at = _lay("... " + spot % YardRun.TOYS[str(toys[toy % toys.size()])], at, beat, false)
					toy += 1
					toy_at = at + _base * float(cfg.get("toy_every", 7.5))
				if bag.is_empty():
					bag = _shuffled()
				var seg: Dictionary = bag.pop_back()
				# A novidade do nível aparece logo no segundo trecho.
				if last != "" and not fresh.is_empty():
					seg = fresh[_rng.randi_range(0, fresh.size() - 1)]
					fresh = []
				if str(seg.id) == last:
					continue
				var size := 0.0
				for raw: String in seg.rows:
					size += _gap(raw) * beat
				if at + size > total - _base * float(d.match.tail):
					if at > total - _base * float(d.match.tail) - beat * 3.0:
						break
					seg = {"id": "rest", "rows": ["... .o.", "... o.o", "... .o."]}
					size = beat * 3.0
				last = str(seg.id)
				var mirror := _rng.randf() < 0.5
				for raw: String in seg.rows:
					at = _lay(raw, at, beat, mirror)
			# Reta final: uma chuva de petiscos até o arco.
			var run_in := at + beat * 0.4
			while run_in < total - 60.0:
				for side in [-1, 0, 1]:
					_good("treat", side, run_in, 14.0)
				run_in += 78.0
			if str(YardRun.goal(level).get("kind", "")) == "letters":
				_spread_letters()
		things.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.d < b.d)
		goods.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.d < b.d)
		for i in things.size():
			things[i]["id"] = i
		for i in goods.size():
			goods[i]["id"] = i

	func _shuffled() -> Array[Dictionary]:
		var list: Array[Dictionary] = []
		for seg: Dictionary in d.segments:
			if level >= int(seg.min) and level <= int(seg.get("max", 99)) and int(seg.min) >= int(cfg.get("from", 1)):
				list.append(seg)
		for i in range(list.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var keep := list[i]
			list[i] = list[j]
			list[j] = keep
		return list

	## Na fase das letras, um petisco do chão vira letra a cada tanto, na ordem do nome dele.
	func _spread_letters() -> void:
		goods.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.d < b.d)
		var due := _base * 2.0
		var count := 0
		for good in goods:
			if good.kind == "letter":
				good["letter"] = count % 4
				count += 1
				due = float(good.d) + _base * float(d.letters.every)
			elif good.kind == "treat" and float(good.d) >= due and float(good.y) < 30.0 and absf(fposmod(float(good.x), _wide)) < 1.0:
				good.kind = "letter"
				good.y = 26.0
				good["letter"] = count % 4
				count += 1
				due = float(good.d) + _base * float(d.letters.every)

	func _gap(raw: String) -> float:
		var parts := raw.split(" ")
		return float(parts[2]) if parts.size() > 2 else 1.0

	## Uma linha do trecho: "obstáculos petiscos [batidas até a próxima]", três letras cada. Devolve onde vai a seguinte.
	func _lay(raw: String, at: float, beat: float, mirror: bool) -> float:
		var parts := raw.split(" ")
		var next := at + beat * _gap(raw)
		rows.append(at)
		for col in 3:
			var side := (1 - col) if mirror else (col - 1)
			var mark := parts[0][col]
			if YardRun.PIECES.has(mark):
				var kind := str(YardRun.PIECES[mark])
				var way := -1 if side > 0 else 1
				things.append({"kind": kind, "lane": side, "d": at, "hit": false, "side": way})
			elif mark in ["R", "="]:
				var joined := false
				for bale: Dictionary in bales:
					if mark == "=" and int(bale.lane) == side and absf(float(bale.to) - at) < 1.0:
						bale.to = next
						joined = true
				if not joined:
					bales.append({"lane": side, "from": at, "to": next, "ramp": mark == "R"})
			_lay_goods(parts[1][col], mark, side, at, next, mirror)
		return next

	func _lay_goods(mark: String, under: String, side: int, at: float, next: float, mirror: bool) -> void:
		var top := float(d.bale.height) if under in ["R", "="] else 0.0
		match mark:
			"o":
				for k in [-1, 0, 1]:
					if k == 0 or not YardRun.PIECES.has(under):
						_good("treat", side, at + k * 62.0, top + 14.0)
			"a":
				for k in [-2, -1, 0, 1, 2]:
					var t: float = k * 0.1
					var half := float(d.jump.seconds) * 0.5
					_good("treat", side, at + t * _base, top + 14.0 + float(d.jump.height) * (1.0 - t * t / (half * half)))
			"b":
				_good("bone", side, at, top + (float(d.jump.height) - 4.0 if YardRun.PIECES.get(under, "") in YardRun.JUMPS else 16.0))
			"-", "/", "\\":
				var turn := 0
				if mark != "-":
					turn = (1 if mark == "/" else -1) * (-1 if mirror else 1)
				var count := maxi(1, int((next - at) / 66.0))
				for k in count:
					var part := float(k) / count
					var good := _good("treat", side, lerpf(at, next, part), top + 14.0)
					good.x = lane_x(side) + turn * _wide * smoothstep(0.15, 0.85, part)
			"m", "u", "d", "z":
				_good(str(YardRun.TOYS.find_key(mark)), side, at, top + 24.0)
			"e":
				var good := _good("spring", side, at, 14.0)
				var far := float(d.spring.seconds) * _base
				good["length"] = far
				for k in range(1, 12):
					var part := k / 12.0
					var high := sin(PI * part) * float(d.spring.height)
					if k == 6:
						_good("bone", side, at + far * part, high + 14.0)
					elif k > 1 and k < 11:
						_good("treat", side, at + far * part, high + 14.0)
			"t":
				var before := goods.filter(func(other: Dictionary) -> bool: return other.kind == "letter").size()
				var good := _good("letter", side, at, top + 26.0)
				good["letter"] = before % 4
			"f":
				var good := _good("fly", side, at, 30.0)
				var far := float(d.fly.seconds) * _base
				good["length"] = far
				var lanes := [side, 0, -1 if _rng.randf() < 0.5 else 1, 0]
				var spot := at + _base * 0.55
				while spot < at + far - _base * 0.25:
					var along := clampf((spot - at) / far, 0.0, 0.999) * (lanes.size() - 1)
					var k := int(along)
					var treat := _good("treat", 0, spot, float(d.fly.height) + 14.0)
					treat.x = lerpf(lane_x(lanes[k]), lane_x(lanes[k + 1]), smoothstep(0.25, 0.75, along - k))
					spot += 66.0

	func _good(kind: String, side: int, at: float, high: float) -> Dictionary:
		var good := {"kind": kind, "x": lane_x(side), "d": at, "y": high, "got": false}
		goods.append(good)
		return good
