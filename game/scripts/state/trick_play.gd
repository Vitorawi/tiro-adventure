class_name TrickPlay
extends RefCounted
## Motor puro do jogo de truques "Passe o dedo e ele faz" (docs/plans/truques): plano por semente e partida em passo fixo
## (`Run`) para a Aula ("lesson"), o Show ("show") e o gesto único da refeição/gorjeta ("single"). Coordenadas em `u`
## (px a 360 de largura): `x` de -180 a 180 (0 no centro), `y` de tela (780 de altura, cresce para baixo).
## Conteúdo e números em `data/trick_play.json`. Sem estado global e sem tela: a tela e o robô usam a MESMA `Run`.

const STEP := 1.0 / 60.0
const CONFIG := "res://data/trick_play.json"
const PATH_POINTS := 64
const MAX_STEPS := 72000
const RULES := preload("res://scripts/ui/gesture_rules.gd")
const INPUT_DOWN := 0
const INPUT_MOVE := 1
const INPUT_UP := 2
## Jogadas de toque (não são gesto): entram na mesma fila, com o mesmo anel.
const TOUCH_KINDS: Array[String] = ["tap", "cat", "rub", "pops"]
## Tudo o que quebra a série de gestos (as de toque e o "Fica!").
const SPECIALS: Array[String] = ["stay", "tap", "cat", "rub", "pops"]

static var _data: Dictionary = {}
static var _paths: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
		if parsed is Dictionary:
			_data = parsed
	return _data


static func level_cfg(level: int) -> Dictionary:
	var table: Array = data().levels
	return table[clampi(level, 1, table.size()) - 1]


static func trick_def(id: String) -> Dictionary:
	var table: Dictionary = data().tricks
	return (table.get(id, table.sit) as Dictionary).duplicate()


## Trilha do gesto, dentro de -1..1 (y para baixo), com `PATH_POINTS` pontos igualmente espaçados na ordem do dedo.
static func path(gesture: String) -> PackedVector2Array:
	if not _paths.has(gesture):
		var raw := PackedVector2Array()
		match gesture:
			"up":
				raw = _poly([Vector2(0, 0.92), Vector2(0, -0.92)], 0.0)
			"down":
				raw = _poly([Vector2(0, -0.92), Vector2(0, 0.92)], 0.0)
			"hook":
				raw = _poly([Vector2(-0.55, -0.88), Vector2(-0.55, 0.6), Vector2(0.75, 0.6)], 0.38)
			"cw":
				raw = _arc(deg_to_rad(-120.0), deg_to_rad(300.0), 0.82)
			"ccw":
				raw = _arc(deg_to_rad(-60.0), deg_to_rad(-300.0), 0.82)
			"zigzag":
				raw = _poly([Vector2(-0.96, 0.46), Vector2(-0.34, -0.46), Vector2(0.34, 0.46), Vector2(0.96, -0.46)], 0.14)
			"double_up":
				raw = _poly([Vector2(-0.62, 0.82), Vector2(-0.62, -0.82), Vector2(0.62, 0.82), Vector2(0.62, -0.82)], 0.18)
			"up_slant":
				raw = _poly([Vector2(-0.52, 0.82), Vector2(0.52, -0.82)], 0.0)
			"up_arc":
				raw = _bezier(Vector2(0.36, 0.9), Vector2(-0.6, 0.45), Vector2(-0.6, -0.45), Vector2(0.36, -0.9))
			"down_slant":
				raw = _poly([Vector2(-0.52, -0.82), Vector2(0.52, 0.82)], 0.0)
			"down_arc":
				raw = _bezier(Vector2(-0.72, -0.82), Vector2(0.05, -0.78), Vector2(-0.05, 0.8), Vector2(0.72, 0.82))
			"hook_left":
				raw = _poly([Vector2(0.55, -0.88), Vector2(0.55, 0.6), Vector2(-0.75, 0.6)], 0.38)
			"smile":
				for i in 65:
					var a := PI - PI * i / 64.0
					raw.append(Vector2(cos(a) * 0.86, sin(a) * 1.05 - 0.48))
			"cw_spiral":
				raw = _spiral(deg_to_rad(-120.0), deg_to_rad(486.0))
			"ccw_spiral":
				raw = _spiral(deg_to_rad(-60.0), deg_to_rad(-486.0))
			"wave":
				for i in 97:
					var t := i / 96.0
					raw.append(Vector2(lerpf(-0.95, 0.95, t), -0.4 * sin(t * PI * 3.0)))
			"zigzag_down":
				raw = _poly([Vector2(0.46, -0.96), Vector2(-0.46, -0.34), Vector2(0.46, 0.34), Vector2(-0.46, 0.96)], 0.14)
			"hop":
				# Bolinha quicando: dois arcos da esquerda para a direita.
				for hop in 2:
					for i in range(0 if hop == 0 else 1, 49):
						var t := i / 48.0
						raw.append(Vector2(-0.92 + 0.92 * (hop + t), 0.5 - 0.92 * pow(maxf(0.0, sin(t * PI)), 0.65)))
			"heart":
				for i in 97:
					var t := TAU * i / 96.0
					raw.append(Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) - 2.0) / 17.5)
			"star":
				var tips: Array = []
				for i in 6:
					tips.append(Vector2.from_angle(deg_to_rad(126.0 + 144.0 * i)) * 0.95)
				raw = _poly(tips, 0.05)
			"bolt":
				raw = _poly([Vector2(0.34, -0.95), Vector2(-0.46, 0.14), Vector2(0.46, -0.14), Vector2(-0.34, 0.95)], 0.05)
			"mountain":
				raw = _poly([Vector2(-0.95, 0.62), Vector2(-0.38, -0.66), Vector2(0.04, 0.14), Vector2(0.44, -0.36), Vector2(0.95, 0.62)], 0.1)
			"loop":
				# Montanha-russa: sobe, dá a volta lá em cima e desce.
				for i in 97:
					var t := lerpf(-PI, PI, i / 96.0)
					raw.append(Vector2(0.3 * t - 0.62 * sin(t), -0.62 * cos(t)))
			"fish":
				raw = _bezier(Vector2(0.92, -0.5), Vector2(-1.45, 2.6), Vector2(-1.45, -2.6), Vector2(0.92, 0.5))
			"triangle":
				raw = _poly([Vector2(0, -0.8), Vector2(0.84, 0.6), Vector2(-0.84, 0.6), Vector2(0, -0.8)], 0.1)
			"eight":
				for i in 97:
					var t := TAU * i / 96.0
					raw.append(Vector2(0.94 * sin(t), -0.5 * sin(2.0 * t)))
			_:
				raw = _poly([Vector2(0, 0.92), Vector2(0, -0.92)], 0.0)
		_paths[gesture] = RULES._by_count(raw, PATH_POINTS)
	return _paths[gesture]


## Encolhe a trilha cujos cantos vão longe do centro (pata, zigue-zague, pulo, dobradinha): tem de caber no anel.
static func fit_size(size: float, trail: PackedVector2Array) -> float:
	var far := 0.0
	for p in trail:
		far = maxf(far, p.length())
	return size * minf(1.0, 0.92 / maxf(far, 0.01))


