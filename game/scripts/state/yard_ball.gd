class_name YardBall
extends RefCounted
## Motor puro da Bolinha "Vai buscar!" (docs/plans/bolinha): plano por semente e corrida em passo fixo de 1/60 (`Run`).
## Mundo em unidades `u` (px a 360 de largura): `x` de lado (0 no centro), `z` distância (1 perto, 2 meio, 3 fundo), `h` altura.
## Conteúdo e números em `data/yard_ball.json`. Sem estado global, sem tela; a tela e o robô usam a MESMA `Run`.
## Nada é sorteado depois do plano: trampolim, alvos, varal e cata-vento são funções do relógio, então a mira é exata.

const STEP := 1.0 / 60.0
const CONFIG := "res://data/yard_ball.json"
const MAX_STEPS := 6000
const TARGET_KINDS := ["blocks", "bear", "ducks", "train", "balloon", "gift", "star", "party"]

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
		if parsed is Dictionary:
			_data = parsed
	return _data


# --- Projeção (única: a tela e o motor usam esta) ------------------------------------------------------------------

static func _row(z: float, column: int) -> float:
	var rows: Array = data().lanes
	for i in range(1, rows.size()):
		if z <= float(rows[i][0]) or i == rows.size() - 1:
			var a: Array = rows[i - 1]
			var b: Array = rows[i]
			return lerpf(float(a[column]), float(b[column]), clampf((z - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0))
	return 0.0


## Linha do chão (u de tela) na distância `z`; `extra` = altura da tela além de 780 (o campo desce junto).
static func lane_y(z: float, extra: float = 0.0) -> float:
	return _row(z, 1) + extra


static func scale_at(z: float) -> float:
	return _row(z, 2)


static func project(x: float, z: float, h: float, extra: float = 0.0) -> Vector2:
	var s := scale_at(z)
	return Vector2(float(data().screen.width) * 0.5 + x * s, lane_y(z, extra) - h * s)


static func half_visible(z: float) -> float:
	return float(data().screen.width) * 0.5 / scale_at(z)


## Bolinhas da coleção (só enfeite: nunca mudam física, pontos ou semente).
static func skins() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for skin: Dictionary in data().get("skins", []):
		list.append({"id": str(skin.id), "name": str(skin.name), "how": str(skin.how), "trail": str(skin.trail)})
	return list


static func level_cfg(level: int) -> Dictionary:
	var table: Array = data().levels
	return table[clampi(level, 1, table.size()) - 1]


## Patinhas (1 a 3) para esta pontuação no nível: 1 só por chegar ao fim.
static func paws_for(level: int, score: int) -> int:
	var cuts: Array = level_cfg(level).paws
	return 1 + (1 if score >= int(cuts[0]) else 0) + (1 if score >= int(cuts[1]) else 0)


# --- Plano ----------------------------------------------------------------------------------------------------------

## Plano de uma partida. `opts`: {balls (3/4), duo (id do amigo), tutorial, avoid (cena que abriu a partida anterior)}.
static func plan(level: int, seed: int, opts: Dictionary = {}) -> Dictionary:
	var d := data()
	level = clampi(level, 1, (d.levels as Array).size())
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var tutorial := bool(opts.get("tutorial", false))
	var result := {"v": 1, "level": 1 if tutorial else level, "seed": seed, "balls": maxi(int(opts.get("balls", d.balls.normal)), int(d.balls.duo) if str(opts.get("duo", "")) != "" else 1),
			"duo": str(opts.get("duo", "")), "tutorial": tutorial, "waves": [], "distract": [], "party": []}
	if tutorial:
		result.waves = [_wave(d.tutorial.scene, 1, rng, {})]
		(result.waves[0] as Dictionary)["wish"] = {}
		return result
	var pool: Array = []
	for band: Dictionary in d.bands:
		if level >= int(band.from) and level <= int(band.to):
			pool = (band.scenes as Array).duplicate()
	var order: Array = []
	while not pool.is_empty():
		order.append(pool.pop_at(rng.randi() % pool.size()))
	if order.size() > 1 and str(order[0].id) == str(opts.get("avoid", "")):
		order.append(order.pop_front())
	var last_wish := ""
	# Pelo menos um dos três pedidos é de algo do fundo (só dá com quique).
	var far_wave := rng.randi() % int(d.match.waves)
	# Cada onda tem uma cara no meio (varal, cata-vento ou 2º trampolim), em ordem sorteada.
	var faces: Array = (level_cfg(level).get("waves", []) as Array).duplicate()
	var mixed: Array = []
	while not faces.is_empty():
		mixed.append(faces.pop_at(rng.randi() % faces.size()))
	for i in int(d.match.waves):
		var face: Dictionary = mixed[i % mixed.size()] if not mixed.is_empty() else {}
		var wave := _wave(order[i % order.size()], level, rng, {"avoid_wish": last_wish, "far": i == far_wave, "face": face})
		last_wish = str(wave.wish.get("kind", ""))
		(result.waves as Array).append(wave)
	if rng.randf() < float(d.targets.gift.chance):
		var wave: Dictionary = result.waves[1 + rng.randi() % maxi(1, int(d.match.waves) - 1)]
		var spot := float(rng.randi_range(-2, 2)) * 10.0 + (90.0 if rng.randf() < 0.5 else -90.0)
		(wave.items as Array).append({"kind": "gift", "lane": 3, "x": spot, "range": 0.0, "speed": 0.0, "phase": 0.0})
	# Chuva de balões da festa: três fileiras, sempre no alcance.
	var speed := float(level_cfg(level).speed) + 30.0
	for i in 8:
		# Nada na frente do trampolim: a chuva de balões fica no meio e no fundo.
		var lane := [2, 3, 3, 2, 3, 3, 2, 3][i] as int
		(result.party as Array).append({"kind": "party", "lane": lane, "x": float(rng.randi_range(-4, 4)) * 10.0,
				"range": 130.0, "speed": speed, "phase": float(i) / 8.0 + rng.randf() * 0.08})
	if level >= int(d.fetcher.distract_from):
		var types: Array = d.fetcher.distract_types
		var at := 7.0 + rng.randf() * 12.0
		for i in 1 + rng.randi() % 2:
			(result.distract as Array).append({"t": at, "type": str(types[rng.randi() % types.size()])})
			at += 14.0 + rng.randf() * 8.0
	return result


static func tutorial_plan() -> Dictionary:
	return plan(1, 1, {"tutorial": true})


static func _wave(scene: Dictionary, level: int, rng: RandomNumberGenerator, opts: Dictionary) -> Dictionary:
	var d := data()
	var speed := float(level_cfg(level).speed)
	var mirror := 1.0 if rng.randi() % 2 == 0 else -1.0
	var items: Array = []
	var kinds: Array = []
	var face: Dictionary = opts.get("face", {})
	var double: bool = bool(face.get("tramp2", false))
	# Um grupo andando no meio por vez; com o 2º trampolim o meio é dele.
	var walker := ""
	for entry: Array in scene.items:
		if int(entry[1]) == 2 and level >= int(d.targets[str(entry[0])].get("from", 1)) \
				and (walker == "" or bool(d.targets[str(entry[0])].get("cross", false))):
			walker = str(entry[0])
	for entry: Array in scene.items:
		var kind := str(entry[0])
		if level < int(d.targets[kind].get("from", 1)):
			continue
		var lane := int(entry[1])
		if lane == 2 and (double or kind != walker):
			continue
		if kind == "star" and not double:
			continue
		var amplitude := float(entry[3]) if entry.size() > 3 else 0.0
		# Perto fica parado; o meio anda; o fundo passeia devagar.
		var pace := 0.0 if lane == 1 else (maxf(speed, float(d.field.mid_speed)) if lane == 2 else maxf(speed * float(d.field.far_scale), float(d.targets.balloon.far_speed)))
		# A coisa inteira fica à vista: metade visível da fileira menos a meia largura do grupo.
		var rules: Dictionary = d.targets[kind]
		var reach := float(rules.width) * 0.5 + (int(rules.get("count", 1)) - 1) * float(rules.get("gap", 0.0)) * 0.5
		if kind == "train":
			reach += float(rules.loco_width)
		var room := maxf(0.0, YardBall.half_visible(float(lane)) - reach - 4.0)
		var x := clampf(float(entry[2]), -room, room) * mirror
		if kind == "blocks" and lane == 3 and level >= int(rules.get("move_from", 99)):
			amplitude = maxf(amplitude, float(rules.drift))
		amplitude = minf(amplitude, room - absf(x))
		var item := {"kind": kind, "lane": lane, "x": x, "range": amplitude if pace > 0.0 else 0.0,
				"speed": pace if amplitude > 0.0 or bool(rules.get("cross", false)) else 0.0, "phase": rng.randf()}
		items.append(item)
		if kind not in kinds and d.wish.need.has(kind):
			kinds.append(kind)
	kinds.erase(str(opts.get("avoid_wish", "")))
	# Sem o grupo do meio, sempre fica um alvo de perto para quem não quica.
	if double and not items.any(func(i: Dictionary) -> bool: return int(i.lane) == 1):
		items.append({"kind": "blocks", "lane": 1, "x": 150.0 * mirror, "range": 0.0, "speed": 0.0, "phase": 0.0})
	var wish := {}
	if bool(opts.get("far", false)):
		var far := str(d.wish.far)
		wish = {"kind": far, "need": int(d.wish.need[far])}
	elif not kinds.is_empty():
		var picked := str(kinds[rng.randi() % kinds.size()])
		wish = {"kind": picked, "need": int(d.wish.need[picked])}
	var wave := {"scene": str(scene.id), "tramp": float(scene.get("tramp", 0.0)) * mirror, "tramp2": float(scene.get("tramp2", 0.0)) * mirror,
			"items": items, "wish": wish, "phase": rng.randf(), "phase2": rng.randf()}
	wave["tramp2_on"] = double
	wave["cat"] = bool(face.get("cat", false))
	var still := str(face.get("still", ""))
	if still == "cloth":
		wave["cloth"] = float(scene.get("cloth", float(rng.randi_range(-3, 3)) * 10.0)) * mirror
	elif still == "wind":
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		# Ao lado do 2º trampolim o cata-vento fica na beirada.
		wave["wind"] = side * (float(d.obstacles.wind.edge) if double else absf(float(scene.get("wind", 120.0))))
	return wave


## Onda triangular de -1 a 1 (vaivém de velocidade constante).
static func _tri(p: float) -> float:
	var f := fposmod(p, 1.0)
	return 4.0 * f - 1.0 if f < 0.5 else 3.0 - 4.0 * f


static func new_run(match_plan: Dictionary) -> Run:
	return Run.new(match_plan)


## Refaz a partida de um relatório ({inputs}) e devolve a `Run` no fim. Relatório vazio = ninguém jogou.
static func replay(match_plan: Dictionary, report: Dictionary) -> Run:
	var run := Run.new(match_plan)
	var raw: Variant = report.get("inputs", [])
	var inputs: Array = raw if raw is Array else []
	var at := 0
	while not run.done and run.steps < MAX_STEPS:
		while at < inputs.size() and inputs[at] is Dictionary and int(inputs[at].get("s", -1)) <= run.steps:
			var input: Dictionary = inputs[at]
			var v := Vector2(float(input.get("x", 0.0)), float(input.get("y", 0.0)))
			if str(input.get("a", "")) == "throw":
				run.throw(v)
			elif str(input.get("a", "")) == "tap":
				run.tap(v.x, v.y + run.view_extra)
			at += 1
		run.step()
	return run


# --- Corrida --------------------------------------------------------------------------------------------------------

class Run extends RefCounted:
	var plan: Dictionary
	var level := 1
	var cfg: Dictionary
	var d: Dictionary
	## Altura da tela além de 780 (só afeta `tap`); a tela ajusta antes de jogar.
	var view_extra := 0.0

	var steps := 0
	var time := 0.0
	var done := false
	## "onda", "festa" ou "fim" (no começo de cada onda `entering` > 0: os objetos estão entrando).
	var phase := "onda"
	var entering := 0.0
	var wave := 0
	var score := 0
	var combo := 0
	var max_combo := 0
	var giant_ready := false
	## {kind, have, need, done} da onda (vazio na festa e na aula).
	var wish: Dictionary = {}
	## Bolinhas: {id, state: "hand" (na almofada)|"fly"|"ground"|"carry"|"hen"|"cat"|"drop" (festa: caindo do céu), x, z, h,
	## spin, giant, age, party}. Fora da festa a bolinha SÓ volta à almofada trazida pelo Tiro (ou pelo amigo).
	var balls: Array[Dictionary] = []
	## Perigos (`danger` true: hen, cat, cloth, wind) têm `warn` 0..1 (acabando de avisar). O trampolim tem `blocked_by`.
	## Objetos: {id, kind, lane, x, h, width, height, state, t, hp}. Estados: "idle", "enter", "hit", "leave", "hide",
	## "squash" (trampolim), "walk"/"sit"/"carry"/"off" (galinha), "warn"/"run"/"carry"/"flee" (gatinho), "fallen" (roupa).
	var objects: Array[Dictionary] = []
	## Tiro e amigo: {who, x, z, pose: "idle"|"run"|"pick"|"carry"|"jump"|"distract", side, distract, ball (a que está buscando,
	## -1 = livre), cheered (já ganhou o "Vem!" nesta ida)}.
	var dog: Dictionary = {}
	var friend: Dictionary = {}
	var events: Array[Dictionary] = []
	var inputs: Array = []
	var tutorial_step := 0
	var _tutorial_from := 0  # arremessos já feitos quando o passo começou

	# Medidas (teste e calibração).
	var throws := 0
	var hits := 0
	var bounce_points := 0
	var stars := 0
	var wishes_done := 0
	var catches := 0
	var bounce_hits := 0
	var balloon_hits := 0
	var duck_hits := 0
	var hen_scares := 0
	var empty_for := 0.0
	var max_empty := 0.0
	var empty_total := 0.0
	var cheers := 0
	## Maior espera do soltar até a bolinha voltar e soma por fileira: {fileira: [soma, quantas]} (medidas).
	var max_trip := 0.0
	var trip_times: Dictionary = {}
	var tiro_brought := 0
	var friend_brought := 0

	var _serial := 0
	var _cooldown := 0.0
	var _distract_at := 0
	## Medidas dos perigos: bolinhas que um perigo pegou, segundos que ele custou e passos com o trampolim tomado.
	var dangered := 0
	var lost_seconds := 0.0
	var tramp_blocked_steps := 0
	var danger_steps := 0
	var dangers: Array = []
	var _hen_t0 := 0.0
	var _hen_side := -1.0
	var _hen_scared := -1.0
	var _hen_scared_x := 0.0
	var _hen_tap_at := 0.0
	var _hen_state := ""
	var _cloth_down: Dictionary = {}  # índice -> até quando
	var _cat_next := 0.0
	var _cat_side := 1.0
	var _giant_next := false
	var _party_next := 0.0
	var _group: Dictionary = {}
	var _spawns: Array = []  # [instante, item]

	func _init(match_plan: Dictionary) -> void:
		plan = match_plan
		d = YardBall.data()
		level = int(plan.level)
		cfg = YardBall.level_cfg(level)
		if not bool(plan.tutorial):
			dangers = cfg.get("dangers", [])
		_hen_t0 = float(d.obstacles.hen.first)
		_hen_side = -1.0 if int(plan.seed) % 2 == 0 else 1.0
		_cat_next = float(d.obstacles.cat.first)
		for i in int(plan.balls):
			balls.append(_new_ball(i, false))
		dog = _new_fetcher("tiro", d.fetcher.home)
		if str(plan.duo) != "":
			friend = _new_fetcher(str(plan.duo), d.fetcher.friend_home)
		_start_wave(0)

	func _new_ball(id: int, party: bool) -> Dictionary:
		return {"id": id, "state": "hand", "x": 0.0, "z": 0.0, "h": 0.0, "spin": 0.0, "giant": false, "age": 0.0,
				"party": party, "legs": [], "leg": 0, "lt": 0.0, "path": {}, "rest": 0.0, "away": 0.0,
				"trip": 0.0, "total": 0.0, "row": 1, "stolen": -1.0}

	func _new_fetcher(who: String, home: Array) -> Dictionary:
		return {"who": who, "x": float(home[0]), "z": float(home[1]), "home": Vector2(float(home[0]), float(home[1])),
				"pose": "idle", "side": -1.0 if float(home[0]) < 0.0 else 1.0, "distract": "", "distract_t": 0.0,
				"ball": -1, "wait": 0.0, "jump": 0.0, "cheered": false, "hold": 0.0}

	func balls_in_hand() -> int:
		var n := 0
		for ball: Dictionary in balls:
			if ball.state == "hand":
				n += 1
		return n

	func duration() -> float:
		return float(d.match.waves) * float(d.match.wave_seconds) + float(d.match.party_seconds)

	func time_left() -> float:
		return maxf(0.0, duration() - time)

	func combo_mult(streak: int = -1) -> float:
		var s := combo if streak < 0 else streak
		var mult := 1.0
		for tier: Array in d.combo:
			if s >= int(tier[0]):
				mult = float(tier[1])
		return mult

	func trampolines() -> Array:
		return objects.filter(func(o: Dictionary) -> bool: return o.kind == "trampoline" and o.state != "leave")

	## Alvos que dá para acertar agora (galinha só quando está com a bolinha).
	func hittable(o: Dictionary) -> bool:
		return o.kind in YardBall.TARGET_KINDS and (o.state == "idle" or o.state == "enter")

	## Acontecimentos desde a última chamada (para efeitos e sons).
	func take_events() -> Array[Dictionary]:
		var result := events.duplicate()
		events.clear()
		return result

	## Contagens por tipo da partida (desafio do dia).
	func tally() -> Dictionary:
		return {"bounce": bounce_hits, "balloon": balloon_hits, "duck": duck_hits, "star": stars,
				"hen": hen_scares, "catch": catches, "wish": wishes_done}

	func report() -> Dictionary:
		return {"v": 1, "seed": int(plan.seed), "level": level, "steps": steps, "inputs": inputs.duplicate(true)}

	func _emit(type: String, x: float, z: float, h: float, extra: Dictionary = {}) -> void:
		var event := {"type": type, "x": x, "z": z, "h": h, "pos": YardBall.project(x, z, h, view_extra), "t": time}
		event.merge(extra)
		events.append(event)

	# --- Mira ---

	## Onde o trampolim da fileira estará no instante `at` (NAN = não há).
	func tramp_x(lane: int, at: float) -> float:
		var width := tramp_width(lane, at)
		if width <= 0.0:
			return NAN
		var w: Dictionary = plan.waves[_wave_at(at)]
		var base := float(w.tramp if lane == 1 else w.tramp2)
		var speed := float(cfg.tramp_speed)
		if speed <= 0.0:
			return base
		var rules: Dictionary = d.obstacles.tramp
		var amplitude := float(rules.range[lane - 1])
		var shift := float(w.phase if lane == 1 else w.phase2)
		return base * float(rules.center_weight) + amplitude * YardBall._tri(shift + at * speed / (4.0 * amplitude))

	## Largura do trampolim da fileira no instante `at` (0 = não há; o 2º só em algumas ondas).
	func tramp_width(lane: int, at: float = -1.0) -> float:
		at = time if at < 0.0 else at
		if lane == 1:
			return float(cfg.tramp)
		if lane == 2 and level >= int(d.obstacles.tramp.second_from) and not _is_party(at) \
				and bool(plan.waves[_wave_at(at)].get("tramp2_on", false)):
			return float(cfg.tramp2)
		return 0.0

	func _wave_at(at: float) -> int:
		return clampi(int(at / float(d.match.wave_seconds)), 0, (plan.waves as Array).size() - 1)

	## Centro do varal no instante `at` (NAN = sem varal). As roupas ficam em centro + (i - 1) * gap.
	func cloth_x(at: float) -> float:
		var w: Dictionary = plan.waves[_wave_at(at)]
		if not w.has("cloth") or _is_party(at):
			return NAN
		var rules: Dictionary = d.obstacles.cloth
		return float(w.cloth) + float(rules.sway) * sin(TAU * at / float(rules.period))

	## Qual roupa barra quem chega em (x) no instante `at` (-1 = vão, ou a roupa está caída).
	func _cloth_at(x: float, at: float) -> int:
		var center := cloth_x(at)
		if is_nan(center):
			return -1
		var rules: Dictionary = d.obstacles.cloth
		var count := int(rules.count)
		for i in count:
			if absf(x - center - (i - (count - 1) * 0.5) * float(rules.gap)) <= float(rules.width) * 0.5:
				return -1 if at < float(_cloth_down.get(i, 0.0)) else i
		return -1

	# --- Galinha: a posição é função do relógio (só um susto a muda), então a mira é exata ---

	## Onde a galinha estará em `at`: {present, x, on_tramp, state, warn}.
	func hen_at(at: float) -> Dictionary:
		var rules: Dictionary = d.obstacles.hen
		var none := {"present": false, "x": 0.0, "on_tramp": false, "state": "", "warn": 0.0}
		if not dangers.has("hen") or _is_party(at):
			return none
		var walk := float(rules.walk)
		var sit := float(rules.sit)
		var leave := float(rules.leave)
		var cycle := walk + sit + leave + float(rules.gap)
		var from := _hen_t0
		if _hen_scared >= 0.0:
			if at < _hen_scared + leave:
				var p := clampf((at - _hen_scared) / leave, 0.0, 1.0)
				return {"present": true, "x": lerpf(_hen_scared_x, _hen_side * 250.0, p), "on_tramp": false, "state": "off", "warn": 0.0}
			from = _hen_scared + leave + float(rules.gap)
		if at < from:
			return none
		var visit := int((at - from) / cycle)
		var side := _hen_side * (1.0 if visit % 2 == 0 else -1.0)
		var u := (at - from) - visit * cycle
		var seat := tramp_x(1, at)
		if u < walk:
			return {"present": true, "x": lerpf(side * 250.0, seat, u / walk), "on_tramp": false, "state": "walk", "warn": u / walk}
		if u < walk + sit:
			return {"present": true, "x": seat, "on_tramp": true, "state": "sit", "warn": 1.0}
		if u < walk + sit + leave:
			return {"present": true, "x": lerpf(seat, -side * 250.0, (u - walk - sit) / leave), "on_tramp": false, "state": "off", "warn": 0.0}
		return none

	func _hen_catches(lane: int, x: float, at: float) -> bool:
		if lane != 1:
			return false
		var hen := hen_at(at)
		var real := _one("hen")
		return bool(hen.present) and str(hen.state) != "off" and (real.is_empty() or int(real.ball) < 0) \
				and absf(x - float(hen.x)) <= float(d.obstacles.hen.width) * 0.5 + float(d.obstacles.hen.reach)

	## Lado para onde o cata-vento está jogando no instante `at` (-1 ou 1).
	func wind_side(at: float) -> float:
		return 1.0 if fposmod(at / float(d.obstacles.wind.turn), 2.0) < 1.0 else -1.0

	func wind_exit(at: float) -> float:
		var w: Dictionary = plan.waves[_wave_at(at)]
		var room := YardBall.half_visible(2.0) - 20.0
		return clampf(float(w.get("wind", 0.0)) + wind_side(at) * float(d.obstacles.wind.throw), -room, room)

	func _is_party(at: float) -> bool:
		return not bool(plan.tutorial) and at >= float(d.match.waves) * float(d.match.wave_seconds)

	func _pull_z(length: float) -> float:
		var table: Array = d.aim.pull
		if length <= float(table[0][0]):
			return float(table[0][1])
		for i in range(1, table.size()):
			if length <= float(table[i][0]):
				return lerpf(float(table[i - 1][1]), float(table[i][1]),
						(length - float(table[i - 1][0])) / (float(table[i][0]) - float(table[i - 1][0])))
		return float(table[-1][1])

	## Onde o puxão (dedo atual − dedo inicial, em u; para baixo = y positivo) manda a bolinha, sem obstáculos.
	func spot(drag: Vector2) -> Dictionary:
		var rules: Dictionary = d.aim
		var length := drag.length()
		var tap := length < float(rules.tap)
		if not tap and drag.y < float(rules.cancel_up):
			return {}
		var z := float(rules.tap_z) if tap else _pull_z(length)
		var x := 0.0
		if not tap:
			x = -drag.x / drag.y * (YardBall.lane_y(0.0) - YardBall.lane_y(z)) / YardBall.scale_at(z)
		var limit := YardBall.half_visible(z) - float(rules.margin)
		var lane := 0
		for row in [1, 2]:
			if absf(z - row) <= float(rules.snap) + 0.0001:
				lane = row
		return {"x": clampf(x, -limit, limit), "z": float(lane) if lane > 0 else z, "raw_z": z, "lane": lane, "tap": tap}

	## Caminho inteiro previsto agora (o que acontece se soltar já): {ok, tap, x, z, lane (0 = entre fileiras),
	## legs: [{from: Vector3(x, z, h), to, seconds, peak}], bounce: [Vector3] (só depois do 1º toque no chão),
	## hits_trampoline, bounces, end_x, end_lane, high, blocked, wind, seconds, target (id do alvo previsto, -1 = nada),
	## danger: {kind, x, z, h, leg, s} onde o caminho bate num perigo ({} = livre), deflect: {x, z, side, to_x} do cata-vento ({} = não)}.
	## `blind` (só o robô distraído) mira como se galinha e varal não existissem.
	func aim(drag: Vector2, giant: bool = false, blind: bool = false) -> Dictionary:
		var first := spot(drag.snapped(Vector2(0.01, 0.01)))
		if first.is_empty():
			return {"ok": false}
		giant = giant or giant_ready or _giant_next
		var flight: Dictionary = d.flight
		var seconds := lerpf(float(flight.near), float(flight.mid), clampf(float(first.z) - 1.0, 0.0, 1.0))
		var from := Vector3(0.0, 0.0, 30.0)
		var x := float(first.x)
		var z := float(first.z)
		var lane := int(first.lane)
		var raw_z := float(first.raw_z)
		var at := time + seconds
		var legs: Array = []
		var bounces := 0
		var blocked := false
		var wind := false
		var high := false
		var hits_trampoline := false
		var target := -1
		var peak := float(flight.peak)
		var danger := {}
		var deflect := {}
		var cloth := -1
		for guard in 4:
			var end := Vector3(x, z, 0.0)
			legs.append({"from": from, "to": end, "seconds": seconds, "peak": peak})
			cloth = _cloth_at(x, at) if lane == 2 and not giant and not blind else -1
			if cloth >= 0:
				blocked = true
				danger = {"kind": "cloth", "x": x, "z": 2.0, "h": float(d.obstacles.cloth.h), "leg": legs.size() - 1, "s": 1.0}
				break
			if lane == 2 and not wind and plan.waves[_wave_at(at)].has("wind") and not _is_party(at) \
					and absf(x - float(plan.waves[_wave_at(at)].wind)) <= float(d.obstacles.wind.radius):
				wind = true
				deflect = {"x": x, "z": 2.0, "side": wind_side(at), "to_x": wind_exit(at)}
				bounces += 1
				from = end + Vector3(0, 0, 40.0)
				x = wind_exit(at)
				seconds = float(flight.bounce)
				peak = float(flight.peak)
				at += seconds
				continue
			var found := _find_targets(lane, x, high, giant, at, bounces > 0)
			if not found.is_empty():
				var o: Dictionary = found[0]
				target = int(o.id)
				end.z = float(o.h)
				(legs[-1] as Dictionary).to = end
				break
			var width := tramp_width(lane, at) if lane > 0 else 0.0
			var hen_there := lane == 1 and not blind and bool(hen_at(at).on_tramp)
			if hen_there and absf(x - float(hen_at(at).x)) <= width * 0.5 + float(d.hit.tramp_extra):
				danger = {"kind": "hen", "x": x, "z": 1.0, "h": 0.0, "leg": legs.size() - 1, "s": 1.0}
			elif width > 0.0 and bounces < 2:
				var center := tramp_x(lane, at)
				if absf(x - center) <= width * 0.5 + float(d.hit.tramp_extra):
					var jump := _bounce_to(lane, x, raw_z, center, width)
					hits_trampoline = true
					bounces += 1
					high = lane == 2 and bounces >= 2
					from = end
					x = jump.x
					lane = int(jump.lane)
					z = float(lane)
					raw_z = z
					seconds = float(flight.bounce)
					peak = float(flight.bounce_peak)
					at += seconds
					continue
			break
		if target < 0 and danger.is_empty() and not blind and _hen_catches(lane, x, at):
			danger = {"kind": "hen", "x": x, "z": 1.0, "h": 0.0, "leg": legs.size() - 1, "s": 1.0}
		var total := 0.0
		for leg: Dictionary in legs:
			total += float(leg.seconds)
		var after: Array = []
		for i in range(1, legs.size()):
			after.append(legs[i].to)
		return {"ok": true, "tap": first.tap, "x": first.x, "z": first.z, "lane": first.lane, "legs": legs, "bounce": after,
				"hits_trampoline": hits_trampoline, "bounces": bounces, "end_x": x, "end_lane": lane, "high": high,
				"blocked": blocked, "wind": wind, "seconds": total, "target": target, "giant": giant, "raw_z": raw_z,
				"ready": can_throw(), "danger": danger, "deflect": deflect, "cloth": cloth}

	## Para onde o quique manda uma bolinha que bateu em (lane, x) no trampolim com centro e largura dados.
	func _bounce_to(lane: int, x: float, raw_z: float, center: float, width: float) -> Dictionary:
		var off := clampf((x - center) / (width * 0.5), -1.0, 1.0)
		var next := 3 if lane == 2 or raw_z >= float(d.bounce.short_z) - 0.001 else 2
		var to := x * float(d.bounce.carry[str(next)]) / float(d.bounce.carry[str(lane)]) + off * float(d.bounce.edge[str(next)])
		return {"lane": next, "x": clampf(to, -YardBall.half_visible(next) * 0.8, YardBall.half_visible(next) * 0.8)}

	## O alvo previsto sumiu no voo: se a bolinha caiu no trampolim, ela quica como sem alvo.
	func _late_bounce(ball: Dictionary, lane: int, x: float) -> bool:
		var path: Dictionary = ball.path
		if (int(path.target) < 0 and str((path.danger as Dictionary).get("kind", "")) != "hen") or int(path.bounces) >= 2 or bool(path.blocked) \
				or (lane == 1 and bool(hen_at(time).on_tramp)):
			return false
		var width := tramp_width(lane) if lane > 0 else 0.0
		if width <= 0.0:
			return false
		var center := tramp_x(lane, time)
		if absf(x - center) > width * 0.5 + float(d.hit.tramp_extra):
			return false
		var jump := _bounce_to(lane, x, float(path.raw_z), center, width)
		var next := int(jump.lane)
		var leg := {"from": Vector3(x, float(lane), 0.0), "to": Vector3(float(jump.x), float(next), 0.0),
				"seconds": float(d.flight.bounce), "peak": float(d.flight.bounce_peak)}
		var changed := path.duplicate()
		changed.merge({"bounces": int(path.bounces) + 1, "high": lane == 2 and int(path.bounces) >= 1, "end_x": float(jump.x),
				"end_lane": next, "target": -1, "danger": {}, "raw_z": float(next), "hits_trampoline": true}, true)
		ball.path = changed
		ball.legs = (ball.legs as Array) + [leg]
		ball.leg = (ball.legs as Array).size() - 1
		ball.lt = 0.0
		ball.state = "fly"
		_emit("bounce", x, float(lane), 0.0, {"id": ball.id, "wind": false})
		_squash(lane, x)
		return true

	## Ponto do caminho previsto na fração `s` (0..1) da perna `leg` (a tela desenha o pontilhado com isto).
	static func arc(leg: Dictionary, s: float) -> Vector3:
		var a: Vector3 = leg.from
		var b: Vector3 = leg.to
		var p := a.lerp(b, s)
		p.z += float(leg.peak) * 4.0 * s * (1.0 - s)
		return p

	## Alvos que uma bolinha chegando em (lane, x) no instante `at` acerta; o primeiro é o mais perto. Gigante pega todos.
	func _find_targets(lane: int, x: float, high: bool, giant: bool, at: float, bounced: bool = false) -> Array:
		if lane <= 0:
			return []
		var tolerance := float(d.hit.tolerance) + (float(d.hit.easy_extra) if level <= int(d.hit.easy_until) else 0.0)
		if giant:
			tolerance += float(d.hit.giant_extra)
		if bounced:
			tolerance += float(d.hit.bounce_extra)  # quicada cai "aberta": pega o vizinho
		if lane == 3:
			tolerance += float(d.hit.far_extra)
		var best: Array = []
		var best_distance := 1.0e9
		var all: Array = []
		for o: Dictionary in objects:
			if int(o.lane) != lane or not hittable(o) or (o.kind == "star" and not high):
				continue
			var distance := absf(x - _object_x(o, at))
			if distance > float(o.width) * 0.5 + tolerance:
				continue
			if o.kind == "star":
				distance -= 1000.0  # no alto, a estrela vem primeiro
			all.append(o)
			if distance < best_distance:
				best_distance = distance
				best = [o]
		if giant and not all.is_empty():
			all.erase(best[0])
			best.append_array(all)
		return best

	func _object_x(o: Dictionary, at: float) -> float:
		if bool(o.get("cross", false)):
			var half := YardBall.half_visible(float(o.lane)) + float(d.field.cross_margin)
			return fposmod(float(o.base_x) + float(o.get("offset", 0.0)) + float(o.dir) * float(o.speed) * at + half, 2.0 * half) - half
		var speed := float(o.get("speed", 0.0))
		var amplitude := float(o.get("range", 0.0))
		if speed <= 0.0 or amplitude <= 0.0:
			return float(o.base_x) + float(o.get("offset", 0.0))
		return float(o.base_x) + amplitude * YardBall._tri(float(o.phase) + at * speed / (4.0 * amplitude)) + float(o.get("offset", 0.0))

	# --- Entradas ---

	## Há bolinha na almofada e dá para soltar? (mirar pode sempre; ver `aim().ready`)
	func can_throw() -> bool:
		return not done and _cooldown <= 0.0 and time < duration() + (1.0e9 if bool(plan.tutorial) else 0.0) \
				and balls_in_hand() > 0

	## Solta a bolinha. Devolve false se cancelou (dedo para cima) ou não há o que jogar.
	func throw(drag: Vector2) -> bool:
		if not can_throw():
			return false
		drag = drag.snapped(Vector2(0.01, 0.01))
		var path := aim(drag)
		if not bool(path.ok):
			return false
		var ball: Dictionary = {}
		for candidate: Dictionary in balls:
			if candidate.state == "hand" and (ball.is_empty() or not bool(candidate.party)):
				ball = candidate
		if ball.is_empty():
			return false
		inputs.append({"s": steps, "a": "throw", "x": drag.x, "y": drag.y})
		ball.state = "fly"
		ball.giant = giant_ready
		giant_ready = false
		ball.trip = 0.0
		ball.total = 0.0
		ball.stolen = -1.0
		ball.path = path
		ball.legs = path.legs
		ball.leg = 0
		ball.lt = 0.0
		ball.age = 0.0
		ball.x = 0.0
		ball.z = 0.0
		ball.h = 30.0
		_cooldown = float(d.aim.cooldown)
		_plan_trip(ball, path)
		throws += 1
		_emit("throw", 0.0, 0.0, 30.0, {"id": ball.id, "giant": ball.giant})
		return true

	## Toque (u de tela) no Tiro/amigo (distraído: chama; buscando: "Vem!", uma vez por ida) ou no gatinho.
	## Devolve "dog", "friend", "cheer", "cat" ou "".
	func tap(x_u: float, y_u: float) -> String:
		var point := Vector2(x_u, y_u - view_extra)
		var recorded := {"s": steps, "a": "tap", "x": snappedf(point.x, 0.01), "y": snappedf(point.y, 0.01)}
		point = Vector2(float(recorded.x), float(recorded.y))
		for fetcher: Dictionary in [dog, friend]:
			if fetcher.is_empty() or str(fetcher.distract) == "":
				continue
			if YardBall.project(fetcher.x, fetcher.z, 25.0).distance_to(point) <= float(d.fetcher.tap_radius):
				inputs.append(recorded)
				_end_distract(fetcher)
				score += int(d.distract_points)
				_emit("distract_done", fetcher.x, fetcher.z, 40.0, {"points": int(d.distract_points), "who": fetcher.who})
				return "dog" if fetcher.who == "tiro" else "friend"
		for fetcher: Dictionary in [dog, friend]:
			if fetcher.is_empty() or int(fetcher.ball) < 0 or bool(fetcher.cheered):
				continue
			if YardBall.project(fetcher.x, fetcher.z, 25.0).distance_to(point) <= float(d.fetcher.tap_radius):
				inputs.append(recorded)
				_cheer(fetcher)
				return "cheer"
		var hen := _one("hen")
		if not hen.is_empty() and str(hen.state) in ["walk", "sit", "carry"] and time >= _hen_tap_at \
				and YardBall.project(hen.x, hen.z, 30.0).distance_to(point) <= float(d.obstacles.hen.tap_radius):
			inputs.append(recorded)
			_hen_tap_at = time + float(d.obstacles.hen.tap_cooldown)
			if int(hen.ball) >= 0:
				var held := _ball(int(hen.ball))
				held.state = "ground"
				held.away = 0.0
				held.total = minf(float(held.total), float(held.trip) + float(d.trip.stolen) * 0.6)
				_emit("rescued", hen.x, 1.0, 20.0, {"id": held.id, "who": "hen"})
			_scare_hen(hen)
			hen_scares += 1
			return "hen"
		var cat := _one("cat")
		if not cat.is_empty() and str(cat.state) in ["warn", "run", "carry"] \
				and YardBall.project(cat.x, cat.z, 20.0).distance_to(point) <= float(d.obstacles.cat.tap_radius):
			inputs.append(recorded)
			_cat_flee(cat)
			return "cat"
		return ""

	# --- Passo ---

	func step() -> void:
		if done:
			return
		steps += 1
		time = steps * YardBall.STEP
		_cooldown = maxf(0.0, _cooldown - YardBall.STEP)
		entering = maxf(0.0, entering - YardBall.STEP)
		_step_waves()
		_step_objects()
		_step_balls()
		_step_fetcher(dog)
		if not friend.is_empty():
			_step_fetcher(friend)
		_step_hen()
		_step_cat()
		_step_danger_marks()
		_step_distract()
		_step_supply()
		if bool(plan.tutorial):
			if tutorial_step >= 3:
				done = true
				phase = "fim"
			return
		if time >= duration():
			var flying := balls.any(func(b: Dictionary) -> bool: return b.state == "fly")
			if not flying or time >= duration() + float(d.match.end_grace):
				done = true
				phase = "fim"
				_emit("end", 0.0, 1.0, 0.0, {"score": score})

	func _step_waves() -> void:
		if bool(plan.tutorial):
			return
		var seconds := float(d.match.wave_seconds)
		var count: int = (plan.waves as Array).size()
		if wave < count - 1 and time >= seconds * (wave + 1):
			_start_wave(wave + 1)
		elif phase == "onda" and time >= seconds * count:
			_start_party()

	func _leave_all() -> void:
		for o: Dictionary in objects:
			if o.kind in ["hen", "cat"]:
				continue
			o.state = "leave"
			o.t = 0.0
		_spawns.clear()

	func _start_wave(index: int) -> void:
		wave = index
		_leave_all()
		_group.clear()
		_cloth_down.clear()
		entering = float(d.match.enter)
		var w: Dictionary = plan.waves[index]
		wish = {} if (w.wish as Dictionary).is_empty() else {"kind": str(w.wish.kind), "need": int(w.wish.need), "have": 0, "done": false}
		for item: Dictionary in w.items:
			_spawn(item)
		for lane in [1, 2]:
			if tramp_width(lane) > 0.0:
				_add("trampoline", lane, 0.0, 0.0, tramp_width(lane), float(d.obstacles.tramp.height))
		if w.has("cloth"):
			var rules: Dictionary = d.obstacles.cloth
			for i in int(rules.count):
				var o := _add("cloth", 2, 0.0, float(rules.h), float(rules.width), float(rules.height))
				o["offset"] = (i - (int(rules.count) - 1) * 0.5) * float(rules.gap)
				o["index"] = i
				o["danger"] = true
		if w.has("wind"):
			var o := _add("wind", 2, float(w.wind), float(d.obstacles.wind.h), float(d.obstacles.wind.width), float(d.obstacles.wind.height))
			o["side"] = wind_side(time)
			o["danger"] = true
			o["exit_x"] = wind_exit(time)
		if index > 0:
			_emit("wave", 0.0, 2.0, 60.0, {"wave": index})

	func _start_party() -> void:
		phase = "festa"
		_leave_all()
		for kind: String in ["hen", "cat"]:
			var animal := _one(kind)
			if not animal.is_empty() and int(animal.ball) < 0:
				objects.erase(animal)
		wish = {}
		entering = float(d.match.enter)
		for item: Dictionary in plan.party:
			_spawn(item)
		for lane in [1, 2]:
			if tramp_width(lane) > 0.0:
				_add("trampoline", lane, 0.0, 0.0, tramp_width(lane), float(d.obstacles.tramp.height))
		_emit("party", 0.0, 2.0, 80.0)

	func _add(kind: String, lane: int, x: float, h: float, width: float, height: float) -> Dictionary:
		_serial += 1
		var o := {"id": _serial, "kind": kind, "lane": lane, "x": x, "z": float(lane), "h": h, "width": width, "height": height,
				"state": "enter", "t": 0.0, "base_x": x, "hp": 1}
		objects.append(o)
		return o

	func _spawn(item: Dictionary) -> void:
		var kind := str(item.kind)
		var rules: Dictionary = d.targets[kind]
		var count := int(rules.get("count", 1))
		# Fila de patinhos e vagões: cada um é um alvo, com o mesmo vaivém.
		if item.has("offset"):
			count = 1
		var group := str(item.get("group", "%s-%d" % [kind, objects.size() + _serial]))
		if kind == "train" and not item.has("offset"):
			var loco := _add("loco", int(item.lane), float(item.x), 0.0, float(rules.loco_width), float(rules.loco_height))
			loco["speed"] = float(item.speed)
			_set_cross(loco, rules, item)
			loco["range"] = float(item.range)
			loco["phase"] = float(item.phase)
			# A locomotiva vai na frente, para o lado em que o trem anda.
			loco["offset"] = float(loco.get("dir", -1.0)) * (float(rules.gap) * 0.5 + (float(rules.width) + float(rules.loco_width)) * 0.5)
			loco.x = _object_x(loco, time)
		for i in count:
			var o := _add(kind, int(item.lane), float(item.x), float(rules.get("h", 0.0)), float(rules.width), float(rules.height))
			o["speed"] = float(item.speed)
			o["range"] = float(item.range)
			o["phase"] = float(item.phase)
			o["offset"] = float(item.get("offset", (i - (count - 1) * 0.5) * float(rules.get("gap", 0.0))))
			o["hp"] = int(rules.get("hp", 1))
			o["item"] = item
			o["group"] = group
			_set_cross(o, rules, item)
			if kind == "star":
				o.h = float(d.flight.star_h)
			o.x = _object_x(o, time)

	## Quem atravessa (patos, trem) sai por um lado e entra outro pelo oposto.
	func _set_cross(o: Dictionary, rules: Dictionary, item: Dictionary) -> void:
		if bool(rules.get("cross", false)) and float(item.speed) > 0.0:
			o["cross"] = true
			o["dir"] = 1.0 if float(item.phase) < 0.5 else -1.0

	func _alive(direct: bool) -> int:
		var n := 0
		for o: Dictionary in objects:
			if hittable(o) and o.kind != "star" and (int(o.lane) < 3) == direct:
				n += 1
		return n

	func _step_objects() -> void:
		var removed: Array = []
		for o: Dictionary in objects:
			o.t = float(o.t) + YardBall.STEP
			var kind := str(o.kind)
			if o.state == "leave":
				if float(o.t) >= float(d.match.enter):
					removed.append(o)
				continue
			if o.state == "hit":
				if float(o.t) >= 0.6:
					removed.append(o)
				continue
			if o.state == "enter" and float(o.t) >= float(d.match.enter):
				o.state = "idle"
			if o.state == "squash" and float(o.t) >= 0.12:
				o.state = "idle"
			match kind:
				"trampoline":
					var tx := tramp_x(int(o.lane), time)
					o.x = tx if not is_nan(tx) else o.x
				"cloth":
					var cx := cloth_x(time)
					if not is_nan(cx):
						o.x = cx + float(o.offset)
					if o.state != "enter":
						o.state = "fallen" if time < float(_cloth_down.get(int(o.index), 0.0)) else "idle"
				"wind":
					var side := wind_side(time)
					o.side = side
					o.exit_x = wind_exit(time)
				"bear":
					var rules: Dictionary = d.targets.bear
					var far := int(o.lane) == 3
					if (far or level >= int(rules.peek_from)) and o.state != "enter":
						var up: bool = fposmod(time + float(o.phase) * float(rules.peek_period), float(rules.peek_period)) < float(rules.peek_up) \
								or _ball_coming(int(o.id)) or (not far and o.state == "idle" and _alive(true) <= 2)
						if far and up and o.state == "hide":
							# Reaparece noutro canto.
							o["hop"] = int(o.get("hop", 0)) + 1
							var hops: Array = rules.hops
							o["offset"] = float(hops[int(o.hop) % hops.size()])
						o.state = "idle" if up else "hide"
					var room := YardBall.half_visible(float(o.lane)) - float(o.width) * 0.5 - 4.0
					o.x = clampf(_object_x(o, time), -room, room)
				"balloon":
					o.x = _object_x(o, time)
					var rules: Dictionary = d.targets.balloon
					if level >= int(rules.rise_from):
						o.h = float(rules.h) + float(rules.rise) * sin(time * 1.7 + float(o.get("phase", 0.0)) * TAU)
				"hen", "cat":
					pass
				_:
					o.x = _object_x(o, time)
		for o: Dictionary in removed:
			objects.erase(o)
		for i in range(_spawns.size() - 1, -1, -1):
			if time >= float(_spawns[i][0]):
				_spawn(_spawns[i][1])
				_spawns.remove_at(i)

	func _ball_coming(object_id: int) -> bool:
		for ball: Dictionary in balls:
			if ball.state == "fly" and int(ball.path.target) == object_id:
				return true
		return false

	func _one(kind: String) -> Dictionary:
		for o: Dictionary in objects:
			if o.kind == kind and o.state != "leave":
				return o
		return {}

	# --- Bolinhas ---

	func _step_balls() -> void:
		var gone: Array = []
		for ball: Dictionary in balls:
			match str(ball.state):
				"fly":
					ball.age = float(ball.age) + YardBall.STEP
					ball.lt = float(ball.lt) + YardBall.STEP
					ball.spin = float(ball.spin) + YardBall.STEP * 9.0
					var leg: Dictionary = ball.legs[int(ball.leg)]
					var p := arc(leg, clampf(float(ball.lt) / float(leg.seconds), 0.0, 1.0))
					ball.x = p.x
					ball.z = p.y
					ball.h = p.z
					if float(ball.lt) >= float(leg.seconds) - 0.0001:
						if int(ball.leg) < (ball.legs as Array).size() - 1:
							var path: Dictionary = ball.path
							_emit("bounce", ball.x, ball.z, 0.0, {"id": ball.id, "wind": bool(path.wind)})
							_squash(roundi(float(ball.z)), float(ball.x))
							ball.leg = int(ball.leg) + 1
							ball.lt = 0.0
						else:
							_arrive(ball)
							if bool(ball.party) and ball.state == "ground":
								gone.append(ball)
				"ground":
					ball.age = float(ball.age) + YardBall.STEP
					ball.h = maxf(0.0, float(ball.h) - 320.0 * YardBall.STEP)
					if float(ball.away) > 0.0:
						# Errou: sai rolando para longe (o Tiro vai atrás).
						ball.away = float(ball.away) - YardBall.STEP
						var far := minf(3.0, float(ball.z) + float(d.miss.roll_z) * YardBall.STEP)
						var side := 1.0 if float(ball.x) >= 0.0 else -1.0
						var limit := YardBall.half_visible(far) - 30.0
						ball.x = clampf(float(ball.x) * YardBall.scale_at(float(ball.z)) / YardBall.scale_at(far) + side * float(d.miss.roll_x) * YardBall.STEP, -limit, limit)
						ball.z = far
						ball.spin = float(ball.spin) + YardBall.STEP * 8.0
				"drop":
					ball.lt = float(ball.lt) + YardBall.STEP
					var s := clampf(float(ball.lt) / float(d.party.fall), 0.0, 1.0)
					ball.h = float(d.party.height) * (1.0 - s * s)
					ball.spin = float(ball.spin) + YardBall.STEP * 4.0
					if s >= 1.0:
						ball.state = "hand"
						ball.h = 0.0
						_emit("drop_in", 0.0, 0.0, 10.0, {"id": ball.id})
		for ball: Dictionary in gone:
			balls.erase(ball)

	func _squash(lane: int, x: float) -> void:
		for o: Dictionary in objects:
			if o.kind == "trampoline" and int(o.lane) == lane and o.state != "leave" and absf(float(o.x) - x) <= float(o.width) * 0.6:
				o.state = "squash"
				o.t = 0.0

	func _arrive(ball: Dictionary) -> void:
		var path: Dictionary = ball.path
		var lane := int(path.end_lane)
		var x := float(path.end_x)
		var z := float(lane) if lane > 0 else float(path.z)
		ball.x = x
		ball.z = z
		ball.state = "ground"
		ball.h = 0.0
		var multiplier: float = float(d.bounce.mult[mini(int(path.bounces), 2)])
		_record_row(ball)
		var found: Array = [] if bool(path.blocked) else _find_targets(lane, x, bool(path.high), bool(ball.giant), time, int(path.bounces) > 0)
		_cat_hit(lane, x, z)
		var hen := _one("hen")
		if found.is_empty():
			if _late_bounce(ball, lane, x):
				return
			_emit("land", x, z, 0.0, {"id": ball.id, "blocked": bool(path.blocked)})
			if not bool(ball.party) and not hen.is_empty() and _hen_catches(lane, x, time):
				_hen_takes(hen, ball)
				return
			if bool(path.blocked):
				_cloth_fall(int(path.cloth), x)
				_miss(ball, lane, "cloth")
				return
			_miss(ball, lane, "wind" if bool(path.wind) else "")
			return
		_last_x = x
		var points := 0
		var before := combo
		for o: Dictionary in found:
			points += _hit(o)
		# Acerto direto só sobe o combo até `direct_combo`: para ir além é preciso quicar.
		if int(path.bounces) > 0 or combo < int(d.direct_combo):
			combo += 1
		max_combo = maxi(max_combo, combo)
		hits += 1
		if int(path.bounces) > 0:
			bounce_hits += 1
		var total := roundi(points * multiplier * combo_mult())
		score += total
		if multiplier > 1.0:
			bounce_points += total
		ball.h = float(found[0].h)
		_emit("hit", x, z, ball.h, {"id": ball.id, "points": total, "bounces": mini(int(path.bounces), 2), "giant": ball.giant,
				"kind": str(found[0].kind), "object": int(found[0].id)})
		if combo_mult() > combo_mult(before):
			_emit("combo_up", x, z, ball.h, {"combo": combo, "mult": combo_mult()})
		if combo != before and combo % int(d.giant_every) == 0:
			_give_giant()
		if bool(plan.tutorial) and ((tutorial_step == 0 and int(path.bounces) == 0) or (tutorial_step == 2 and int(path.bounces) >= 1)):
			tutorial_step += 1
			_tutorial_from = throws
		ball.giant = false

	## A bolona vem com o Tiro: fica marcada e ele a traz no lugar da comum (na festa, na próxima que cair).
	func _give_giant() -> void:
		if giant_ready or _giant_next:
			return
		_giant_next = true
		_emit("giant", float(dog.x), float(dog.z), 40.0)

	## Acerto num alvo: devolve os pontos (antes dos multiplicadores) e tira/troca o objeto.
	func _hit(o: Dictionary) -> int:
		var kind := str(o.kind)
		var rules: Dictionary = d.targets[kind]
		var points := int(rules.points)
		var gone := true
		if kind == "blocks":
			if absf(float(o.x) - _last_x) <= float(d.hit.base_center):
				points = int(rules.all)
			else:
				o.hp = int(o.hp) - 1
				gone = int(o.hp) <= 0
			_emit("block_fall", o.x, o.z, 30.0, {"object": o.id, "left": 0 if gone else int(o.hp)})
		if kind == "star":
			stars += 1
		elif kind == "balloon":
			balloon_hits += 1
		elif kind == "ducks":
			duck_hits += 1
		if rules.has("all") and int(rules.get("count", 1)) > 1:
			var key := str(o.group)
			_group[key] = int(_group.get(key, 0)) + 1
			if int(_group[key]) >= int(rules.count):
				points += int(rules.all)
				_group.erase(key)
		_count_wish(kind, o)
		if not gone:
			return points
		o.state = "hit"
		o.t = 0.0
		var item: Dictionary = (o.item as Dictionary).duplicate()
		if int(rules.get("count", 1)) > 1:
			item["offset"] = float(o.offset)
			item["group"] = str(o.group)
		if kind == "gift":
			return points
		# Volta outro: já, se o campo ficaria pobre; senão daqui a pouco.
		var direct := int(o.lane) < 3
		var poor := _alive(direct) < (2 if direct else int(d.field.far_min))
		if kind == "star":
			_spawns.append([time + float(d.match.respawn) * 4.0, item])
		elif poor:
			_spawn(item)
		else:
			_spawns.append([time + float(d.match.respawn), item])
		return points

	func _count_wish(kind: String, o: Dictionary) -> void:
		if wish.is_empty() or bool(wish.done) or str(wish.kind) != kind:
			return
		wish.have = int(wish.have) + 1
		if int(wish.have) >= int(wish.need):
			wish.done = true
			wishes_done += 1
			score += int(d.wish.points)
			_emit("wish_done", o.x, o.z, 60.0, {"points": int(d.wish.points), "kind": kind})
			_give_giant()

	var _last_x := 0.0

	## Errou. `danger` = "cloth"/"wind" quando foi um perigo: o combo volta a zero.
	func _miss(ball: Dictionary, lane: int, danger: String = "") -> void:
		ball.giant = false
		var x := float(ball.x)
		var z := float(ball.z)
		var fetcher := _owner(int(ball.id))
		if danger == "" and not bool(ball.party) and not fetcher.is_empty() and str(fetcher.distract) == "" \
				and _travel(fetcher.get("start", fetcher.home), Vector2(x, z)) <= float(d.trip.catch_reach):
			ball.state = "carry"
			ball.total = maxf(float(ball.trip) + 0.35, float(ball.total) * float(d.trip.catch))
			fetcher.pose = "jump"
			fetcher.jump = float(d.trip.jump)
			fetcher.carry_total = -1.0
			fetcher.x = x
			fetcher.z = z
			catches += 1
			score += int(d.catch_points)
			_emit("catch_air", x, z, 40.0, {"id": ball.id, "points": int(d.catch_points), "who": fetcher.who})
			return
		_emit("miss", x, z, 0.0, {"id": ball.id})
		if danger != "" and not bool(ball.party):
			dangered += 1
			lost_seconds += float(d.miss.seconds)
			if danger == "wind":
				_emit("pull", x, z, 30.0, {"id": ball.id})
			_break_combo(x, z)
		elif combo > 0:
			# Cai `miss.tiers` degraus do multiplicador, não zera.
			var at := 0
			for i in (d.combo as Array).size():
				if combo >= int(d.combo[i][0]):
					at = i
			var next := int(d.combo[maxi(0, at - int(d.miss.tiers))][0])
			if next != combo:
				combo = next
				_emit("combo_down", x, z, 0.0, {"combo": combo, "mult": combo_mult()})
		if bool(ball.party):
			return
		ball.away = float(d.miss.seconds)
		ball.total = float(ball.total) + float(d.miss.seconds)

	func _break_combo(x: float, z: float) -> void:
		if combo <= 0:
			return
		_emit("combo_break", x, z, 20.0, {"combo": combo})
		combo = 0
		_emit("combo_down", x, z, 0.0, {"combo": 0, "mult": 1.0})

	# --- Tiro e amigo ---

	func _ball(id: int) -> Dictionary:
		for ball: Dictionary in balls:
			if int(ball.id) == id:
				return ball
		return {}

	func _owner(ball_id: int) -> Dictionary:
		for fetcher: Dictionary in [dog, friend]:
			if not fetcher.is_empty() and int(fetcher.ball) == ball_id:
				return fetcher
		return {}

	func _travel(from: Vector2, to: Vector2) -> float:
		var dx := (to.x - from.x) / float(d.fetcher.vx)
		var dz := (to.y - from.y) / float(d.fetcher.vz)
		return sqrt(dx * dx + dz * dz)

	## Onde a bolinha jogada vai parar.
	func _landing(ball: Dictionary) -> Vector2:
		var path: Dictionary = ball.path
		return Vector2(float(path.end_x), float(path.end_lane) if int(path.end_lane) > 0 else float(path.z))

	## Tempo total do soltar até voltar, pela distância, e quem vai buscar (quem está livre e mais perto).
	func _plan_trip(ball: Dictionary, path: Dictionary) -> void:
		var to := _landing(ball)
		var rows: Array = d.trip.rows
		var z := clampf(to.y, 1.0, 3.0)
		var low := mini(int(z) - 1, 1)
		ball.total = lerpf(float(rows[low]), float(rows[low + 1]), z - 1.0 - low)
		ball.row = clampi(roundi(z), 1, 3)
		if bool(ball.party):
			return
		var chosen := {}
		for fetcher: Dictionary in [dog, friend]:
			if fetcher.is_empty() or int(fetcher.ball) >= 0:
				continue
			if chosen.is_empty() or _travel(Vector2(fetcher.x, fetcher.z), to) < _travel(Vector2(chosen.x, chosen.z), to):
				chosen = fetcher
		if not chosen.is_empty():
			_assign(chosen, ball)

	func _assign(fetcher: Dictionary, ball: Dictionary) -> void:
		fetcher.ball = ball.id
		fetcher.cheered = false
		fetcher.hold = 0.0
		fetcher.carry_total = -1.0
		fetcher.start = Vector2(fetcher.x, fetcher.z)
		if str(fetcher.distract) != "":
			# Distraído: demora um pouco a perceber (tocar nele resolve na hora).
			fetcher.hold = float(d.trip.distracted)
			ball.total = float(ball.total) + float(d.trip.distracted)

	func _cheer(fetcher: Dictionary) -> void:
		fetcher.cheered = true
		cheers += 1
		var ball := _ball(int(fetcher.ball))
		var least := float(ball.trip) + 0.25
		if ball.state == "fly":
			var flying := 0.0
			for leg: Dictionary in ball.legs:
				flying += float(leg.seconds)
			least = flying + 0.3
		ball.total = maxf(least, float(ball.trip) + (float(ball.total) - float(ball.trip)) * float(d.trip.cheer))
		_emit("cheer", fetcher.x, fetcher.z, 70.0, {"who": fetcher.who, "id": ball.id})

	## Galinha ou gatinho levaram: o Tiro corre atrás e a volta não passa do limite.
	func _stolen(ball: Dictionary, who: String, x: float, z: float) -> void:
		var before := float(ball.total)
		ball.stolen = float(ball.trip)
		ball.total = minf(float(ball.trip) + float(d.trip.stolen), float(d.trip.cap_stolen))
		ball.away = 0.0
		dangered += 1
		lost_seconds += maxf(0.0, float(ball.total) - before)
		var fetcher := _owner(int(ball.id))
		if not fetcher.is_empty():
			fetcher.jump = 0.0
			fetcher.carry_total = -1.0
		_break_combo(x, z)
		_emit("steal", x, z, 30.0, {"id": ball.id, "who": who})
		_emit("chase", x, z, 30.0, {"id": ball.id, "who": who, "seconds": float(ball.total) - float(ball.trip)})

	## Passo para chegar em `to` daqui a `seconds`.
	func _approach(fetcher: Dictionary, to: Vector2, seconds: float) -> void:
		var f := clampf(YardBall.STEP / maxf(YardBall.STEP, seconds), 0.0, 1.0)
		if absf(to.x - float(fetcher.x)) > 2.0:
			fetcher.side = signf(to.x - float(fetcher.x))
		fetcher.x = lerpf(float(fetcher.x), to.x, f)
		fetcher.z = lerpf(float(fetcher.z), to.y, f)

	func _step_fetcher(fetcher: Dictionary) -> void:
		var ball := _ball(int(fetcher.ball))
		if ball.is_empty() or ball.state == "hand":
			fetcher.ball = -1
			# Outra bolinha esperando no chão (bolinha que apita)?
			for other: Dictionary in balls:
				if not bool(other.party) and other.state != "hand" and _owner(int(other.id)).is_empty():
					_assign(fetcher, other)
					var back := float(other.trip) + maxf(0.6, float(d.trip.rows[int(other.row) - 1]) * 0.55)
					other.total = minf(float(d.trip.cap) + float(other.trip) * 0.5, maxf(float(other.total), back))
					return
			if str(fetcher.distract) != "":
				fetcher.distract_t = float(fetcher.distract_t) + YardBall.STEP
				if float(fetcher.distract_t) >= float(d.fetcher.distract_max):
					_end_distract(fetcher)
				return
			var home: Vector2 = fetcher.home
			var away := _travel(Vector2(fetcher.x, fetcher.z), home)
			_approach(fetcher, home, away)
			fetcher.pose = "idle" if away < 0.02 else "run"
			return
		ball.trip = float(ball.trip) + YardBall.STEP
		ball.total = minf(float(ball.total), float(d.trip.cap_stolen if float(ball.stolen) >= 0.0 else d.trip.cap))
		if float(fetcher.hold) > 0.0:
			fetcher.hold = float(fetcher.hold) - YardBall.STEP
			if float(fetcher.hold) <= 0.0:
				_end_distract(fetcher)
			return
		if str(fetcher.distract) != "":
			_end_distract(fetcher)
		var left := float(ball.total) - float(ball.trip)
		var jumping := float(fetcher.jump) > 0.0
		if jumping:
			fetcher.jump = float(fetcher.jump) - YardBall.STEP
		match str(ball.state):
			"fly":
				var flying := 0.0
				for leg: Dictionary in ball.legs:
					flying += float(leg.seconds)
				fetcher.pose = "run"
				_approach(fetcher, _landing(ball), flying - float(ball.age))
			"ground":
				fetcher.pose = "run"
				var at := Vector2(ball.x, ball.z)
				_approach(fetcher, at, maxf(float(ball.away), float(d.trip.arrive)))
				if float(ball.away) <= 0.0 and _travel(Vector2(fetcher.x, fetcher.z), at) < 0.04:
					ball.state = "carry"
					fetcher.pose = "pick"
					fetcher.jump = float(d.trip.pickup)
					fetcher.carry_total = -1.0
					_emit("pick", fetcher.x, fetcher.z, 10.0, {"id": ball.id, "who": fetcher.who})
			"hen", "cat":
				fetcher.pose = "run"
				var at := Vector2(ball.x, ball.z)
				var chase := minf(float(ball.stolen) + float(d.trip.chase), float(ball.total) - 0.5) - float(ball.trip)
				if fetcher.cheered:
					chase *= float(d.trip.cheer)
				_approach(fetcher, at, chase)
				if chase <= YardBall.STEP:
					_take_back(ball)
					fetcher.pose = "pick"
					fetcher.carry_total = -1.0
			"carry":
				if not jumping:
					fetcher.pose = "carry"
					_carry(fetcher, ball)
				ball.x = fetcher.x
				ball.z = fetcher.z
				ball.h = 18.0
				if left <= 0.0:
					_give_back(fetcher, ball)

	## Volta para casa gastando exatamente o tempo que falta: arranca e freia de leve, sem nunca parar.
	func _carry(fetcher: Dictionary, ball: Dictionary) -> void:
		var total := float(ball.total)
		if float(fetcher.get("carry_total", -1.0)) != total:
			# Começo da volta (arranca suave) ou "Vem!" no meio (dispara).
			fetcher["spurt"] = float(fetcher.get("carry_total", -1.0)) >= 0.0
			fetcher["carry_total"] = total
			fetcher["carry_from"] = Vector2(fetcher.x, fetcher.z)
			fetcher["carry_at"] = float(ball.trip) - YardBall.STEP
		var p := clampf((float(ball.trip) - float(fetcher.carry_at)) / maxf(YardBall.STEP, total - float(fetcher.carry_at)), 0.0, 1.0)
		var s := 1.0 - (1.0 - p) * (1.0 - p) if bool(fetcher.spurt) else 0.5 * p + 0.5 * smoothstep(0.0, 1.0, p)
		var home: Vector2 = fetcher.home
		var at := (fetcher.carry_from as Vector2).lerp(home, s)
		if absf(home.x - float(fetcher.x)) > 2.0:
			fetcher.side = signf(home.x - float(fetcher.x))
		fetcher.x = at.x
		fetcher.z = at.y

	## Tira a bolinha da galinha ou do gatinho.
	func _take_back(ball: Dictionary) -> void:
		var who := "cat" if ball.state == "cat" else "hen"
		var hen := _one("hen")
		if not hen.is_empty() and int(hen.ball) == int(ball.id):
			_scare_hen(hen)
		var cat := _one("cat")
		if not cat.is_empty() and int(cat.ball) == int(ball.id):
			cat.ball = -1
			_cat_flee(cat)
		ball.state = "carry"
		_emit("rescued", ball.x, ball.z, 20.0, {"id": ball.id, "who": who})

	func _record_row(ball: Dictionary) -> void:
		ball.row = clampi(roundi(float(ball.z)), 1, 3)

	func _give_back(fetcher: Dictionary, ball: Dictionary) -> void:
		ball.state = "hand"
		ball.x = 0.0
		ball.z = 0.0
		ball.h = 0.0
		ball.age = 0.0
		if ball.stolen < 0.0:
			var row: Array = trip_times.get(int(ball.row), [0.0, 0])
			trip_times[int(ball.row)] = [float(row[0]) + float(ball.trip), int(row[1]) + 1]
		max_trip = maxf(max_trip, float(ball.trip))
		fetcher.ball = -1
		fetcher.pose = "idle"
		fetcher.x = fetcher.home.x
		fetcher.z = fetcher.home.y
		if _giant_next:
			_giant_next = false
			giant_ready = true
		if fetcher.who == "tiro":
			tiro_brought += 1
		else:
			friend_brought += 1
		_emit("return", fetcher.x, fetcher.z, 10.0, {"id": ball.id, "who": fetcher.who})
		if bool(plan.tutorial):
			# Ninguém fica preso: três arremessos sem acertar e a aula segue.
			if tutorial_step == 1:
				tutorial_step = 2
				_tutorial_from = throws
			elif throws - _tutorial_from >= int(YardBall.data().tutorial.tries):
				tutorial_step = 2 if tutorial_step == 0 else 3
				_tutorial_from = throws

	## Festa: bolinhas caem do céu na almofada, uma atrás da outra. Fora dela só mede a espera.
	func _step_supply() -> void:
		if phase == "festa" and time < duration():
			empty_for = 0.0
			if time >= _party_next and not balls.any(func(b: Dictionary) -> bool: return b.state == "hand" or b.state == "drop"):
				_party_next = time + float(d.party.every)
				_serial += 1
				var ball := _new_ball(1000 + _serial, true)
				ball.state = "drop"
				ball.h = float(d.party.height)
				if _giant_next:
					_giant_next = false
					giant_ready = true
				balls.append(ball)
			return
		if balls_in_hand() > 0 or time >= duration():
			empty_for = 0.0
			return
		empty_for += YardBall.STEP
		empty_total += YardBall.STEP
		max_empty = maxf(max_empty, empty_for)

	# --- Galinha, gatinho e distrações ---

	func _hen_takes(hen: Dictionary, ball: Dictionary) -> void:
		hen.ball = ball.id
		hen.state = "carry"
		hen["run_from"] = float(hen.x)
		ball.state = "hen"
		_stolen(ball, "hen", float(hen.x), 1.0)
		_emit("hen_grab", hen.x, 1.0, 20.0, {"id": ball.id})

	## Susto: ela desce/vai embora de onde está, levando nada.
	func _scare_hen(hen: Dictionary) -> void:
		if int(hen.ball) >= 0:
			_emit("hen_drop", hen.x, 1.0, 20.0, {"id": int(hen.ball)})
		hen.ball = -1
		_hen_scared = time
		_hen_scared_x = float(hen.x)
		if _hen_state == "sit":
			_emit("hen_off", hen.x, 1.0, 30.0)
		_hen_state = "off"
		hen.state = "off"

	func _step_hen() -> void:
		if not dangers.has("hen"):
			return
		var hen := _one("hen")
		if not hen.is_empty() and int(hen.ball) >= 0:
			# Fugindo com a bolinha: corre para o lado de onde veio.
			var rules: Dictionary = d.obstacles.hen
			hen.side = 1.0 if float(hen.x) >= 0.0 else -1.0
			hen.x = clampf(float(hen.x) + float(hen.side) * float(rules.run_speed) * YardBall.STEP, -150.0, 150.0)
			var ball := _ball(int(hen.ball))
			if not ball.is_empty():
				ball.x = hen.x
				ball.z = 1.0
				ball.h = 30.0
			return
		var now := hen_at(time)
		if not bool(now.present):
			if not hen.is_empty():
				objects.erase(hen)
			if _hen_state == "sit":
				_emit("hen_off", 0.0, 1.0, 30.0)
			_hen_state = ""
			return
		if hen.is_empty():
			hen = _add("hen", 1, float(now.x), 0.0, float(d.obstacles.hen.width), float(d.obstacles.hen.height))
			hen["side"] = -1.0 if float(now.x) > 0.0 else 1.0
			hen["ball"] = -1
			hen["danger"] = true
			_emit("danger_in", float(now.x), 1.0, 40.0, {"kind": "hen"})
		var before := float(hen.x)
		hen.x = float(now.x)
		if absf(float(hen.x) - before) > 0.05:
			hen.side = signf(float(hen.x) - before)
		hen.state = str(now.state)
		hen["warn"] = float(now.warn)
		if str(now.state) != _hen_state:
			if str(now.state) == "sit":
				_emit("hen_on_tramp", hen.x, 1.0, 40.0)
			elif _hen_state == "sit":
				_emit("hen_off", hen.x, 1.0, 30.0)
			_hen_state = str(now.state)

	func _cloth_fall(index: int, x: float) -> void:
		if index < 0:
			return
		_cloth_down[index] = time + float(d.obstacles.cloth.fall)
		_emit("cloth_fall", x, 2.0, float(d.obstacles.cloth.h), {"index": index})

	## O gatinho sobe na cerca de tempos em tempos; corre atrás da primeira bolinha que estiver fora da almofada.
	func _step_cat() -> void:
		var rules: Dictionary = d.obstacles.cat
		var cat := _one("cat")
		if cat.is_empty():
			if not dangers.has("cat") or phase != "onda" or time < _cat_next or not bool((plan.waves[wave] as Dictionary).get("cat", false)):
				return
			_cat_side = -_cat_side
			cat = _add("cat", 3, _cat_side * 150.0, 0.0, float(rules.width), float(rules.height))
			cat.state = "warn"
			cat.z = 2.5
			cat["ball"] = -1
			cat["prey"] = -1
			cat["side"] = _cat_side
			cat["danger"] = true
			cat["warn"] = 0.0
			_emit("danger_in", cat.x, cat.z, 30.0, {"kind": "cat"})
			_emit("cat_warn", cat.x, cat.z, 30.0)
			return
		var prey := _ball(int(cat.prey))
		match str(cat.state):
			"warn":
				cat.warn = clampf(float(cat.t) / float(rules.warn), 0.0, 1.0)
				if float(cat.t) >= float(rules.warn):
					for ball: Dictionary in balls:
						if not bool(ball.party) and ball.state in ["fly", "ground", "carry"]:
							cat.prey = ball.id
							cat.state = "run"
							cat.t = 0.0
							cat["from"] = Vector2(cat.x, cat.z)
							return
					if float(cat.t) >= float(rules.warn) + float(rules.wait):
						_cat_flee(cat)
			"run":
				if prey.is_empty() or prey.state in ["hand", "hen"]:
					_cat_flee(cat)
					return
				var s := clampf(float(cat.t) / float(rules.run), 0.0, 1.0)
				var p := (cat.from as Vector2).lerp(Vector2(prey.x, prey.z), s)
				cat.x = p.x
				cat.z = p.y
				if s >= 1.0 and prey.state in ["ground", "carry"]:
					cat.state = "carry"
					cat.t = 0.0
					cat.ball = prey.id
					prey.state = "cat"
					_stolen(prey, "cat", float(cat.x), float(cat.z))
					_emit("cat_grab", cat.x, cat.z, 20.0, {"id": prey.id})
			"carry":
				cat.x = clampf(float(cat.x) + float(cat.side) * float(rules.run_speed) * YardBall.STEP, -170.0, 170.0)
				if not prey.is_empty() and prey.state == "cat":
					prey.x = cat.x
					prey.z = cat.z
					prey.h = 18.0
			"flee":
				cat.x = float(cat.x) + float(cat.side) * 260.0 * YardBall.STEP
				if float(cat.t) >= 0.8:
					objects.erase(cat)

	## Bolinha que cai perto do gatinho: ele larga um presente e foge.
	func _cat_hit(lane: int, x: float, z: float) -> void:
		var rules: Dictionary = d.obstacles.cat
		var cat := _one("cat")
		if cat.is_empty() or str(cat.state) not in ["warn", "run"] or lane < 2 \
				or absf(float(cat.x) - x) > float(rules.hit_radius) or absf(float(cat.z) - z) > 1.0:
			return
		score += int(rules.gift)
		_emit("gift", cat.x, cat.z, 40.0, {"points": int(rules.gift)})
		_cat_flee(cat)

	## Marca de aviso dos perigos fixos e medidas.
	func _step_danger_marks() -> void:
		var active := false
		var blocked := false
		for o: Dictionary in objects:
			match str(o.kind):
				"cloth", "wind":
					if str(o.kind) == "wind":
						var turn := float(d.obstacles.wind.turn)
						o["warn"] = clampf(1.0 - (turn - fposmod(time, turn)), 0.0, 1.0)
					else:
						o["warn"] = 0.0
					active = active or o.state != "leave"
				"hen", "cat":
					active = true
				"trampoline":
					var taken := int(o.lane) == 1 and bool(hen_at(time).on_tramp)
					o["blocked_by"] = "hen" if taken else ""
					blocked = blocked or taken
		if phase == "onda":
			danger_steps += 1 if active else 0
			tramp_blocked_steps += 1 if blocked else 0

	func _cat_flee(cat: Dictionary) -> void:
		_cat_next = time + float(d.obstacles.cat.gap)
		var ball := _ball(int(cat.ball))
		if not ball.is_empty() and ball.state == "cat":
			# Espantado, larga ali: o Tiro pega e volta mais cedo.
			ball.state = "ground"
			ball.away = 0.0
			ball.z = clampf(float(cat.z), 1.0, 3.0)
			ball.x = cat.x
			ball.total = minf(float(ball.total), float(ball.trip) + float(d.trip.stolen) * 0.6)
			_emit("rescued", cat.x, cat.z, 20.0, {"id": ball.id, "who": "cat"})
		cat.ball = -1
		cat.state = "flee"
		cat.t = 0.0
		_emit("cat_flee", cat.x, cat.z, 30.0)

	func _step_distract() -> void:
		var list: Array = plan.distract
		if _distract_at >= list.size() or phase != "onda":
			return
		var next: Dictionary = list[_distract_at]
		if time < float(next.t) or int(dog.ball) >= 0 or balls_in_hand() == 0 or str(dog.distract) != "":
			return
		_distract_at += 1
		dog.distract = str(next.type)
		dog.distract_t = 0.0
		dog.pose = "distract"
		_emit("distract", dog.x, dog.z, 50.0, {"type_of": dog.distract, "who": "tiro"})

	func _end_distract(fetcher: Dictionary) -> void:
		fetcher.distract = ""
		fetcher.hold = 0.0
		fetcher.pose = "idle"
