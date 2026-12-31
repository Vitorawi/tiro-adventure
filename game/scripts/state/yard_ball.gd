class_name YardBall
extends RefCounted
## Motor puro da Bolinha "Vai buscar!" (docs/plans/bolinha): plano por semente e corrida em passo fixo de 1/60 (`Run`).
## Mundo em unidades `u` (px a 360 de largura): `x` de lado (0 no centro), `z` distância (1 perto, 2 meio, 3 fundo), `h` altura.
## Conteúdo e números em `data/yard_ball.json`. Sem estado global, sem tela; a tela e o robô usam a MESMA `Run`.
## A força da puxada manda na distância (linear na tela, z 0,75 a 3,25); a bolinha cai e rola um pouco para a frente.
## Colisão "encostou, acertou": em cada fileira a bolinha é comparada com o corpo DESENHADO (`bodies`), por `contact` (mira e jogo).
## Nada é sorteado depois do plano: trampolim, alvos, varal e cata-vento são funções do relógio, então a mira é exata.

const STEP := 1.0 / 60.0
const CONFIG := "res://data/yard_ball.json"
const MAX_STEPS := 6000
const TARGET_KINDS := ["blocks", "bear", "ducks", "train", "loco", "balloon", "gift", "star", "party"]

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


## Quanto vale acertar uma coisa do objetivo em cada fileira: lá longe vale mais. 0 = não conta na fase.
static func worth(level: int, kind: String, lane: int) -> int:
	var want := goal(level)
	if want.is_empty() or str(want.kind) == "bonus" \
			or str({"party": "balloon", "ducks": "duck", "loco": "train"}.get(kind, kind)) != str(want.kind):
		return 0
	return int((data().goal_worth as Array)[clampi(lane, 1, 3) - 1])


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
		return result
	var pool: Array = []
	for band: Dictionary in d.bands:
		if level >= int(band.from) and level <= int(band.to):
			pool = (band.scenes as Array).duplicate()
	if level_cfg(level).has("scenes"):   # fase com cenário próprio
		pool = (level_cfg(level).scenes as Array).duplicate()
	var order: Array = []
	while not pool.is_empty():
		order.append(pool.pop_at(rng.randi() % pool.size()))
	if order.size() > 1 and str(order[0].id) == str(opts.get("avoid", "")):
		order.append(order.pop_front())
	# Pedidos do Tiro, em ordem: o seguinte só entra quando o anterior é cumprido.
	var wishes: Array = []
	var bag: Array = []
	while wishes.size() < 12:
		if bag.is_empty():
			bag = (d.wish.kinds as Array).duplicate()
		var pick: String = str(bag.pop_at(rng.randi() % bag.size()))
		if not wishes.is_empty() and str(wishes[-1]) == pick and not bag.is_empty():
			var other: String = str(bag.pop_at(rng.randi() % bag.size()))
			bag.append(pick)
			pick = other
		wishes.append(pick)
	result["wishes"] = wishes
	# Cada onda tem uma cara (varal, cata-vento ou trampolim), em ordem sorteada.
	var faces: Array = (level_cfg(level).get("waves", []) as Array).duplicate()
	var mixed: Array = []
	while not faces.is_empty():
		mixed.append(faces.pop_at(rng.randi() % faces.size()))
	for i in int(d.match.waves):
		var face: Dictionary = mixed[i % mixed.size()] if not mixed.is_empty() else {}
		var wave := _wave(order[i % order.size()], level, rng, {"face": face})
		(result.waves as Array).append(wave)
	if rng.randf() < float(d.targets.gift.chance):
		var wave: Dictionary = result.waves[1 + rng.randi() % maxi(1, int(d.match.waves) - 1)]
		var spot := float(rng.randi_range(-2, 2)) * 10.0 + (90.0 if rng.randf() < 0.5 else -90.0)
		(wave.items as Array).append({"kind": "gift", "lane": 3, "x": spot, "range": 0.0, "speed": 0.0, "phase": 0.0})
	# Chuva de balões da festa: três fileiras, sempre no alcance.
	var speed := float(level_cfg(level).speed) + 30.0
	for i in 8:
		var lane := [1, 3, 2, 3, 1, 3, 2, 3][i] as int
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
	var face: Dictionary = opts.get("face", {})
	var tramp: bool = bool(face.get("tramp", false))
	# Um grupo andando no meio por vez; na onda do trampolim o meio é dele.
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
		if lane == 2 and (tramp or kind != walker):
			continue
		var amplitude := float(entry[3]) if entry.size() > 3 else 0.0
		if kind == "star":
			amplitude = maxf(amplitude, float(d.targets.star.drift))
		items.append(_item(kind, lane, float(entry[2]) * mirror, amplitude, speed, level, rng.randf()))
	# Sempre há um alvo bom em cada fileira.
	var fill := str(level_cfg(level).get("fill", "blocks"))
	if not items.any(func(i: Dictionary) -> bool: return int(i.lane) == 1):
		items.append(_item(fill, 1, 150.0 * mirror, 0.0, speed, level, rng.randf()))
	if not items.any(func(i: Dictionary) -> bool: return int(i.lane) == 2):
		var side := (165.0 if fill == "bear" else 140.0) * mirror
		items.append(_item(fill, 2, -side, 0.0, speed, level, rng.randf()))
		if tramp:
			items.append(_item(fill, 2, side, 0.0, speed, level, rng.randf()))
	var wave := {"scene": str(scene.id), "tramp": float(scene.get("tramp2", 0.0)) * mirror, "tramp_on": tramp, "items": items,
			"phase": rng.randf()}
	wave["cat"] = bool(face.get("cat", false))
	var still := str(face.get("still", ""))
	if still == "cloth":
		wave["cloth"] = float(scene.get("cloth", float(rng.randi_range(-3, 3)) * 10.0)) * mirror
	elif still == "wind":
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		wave["wind"] = side * absf(float(scene.get("wind", 120.0)))
	return wave