## Trilha da dobradinha: os dois gestos emendados. Devolve {path, mid} (`mid` = índice da segunda patinha).
static func compose(first: String, second: String) -> Dictionary:
	var key := first + "+" + second
	if not _paths.has(key):
		var a := path(first)
		var b := path(second)
		var all := PackedVector2Array()
		for p in a:
			all.append(p * 0.62)
		var joint := all[all.size() - 1] - b[0] * 0.62
		for i in range(1, b.size()):
			all.append(b[i] * 0.62 + joint)
		var box := Rect2(all[0], Vector2.ZERO)
		for p in all:
			box = box.expand(p)
		var fit := minf(1.0, 1.9 / maxf(box.size.x, box.size.y))
		for i in all.size():
			all[i] = (all[i] - box.get_center()) * fit
		var total := RULES.path_length(all)
		var until := RULES.path_length(all.slice(0, a.size()))
		var mid := clampi(roundi(until / total * (PATH_POINTS * 2 - 1)), 1, PATH_POINTS * 2 - 2)
		_paths[key] = {"path": RULES._by_count(all, PATH_POINTS * 2), "mid": mid}
	return _paths[key]


static func _poly(corners: Array, rounding: float) -> PackedVector2Array:
	var out := PackedVector2Array([corners[0]])
	for i in range(1, corners.size() - 1):
		var c: Vector2 = corners[i]
		var before: Vector2 = corners[i - 1]
		var after: Vector2 = corners[i + 1]
		var from := c + (before - c).normalized() * minf(rounding, c.distance_to(before) * 0.45)
		var to := c + (after - c).normalized() * minf(rounding, c.distance_to(after) * 0.45)
		for k in 13:
			var t := k / 12.0
			out.append(from.lerp(c, t).lerp(c.lerp(to, t), t))
	out.append(corners[corners.size() - 1])
	return out


static func _arc(from: float, sweep: float, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 97:
		var a := from + sweep * i / 96.0
		out.append(Vector2(cos(a), sin(a)) * radius)
	return out


static func _bezier(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 65:
		out.append(a.bezier_interpolate(b, c, d, i / 64.0))
	return out


## Caracol de fora para dentro (com vão entre as voltas, para a trilha não encostar nela mesma).
static func _spiral(from: float, sweep: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 129:
		var t := i / 128.0
		var a := from + sweep * t
		out.append(Vector2(cos(a), sin(a)) * lerpf(0.92, 0.24, t))
	return out


static func plan(mode: String, level: int, seed: int, options := {}) -> Dictionary:
	var out := {"mode": mode, "level": clampi(level, 1, (data().levels as Array).size()), "seed": seed}
	match mode:
		"lesson":
			out.trick = str(options.get("trick", "sit"))
			out.tricks = [out.trick]
			for id: Variant in options.get("tricks", []):
				if (data().tricks as Dictionary).has(str(id)) and not (out.tricks as Array).has(str(id)):
					(out.tricks as Array).append(str(id))
			out.fresh = bool(options.get("fresh", false))
			out.first_ever = bool(options.get("first_ever", false))
			out.teach = (options.get("teach", []) as Array).duplicate()
		"show":
			var tricks: Array = []
			for id: Variant in options.get("tricks", []):
				if (data().tricks as Dictionary).has(str(id)) and not tricks.has(str(id)):
					tricks.append(str(id))
			if tricks.is_empty():
				tricks.append("sit")
			out.tricks = tricks
			out.teach = (options.get("teach", []) as Array).duplicate()
		_:
			out.mode = "single"
			out.trick = str(options.get("trick", "sit"))
			out.gesture = str(options.get("gesture", ""))
			out.limit = float(options.get("limit", data().lesson.single_limit))
	return out


static func new_run(plan_data: Dictionary) -> Run:
	return Run.new(plan_data)


## Refaz a partida só pelas entradas gravadas.
static func replay(plan_data: Dictionary, report: Dictionary) -> Run:
	var run := Run.new(plan_data)
	var inputs: Array = report.get("inputs", [])
	var steps := clampi(int(report.get("steps", 0)), 0, MAX_STEPS)
	var at := 0
	while run.tick < steps and not run.done:
		while at < inputs.size() and int((inputs[at] as Array)[0]) <= run.tick:
			var entry: Array = inputs[at]
			run._queue.append([int(entry[1]), Vector2(float(entry[2]), float(entry[3]))])
			at += 1
		run.step()
		run.events.clear()
	return run


static func validate(plan_data: Dictionary, report: Dictionary) -> String:
	if not (report.get("inputs") is Array) or not (report.get("results") is Array):
		return "Relatório incompleto."
	var steps := int(report.get("steps", -1))
	if steps < 0 or steps > MAX_STEPS:
		return "Duração impossível."
	var last := 0
	for entry: Variant in report.inputs:
		if not (entry is Array) or (entry as Array).size() != 4:
			return "Toque inválido."
		var at := int((entry as Array)[0])
		if at < last or at >= steps or int((entry as Array)[1]) < INPUT_DOWN or int((entry as Array)[1]) > INPUT_UP:
			return "Toques fora de ordem."
		last = at
	var run := replay(plan_data, report)
	if run.tick != steps or bool(report.get("done", false)) != run.done:
		return "A duração não bate."
	if int(report.get("score", -1)) != run.score:
		return "Os pontos não batem."
	var results: Array = report.results
	if results.size() != run.results.size():
		return "Os resultados não batem."
	for i in results.size():
		if int(results[i]) != int(run.results[i]):
			return "Os resultados não batem."
	return ""


## Patinhas (Show), estrelas (Aula) ou o resultado do gesto (único).
static func paws(plan_data: Dictionary, run: Run) -> int:
	match str(plan_data.mode):
		"lesson":
			if not run.done:
				return 0
			var stars := 0
			# Terminar o treino já vale uma estrela: a primeira é só para encher na tela.
			for cut: Variant in lesson_cuts(int(plan_data.level)):
				stars += 1 if run.score >= int(cut) else 0
			return maxi(stars, 1)
		"show":
			var count := 0
			for cut: Variant in level_cfg(int(plan_data.level)).paws:
				count += 1 if run.score >= int(cut) else 0
			return count
		_:
			return int(run.results[0]) if not run.results.is_empty() and int(run.results[0]) > 0 else 0


## Pontos de cada estrela do treino: `level` 1 é o truque novo; quem já sabe treina mais rápido.
static func lesson_cuts(level: int) -> Array:
	var all: Array = data().lesson.star_points
	return all[clampi(level, 1, all.size()) - 1]


class Run extends RefCounted:
	var plan: Dictionary
	var d: Dictionary
	var mode: String
	var level: int
	var tick := 0
	var time := 0.0
	var time_left := -1.0
	var act := 0
	var score := 0
	var chain := 0
	var mult := 1.0
	var done := false
	var discs: Array[Dictionary] = []
	var butterfly := {"on": false, "x": 0.0, "y": 0.0, "state": "off", "t": 0.0}
	var hen := {"on": false, "x": 0.0, "y": 0.0, "state": "off", "t": 0.0, "side": 1.0}
	var dark := false
	var wish: Dictionary = {}
	var crowd := 0
	var counts := {"perfect": 0, "chain": 0, "gold": 0, "wish": 0, "stay": 0, "shoo": 0, "cat": 0, "hits": 0, "missed": 0}
	var results: Array[int] = []
	var card := 0
	var events: Array[Dictionary] = []
	## Traço do dedo agora (em `u`), para a tela desenhar faíscas.
	var stroke := PackedVector2Array()

	var _rng := RandomNumberGenerator.new()
	var _queue: Array = []
	var _inputs: Array = []
	var _finger := false
	var _pos := Vector2.ZERO
	var _stale := false
	var _anchor := Vector2.ZERO
	var _target := -1  # id do disco que o traço está pintando
	## O traço começou antes deste desenho aparecer (o dedo não levantou).
	var _glued := false
	var _trackers: Array = []
	var _history: Array = []  # traços anteriores (para o "duas vezes para cima" antigo)
	var _stroke_t0 := 0.0
	var _next_at := 0.0
	var _serial := 0
	var _spawned := 0
	var _in_act := 0
	var _since_gold := 0
	var _gesture_run := 0      # gestos seguidos desde a última jogada especial
	var _last_special := ""
	var _corner := -1          # canto do último gatinho
	var _picked: Array[String] = []
	var _last_shape := ""  # desenho do gesto anterior
	var _taught: Array = []
	var _spent := 0.0          # treino: segundos gastos (o relógio espera enquanto algo é ensinado)
	var _recent: Array[String] = []  # treino: últimos desenhos, para não repetir
	var _tries := 0            # treino: tentativas do truque novo

	func _init(plan_data: Dictionary) -> void:
		plan = plan_data
		d = TrickPlay.data()
		if str(plan.mode) == "show":
			# No palco o Tiro é menor: o focinho (onde a borboleta pousa) e o corpo ficam mais embaixo.
			d = d.duplicate()
			d.butterfly = (d.butterfly as Dictionary).merged(d.butterfly.show, true)
		mode = str(plan.mode)
		level = int(plan.level)
		_rng.seed = int(plan.seed) * 7919 + 104729
		match mode:
			"lesson":
				results.append(-1)
				_next_at = float(d.lesson.start)
				for part: Dictionary in d.lesson.parts:
					time_left = maxf(time_left, 0.0) + float(part.seconds)
			"show":
				_next_at = float(d.show.start)
				time_left = float(d.show.act_seconds) * 2.0 + float(d.show.final_seconds)
			_:
				results.append(-1)
				time_left = float(plan.limit)

	# ---- entradas ----

	func finger_down(pos: Vector2) -> void:
		_queue.append([TrickPlay.INPUT_DOWN, pos.round()])

	func finger_move(pos: Vector2) -> void:
		var rounded := pos.round()
		if not _queue.is_empty() and int(_queue[-1][0]) == TrickPlay.INPUT_MOVE:
			_queue[-1][1] = rounded
		else:
			_queue.append([TrickPlay.INPUT_MOVE, rounded])

	func finger_up(pos: Vector2) -> void:
		_queue.append([TrickPlay.INPUT_UP, pos.round()])

	func report() -> Dictionary:
		var out: Array = []
		for value in results:
			out.append(value)
		return {"inputs": _inputs.duplicate(true), "steps": tick, "done": done, "score": score, "results": out,
				"counts": counts.duplicate()}

	func step() -> void:
		if done:
			return
		var queued := _queue
		_queue = []
		for entry: Array in queued:
			var kind := int(entry[0])
			var pos: Vector2 = entry[1]
			if kind == TrickPlay.INPUT_MOVE and (not _finger or pos.distance_to(_pos) < 1.0):
				continue
			_inputs.append([tick, kind, int(pos.x), int(pos.y)])
			match kind:
				TrickPlay.INPUT_DOWN:
					_down(pos)
				TrickPlay.INPUT_MOVE:
					_move(pos)
				_:
					_up(pos)
			if done:
				break
		tick += 1
		time = tick * TrickPlay.STEP
		if done:
			return
		_clock()
		if done:
			return
		_critters()
		_update_discs()
		if not done and time >= _next_at and not _any_active():
			_spawn()
		if tick >= TrickPlay.MAX_STEPS:
			_finish()

	# ---- relógio ----

	func _clock() -> void:
		if mode == "single":
			time_left = maxf(0.0, float(plan.limit) - time)
			if time_left <= 0.0:
				results[0] = 0
				_finish()
			return
		if mode == "lesson":
			_lesson_clock()
			return
		var length := float(d.show.act_seconds)
		var total := length * 2.0 + float(d.show.final_seconds)
		time_left = maxf(0.0, total - time)
		if time_left <= 0.0:
			for disc in discs:
				if _active(disc):
					_close(disc, "out")
			_finish()
			return
		var now := 2 if time >= length * 2.0 else (1 if time >= length else 0)
		if now != act:
			act = now
			_in_act = 0
			events.append({"type": "act", "n": act})
			if act == 2:
				events.append({"type": "finale"})
		var shade := false
		if bool(TrickPlay.level_cfg(level).get("dark", false)) and act < 2:
			var t := time - act * length
			shade = t >= float(d.dark.from) and t < float(d.dark.from) + float(d.dark.seconds)
		if shade != dark:
			dark = shade
			events.append({"type": "dark_on" if dark else "dark_off"})

	## O relógio do treino só anda com o jogo andando: a primeira vez de cada coisa espera a pessoa.
	func _lesson_clock() -> void:
		for disc in discs:
			if _active(disc) and disc.waiting:
				return
		_spent += TrickPlay.STEP
		var total := 0.0
		var now := -1
		for part: Dictionary in d.lesson.parts:
			if _spent >= total:
				now += 1
			total += float(part.seconds)
		time_left = maxf(0.0, total - _spent)
		if time_left <= 0.0:
			for disc in discs:
				if _active(disc):
					_close(disc, "out")
			_finish()
			return
		if now != act:
			act = now
			_in_act = 0
			events.append({"type": "act", "n": act})
			if act == (d.lesson.parts as Array).size() - 1:
				events.append({"type": "finale"})

	func _finish() -> void:
		if mode == "lesson" and not results.is_empty() and results[-1] < 0:
			results.pop_back()
		done = true
		butterfly.on = false
		hen.on = false
		dark = false
		events.append({"type": "done"})

	# ---- discos ----

	func _active(disc: Dictionary) -> bool:
		return str(disc.state) == "in" or str(disc.state) == "live"

	func _any_active() -> bool:
		for disc in discs:
			if _active(disc):
				return true
		return false

	func _disc(id: int) -> Dictionary:
		for disc in discs:
			if int(disc.id) == id:
				return disc
		return {}

	## Tamanho do desenho: a seta tem de caber dentro do anel (o par e a dobradinha desenham um pouco menor).
	func _size_of(kind: String, gesture: String, r: float) -> float:
		var draw := float(d.disc.draw)
		if r <= float(d.disc.pair_r):
			draw = float(d.disc.draw_pair)
		elif kind == "double":
			draw = float(d.disc.draw_double)
		elif gesture.ends_with("_spiral"):
			draw = float(d.disc.draw_spiral)
		return TrickPlay.fit_size(r * draw, TrickPlay.path(gesture))

	func _reshape(disc: Dictionary, gesture: String) -> void:
		disc.gesture = gesture
		disc.path = TrickPlay.path(gesture)
		disc.size = _size_of(str(disc.kind), gesture, float(disc.r))

	## Desenhos do truque além do de sempre.
	func _other_shapes(trick: String) -> Array:
		var def := TrickPlay.trick_def(trick)
		return (def.get("shapes", []) as Array).filter(func(g: Variant) -> bool: return str(g) != str(def.gesture))

	func _make(kind: String, trick: String, x: float, r: float, gesture: String = "") -> Dictionary:
		_serial += 1
		var def := TrickPlay.trick_def(trick)
		var shape := str(def.gesture) if gesture == "" else gesture
		var trail := TrickPlay.path(shape)
		return {"id": _serial, "kind": kind, "trick": trick, "tricks": [trick], "gesture": shape, "x": x,
				"y": float(d.disc.y), "r": r, "size": _size_of(kind, shape, r), "born": time, "left": 1.0, "timed": true,
				"progress": 0.0, "locked": "", "hidden": false, "requested": false, "gold": false, "hold": 0.0,
				"state": "in", "path": trail, "mid": -1, "half": false, "memory": false, "vx": 0.0, "home": x,
				"duration": 0.0, "used": 0.0, "strokes": 0, "floor": 0, "waiting": false, "gone": 0.0, "card": -1,
				"need": 1, "made": 0.0, "targets": [], "cross": false}

	## Disco de uma jogada de toque (sem truque nem trilha).
	func _make_touch(kind: String) -> Dictionary:
		var cfg: Dictionary = d[kind]
		var disc := _make(kind, "sit", 0.0, float(cfg.r))
		disc.trick = ""
		disc.tricks = []
		disc.gesture = ""
		disc.path = PackedVector2Array()
		disc.size = 0.0
		return disc

	## `hops` = quantas vezes o gatinho pula antes de ser pego (0 toques a mais = pego no primeiro).
	func _setup_touch(disc: Dictionary, final: bool) -> void:
		match str(disc.kind):
			"tap":
				disc.need = 3 if level >= int(d.tap.three_from) else (2 if level >= int(d.tap.two_from) else 1)
				if mode == "lesson":
					disc.need = act + 1
				elif mode != "show":
					disc.need = 1
			"rub":
				disc.need = float(d.rub.need)
			"pops":
				var count := 5 if level >= int(d.pops.five_from) else (4 if level >= int(d.pops.four_from) else 3)
				if mode == "lesson":
					count = 3 + act
				disc.need = count
				var targets: Array = []
				for spot: Array in d.pops.spots[str(count)]:
					var at := Vector2(float(spot[0]), float(disc.y) + float(spot[1]))
					targets.append({"x": at.x, "y": at.y, "home_x": at.x, "home_y": at.y, "popped": false})
				disc.targets = targets

	## Gatinho num canto; `cross` = atravessa correndo (um toque só).
	func _setup_cat(disc: Dictionary, hops: int, cross: bool) -> void:
		disc.cross = cross
		if cross:
			var side := 1.0 if _rng.randi_range(0, 1) == 0 else -1.0
			disc.need = 1
			disc.x = float(d.cat.from_x) * side
			disc.y = float(d.cat.cross_y)
			disc.vx = -2.0 * float(d.cat.from_x) * side / maxf(0.1, float(disc.duration))
			return
		disc.need = hops + 1
		_hop(disc)

	## Outro canto, nunca o mesmo duas vezes seguidas.
	func _hop(disc: Dictionary) -> void:
		var corners: Array = d.cat.corners
		var pick := _rng.randi_range(0, corners.size() - 1)
		if _corner >= 0:
			pick = _rng.randi_range(0, corners.size() - 2)
			if pick >= _corner:
				pick += 1
		_corner = pick
		disc.x = float(corners[pick][0])
		disc.y = float(corners[pick][1])
		disc.home = disc.x

	func _spawn() -> void:
		var made: Array[Dictionary] = []
		match mode:
			"lesson":
				made = _spawn_lesson()
			"show":
				made = _spawn_show()
			_:
				var disc := _make("trick", str(plan.trick), 0.0, float(d.disc.r), str(plan.get("gesture", "")))
				disc.timed = false
				made = [disc]
		_history.clear()
		for disc in made:
			discs.append(disc)
			events.append({"type": "spawn", "disc": disc.id, "trick": disc.trick, "tricks": disc.tricks, "kind": disc.kind})
		if _finger:
			_stale = true
			_anchor = _pos
			_target = -1

	## Treino: desenhos diferentes e jogadas de toque desde o começo, cada parte mais rápida que a outra.
	func _spawn_lesson() -> Array[Dictionary]:
		var rules: Dictionary = d.lesson
		var part: Dictionary = (rules.parts as Array)[act]
		var cfg := part.duplicate()
		if bool(plan.first_ever):
			for kind: String in rules.first_skip:
				cfg.erase(kind)
		var final := act == (rules.parts as Array).size() - 1
		var forced := _gesture_run >= int(rules.max_plain)
		var kind := "trick"
		if _spawned == 1:
			kind = "tap"  # logo depois do primeiro desenho, um toque: cada jogada é diferente da outra
		elif _spawned > 1:
			kind = _pick_kind(cfg, false, (plan.tricks as Array).size(), forced)
		var pace: Array = rules.pace
		var duration := float(part.ring) * float(pace[clampi(level, 1, pace.size()) - 1])
		var made: Array[Dictionary] = []
		if TrickPlay.SPECIALS.has(kind):
			_gesture_run = 0
			_last_special = kind
		else:
			_gesture_run += 1
		if TrickPlay.TOUCH_KINDS.has(kind):
			var touch := _make_touch(kind)
			touch.duration = duration * float((d[kind] as Dictionary).ring)
			_setup_touch(touch, final)
			if kind == "cat":
				var teaching: bool = (plan.teach as Array).has("cat") and not _taught.has("cat")
				var cross := final and not teaching
				var hops := 0 if teaching else 1
				if not cross:
					touch.duration = float(touch.duration) * (1.0 + float(d.cat.per_hop) * hops)
				_setup_cat(touch, hops, cross)
			made.append(touch)
		else:
			made.append(_lesson_drawing(kind, part, duration))
		made[0].card = card
		_teach(made)
		if _spawned == 0 and bool(plan.fresh):
			made[0].waiting = true
		_spawned += 1
		_in_act += 1
		return made

	## Um desenho do treino: uma figura, o gesto do truque, dois emendados ou o "Fica!".
	func _lesson_drawing(kind: String, part: Dictionary, duration: float) -> Dictionary:
		var rules: Dictionary = d.lesson
		var tricks: Array = plan.tricks
		var trick := str(plan.trick)
		if tricks.size() > 1 and _rng.randf() >= float(rules.own):
			trick = str(tricks[_rng.randi_range(1, tricks.size() - 1)])
		var gold := false
		_since_gold += 1
		if kind == "trick" and _spawned > 2 and _since_gold >= 4 and _rng.randf() < float(part.get("gold", 0.0)):
			gold = true
			_since_gold = 0
		var disc := _make("gold" if gold else kind, trick, 0.0, float(d.disc.gold_r if gold else d.disc.r))
		disc.gold = gold
		if kind == "double":
			var others := tricks.filter(func(id: String) -> bool: return id != trick)
			var second := str(others[_rng.randi_range(0, others.size() - 1)])
			var joined := TrickPlay.compose(str(disc.gesture), str(TrickPlay.trick_def(second).gesture))
			disc.tricks = [trick, second]
			disc.path = joined.path
			disc.size = TrickPlay.fit_size(float(disc.r) * float(d.disc.draw_double), joined.path)
			disc.mid = joined.mid
		elif kind != "stay":
			_reshape(disc, _lesson_shape(trick, part))
		disc.duration = duration * _length_factor(disc)
		if _spawned > 0:
			var jitter := float(d.disc.jitter)
			disc.x = roundf(_rng.randf_range(-jitter, jitter))
			disc.y = float(d.disc.y) + roundf(_rng.randf_range(-jitter, jitter))
			disc.home = disc.x
		if kind == "trick" and not bool(plan.first_ever) and _spawned > 2 and not butterfly.on \
				and _rng.randf() < float(part.get("butterfly", 0.0)):
			_land(disc)
		return disc

	## Nunca um dos três últimos desenhos. O segundo de um truque novo é sempre o gesto dele.
	func _lesson_shape(trick: String, part: Dictionary) -> String:
		var own: Array = TrickPlay.trick_def(trick).get("shapes", [])
		var from: Array = own if _rng.randf() < float(d.lesson.own_shape) else (part.shapes as Array)
		if bool(plan.fresh) and _tries == 1:
			from = [TrickPlay.trick_def(trick).gesture]
		var free := from.filter(func(g: Variant) -> bool: return not _recent.has(str(g)))
		if free.is_empty():
			free = (part.shapes as Array).filter(func(g: Variant) -> bool: return not _recent.has(str(g)))
		var shape := str(free[_rng.randi_range(0, free.size() - 1)])
		_recent.append(shape)
		if _recent.size() > 3:
			_recent.pop_front()
		return shape

	## Desenho comprido ganha mais tempo; risco curto, menos.
	func _length_factor(disc: Dictionary) -> float:
		if str(disc.kind) == "stay":
			return 1.0
		var long := RULES.path_length(disc.path) * float(disc.size) / (float(d.disc.r) * float(d.disc.draw))
		return clampf(float(d.lesson.length[0]) + long * float(d.lesson.length[1]), 0.8, float(d.lesson.length[2]))

	## Sorteia o que vem: gesto ("trick"), par, dobradinha ou uma especial. `forced` = já vieram gestos demais.
	func _pick_kind(cfg: Dictionary, final: bool, tricks: int, forced: bool) -> String:
		var weights: Array = []
		var all := 0.0
		for kind: String in (d.show.final_kinds if final else TrickPlay.SPECIALS):
			var weight := float(cfg.get(kind, 0.0))
			all += weight
			if weight > 0.0 and kind != _last_special:
				weights.append([kind, weight])
		var open := 0.0
		for entry: Array in weights:
			open += float(entry[1])
		if weights.is_empty():
			all = 0.0
			if forced:
				weights = [[_last_special, 1.0]]
				open = 1.0
		var double := 0.0 if final or tricks < 2 else float(cfg.get("double", 0.0))
		var pair := float(cfg.get("pair", 0.0)) if tricks >= 2 else 0.0
		var roll := _rng.randf()
		if forced:
			roll *= open
		elif roll >= all:
			if roll < all + double:
				return "double"
			return "pair" if roll < all + double + pair else "trick"
		else:
			roll *= open / all
		for entry: Array in weights:
			roll -= float(entry[1])
			if roll < 0.0:
				return str(entry[0])
		return str((weights.back() as Array)[0]) if not weights.is_empty() else "trick"

	func _spawn_show() -> Array[Dictionary]:
		var cfg := TrickPlay.level_cfg(level)
		var final := act == 2
		var plain := _in_act < int(d.show.first_plain)
		var tricks: Array = plan.tricks
		var forced := _gesture_run >= int(d.show.max_plain)
		var kind := "trick"
		if forced or not plain:
			kind = _pick_kind(cfg, final, tricks.size(), forced)
		var duration := float(cfg.ring) * (float(d.show.final_ring) if final else 1.0) \
				* (float(d.dark.ring) if dark else 1.0)
		var gold := false
		_since_gold += 1
		if kind == "trick" and not plain and _since_gold >= 6 and (_rng.randf() < 0.3 or _since_gold >= 11):
			gold = true
			_since_gold = 0
		if TrickPlay.SPECIALS.has(kind):
			_gesture_run = 0
			_last_special = kind
		else:
			_gesture_run += 1
		var made: Array[Dictionary] = []
		if TrickPlay.TOUCH_KINDS.has(kind):
			var touch := _make_touch(kind)
			touch.duration = duration * float((d[kind] as Dictionary).ring)
			_setup_touch(touch, final)
			made.append(touch)
			wish = {}
			if kind == "cat":
				var teaching: bool = (plan.teach as Array).has("cat") and not _taught.has("cat")
				var cross := not final and not teaching and level >= int(d.cat.cross_from) and _rng.randf() < float(d.cat.cross)
				var hops := 1 if final else _rng.randi_range(1, int(d.cat.max_hops if level >= int(d.cat.more_from) else d.cat.few_hops))
				if not cross:
					# Cada pulo a mais ganha um pouco de tempo: dá para alcançar em qualquer nível.
					touch.duration = float(touch.duration) * (1.0 + float(d.cat.per_hop) * hops)
				_setup_cat(touch, hops, cross)
			_teach(made)
			_spawned += 1
			_in_act += 1
			return made
		var first := _pick_trick(tricks, "")
		if kind == "pair":
			var second := _pick_trick(tricks, first)
			var wanted := _rng.randi_range(0, 1)
			for i in 2:
				var side := float(d.disc.pair_x) * (-1.0 if i == 0 else 1.0)
				made.append(_make("trick", first if i == 0 else second, side, float(d.disc.pair_r)))
			made[wanted].requested = true
			wish = {"who": "bloblo" if _rng.randi_range(0, 1) == 0 else "lais", "trick": made[wanted].trick,
					"disc": made[wanted].id}
		else:
			var disc := _make("gold" if gold else kind, first, 0.0, float(d.disc.gold_r if gold else d.disc.r))
			disc.gold = gold
			if kind == "double":
				var second := _pick_trick(tricks, first)
				var joined := TrickPlay.compose(str(disc.gesture), str(TrickPlay.trick_def(second).gesture))
				disc.tricks = [first, second]
				disc.path = joined.path
				disc.size = TrickPlay.fit_size(float(disc.r) * float(d.disc.draw_double), joined.path)
				disc.mid = joined.mid
			made.append(disc)
			wish = {}
		var memory := not plain and not final and (kind == "trick") and not gold \
				and _rng.randf() < float(cfg.get("memory", 0.0))
		var moving := not plain and not final and made.size() == 1 and _rng.randf() < float(cfg.get("drift", 0.0))
		for disc in made:
			disc.duration = duration
			match str(disc.kind):
				"double":
					disc.duration = duration * 1.6
			if memory:
				disc.memory = true
			if moving:
				disc.vx = float(d.drift.speed) * (1.0 if _rng.randi_range(0, 1) == 0 else -1.0)
		if not plain and not final:
			var butterfly_chance := float(cfg.get("butterfly", 0.0))
			var hen_chance := float(cfg.get("hen", 0.0))
			var visit := _rng.randf()
			if not butterfly.on and not hen.on and kind != "stay":
				if visit < butterfly_chance:
					for disc in made:
						_land(disc)
				elif visit < butterfly_chance + hen_chance:
					_invade(made)
		_teach(made)
		# O mesmo truque com outro desenho (metade das vezes o de sempre), nunca o mesmo desenho duas vezes seguidas.
		if made.size() == 1:
			var disc := made[0]
			var other := _rng.randf() >= float(d.show.base_shape) or str(disc.gesture) == _last_shape
			if str(disc.kind) == "trick" and not disc.gold and not disc.memory and not disc.waiting and other:
				var shapes := _other_shapes(str(disc.trick)).filter(func(g: Variant) -> bool: return str(g) != _last_shape)
				if not shapes.is_empty():
					_reshape(disc, str(shapes[_rng.randi_range(0, shapes.size() - 1)]))
			if str(disc.kind) in ["trick", "gold"]:
				_last_shape = str(disc.gesture)
		_spawned += 1
		_in_act += 1
		return made

	## Na primeira vez de cada novidade (lista `teach` do plano) o anel espera parado.
	func _teach(made: Array[Dictionary]) -> void:
		var found := ""
		for disc in made:
			for news: Array in [["butterfly", disc.locked == "butterfly"], ["hen", disc.locked == "hen"],
					["pair", disc.requested], ["stay", disc.kind == "stay"], ["double", disc.kind == "double"],
					["memory", disc.memory], ["tap", disc.kind == "tap"], ["cat", disc.kind == "cat"],
					["rub", disc.kind == "rub"], ["pops", disc.kind == "pops"]]:
				if news[1] and (plan.teach as Array).has(news[0]) and not _taught.has(news[0]):
					found = news[0]
		if found == "":
			return
		_taught.append(found)
		for disc in made:
			disc.waiting = true
		events.append({"type": "teach", "kind": found})

	## Sorteia o truque: nunca três iguais seguidos e, com 3+ truques, 3 diferentes a cada 6.
	func _pick_trick(tricks: Array, avoid: String) -> String:
		var options: Array = []
		for id: String in tricks:
			if id == avoid:
				continue
			var n := _picked.size()
			if n >= 2 and _picked[n - 1] == id and _picked[n - 2] == id:
				continue
			if tricks.size() >= 3 and n >= 3:
				var window := _picked.slice(maxi(0, n - 5))
				window.append(id)
				var distinct := {}
				for other in window:
					distinct[other] = true
				# Faltam vagas na janela de 6 para chegar a 3 diferentes?
				if 3 - distinct.size() > 6 - window.size():
					continue
			options.append(id)
		if options.is_empty():
			options = tricks.filter(func(id: String) -> bool: return id != avoid)
		if options.is_empty():
			options = tricks
		var chosen := str(options[_rng.randi_range(0, options.size() - 1)])
		_picked.append(chosen)
		return chosen

	# ---- borboleta e galinha ----

	func _land(disc: Dictionary) -> void:
		disc.locked = "butterfly"
		if butterfly.on:
			return
		butterfly = {"on": true, "x": float(d.butterfly.x), "y": float(d.butterfly.y), "state": "sit", "t": 0.0}
		events.append({"type": "butterfly_land"})

	func _invade(made: Array[Dictionary]) -> void:
		var side := 1.0 if _rng.randi_range(0, 1) == 0 else -1.0
		hen = {"on": true, "x": float(d.hen.from_x) * side, "y": float(d.hen.y), "state": "walk", "t": 0.0, "side": side}
		for disc in made:
			disc.locked = "hen"
		events.append({"type": "hen_enter"})

	func _critters() -> void:
		if butterfly.on:
			butterfly.t += TrickPlay.STEP
			if butterfly.t >= float(d.butterfly.lesson_leave if mode == "lesson" else d.butterfly.leave):
				_clear_visit("butterfly", false)
		if hen.on:
			hen.t += TrickPlay.STEP
			var walk := minf(1.0, float(hen.t) / float(d.hen.walk))
			hen.x = float(d.hen.from_x) * float(hen.side) * (1.0 - walk)
			hen.state = "walk" if walk < 1.0 else "stand"
			if hen.t >= float(d.hen.walk) + float(d.hen.stay):
				_clear_visit("hen", false)

	func _clear_visit(who: String, shooed: bool) -> void:
		if who == "butterfly":
			butterfly.on = false
			butterfly.state = "off"
		else:
			hen.on = false
			hen.state = "off"
		for disc in discs:
			if str(disc.locked) == who:
				disc.locked = ""
		if shooed:
			counts.shoo += 1
			events.append({"type": "shoo", "who": who})
		else:
			events.append({"type": "leave", "who": who})

	func _try_shoo(pos: Vector2) -> bool:
		if butterfly.on:
			if pos.distance_to(Vector2(butterfly.x, butterfly.y)) <= float(d.butterfly.reach) \
					or pos.distance_to(Vector2(0.0, float(d.butterfly.tiro_y))) <= float(d.butterfly.tiro_reach):
				_clear_visit("butterfly", true)
				return true
		if hen.on and pos.distance_to(Vector2(hen.x, hen.y)) <= float(d.hen.reach):
			_clear_visit("hen", true)
			return true
		return false

	# ---- dedo ----

	func _down(pos: Vector2) -> void:
		if _finger:
			_up(_pos)
		_finger = true
		_pos = pos
		_stale = false
		_target = -1
		_glued = false
		stroke = PackedVector2Array([pos])
		_stroke_t0 = time
		if _try_shoo(pos):
			_finger = false  # o toque que espanta não começa traço
			stroke = PackedVector2Array()
			return
		var touch := _touch_disc()
		if not touch.is_empty():
			_touch_down(touch, pos)
			return
		_engage(pos)

	func _move(pos: Vector2) -> void:
		var from := _pos
		_pos = pos
		if _stale:
			if pos.distance_to(_anchor) < float(d.paint.stale_move):
				return
			_stale = false
			stroke = PackedVector2Array([_anchor])
			_stroke_t0 = time
			from = _anchor
			_engage(_anchor)
			_glued = _target >= 0
		elif stroke.is_empty():
			return
		stroke.append(pos)
		var touch := _touch_disc()
		if not touch.is_empty():
			_touch_move(touch, from, pos)
			return
		if _target < 0:
			if _any_active():
				_engage(stroke[0])
				_glued = _target >= 0
			if _target < 0:
				return
		var disc := _disc(_target)
		if disc.is_empty() or not _active(disc) or str(disc.locked) == "butterfly" or str(disc.kind) == "stay":
			return
		var pieces := maxi(1, ceili(from.distance_to(pos) / 6.0))
		var before := float(disc.progress)
		for i in pieces:
			_paint(disc, from.lerp(pos, (i + 1) / float(pieces)))
			if not _active(disc):
				return
		if float(disc.progress) > before:
			events.append({"type": "paint", "disc": disc.id, "progress": disc.progress})

	## A jogada de toque na tela agora (nunca vem junto de outro disco).
	func _touch_disc() -> Dictionary:
		for disc in discs:
			if _active(disc) and TrickPlay.TOUCH_KINDS.has(str(disc.kind)):
				return disc
		return {}

	## Toque fora não pune nem conta erro.
	func _touch_down(disc: Dictionary, pos: Vector2) -> void:
		var center := Vector2(disc.x, disc.y)
		match str(disc.kind):
			"tap":
				if pos.distance_to(center) > float(disc.r) + float(d.tap.reach):
					return
				disc.made += 1.0
				disc.progress = float(disc.made) / float(disc.need)
				events.append({"type": "tap", "disc": disc.id, "n": int(disc.made)})
				if disc.made >= float(disc.need):
					_hit(disc, true)
			"cat":
				if pos.distance_to(center) > float(d.cat.reach):
					return
				disc.made += 1.0
				if disc.made >= float(disc.need):
					events.append({"type": "cat_caught", "disc": disc.id, "x": disc.x, "y": disc.y})
					_hit(disc, true)
					return
				var from := center
				_hop(disc)
				events.append({"type": "cat_hop", "disc": disc.id, "x": disc.x, "y": disc.y, "from_x": from.x, "from_y": from.y})
			"pops":
				_pop_along(disc, pos, pos)

	func _touch_move(disc: Dictionary, from: Vector2, pos: Vector2) -> void:
		match str(disc.kind):
			"pops":
				_pop_along(disc, from, pos)
			"rub":
				var center := Vector2(disc.x, disc.y)
				var reach := float(disc.r) + float(d.rub.reach)
				var pieces := maxi(1, ceili(from.distance_to(pos) / 6.0))
				var step := from.distance_to(pos) / pieces
				var before := float(disc.made)
				for i in pieces:
					if from.lerp(pos, (i + 0.5) / pieces).distance_to(center) <= reach:
						disc.made += step
				if disc.made <= before:
					return
				disc.progress = minf(1.0, float(disc.made) / float(disc.need))
				events.append({"type": "rub", "disc": disc.id, "progress": disc.progress})
				if disc.made >= float(disc.need):
					_hit(disc, true)

	## Estoura toda bolha que o dedo atravessou (o trecho entre dois pontos, não só o ponto).
	func _pop_along(disc: Dictionary, from: Vector2, to: Vector2) -> void:
		var targets: Array = disc.targets
		for i in targets.size():
			var target: Dictionary = targets[i]
			if target.popped:
				continue
			var at := Vector2(float(target.x), float(target.y))
			var near := from if from == to else Geometry2D.get_closest_point_to_segment(at, from, to)
			if near.distance_to(at) > float(d.pops.reach):
				continue
			target.popped = true
			disc.made += 1.0
			disc.progress = float(disc.made) / float(disc.need)
			events.append({"type": "pop_one", "disc": disc.id, "i": i, "x": at.x, "y": at.y})
		if disc.made >= float(disc.need):
			_hit(disc, true)

	## Escolhe o disco mais perto do encosto e prepara os rastreadores da pintura.
	func _engage(pos: Vector2) -> void:
		var best: Dictionary = {}
		var near := INF
		for disc in discs:
			if not _active(disc) or TrickPlay.TOUCH_KINDS.has(str(disc.kind)):
				continue
			var distance := pos.distance_to(Vector2(disc.x, disc.y))
			if distance < near:
				near = distance
				best = disc
		if best.is_empty():
			return
		if str(best.kind) == "stay":
			if near <= float(best.r) + float(d.stay.reach) and str(best.locked) != "butterfly":
				_target = best.id
				events.append({"type": "stay_start", "disc": best.id})
			return
		_target = best.id
		var trail: PackedVector2Array = best.path
		var size := float(best.size)
		var start := int(best.floor)
		var paw := Vector2(best.x, best.y) + trail[start] * size
		# Relativo ao encosto; perto da patinha vale também por cima da trilha desenhada.
		_trackers = [{"origin": pos - trail[start] * size, "at": start, "start": start, "from": 0}]
		if pos.distance_to(paw) <= float(d.paint.near_paw):
			_trackers.append({"origin": Vector2(best.x, best.y), "at": start, "start": start, "from": 0})
		best.progress = start / float(trail.size() - 1)
		if str(best.locked) != "butterfly":
			events.append({"type": "paint_start", "disc": best.id})

	func _paint(disc: Dictionary, point: Vector2) -> void:
		var trail: PackedVector2Array = disc.path
		var size := float(disc.size)
		var tolerance := float(d.lesson.tolerance if mode != "show" else TrickPlay.level_cfg(level).tolerance)
		var window := ceili(trail.size() * float(d.paint.window) * (0.6 if disc.kind == "double" else 1.0))
		var last := trail.size() - 1
		# Quem chega de outro desenho sem levantar o dedo começa a valer ao passar pela patinha.
		if _glued:
			var begin := int((_trackers[0] as Dictionary).start)
			var home := Vector2(disc.x, disc.y)
			if point.distance_to(home + trail[begin] * size) <= float(d.paint.near_paw) * 0.5:
				_trackers.append({"origin": home, "at": begin, "start": begin, "from": stroke.size() - 1})
				_glued = false
		var best := -1
		for tracker: Dictionary in _trackers:
			var local: Vector2 = (point - (tracker.origin as Vector2)) / size
			var near := tolerance / size
			var found := -1
			for i in range(int(tracker.at), mini(last, int(tracker.at) + window) + 1):
				var distance := local.distance_to(trail[i])
				if distance <= near:
					near = distance
					found = i
			if found > int(tracker.at):
				tracker.at = found
			# De volta ao começo (quem recua para pegar impulso): a forma conta a partir daqui.
			if int(tracker.at) <= int(tracker.start) + 1 and local.distance_to(trail[int(tracker.start)]) <= 14.0 / size:
				tracker.from = stroke.size() - 1
			if best < 0 or int(tracker.at) > int((_trackers[best] as Dictionary).at):
				best = _trackers.find(tracker)
		var lead: Dictionary = _trackers[best]
		var progress := int(lead.at) / float(last)
		if progress > float(disc.progress):
			disc.progress = progress
		if disc.kind == "double" and not disc.half and int(lead.at) >= int(disc.mid):
			_half(disc)
		for tracker: Dictionary in _trackers:
			if int(tracker.at) / float(last) >= float(d.paint.complete) \
					and _fits(stroke.slice(int(tracker.from)), trail.slice(int(tracker.start), int(tracker.at) + 1), float(d.paint.live_fit)):
				_hit(disc, disc.strokes == 0)
				return

	func _half(disc: Dictionary) -> void:
		disc.half = true
		disc.floor = disc.mid
		events.append({"type": "half", "disc": disc.id, "trick": (disc.tricks as Array)[0]})

	func _fits(points: PackedVector2Array, template: PackedVector2Array, limit: float) -> bool:
		if points.size() < 2 or template.size() < 2:
			return false
		var box := Rect2(points[0], Vector2.ZERO)
		for p in points:
			box = box.expand(p)
		if maxf(box.size.x, box.size.y) < float(d.paint.min_size):
			return false
		return RULES.shape_score(points, template, deg_to_rad(float(d.paint.max_turn_deg))) <= limit

	## Conferência da forma do traço inteiro contra um disco: 0 = não é, 1 = metade da dobradinha, 2 = fechou.
	func _check(disc: Dictionary, points: PackedVector2Array) -> int:
		var trail: PackedVector2Array = disc.path
		var limit := float(d.paint.release_fit)
		# Menor que isto não é "desenho pequeno": é quem soltou no meio do caminho.
		var least := RULES.path_length(points) / (float(disc.size) * float(d.paint.release_size))
		if _fits(points, trail, limit) and least >= RULES.path_length(trail):
			return 2
		if disc.kind == "double":
			var second := TrickPlay.path(str(TrickPlay.trick_def((disc.tricks as Array)[1]).gesture))
			var part := second if disc.half else TrickPlay.path(str(disc.gesture))
			if least * 1.6 < RULES.path_length(part) or not _fits(points, part, limit):
				return 0
			return 2 if disc.half else 1
		return 0

	func _up(_at: Vector2) -> void:
		if not _finger:
			return
		_finger = false
		var drawn := stroke
		var retaken := 0
		for tracker: Dictionary in _trackers:
			retaken = maxi(retaken, int(tracker.from))
		stroke = PackedVector2Array()
		var target := _target
		_target = -1
		if target < 0:
			retaken = 0
		if _stale:
			_stale = false
			return
		var disc := _disc(target)
		if disc.is_empty() or not _active(disc) or str(disc.locked) == "butterfly":
			return
		if disc.kind == "stay":
			if float(disc.hold) < 1.0:
				_close(disc, "out")
				events.append({"type": "stay_eat", "disc": disc.id})
				_advance()
			return
		if RULES.path_length(drawn) < RULES.TAP_LENGTH:
			return
		_history.append({"points": drawn, "t0": _stroke_t0, "t1": time})
		if _history.size() > 2:
			_history.pop_front()
		var verdict := _check(disc, drawn)
		if verdict == 0 and retaken > 0 and retaken < drawn.size() - 1:
			verdict = _check(disc, drawn.slice(retaken))
		if verdict == 2:
			_hit(disc, disc.strokes == 0)
			return
		if verdict == 1:
			_half(disc)
			disc.strokes += 1
			disc.progress = int(disc.mid) / float((disc.path as PackedVector2Array).size() - 1)
			return
		# Pula à moda antiga: dois deslizes curtos para cima.
		if str(disc.gesture) == "double_up" and disc.kind != "double" and RULES.matches("double_up", _history):
			_hit(disc, false)
			return
		# Com dois discos, o desenho pode ser o do outro.
		for other in discs:
			if _active(other) and int(other.id) != int(disc.id) and other.kind != "stay" and _check(other, drawn) == 2:
				disc.progress = 0.0
				_hit(other, other.strokes == 0)
				return
		disc.strokes += 1
		if float(disc.progress) - int(disc.floor) / float((disc.path as PackedVector2Array).size() - 1) \
				< float(d.paint.wrong_below):
			events.append({"type": "wrong", "disc": disc.id})
		events.append({"type": "drain", "disc": disc.id})

	# ---- andamento dos discos ----

	func _update_discs() -> void:
		for i in range(discs.size() - 1, -1, -1):
			var disc := discs[i]
			if done:
				return
			if not _active(disc):
				disc.gone += TrickPlay.STEP
				if disc.gone >= float(d.disc.out_seconds):
					discs.remove_at(i)
				continue
			if str(disc.state) == "in" and time - float(disc.born) >= float(d.disc.in_seconds):
				disc.state = "live"
			if disc.cross:
				disc.x += float(disc.vx) * TrickPlay.STEP if not disc.waiting else 0.0
			elif disc.vx != 0.0:
				disc.x += float(disc.vx) * TrickPlay.STEP
				if absf(float(disc.x) - float(disc.home)) > float(d.drift.limit):
					disc.x = float(disc.home) + float(d.drift.limit) * signf(float(disc.x) - float(disc.home))
					disc.vx = -float(disc.vx)
			if disc.memory and not disc.hidden and time - float(disc.born) >= float(d.memory.show):
				disc.hidden = true
			for j in (disc.targets as Array).size():
				# As bolhas boiam; a tela desenha onde o motor diz.
				var target: Dictionary = disc.targets[j]
				var age := time - float(disc.born)
				target.x = float(target.home_x) + sin(age * 1.7 + j * 2.1) * float(d.pops.float)
				target.y = float(target.home_y) + cos(age * 1.3 + j * 1.3) * float(d.pops.float)
			var painting := _finger and not _stale and _target == int(disc.id)
			if not painting and float(disc.progress) > 0.0 and disc.kind != "stay" and not TrickPlay.TOUCH_KINDS.has(str(disc.kind)):
				var floor_at := int(disc.floor) / float((disc.path as PackedVector2Array).size() - 1)
				disc.progress = maxf(floor_at, float(disc.progress) - TrickPlay.STEP / float(d.paint.drain))
			if disc.kind == "stay" and painting:
				disc.hold = minf(1.0, float(disc.hold) + TrickPlay.STEP / float(d.stay.seconds))
				if disc.hold >= 1.0 - 0.0001:
					disc.hold = 1.0
					_hit(disc, true)
				continue
			if not disc.timed or str(disc.locked) == "butterfly" or disc.waiting:
				continue
			disc.used += TrickPlay.STEP
			disc.left = maxf(0.0, 1.0 - float(disc.used) / float(disc.duration))
			var grace := float(d.paint.grace) if painting and float(disc.progress) >= 0.5 else 0.0
			if float(disc.used) >= float(disc.duration) + grace:
				_miss(disc)

	func _close(disc: Dictionary, state: String) -> void:
		disc.state = state
		disc.gone = 0.0
		if _target == int(disc.id):
			_target = -1
			stroke = PackedVector2Array()

	func _miss(disc: Dictionary) -> void:
		var others := false
		for other in discs:
			if _active(other) and int(other.id) != int(disc.id):
				others = true
		_close(disc, "missed")
		if disc.kind == "cat":
			events.append({"type": "cat_escape", "disc": disc.id, "x": disc.x, "y": disc.y})
		events.append({"type": "miss", "disc": disc.id, "trick": disc.trick})
		if others:
			return  # par: os dois vencem juntos e contam um só
		counts.missed += 1
		if mode == "lesson":
			results[card] = 0
		if chain > 0 and act < 2:
			chain = 0
			mult = 1.0
			events.append({"type": "chain_break"})
		_advance()

	func _hit(disc: Dictionary, single: bool) -> void:
		var perfect: bool = single and (not disc.timed or float(disc.left) > 0.5)
		var result := 2 if perfect else 1
		var points := 0
		var counted: bool = str(disc.locked) != "hen"
		var trick := str((disc.tricks as Array)[-1]) if not (disc.tricks as Array).is_empty() else ""
		disc.progress = 1.0
		_close(disc, "done")
		counts.hits += 1
		if perfect:
			counts.perfect += 1
		if disc.kind == "stay":
			counts.stay += 1
			events.append({"type": "stay_done", "disc": disc.id})
		elif disc.kind == "cat":
			counts.cat += 1
		if mode == "lesson":
			results[card] = result
		elif mode == "single":
			results[0] = result
		if mode != "single" and counted:
			chain += 1
			counts.chain = maxi(counts.chain, chain)
			for tier: Array in d.points.chain:
				if chain >= int(tier[0]):
					mult = float(tier[1])
			var value := float(d.points.perfect if perfect else d.points.good) * mult
			if disc.gold:
				value *= float(d.points.gold)
				counts.gold += 1
			if disc.memory:
				value *= float(d.points.memory)
			if disc.kind == "double":
				value *= float(d.points.double)
			if disc.requested:
				value += float(d.points.wish)
				counts.wish += 1
			if act == 2:
				value *= float(d.points.final)
			points = roundi(value)
			score += points
		events.append({"type": "hit", "disc": disc.id, "kind": disc.kind, "trick": trick, "result": result, "gold": disc.gold,
				"points": points, "chain": chain, "requested": disc.requested, "card": disc.card})
		if mode == "lesson" and bool(plan.fresh) and _tries < 3 and trick == str(plan.trick) and disc.kind != "stay":
			events.append({"type": "attempt", "quality": ["clumsy", "almost", "good"][_tries]})
			_tries += 1
		for other in discs:
			if _active(other):
				_close(other, "out")
				events.append({"type": "pop", "disc": other.id})
		for other in discs:
			other.waiting = false
		wish = {}
		if mode == "show":
			var cuts: Array = TrickPlay.level_cfg(level).paws
			while crowd < (d.crowd as Array).size() and score >= float(cuts[-1]) * float(d.crowd[crowd]):
				crowd += 1
				events.append({"type": "crowd", "n": crowd})
		_advance()

	## Um disco (ou par) se resolveu: marca o próximo ou encerra.
	func _advance() -> void:
		wish = {}
		match mode:
			"single":
				if results[0] < 0:
					results[0] = 0
				_finish()
			"lesson":
				if results[card] < 0:
					results[card] = 0
				card += 1
				results.append(-1)
				if butterfly.on:
					_clear_visit("butterfly", false)
				_next_at = time + float(((d.lesson.parts as Array)[act] as Dictionary).gap)
			_:
				var gap := float(d.show.final_gap if act == 2 else TrickPlay.level_cfg(level).gap)
				_next_at = time + gap