## Um item de cena pronto para nascer: perto fica parado; o meio anda; o fundo passeia devagar.
static func _item(kind: String, lane: int, x: float, amplitude: float, speed: float, level: int, phase: float) -> Dictionary:
	var d := data()
	var rules: Dictionary = d.targets[kind]
	var cfg := level_cfg(level)
	var far_scale := float(cfg.get("far_scale", d.field.far_scale))
	var pace := float(cfg.get("near", 0.0)) if lane == 1 else (maxf(speed, float(d.field.mid_speed)) if lane == 2 else maxf(speed * far_scale, float(d.targets.balloon.far_speed)))
	pace *= float(cfg.get("faster", 1.0))
	# A coisa inteira fica à vista: metade visível da fileira menos a meia largura do grupo.
	var reach := float(rules.width) * 0.5 + (int(rules.get("count", 1)) - 1) * float(rules.get("gap", 0.0)) * 0.5
	if kind == "train":
		reach += float(rules.loco_width)
	var room := maxf(0.0, half_visible(float(lane)) - reach - 4.0)
	x = clampf(x, -room, room)
	if kind == "blocks" and lane == 3 and level >= int(rules.get("move_from", 99)):
		amplitude = maxf(amplitude, float(rules.drift))
	amplitude = minf(amplitude, room - absf(x))
	return {"kind": kind, "lane": lane, "x": x, "range": amplitude if pace > 0.0 else 0.0,
			"speed": pace if amplitude > 0.0 or bool(rules.get("cross", false)) else 0.0, "phase": phase}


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
	## Pedido do Tiro: {kind, have, need, done, points}. Só troca quando cumprido (vazio só na aula).
	var wish: Dictionary = {}
	var _wish_index := 0
	var stars_lit := 0
	var _wish_wait := 0.0
	var _wish_gap := 0.0
	var far_hits := 0
	var bonus_hits := 0
	var row_hits: Array[int] = [0, 0, 0]
	var _hen_spots: Dictionary = {}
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
	var _gold_id := -1
	var _gold_wait := 1.0
	var _gold_from := -1000.0
	var _gold_count := 0
	var _cooldown := 0.0
	var _distract_at := 0
	## Medidas dos perigos: bolinhas que um perigo pegou, segundos que ele custou e passos com o trampolim tomado.
	var dangered := 0
	var lost_seconds := 0.0
	var tramp_blocked_steps := 0
	var danger_steps := 0
	var dangers: Array = []
	var _hen_lane := 1
	var _tramp_back := 0.0  # o trampolim some um tempo depois de usado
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
		stars_lit = 1 if YardBall.goal(level).is_empty() else 0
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
		if not bool(plan.tutorial):
			_new_wish()

	func _new_ball(id: int, party: bool) -> Dictionary:
		return {"id": id, "state": "hand", "x": 0.0, "z": 0.0, "h": 0.0, "spin": 0.0, "giant": false, "age": 0.0,
				"party": party, "legs": [], "leg": 0, "lt": 0.0, "path": {}, "rest": 0.0, "away": 0.0,
				"trip": 0.0, "total": 0.0, "row": 1, "stolen": -1.0}

	func _new_fetcher(who: String, home: Array) -> Dictionary:
		return {"who": who, "x": float(home[0]), "z": float(home[1]), "home": Vector2(float(home[0]), float(home[1])),
				"pose": "idle", "side": -1.0 if float(home[0]) < 0.0 else 1.0, "distract": "", "distract_t": 0.0,
				"ball": -1, "wait": 0.0, "jump": 0.0, "cheered": false, "hold": 0.0, "speed": 0.0}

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
		return {"far": far_hits, "bonus": bonus_hits, "balloon": balloon_hits, "duck": duck_hits, "star": stars,
				"hen": hen_scares, "catch": catches, "wish": wishes_done}

	## O que a fase conta: as coisas do objetivo ou, sem objetivo, os pontos.
	func value() -> int:
		if bool(plan.tutorial):
			return score
		match str(YardBall.goal(level).get("kind", "")):
			"":
				return score
			"balloon", "duck", "bear", "train":
				return int(wish.get("have", 0))
			var kind:
				return int(tally().get(kind, 0))

	func report() -> Dictionary:
		return {"v": 1, "seed": int(plan.seed), "level": level, "steps": steps, "inputs": inputs.duplicate(true)}

	func _emit(type: String, x: float, z: float, h: float, extra: Dictionary = {}) -> void:
		var event := {"type": type, "x": x, "z": z, "h": h, "pos": YardBall.project(x, z, h, view_extra), "t": time}
		event.merge(extra)
		events.append(event)

	# --- Mira ---

	## Onde o trampolim (só no meio) estará no instante `at` (NAN = não há).
	func tramp_x(lane: int, at: float) -> float:
		if tramp_width(lane, at) <= 0.0:
			return NAN
		var w: Dictionary = plan.waves[_wave_at(at)]
		var rules: Dictionary = d.obstacles.tramp
		var amplitude := float(rules.range)
		var speed := float(cfg.tramp_speed)
		return float(w.tramp) * float(rules.center_weight) + amplitude * YardBall._tri(float(w.phase) + at * speed / (4.0 * amplitude))

	## Largura do trampolim no instante `at` (0 = não há: só em algumas ondas do nível 3 em diante).
	func tramp_width(lane: int, at: float = -1.0) -> float:
		at = time if at < 0.0 else at
		if lane != 2 or at < _tramp_back or _is_party(at) or not bool(plan.waves[_wave_at(at)].get("tramp_on", false)):
			return 0.0
		return float(cfg.tramp)

	func _wave_at(at: float) -> int:
		return clampi(int(at / float(d.match.wave_seconds)), 0, (plan.waves as Array).size() - 1)

	## Centro do varal no instante `at` (NAN = sem varal). As roupas ficam em centro + (i - 1) * gap.
	func cloth_x(at: float) -> float:
		var w: Dictionary = plan.waves[_wave_at(at)]
		if not w.has("cloth") or _is_party(at):
			return NAN
		var rules: Dictionary = d.obstacles.cloth
		return float(w.cloth) + float(rules.sway) * sin(TAU * at / float(rules.period))

	# --- Galinha: a posição é função do relógio (só um susto a muda), então a mira é exata ---

	## Onde a galinha estará em `at`: {present, x, lane, on_tramp, state, warn}.
	func hen_at(at: float) -> Dictionary:
		var rules: Dictionary = d.obstacles.hen
		var none := {"present": false, "x": 0.0, "lane": 1, "on_tramp": false, "state": "", "warn": 0.0}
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
				return {"present": true, "x": lerpf(_hen_scared_x, _hen_side * 250.0, p), "lane": _hen_lane, "on_tramp": false, "state": "off", "warn": 0.0}
			from = _hen_scared + leave + float(rules.gap)
		if at < from:
			return none
		var visit := int((at - from) / cycle)
		var side := _hen_side * (1.0 if visit % 2 == 0 else -1.0)
		var u := (at - from) - visit * cycle
		var spot := _hen_spot(visit, from + visit * cycle + walk)
		var on_tramp: bool = bool(spot.tramp) and tramp_width(2, at) > 0.0
		var lane := int(spot.lane)
		var seat := tramp_x(2, at) if on_tramp else float(spot.x)
		if u < walk:
			return {"present": true, "x": lerpf(side * 250.0, seat, u / walk), "lane": lane, "on_tramp": false, "state": "walk", "warn": u / walk}
		if u < walk + sit:
			return {"present": true, "x": seat, "lane": lane, "on_tramp": on_tramp, "state": "sit", "warn": 1.0}
		if u < walk + sit + leave:
			return {"present": true, "x": lerpf(seat, -side * 250.0, (u - walk - sit) / leave), "lane": lane, "on_tramp": false, "state": "off", "warn": 0.0}
		return none

	## Onde ela vai ciscar nesta visita: na frente de um alvo de perto ou do meio (nunca o do pedido), ou no trampolim.
	func _hen_spot(visit: int, at: float) -> Dictionary:
		var key := "%d:%d" % [int(_hen_scared * 60.0), visit]
		if _hen_spots.has(key):
			return _hen_spots[key]
		var spot := {}
		if tramp_width(2, at) > 0.0 and visit % 2 == 1:
			spot = {"lane": 2, "x": 0.0, "tramp": true}
		else:
			var wanted := str(wish.get("kind", ""))
			var near: Array = []
			var mirrored := 150.0
			for item: Dictionary in plan.waves[_wave_at(at)].items:
				if int(item.lane) == 3 or str(item.kind) in ["ducks", "train"]:
					continue
				if str(item.kind) == wanted:
					mirrored = -float(item.x)
					continue
				near.append(item)
			if near.is_empty():
				spot = {"lane": 1, "x": mirrored, "tramp": false}
			else:
				var item: Dictionary = near[(visit + int(plan.seed)) % near.size()]
				spot = {"lane": int(item.lane), "x": float(item.x), "tramp": false}
		_hen_spots[key] = spot
		return spot

	## Lado para onde o cata-vento está jogando no instante `at` (-1 ou 1).
	func wind_side(at: float) -> float:
		return 1.0 if fposmod(at / float(d.obstacles.wind.turn), 2.0) < 1.0 else -1.0

	func wind_exit(at: float) -> float:
		var w: Dictionary = plan.waves[_wave_at(at)]
		var room := YardBall.half_visible(2.0) - 20.0
		return clampf(float(w.get("wind", 0.0)) + wind_side(at) * float(d.obstacles.wind.throw), -room, room)

	func _is_party(at: float) -> bool:
		return not bool(plan.tutorial) and at >= float(d.match.waves) * float(d.match.wave_seconds)

	## Distância `z` cuja linha do chão fica na altura de tela `y`.
	static func _z_at(y: float) -> float:
		var rows: Array = YardBall.data().lanes
		for i in range(1, rows.size()):
			if y >= float(rows[i][1]) or i == rows.size() - 1:
				var a: Array = rows[i - 1]
				var b: Array = rows[i]
				return lerpf(float(a[0]), float(b[0]), clampf((y - float(a[1])) / (float(b[1]) - float(a[1])), 0.0, 1.0))
		return 0.0

	## Fileira que uma bolinha caída em `z` alcança rolando (0 = nenhuma): de 0,15 atrás até 0,35 à frente.
	func _lane_of(z: float) -> int:
		for lane in [1, 2, 3]:
			if lane - z >= -float(d.aim.window_back) - 0.0001 and lane - z <= float(d.flight.roll_z) + 0.0001:
				return lane
		return 0

	## Onde o puxão (dedo atual − dedo inicial, em u; para baixo = y positivo) manda a bolinha, sem obstáculos.
	## O comprimento anda o anel em linha reta na tela (mesmo tanto por u de puxada); a direção é a do dedo.
	func spot(drag: Vector2) -> Dictionary:
		var rules: Dictionary = d.aim
		var length := drag.length()
		var tap := length < float(rules.tap)
		if not tap and drag.y < float(rules.cancel_up):
			return {}
		var low: float = float(rules.pull[0])
		var high: float = float(rules.pull[1])
		var near_y := YardBall.lane_y(float(rules.z[0]))
		var angle := 0.0
		var power := 0.0
		var y := YardBall.lane_y(float(rules.tap_z))
		if not tap:
			var limit_angle := deg_to_rad(float(rules.max_angle))
			angle = clampf(atan2(-drag.x, drag.y), -limit_angle, limit_angle)
			var slope := (near_y - YardBall.lane_y(float(rules.z[1]))) / (high - low)
			slope = minf(slope, float(rules.max_rate) * cos(angle))
			var pulled := clampf(length, low, high)
			power = (pulled - low) / (high - low)
			y = near_y - slope * (pulled - low)
		var z := _z_at(y)
		var x := tan(angle) * (YardBall.lane_y(0.0) - y) / YardBall.scale_at(z)
		var limit := YardBall.half_visible(z) - float(rules.margin)
		return {"x": clampf(x, -limit, limit), "z": z, "lane": _lane_of(z), "tap": tap, "power": power}

	## Caminho inteiro previsto agora (o que acontece se soltar já): {ok, tap, power (0..1), x, z (queda), lane (fileira que
	## alcança; 0 = entre fileiras; o voo/rolagem TERMINA no primeiro contato), end_h, contact_lane (0 = nada no caminho), legs: [{from: Vector3(x, z, h), to, seconds, peak}] (voo; 2 com vento ou trampolim),
	## roll: {from, to} ({} = não rola), bonus (vai ao trampolim), bounce, hits_trampoline, bounces, end_x, end_z, end_lane,
	## high, blocked, wind, seconds, target (id do alvo previsto, -1 = nada), danger: {kind, x, z, h, leg, s} ({} = livre),
	## deflect: {x, z, side, to_x} do cata-vento ({} = não), land_at, hit_at}. `blind` (robô distraído) ignora galinha e varal.
	func aim(drag: Vector2, giant: bool = false, blind: bool = false) -> Dictionary:
		var first := spot(drag.snapped(Vector2(0.01, 0.01)))
		if first.is_empty():
			return {"ok": false}
		giant = giant or giant_ready or _giant_next
		var flight: Dictionary = d.flight
		var x := float(first.x)
		var z := float(first.z)
		var lane := int(first.lane)
		var reach := clampf((z - 1.0) / 2.0, 0.0, 1.0)
		var seconds := lerpf(float(flight.near), float(flight.far), reach)
		var peak := lerpf(float(flight.peak), float(flight.peak_far), reach)
		var from := Vector3(0.0, 0.0, 30.0)
		var legs: Array = [{"from": from, "to": Vector3(x, z, 0.0), "seconds": seconds, "peak": peak, "t0": time}]
		var at := time + seconds
		var blocked := false
		var wind := false
		var bonus := false
		var target := -1
		var danger := {}
		var deflect := {}
		var cloth := -1
		var roll := {}
		var contact_lane := 0
		var hit_at := at
		var found := _trace(legs[0], giant, blind)
		if not found.is_empty() and str(found.contact.kind) == "wind":
			# O vento pega no meio do caminho e joga de lado: o resto do voo vai para a saída.
			wind = true
			_cut(legs[0], float(found.s))
			var mid: Vector3 = legs[0].to
			x = wind_exit(float(found.at))
			z = maxf(z, mid.y + 0.05)
			deflect = {"x": mid.x, "z": mid.y, "side": wind_side(float(found.at)), "to_x": x}
			legs.append({"from": mid, "to": Vector3(x, z, 0.0), "seconds": float(flight.bounce), "peak": float(flight.peak), "kind": "wind",
					"t0": float(found.at)})
			at = float(found.at) + float(flight.bounce)
			found = _trace(legs[1], giant, blind)
		var land_at := at
		hit_at = at
		if not found.is_empty():
			# Parou no ar: a última perna termina no contato.
			_cut(legs[-1], float(found.s))
			var stop: Vector3 = legs[-1].to
			x = stop.x
			z = stop.y
			land_at = float(found.at)
		else:
			var width := tramp_width(2, at)
			if lane == 2 and not wind and width > 0.0 and absf(x - tramp_x(2, at)) <= width * 0.5 + float(d.hit.tramp_extra):
				if not blind and bool(hen_at(at).on_tramp):
					danger = {"kind": "hen", "x": x, "z": 2.0, "h": 0.0, "leg": legs.size() - 1, "s": 1.0}
				else:
					bonus = true
					var up := float(flight.bonus)
					var best := _best_far(at + up)
					var goal := Vector3(x * 1.4, 3.0, 0.0)
					if not best.is_empty():
						target = int(best.id)
						goal = Vector3(_object_x(best, at + up), 3.0, float(best.h))
					legs.append({"from": Vector3(x, z, 0.0), "to": goal, "seconds": up, "peak": float(flight.bonus_peak), "kind": "bonus", "t0": at})
					x = goal.x
					z = 3.0
					lane = 3
					hit_at = at + up
			else:
				# Caiu curto: rola até `roll_reach` para alcançar o que está logo adiante.
				var speed := float(flight.roll_z) / float(flight.roll_seconds)
				var ground := {"from": Vector3(x, z, 0.0), "to": Vector3(x, z + float(flight.roll_reach), 0.0),
						"seconds": float(flight.roll_reach) / speed, "peak": 0.0, "t0": at}
				found = _trace(ground, giant, blind)
				if not found.is_empty():
					_cut(ground, float(found.s))
				elif danger.is_empty():
					_cut(ground, float(flight.roll_z) / float(flight.roll_reach))
				roll = ground
		var end_h := 0.0
		if not found.is_empty():
			contact_lane = int(found.lane)
			lane = contact_lane
			hit_at = float(found.at)
			var last: Dictionary = roll if not roll.is_empty() else legs[-1]
			var stop: Vector3 = last.to
			x = stop.x
			z = stop.y
			end_h = stop.z
			var what: Dictionary = found.contact
			match str(what.kind):
				"hit":
					target = int(what.found[0].id)
				"cloth":
					blocked = true
					cloth = int(what.index)
					danger = {"kind": "cloth", "x": x, "z": z, "h": end_h, "leg": legs.size() - 1, "s": 1.0}
				"hen":
					danger = {"kind": "hen", "x": x, "z": z, "h": end_h, "leg": legs.size() - 1, "s": 1.0}
				"wind":
					# Rolando no cabinho do cata-vento: para ali.
					danger = {"kind": "wind", "x": x, "z": z, "h": end_h, "leg": legs.size() - 1, "s": 1.0}
		elif not bonus:
			if not roll.is_empty():
				z = (roll.to as Vector3).y
			lane = _lane_of(z) if danger.is_empty() else lane
		var total := 0.0
		for leg: Dictionary in legs:
			total += float(leg.seconds)
		var end_z := z
		if not roll.is_empty():
			total += float(roll.seconds)
		var after: Array = []
		for i in range(1, legs.size()):
			after.append(legs[i].to)
		return {"ok": true, "tap": first.tap, "power": first.power, "x": first.x, "z": first.z, "raw_z": first.z, "lane": first.lane,
				"legs": legs, "roll": roll, "bonus": bonus, "bounce": after, "hits_trampoline": bonus, "bounces": int(bonus or wind),
				"end_x": x, "end_z": end_z, "end_h": end_h, "end_lane": lane, "contact_lane": contact_lane, "high": false, "blocked": blocked,
				"wind": wind, "seconds": total, "target": target, "giant": giant, "ready": can_throw(), "danger": danger, "deflect": deflect,
				"cloth": cloth, "land_at": land_at, "hit_at": hit_at}

	## O melhor alvo do fundo no instante `at` (para onde o trampolim joga).
	func _best_far(at: float) -> Dictionary:
		var best := {}
		var value := -1.0
		for o: Dictionary in objects:
			if int(o.lane) != 3 or not hittable(o) or o.kind == "loco" or absf(_object_x(o, at)) > YardBall.half_visible(3.0) - 10.0:
				continue
			var worth := float(d.targets[str(o.kind)].get("factor", 0.1))
			if worth > value:
				value = worth
				best = o
		return best

	## Ponto do caminho previsto na fração `s` (0..1) da perna `leg` (a tela desenha o pontilhado com isto).
	static func arc(leg: Dictionary, s: float) -> Vector3:
		var a: Vector3 = leg.from
		var b: Vector3 = leg.to
		var p := a.lerp(b, s)
		p.z += float(leg.peak) * 4.0 * s * (1.0 - s)
		return p

	## Onde o desenho do objeto está em `at`: {x, lo, hi (alturas sobre o chão), half}.
	func body(o: Dictionary, at: float) -> Dictionary:
		var bodies: Dictionary = d.bodies
		var kind := str(o.kind)
		var key := kind if kind != "train" else ("train_blue" if int(o.id) % 2 == 0 else "train_pink")
		var b: Array = bodies[key]
		var x := float(o.x) if kind in ["hen", "wind", "cat"] else _object_x(o, at)
		var h := float(o.h)
		var top := float(b[2])
		match kind:
			"bear":
				var room := YardBall.half_visible(float(o.lane)) - float(o.width) * 0.5 - 4.0
				x = clampf(x, -room, room)
			"balloon":
				var rules: Dictionary = d.targets.balloon
				if level >= int(rules.rise_from):
					h = float(rules.h) + float(rules.rise) * sin(at * 1.7 + float(o.get("phase", 0.0)) * TAU)
			"blocks":
				top = float((bodies.block_tops as Array)[clampi(int(o.hp), 1, 3)])
		var size := float(o.get("size", 1.0))
		# Encolhe em volta do ponto em que o desenho se apoia (o chão, ou o meio do balão e da estrela).
		var anchor := h + (46.0 if kind == "party" else 0.0)
		var shift := 46.0 if kind == "party" else 0.0
		return {"x": x, "half": float(b[0]) * size, "lo": anchor + (float(b[1]) - shift) * size, "hi": anchor + (top - shift) * size}

	## A ÚNICA conta de colisão (mira e jogo): bolinha com centro na altura `h` + 0,8 raio, em (x, fileira), no instante `at`.
	## {} = passa; {kind: "cloth", index}, {kind: "hen"}, {kind: "wind"} ou {kind: "hit", found: [alvos, o primeiro vale]}.
	## Perigo vem na frente do alvo da mesma fileira e só bate se o desenho encosta; alvo tem folga generosa.
	func contact(lane: int, x: float, h: float, at: float, giant: bool, blind: bool = false) -> Dictionary:
		var hit_rules: Dictionary = d.hit
		var radius := float(hit_rules.radius) * (2.0 if giant else 1.0)
		var centre := Vector2(x, h + radius * 0.8)
		var bodies: Dictionary = d.bodies
		# Alvo acertado em cheio (centro da bolinha no desenho) ganha do perigo em que ela só raspa.
		var full := false
		for o: Dictionary in objects:
			if int(o.lane) == lane and hittable(o):
				var solid := body(o, at)
				full = full or _touches(centre, float(solid.x), float(solid.half), float(solid.lo), float(solid.hi), 0.0)
		var near := 0.0 if full else radius + float(hit_rules.danger_slack)
		if not blind:
			var hen := hen_at(at)
			var real := _one("hen")
			if bool(hen.present) and int(hen.lane) == lane and str(hen.state) != "off" and (real.is_empty() or int(real.ball) < 0):
				var b: Array = bodies.hen
				if _touches(centre, float(hen.x), float(b[0]), float(b[1]), float(b[2]), near):
					return {"kind": "hen"}
		# Varal e cata-vento só batem depois de aparecer inteiros na troca de cena.
		var shown := fposmod(at, float(d.match.wave_seconds)) >= float(d.match.enter)
		if lane == 2 and shown and not giant and not _is_party(at):
			var w: Dictionary = plan.waves[_wave_at(at)]
			if not blind and w.has("cloth"):
				var rules: Dictionary = d.obstacles.cloth
				var b: Array = bodies.cloth
				var count := int(rules.count)
				for i in count:
					var at_x := cloth_x(at) + (i - (count - 1) * 0.5) * float(rules.gap)
					if at >= float(_cloth_down.get(i, 0.0)) and _touches(centre, at_x, float(b[0]), float(b[1]), float(b[2]), near):
						return {"kind": "cloth", "index": i}
			if w.has("wind"):
				var wheel: Array = bodies.wind
				var stick: Array = bodies.stick
				var middle := Vector2(float(w.wind), float(d.obstacles.wind.h))
				if centre.distance_to(middle) <= float(wheel[0]) + near or _touches(centre, middle.x, float(stick[0]), float(stick[1]), float(stick[2]), near):
					return {"kind": "wind"}
		var slack := float(hit_rules.slack_easy if level <= int(hit_rules.easy_until) else hit_rules.slack)
		var old := float(hit_rules.tolerance) + (float(hit_rules.easy_extra) if level <= int(hit_rules.easy_until) else 0.0)
		var wanted := str(wish.get("kind", ""))
		var found: Array = []
		var best := 1.0e9
		var first := -1
		for o: Dictionary in objects:
			if int(o.lane) != lane or not hittable(o):
				continue
			var shape := body(o, at)
			var side := maxf(float(shape.half) + radius + slack, float(o.width) * 0.5 + old)
			if giant:
				side += float(hit_rules.giant_extra)
			var distance := absf(x - float(shape.x))
			if distance > side or centre.y < float(shape.lo) - radius - slack or centre.y > float(shape.hi) + radius + slack:
				continue
			# Dois encostados: o que a bolinha encosta mais (no balão, o próprio balão antes do barbante); quase empate, o do pedido.
			var lo := float(shape.hi) - 46.0 * float(o.size) if str(o.kind) == "balloon" else float(shape.lo)
			var core := centre.clamp(Vector2(float(shape.x) - float(shape.half), lo), Vector2(float(shape.x) + float(shape.half), float(shape.hi)))
			var value := centre.distance_to(core) + distance * 0.1 - (3.0 if str(o.kind) == wanted else 0.0)
			if value < best:
				best = value
				first = found.size()
			found.append(o)
		if found.is_empty():
			return {}
		# Balão escondido atrás de outro alvo que a bolinha encostou: vale quem está na frente.
		if str(found[first].kind) == "balloon":
			var hidden := body(found[first], at)
			var middle := Vector2(float(hidden.x), float(hidden.hi) - 23.0 * float(found[first].size))
			for i in found.size():
				var front := body(found[i], at)
				if str(found[i].kind) not in ["balloon", "party", "star"] \
						and _touches(centre, float(front.x), float(front.half), float(front.lo), float(front.hi), radius) \
						and _touches(middle, float(front.x), float(front.half), float(front.lo), float(front.hi), 8.0):
					first = i
					break
		var chosen: Dictionary = found[first]
		found.remove_at(first)
		found.push_front(chosen)
		return {"kind": "hit", "found": found if giant else [chosen]}

	## A bolinha encosta (até `reach`) no retângulo desenhado?
	func _touches(centre: Vector2, x: float, half: float, lo: float, hi: float, reach: float) -> bool:
		return centre.distance_to(centre.clamp(Vector2(x - half, lo), Vector2(x + half, hi))) <= reach

	## Primeiro contato ao longo de uma perna que começa no instante `leg.t0`: {} ou {s, lane, at, contact}.
	func _trace(leg: Dictionary, giant: bool, blind: bool) -> Dictionary:
		var a: Vector3 = leg.from
		var b: Vector3 = leg.to
		for lane in [1, 2, 3]:
			if lane - a.y <= 0.0001 or lane - b.y > 0.0001:
				continue
			var s := clampf((lane - a.y) / (b.y - a.y), 0.0, 1.0)
			var p := arc(leg, s)
			var at := float(leg.t0) + s * float(leg.seconds)
			var found := contact(lane, p.x, p.z, at, giant, blind)
			if not found.is_empty():
				return {"s": s, "lane": lane, "at": at, "contact": found}
		return {}

	## Encurta a perna na fração `s` sem mudar o desenho do arco.
	static func _cut(leg: Dictionary, s: float) -> void:
		var end := arc(leg, s)
		leg.to = end
		leg.peak = float(leg.peak) * s * s
		leg.seconds = float(leg.seconds) * s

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
		var legs: Array = (path.legs as Array).duplicate()
		if not (path.roll as Dictionary).is_empty():
			legs.append({"from": path.roll.from, "to": path.roll.to, "seconds": path.roll.seconds, "peak": 0.0, "kind": "roll", "t0": path.roll.t0})
		ball.legs = legs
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
		_step_wish()
		_step_objects()
		_step_gold()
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

	## Saem os objetos da cena; o que é do pedido (`keep`) fica.
	func _leave_all(keep: String = "") -> void:
		for o: Dictionary in objects:
			if o.kind in ["hen", "cat"] or (o.kind == keep and hittable(o)):
				continue
			o.state = "leave"
			o.t = 0.0
		_spawns.clear()

	func _start_wave(index: int) -> void:
		wave = index
		var wanted := str(wish.get("kind", "")) if not bool(wish.get("done", true)) else ""
		_leave_all(wanted)
		_group.clear()
		_cloth_down.clear()
		_tramp_back = 0.0
		_hen_spots.clear()
		entering = float(d.match.enter)
		var w: Dictionary = plan.waves[index]
		# Na onda do trampolim o meio é dele: patinhos, vagões e ursinhos do meio saem.
		if bool(w.get("tramp_on", false)):
			for o: Dictionary in objects:
				if int(o.lane) == 2 and o.kind in ["ducks", "train", "bear"] and o.state != "leave":
					o.state = "leave"
					o.t = 0.0
		var kept: Array = objects.filter(func(o: Dictionary) -> bool: return str(o.kind) == wanted and o.state != "leave")
		var later := 0.0
		for item: Dictionary in w.items:
			var entry := item
			if wanted == "ducks" and str(item.kind) == "train":
				entry = item.duplicate()
				entry["kind"] = "ducks"
			if kept.any(func(o: Dictionary) -> bool: return int(o.lane) == int(entry.lane) and (str(o.kind) == str(entry.kind) or int(o.lane) == 2)):
				continue
			if index == 0:
				_spawn(entry)
			else:
				# Entram aos poucos.
				_spawns.append([time + later, entry])
				later += float(d.match.stagger)
		if bool(w.get("tramp_on", false)):
			_add("trampoline", 2, 0.0, 0.0, float(cfg.tramp), float(d.obstacles.tramp.height))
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
		entering = float(d.match.enter)
		for item: Dictionary in plan.party:
			_spawn(item)
		_emit("party", 0.0, 2.0, 80.0)

	func _add(kind: String, lane: int, x: float, h: float, width: float, height: float) -> Dictionary:
		_serial += 1
		var o := {"id": _serial, "kind": kind, "lane": lane, "x": x, "z": float(lane), "h": h, "width": width, "height": height,
				"state": "enter", "t": 0.0, "base_x": x, "hp": 1, "size": 1.0, "gold": false}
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
			_shrink(loco)
			loco["speed"] = float(item.speed)
			_set_cross(loco, rules, item)
			loco["range"] = float(item.range)
			loco["phase"] = float(item.phase)
			# A locomotiva vai na frente, para o lado em que o trem anda.
			loco["offset"] = float(loco.get("dir", -1.0)) * (float(rules.gap) * 0.5 + (float(rules.width) + float(rules.loco_width)) * 0.5)
			loco.x = _object_x(loco, time)
		for i in count:
			var o := _add(kind, int(item.lane), float(item.x), float(rules.get("h", 0.0)), float(rules.width), float(rules.height))
			_shrink(o)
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

	## Níveis difíceis: alvo um pouco menor (desenho e corpo juntos, pé no mesmo chão). Perigos e trampolim não.
	func _shrink(o: Dictionary) -> void:
		o.size = float(cfg.get("size", 1.0))
		o.width = float(o.width) * float(o.size)
		o.height = float(o.height) * float(o.size)

	# --- Alvo dourado ---

	## Um por vez, entre os que ANDAM: vale o dobro até ser acertado ou sair de cena; o próximo vem um pouco depois, longe.
	func _step_gold() -> void:
		if not bool(cfg.get("gold", false)) or bool(plan.tutorial):
			return
		var rules: Dictionary = d.gold
		if _gold_id >= 0:
			for o: Dictionary in objects:
				if int(o.id) == _gold_id:
					if o.state == "hit" or o.state == "leave":
						break
					_gold_from = YardBall.project(float(o.x), float(o.lane), 0.0).x
					return
			_gold_id = -1
			_gold_wait = float(rules.wait)
		_gold_wait -= YardBall.STEP
		if _gold_wait > 0.0 or entering > 0.0 or phase != "onda" or _ball_flying() or steps % 6 != 0:
			return
		var near: Array = []
		var far: Array = []
		for o: Dictionary in objects:
			if not _may_gold(o):
				continue
			var at := YardBall.project(float(o.x), float(o.lane), 0.0).x
			(far if absf(at - _gold_from) >= float(rules.apart) else near).append(o)
		var chosen := {}
		for pool: Array in [far, near]:
			for i in pool.size():
				var o: Dictionary = pool[(int(plan.seed) + _gold_count * 7 + i) % pool.size()]
				if chosen.is_empty() and _stays_clear(o):
					chosen = o
		if chosen.is_empty():
			return
		_gold_count += 1
		_gold_id = int(chosen.id)
		chosen.gold = true
		_emit("gold_on", chosen.x, float(chosen.lane), float(chosen.h), {"object": chosen.id})

	## Anda, está à vista e nada na frente o esconde.
	func _may_gold(o: Dictionary) -> bool:
		if str(o.kind) not in (d.gold.kinds as Array) or str(o.state) != "idle":
			return false
		if float(o.speed) <= 0.0 or (not bool(o.get("cross", false)) and float(o.range) <= 0.0):
			return false
		if absf(float(o.x)) > YardBall.half_visible(float(o.lane)) - 20.0:
			return false
		return true

	## Nem agora nem no próximo instante pode ficar atrás de alguma coisa (com margem sobre `cover`).
	func _stays_clear(o: Dictionary) -> bool:
		var ahead := 0.0
		while ahead <= float(d.gold.clear) + 0.001:
			for other: Dictionary in objects:
				if hides(other, o, time + ahead, float(d.gold.cover) * 0.5):
					return false
			ahead += 0.1
		return true

	## `front` (estrela ou alvo da mesma fileira ou mais perto) cobre um bom pedaço do desenho de `o` no instante `at`?
	func hides(front: Dictionary, o: Dictionary, at: float, share: float = -1.0) -> bool:
		if int(front.id) == int(o.id) or int(front.lane) > int(o.lane) or str(front.kind) not in YardBall.TARGET_KINDS \
				or str(front.state) in ["hit", "leave"]:
			return false
		var mine := _screen_box(o, at)
		var common := mine.intersection(_screen_box(front, at))
		return common.get_area() > mine.get_area() * (share if share >= 0.0 else float(d.gold.cover))

	## Retângulo desenhado na tela (no balão, só o próprio balão, sem o barbante).
	func _screen_box(o: Dictionary, at: float) -> Rect2:
		var shape := body(o, at)
		var low := float(shape.lo) if str(o.kind) != "balloon" else float(shape.hi) - 46.0 * float(o.size)
		var a := YardBall.project(float(shape.x) - float(shape.half), float(o.lane), float(shape.hi))
		var b := YardBall.project(float(shape.x) + float(shape.half), float(o.lane), low)
		return Rect2(a, b - a)

	## Quem atravessa (patos, trem) sai por um lado e entra outro pelo oposto.
	func _set_cross(o: Dictionary, rules: Dictionary, item: Dictionary) -> void:
		if bool(rules.get("cross", false)) and float(item.speed) > 0.0:
			o["cross"] = true
			o["dir"] = 1.0 if float(item.phase) < 0.5 else -1.0

	func _alive(lane: int) -> int:
		var n := 0
		for o: Dictionary in objects:
			if hittable(o) and o.kind != "loco" and int(o.lane) == lane:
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
					if o.state != "squash" and o.state != "enter":
						o.state = "hide" if time < _tramp_back else "idle"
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
					# Com bolinha no ar (ou rolando) o urso fica como está: o que a mira mostrou é o que acontece.
					if (far or level >= int(rules.peek_from)) and o.state != "enter" and not _ball_flying():
						var up: bool = fposmod(time + float(o.phase) * float(rules.peek_period), float(rules.peek_period)) < float(rules.peek_up) \
								or _ball_coming(int(o.id)) or (not far and o.state == "idle" and _alive(1) <= 1) or str(wish.get("kind", "")) == "bear"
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

	func _ball_flying() -> bool:
		return balls.any(func(b: Dictionary) -> bool: return b.state == "fly")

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
					if _step_contact(ball, leg, float(ball.z), p):
						if bool(ball.party) and ball.state == "ground":
							gone.append(ball)
						continue
					ball.x = p.x
					ball.z = p.y
					ball.h = p.z
					if float(ball.lt) >= float(leg.seconds) - 0.0001:
						if int(ball.leg) < (ball.legs as Array).size() - 1:
							var next := str((ball.legs[int(ball.leg) + 1] as Dictionary).get("kind", ""))
							if next == "roll":
								_emit("roll", ball.x, ball.z, 0.0, {"id": ball.id})
							elif next == "bonus":
								_emit("bonus", ball.x, ball.z, 0.0, {"id": ball.id})
								_squash(2, float(ball.x))
								_tramp_back = time + float(cfg.get("tramp_rest", d.obstacles.tramp.rest))
							else:
								_emit("bounce", ball.x, ball.z, ball.h, {"id": ball.id, "wind": next == "wind"})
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
						var far := maxf(float(ball.z), minf(3.0, float(ball.z) + float(d.miss.roll_z) * YardBall.STEP))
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

	## O campo muda no voo (alvo que nasceu, urso que subiu): o que o desenho encostar agora também vale.
	## As fileiras do caminho usam o mesmo instante da mira, então sem mudança o resultado é o previsto.
	func _step_contact(ball: Dictionary, leg: Dictionary, from_z: float, to: Vector3) -> bool:
		var path: Dictionary = ball.path
		if str(leg.get("kind", "")) == "bonus":
			return false
		var a: Vector3 = leg.from
		var b: Vector3 = leg.to
		for lane in [1, 2, 3]:
			if lane - from_z <= 0.0001 or lane - to.y > 0.0001 or lane == int(path.contact_lane) or lane - a.y <= 0.0001:
				continue
			var s := clampf((lane - a.y) / (b.y - a.y), 0.0, 1.0)
			var p := arc(leg, s)
			var at := float(leg.t0) + s * float(leg.seconds)
			var found := contact(lane, p.x, p.z, at, bool(ball.giant))
			if str(found.get("kind", "")) not in ["hit", "hen", "cloth"]:
				continue
			path = path.duplicate()
			path.merge({"end_x": p.x, "end_z": p.y, "end_h": p.z, "end_lane": lane, "contact_lane": lane, "hit_at": at, "land_at": at,
					"bonus": false, "blocked": found.kind == "cloth", "cloth": int(found.get("index", -1)),
					"danger": {"kind": found.kind} if found.kind != "hit" else {},
					"target": int(found.found[0].id) if found.kind == "hit" else -1}, true)
			ball.path = path
			_arrive(ball)
			return true
		return false

	func _squash(lane: int, x: float) -> void:
		for o: Dictionary in objects:
			if o.kind == "trampoline" and int(o.lane) == lane and o.state != "leave" and absf(float(o.x) - x) <= float(o.width) * 0.6:
				o.state = "squash"
				o.t = 0.0

	func _arrive(ball: Dictionary) -> void:
		var path: Dictionary = ball.path
		var lane := int(path.end_lane)
		var x := float(path.end_x)
		var z := float(path.end_z)
		var bonus := bool(path.bonus)
		var blocked := bool(path.blocked)
		var h := float(path.end_h)
		var at := float(path.hit_at)
		var reached := int(path.contact_lane)
		ball.x = x
		ball.z = z
		ball.state = "ground"
		ball.h = h
		_record_row(ball)
		_cat_hit(lane, x, z)
		var touched := contact(reached, x, h, at, bool(ball.giant)) if reached > 0 and not bonus else {}
		var hen := _one("hen")
		if not bonus and not bool(ball.party) and not hen.is_empty() and str((path.danger as Dictionary).get("kind", "")) == "hen" \
				and bool(hen_at(float(path.land_at)).present) and int(hen.ball) < 0:
			_emit("land", x, z, h, {"id": ball.id, "blocked": false})
			_hen_takes(hen, ball)
			return
		var found: Array = []
		if bonus:
			for o: Dictionary in objects:
				if int(o.id) == int(path.target) and hittable(o):
					found = [o]
			if found.is_empty() and not _best_far(time).is_empty():
				found = [_best_far(time)]
		elif str(touched.get("kind", "")) == "hit":
			found = touched.found
		if found.is_empty():
			_emit("land", x, z, 0.0, {"id": ball.id, "blocked": blocked})
			if blocked:
				_cloth_fall(int(path.cloth), x)
				_miss(ball, lane, "cloth")
				return
			_miss(ball, lane, "wind" if bool(path.wind) or str((path.danger as Dictionary).get("kind", "")) == "wind" else "")
			return
		_last_x = x
		var points := 0
		var before := combo
		for o: Dictionary in found:
			points += _hit(o)
		combo += 1
		max_combo = maxi(max_combo, combo)
		hits += 1
		var row := int(found[0].lane)
		row_hits[row - 1] += 1
		if row == 3:
			far_hits += 1
		_note_star()
		var total := roundi(points * (float(d.tramp_bonus) if bonus else 1.0) * combo_mult())
		score += total
		if bonus:
			bonus_hits += 1
			bounce_points += total
		if bonus:
			ball.h = float(found[0].h)
		_emit("hit", x, z, ball.h, {"id": ball.id, "points": total, "bounces": int(bonus), "bonus": bonus, "giant": ball.giant,
				"kind": str(found[0].kind), "object": int(found[0].id), "worth": YardBall.worth(level, str(found[0].kind), int(found[0].lane)), "gold": bool(found[0].get("gold", false))})
		if combo_mult() > combo_mult(before):
			_emit("combo_up", x, z, ball.h, {"combo": combo, "mult": combo_mult()})
		if combo % int(d.giant_every) == 0:
			_give_giant()
		if bool(plan.tutorial) and (tutorial_step == 0 or (tutorial_step == 2 and row == 3)):
			tutorial_step += 1
			_tutorial_from = throws
		ball.giant = false

	## Passou de uma estrela para outra? A tela comemora na hora.
	func _note_star() -> void:
		var now := YardBall.paws_of(self)
		if now > stars_lit and not bool(plan.tutorial):
			stars_lit = now
			_emit("star_up", 0.0, 2.0, 80.0, {"stars": now})

	## A bolona vem com o Tiro: fica marcada e ele a traz no lugar da comum (na festa, na próxima que cair).
	func _give_giant() -> void:
		if giant_ready or _giant_next:
			return
		_giant_next = true
		_emit("giant", float(dog.x), float(dog.z), 40.0)

	## Acerto num alvo: devolve os pontos (antes dos multiplicadores) e tira/troca o objeto.
	func _hit(o: Dictionary) -> int:
		var kind := str(o.kind)
		if kind == "loco":
			# A locomotiva vale um vagão: apita, balança e segue andando.
			o["toot"] = time
			_emit("toot", o.x, o.z, 40.0, {"object": o.id})
			_count_wish("train", o)
			return _points("loco", int(o.lane))
		var rules: Dictionary = d.targets[kind]
		var row_points := float(d.row_points[int(o.lane) - 1])
		var points := _points(kind, int(o.lane))
		var gone := true
		if kind == "blocks":
			if absf(float(o.x) - _last_x) <= float(d.hit.base_center):
				points *= 2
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
		if bool(o.get("gold", false)):
			points = roundi(float(points) * float(d.gold.mult))
		if rules.has("all") and int(rules.get("count", 1)) > 1:
			var key := str(o.group)
			_group[key] = int(_group.get(key, 0)) + 1
			if int(_group[key]) >= int(rules.count):
				points += int(row_points)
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
		var poor := _alive(int(o.lane)) < (int(d.field.far_min) if int(o.lane) == 3 else 1)
		if kind == "star":
			_spawns.append([time + float(d.match.respawn) * 4.0, item])
		elif poor:
			_spawn(item)
		elif kind == str(wish.get("kind", "")):
			_spawns.append([time + float(d.wish.respawn), item])
		else:
			_spawns.append([time + float(d.match.respawn), item])
		return points

	## Pontos de um alvo: nos níveis difíceis pela dificuldade (`hard_points`), antes pela fileira.
	func _points(kind: String, lane: int) -> int:
		if bool(cfg.get("hard", false)) and (d.hard_points as Dictionary).has(kind):
			var value: Variant = d.hard_points[kind]
			return int(value[lane - 1]) if value is Array else int(value)
		var rules: Dictionary = d.targets["train" if kind == "loco" else kind]
		return int(rules.points) if rules.has("points") else roundi(float(d.row_points[lane - 1]) * float(rules.factor))

	func _count_wish(kind: String, o: Dictionary) -> void:
		if kind == "party":
			kind = "balloon"
		if wish.is_empty() or bool(wish.done) or str(wish.kind) != kind:
			return
		if wish.has("goal"):
			wish.have = int(wish.have) + YardBall.worth(level, kind, int(o.lane))
			return
		wish.have = int(wish.have) + 1
		if int(wish.have) >= int(wish.need):
			wish.done = true
			wishes_done += 1
			score += int(wish.points)
			_wish_wait = float(d.wish.next_after)
			_emit("wish_done", o.x, o.z, 60.0, {"points": int(wish.points), "kind": kind, "count": wishes_done})
			_give_giant()

	func _new_wish() -> void:
		var want := YardBall.goal(level)
		if not want.is_empty():
			# Fase com objetivo: o Tiro só fala dele; o que ele quer nunca some do campo.
			var object := str({"balloon": "balloon", "duck": "ducks", "bear": "bear", "train": "train"}.get(str(want.kind), ""))
			if object != "":
				wish = {"kind": object, "need": int(want.need[1]), "have": 0, "done": false, "points": 0, "goal": true}
			return
		var list: Array = plan.wishes
		var prizes: Array = d.wish.prizes
		var kind := str(list[_wish_index % list.size()])
		wish = {"kind": kind, "need": int(d.wish.need[kind]), "have": 0, "done": false,
				"points": int(prizes[mini(wishes_done, prizes.size() - 1)])}
		_wish_gap = 0.0
		if not _wish_present() and phase == "onda":
			_spawn_wish()
		if _wish_index > 0:
			_emit("wish_new", 0.0, 2.0, 80.0, {"kind": kind})

	## Há um alvo do pedido em campo, livre?
	func _wish_present() -> bool:
		var kind := str(wish.get("kind", ""))
		for o: Dictionary in objects:
			if hittable(o) and (str(o.kind) == kind or (kind == "balloon" and o.kind == "party")):
				return true
		return false

	func _spawn_wish() -> void:
		var kind := str(wish.kind)
		var lane := 3
		var x := [-90.0, 90.0, 0.0][_serial % 3] as float
		var amplitude := 0.0
		if kind == "blocks" and _alive(1) == 0:
			lane = 1
			x = 150.0 if _serial % 2 == 0 else -150.0
		elif kind in ["ducks", "train"]:
			x = 0.0
			var walking := objects.any(func(o: Dictionary) -> bool: return int(o.lane) == 2 and o.state != "leave" and o.kind in ["train", "ducks"])
			lane = 3 if walking or tramp_width(2) > 0.0 else 2
		elif kind == "balloon":
			amplitude = 45.0
		elif kind == "bear":
			amplitude = 26.0
		_spawn(YardBall._item(kind, lane, x, amplitude, float(cfg.speed), level, fposmod(_serial * 0.37, 1.0)))

	## Pedido: só troca depois de cumprido; se faltar alvo do tipo, repõe.
	func _step_wish() -> void:
		if wish.is_empty():
			return
		if bool(wish.done):
			_wish_wait -= YardBall.STEP
			if _wish_wait <= 0.0:
				_wish_index += 1
				_new_wish()
			return
		if phase != "onda" or entering > 0.0 or _wish_present():
			_wish_gap = 0.0
			return
		_wish_gap += YardBall.STEP
		if _wish_gap >= float(d.wish.refill):
			_wish_gap = 0.0
			var kind := str(wish.kind)
			_spawns = _spawns.filter(func(p: Array) -> bool: return str(p[1].kind) != kind)
			_spawn_wish()

	var _last_x := 0.0

	## Errou. `danger` = "cloth"/"wind" quando foi um perigo: o combo volta a zero.
	func _miss(ball: Dictionary, lane: int, danger: String = "") -> void:
		ball.giant = false
		var x := float(ball.x)
		var z := float(ball.z)
		var fetcher := _owner(int(ball.id))
		if danger == "" and not bool(ball.party) and not fetcher.is_empty() and str(fetcher.distract) == "" \
				and _travel(fetcher.get("start", fetcher.home), Vector2(x, z)) <= float(d.trip.catch_reach):
			_break_combo(x, z)
			ball.state = "carry"
			ball.total = maxf(float(ball.trip) + 0.35, float(ball.total) * float(d.trip.catch))
			fetcher.pose = "jump"
			fetcher.jump = float(d.trip.jump)
			fetcher.speed = 0.0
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
		return Vector2(float(path.end_x), float(path.end_z))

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
		fetcher.speed = 0.0
		fetcher.ball = ball.id
		fetcher.cheered = false
		fetcher.hold = 0.0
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
		_break_combo(x, z)
		_emit("steal", x, z, 30.0, {"id": ball.id, "who": who})
		_emit("chase", x, z, 30.0, {"id": ball.id, "who": who, "seconds": float(ball.total) - float(ball.trip)})

	## Passo para chegar em `to` daqui a `seconds`.
	## Distância na tela entre o Tiro e um ponto do chão.
	func _gap(fetcher: Dictionary, to: Vector2) -> float:
		return YardBall.project(float(fetcher.x), float(fetcher.z), 0.0).distance_to(YardBall.project(to.x, to.y, 0.0))

	## Corre como filhote: arranca, tem velocidade máxima (`run.speed`, u de tela/s) e freia chegando, em trote.
	## `seconds` = em quanto tempo gostaria de chegar (nunca passa do máximo por causa disso).
	func _approach(fetcher: Dictionary, to: Vector2, seconds: float) -> void:
		var run: Dictionary = d.run
		var gap := _gap(fetcher, to)
		if gap <= 0.3:
			fetcher.speed = 0.0
			fetcher.x = to.x
			fetcher.z = to.y
			return
		var top := float(run.speed) * (float(run.cheer) if bool(fetcher.cheered) and int(fetcher.ball) >= 0 else 1.0)
		var accel := float(run.accel)
		var wanted := maxf(float(run.trot), gap / maxf(YardBall.STEP, seconds) * 1.2)
		var speed := minf(float(fetcher.speed) + accel * YardBall.STEP, minf(wanted, top))
		speed = minf(speed, float(run.trot) + sqrt(2.0 * accel * 0.5 * gap))
		fetcher.speed = speed
		if absf(to.x - float(fetcher.x)) > 2.0:
			fetcher.side = signf(to.x - float(fetcher.x))
		if speed * YardBall.STEP >= gap:
			fetcher.x = to.x
			fetcher.z = to.y
			return
		# Anda em linha reta na tela, para a velocidade ser a mesma perto e no fundo.
		var here := YardBall.project(float(fetcher.x), float(fetcher.z), 0.0)
		var there := here.move_toward(YardBall.project(to.x, to.y, 0.0), speed * YardBall.STEP)
		var z := _z_at(there.y)
		fetcher.x = (there.x - float(d.screen.width) * 0.5) / YardBall.scale_at(z)
		fetcher.z = z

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
			_approach(fetcher, home, _gap(fetcher, home) / float(d.run.trot))
			fetcher.pose = "idle" if _gap(fetcher, home) < 1.0 else "run"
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
				if float(ball.away) <= 0.0 and _gap(fetcher, at) < float(d.run.reach):
					ball.state = "carry"
					fetcher.pose = "pick"
					fetcher.speed = 0.0
					fetcher.jump = float(d.trip.pickup)
					_emit("pick", fetcher.x, fetcher.z, 10.0, {"id": ball.id, "who": fetcher.who})
			"hen", "cat":
				fetcher.pose = "run"
				var at := Vector2(ball.x, ball.z)
				var chase := minf(float(ball.stolen) + float(d.trip.chase), float(ball.total) - 0.5) - float(ball.trip)
				if fetcher.cheered:
					chase *= float(d.trip.cheer)
				_approach(fetcher, at, chase)
				# Só pega de volta quando alcança (ou no limite de tempo).
				if chase <= YardBall.STEP and (_gap(fetcher, at) < float(d.run.reach) or float(ball.trip) >= float(d.trip.cap_stolen) - 1.4):
					_take_back(ball)
					fetcher.pose = "pick"
			"carry":
				var home: Vector2 = fetcher.home
				if not jumping:
					fetcher.pose = "carry"
					_approach(fetcher, home, left)
				ball.x = fetcher.x
				ball.z = fetcher.z
				ball.h = 18.0
				var limit := float(d.trip.cap_stolen if float(ball.stolen) >= 0.0 else d.trip.cap)
				if (left <= 0.0 and _gap(fetcher, home) < 0.4) or float(ball.trip) >= limit - 0.001:
					_give_back(fetcher, ball)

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
		fetcher.speed = 0.0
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
		_stolen(ball, "hen", float(hen.x), float(hen.z))
		_emit("hen_grab", hen.x, float(hen.z), 20.0, {"id": ball.id})

	## Susto: ela desce/vai embora de onde está, levando nada.
	func _scare_hen(hen: Dictionary) -> void:
		if int(hen.ball) >= 0:
			_emit("hen_drop", hen.x, float(hen.z), 20.0, {"id": int(hen.ball)})
		hen.ball = -1
		_hen_scared = time
		_hen_scared_x = float(hen.x)
		if _hen_state == "sit":
			_emit("hen_off", hen.x, float(hen.z), 30.0)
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
				ball.z = hen.z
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
			_hen_lane = int(now.lane)
			hen = _add("hen", _hen_lane, float(now.x), 0.0, float(d.obstacles.hen.width), float(d.obstacles.hen.height))
			hen["side"] = -1.0 if float(now.x) > 0.0 else 1.0
			hen["ball"] = -1
			hen["danger"] = true
			_emit("danger_in", float(now.x), float(_hen_lane), 40.0, {"kind": "hen"})
		_hen_lane = int(now.lane)
		hen.lane = _hen_lane
		hen.z = _hen_lane - 0.1
		var before := float(hen.x)
		hen.x = float(now.x)
		if absf(float(hen.x) - before) > 0.05:
			hen.side = signf(float(hen.x) - before)
		hen.state = str(now.state)
		hen["warn"] = float(now.warn)
		if str(now.state) != _hen_state:
			if str(now.state) == "sit":
				if bool(now.on_tramp):
					_emit("hen_on_tramp", hen.x, 2.0, 40.0)
			elif _hen_state == "sit":
				_emit("hen_off", hen.x, float(hen.z), 30.0)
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
					var taken := bool(hen_at(time).on_tramp)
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
