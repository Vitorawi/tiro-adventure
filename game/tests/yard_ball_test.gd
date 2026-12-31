extends SceneTree
## Motor da Bolinha "Vai buscar!" (`YardBall`): física, quique, combo, buscas, obstáculos, determinismo, relatório e a
## ligação com o `GameState` (rodada, prêmios, nível, recorde).

var failures := 0
var checks := 0
var motor: GDScript
var bot: GDScript


func _initialize() -> void:
	_run.call_deferred()
	create_timer(520.0).timeout.connect(func() -> void:
		print("YARD BALL: TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHOU: ", what)


func _run() -> void:
	motor = load("res://scripts/state/yard_ball.gd")
	bot = load("res://tests/helpers/yard_ball_bot.gd")
	var db := root.get_node("Database")
	check((db.call("yard_ball_problems") as Array).is_empty(), "dados válidos: " + str(db.call("yard_ball_problems")))
	for part: Callable in _parts():
		part.call()
	print("YARD BALL: %d verificações, %s" % [checks, "PASS" if failures == 0 else "FAIL (%d)" % failures])
	quit(0 if failures == 0 else 1)


## A suíte é dividida em quatro arquivos para rodarem em paralelo (cada um troca só esta lista):
## yard_ball_test (mira e regras), yard_ball_bots_test, yard_ball_state_test e yard_ball_levels_test.
func _parts() -> Array[Callable]:
	return [_projection_and_aim, _force_windows, _contact, _bonus, _one_ball, _puppy_pace, _combo_and_catch, _obstacles,
			_wishes, _party, _rare_cases, _tutorial]


## Corrida sem alvos nem trampolim no caminho, para testar uma regra de cada vez.
func _empty(level: int = 1) -> Object:
	var run: Object = motor.call("new_run", motor.call("plan", level, 5, {}))
	run.objects.clear()
	run._spawns.clear()
	run.plan.distract = []
	run.wish = {}
	return run


func _steps(run: Object, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		run.step()


func _types(run: Object) -> Array:
	return run.take_events().map(func(e: Dictionary) -> String: return str(e.type))


## Puxão (u) que manda a bolinha cair em (x, z): o inverso de `spot`.
func _drag(x: float, z: float) -> Vector2:
	var aim: Dictionary = motor.call("data").aim
	var near_y: float = motor.call("lane_y", float(aim.z[0]))
	var y: float = motor.call("lane_y", z)
	var angle := atan2(x * float(motor.call("scale_at", z)), float(motor.call("lane_y", 0.0)) - y)
	var slope := minf((near_y - float(motor.call("lane_y", float(aim.z[1])))) / (float(aim.pull[1]) - float(aim.pull[0])), float(aim.max_rate) * cos(angle))
	var length := float(aim.pull[0]) + (near_y - y) / slope
	return Vector2(-sin(angle), cos(angle)) * length


## Alvo parado de teste.
func _put(run: Object, kind: String, lane: int, x: float, width: float = 62.0) -> Dictionary:
	var o: Dictionary = run._add(kind, lane, x, 0.0, width, 74.0)
	o.merge({"speed": 0.0, "range": 0.0, "phase": 0.0, "group": "g%d" % int(o.id), "offset": 0.0,
			"item": {"kind": kind, "lane": lane, "x": x, "range": 0.0, "speed": 0.0, "phase": 0.0}}, true)
	o.state = "idle"
	return o


func _projection_and_aim() -> void:
	check(motor.call("project", 0.0, 0.0, 0.0) == Vector2(180, 650) and motor.call("project", 100.0, 1.0, 0.0) == Vector2(280, 500), "projeção das fileiras")
	check(is_equal_approx(motor.call("lane_y", 2.0), 372.0) and is_equal_approx(motor.call("scale_at", 3.0), 0.64), "fundo e meio")
	var run := _empty()
	check(not run.aim(Vector2(0, -60)).ok and not run.throw(Vector2(0, -60)) and run.throws == 0, "dedo para cima cancela sem gastar")
	var tap: Dictionary = run.aim(Vector2.ZERO)
	check(tap.ok and tap.tap and tap.lane == 1 and tap.x == 0.0, "toque curto = jogada curta para a frente")
	# Puxada → posição na tela: linear, monótona, sem degrau nem trecho morto (também em diagonal).
	for degrees: float in [0.0, 15.0, -30.0, 40.0]:
		var direction := Vector2(sin(deg_to_rad(degrees)), cos(deg_to_rad(degrees)))
		var last := Vector2.ZERO
		var last_z := 0.0
		var low := 1.0e9
		var high := 0.0
		var monotone := true
		for i in range(14, 131):
			var at: Dictionary = run.spot(direction * float(i))
			var point: Vector2 = motor.call("project", float(at.x), float(at.z), 0.0)
			var clamped: bool = absf(float(at.x)) >= float(motor.call("half_visible", float(at.z))) - float(run.d.aim.margin) - 0.01
			if i > 14 and not clamped:
				var moved := point.distance_to(last)
				low = minf(low, moved)
				high = maxf(high, moved)
				monotone = monotone and float(at.z) > last_z
			last = point
			last_z = float(at.z)
		check(monotone and low >= 2.2 and high <= 3.2, "puxada a %.0f°: anel anda %.2f a %.2f u por u" % [degrees, low, high])
	check(float(run.spot(Vector2(0, 130)).z) >= 3.2 and float(run.spot(Vector2(0, 14)).z) <= 0.76, "a força cobre o campo (%.2f a %.2f)" % [float(run.spot(Vector2(0, 14)).z), float(run.spot(Vector2(0, 130)).z)])
	check(is_equal_approx(float(run.spot(Vector2(0, 14)).power), 0.0) and is_equal_approx(float(run.spot(Vector2(0, 130)).power), 1.0), "power 0 a 1")
	check(float(run.aim(Vector2(0, 40)).z) < float(run.aim(Vector2(0, 45)).z) and float(run.aim(Vector2(0, 45)).z) - float(run.aim(Vector2(0, 40)).z) < 0.2, "e volta junto com o dedo")
	var predicted: Dictionary = run.aim(_drag(-80.0, 2.0))
	check(predicted.lane == 2 and absf(float(predicted.x) + 80.0) < 1.0 and absf(float(predicted.z) - 2.0) < 0.01, "o puxão manda onde se quer")
	check(run.throw(_drag(-80.0, 2.0)), "lança")
	check(not run.can_throw(), "trava curta entre arremessos")
	_steps(run, float(predicted.seconds) + 0.02)
	var land: Array = run.take_events().filter(func(e: Dictionary) -> bool: return e.type in ["land", "miss", "catch_air"])
	check(not land.is_empty() and absf(float(land[0].x) - float(predicted.end_x)) < 0.01 and absf(float(land[0].z) - float(predicted.end_z)) < 0.01, "cai e rola até onde a mira disse")
	check(float(run.aim(Vector2(0, 130)).seconds) > float(run.aim(Vector2(0, 30)).seconds) and float(run.aim(Vector2(0, 130)).legs[0].peak) > float(run.aim(Vector2(0, 30)).legs[0].peak), "mais longe: mais tempo e arco mais alto")


## Alvo parado em qualquer fileira: faixa de força de pelo menos 14 u; cai e rola.
func _force_windows() -> void:
	for lane: int in [1, 2, 3]:
		for x: float in [0.0, 70.0]:
			var run := _empty()
			var toy := _put(run, "bear", lane, x, 40.0)
			var direction := _drag(x, float(lane)).normalized()
			var best := 0
			var streak := 0
			for i in range(14, 131):
				streak = streak + 1 if int(run.aim(direction * float(i)).target) == int(toy.id) else 0
				best = maxi(best, streak)
			check(best >= 14, "fileira %d x %.0f: faixa de força de %d u" % [lane, x, best])
	var run := _empty()
	var bear := _put(run, "bear", 2, 0.0)
	var short: Dictionary = run.aim(_drag(0.0, 1.75))
	check(short.target == int(bear.id) and not short.roll.is_empty() and is_equal_approx(float(short.end_z), 2.0), "curto um pouco: rola e acerta")
	check(run.aim(_drag(0.0, 2.1)).target == int(bear.id) and run.aim(_drag(0.0, 2.1)).roll.is_empty(), "um pouco longo ainda pega")
	check(run.aim(_drag(0.0, 2.6)).target == int(bear.id) and run.aim(_drag(0.0, 1.35)).target == -1, "mais longo encosta no voo; curto demais não chega")
	run.throw(_drag(0.0, 1.75))
	var seen := _event_types(run, float(short.seconds) + 0.03)
	check(seen.has("roll") and seen.has("hit") and run.hits == 1, "rolou e acertou")
	# Alvo andando: a mira já conta o movimento.
	run = _empty()
	var duck := _put(run, "balloon", 3, -40.0, 40.0)
	duck.merge({"speed": 40.0, "range": 60.0, "phase": 0.3}, true)
	var found := {}
	for i in range(14, 131):
		for k in 33:
			var drag := Vector2(sin(deg_to_rad(-32.0 + 2.0 * k)), cos(deg_to_rad(-32.0 + 2.0 * k))) * float(i)
			if int(run.aim(drag).target) == int(duck.id):
				found = {"drag": drag, "path": run.aim(drag)}
				break
		if not found.is_empty():
			break
	check(not found.is_empty(), "alvo andando se alcança")
	if not found.is_empty():
		run.throw(found.drag)
		_steps(run, float(found.path.seconds) + 0.03)
		check(run.hits == 1, "e a previsão vale no voo")


## Encostou, acertou: o anel no meio do desenho de cada tipo acerta em cada fileira; o primeiro do caminho segura.
func _contact() -> void:
	for level: int in [1, 5]:
		for kind: String in ["blocks", "bear", "ducks", "train", "loco", "balloon", "gift", "star"]:
			for lane: int in [1, 2, 3]:
				var run := _empty(level)
				var toy := _drawn(run, kind, lane, 40.0)
				var middle: float = bot.call("drawn_middle", run, toy)
				var point: Vector2 = motor.call("project", 40.0, float(lane), middle)
				var path: Dictionary = run.aim(bot.call("drag_to", run, point))
				check(path.target == int(toy.id), "nível %d: anel no meio do desenho de %s na fileira %d acerta (%s z %.2f)" % [level, kind, lane, str(path.target), float(path.z)])
	var run := _empty(5)
	var tower := _drawn(run, "blocks", 1, 0.0)
	_drawn(run, "bear", 3, 0.0)
	var low: Dictionary = run.aim(_drag(0.0, 1.8))
	check(low.target == int(tower.id) and is_equal_approx(float(low.end_z), 1.0) and float(low.end_h) > 0.0, "a torre alta segura o que passa baixo")
	check(run.aim(_drag(0.0, 3.0)).target != int(tower.id), "bem por cima passa")
	run = _empty()
	var loco := _drawn(run, "loco", 2, 0.0)
	run.throw(_drag(0.0, 2.0))
	var seen := _event_types(run, 1.2)
	check(seen.has("toot") and seen.has("hit") and run.hits == 1 and run.score > 0 and str(loco.state) == "idle" and run.objects.has(loco), "a locomotiva vale um acerto, apita e segue")


## Alvo de teste com a altura que o desenho tem no jogo.
func _drawn(run: Object, kind: String, lane: int, x: float) -> Dictionary:
	var rules: Dictionary = run.d.targets["train" if kind == "loco" else kind]
	var o := _put(run, kind, lane, x, float(rules.loco_width if kind == "loco" else rules.width))
	o.h = float(run.d.flight.star_h) if kind == "star" else float(rules.get("h", 0.0))
	if kind == "balloon" and run.level >= int(rules.rise_from):
		o.h = float(rules.h) + float(rules.rise) * sin(run.time * 1.7)
	o.hp = int(rules.get("hp", 1))
	return o


## A mira e o voo usam a mesma conta: o que a prévia diz é o que acontece, com alvos parados e andando.
func _preview_matches() -> void:
	_preview_levels([1, 5, 10])


func _preview_levels(levels: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var wrong := 0
	var hits := 0
	var total := 2500
	var run: Object
	for n in total:
		run = _empty(levels[n % levels.size()])
		run.dangers = []
		var made: Array = []
		for i in 4:
			var kind: String = ["blocks", "bear", "gift", "balloon", "star"][rng.randi() % 5]
			var o := _drawn(run, kind, 1 + rng.randi() % 3, rng.randf_range(-90.0, 90.0))
			run._shrink(o)
			o.speed = 30.0 if i % 2 == 0 else 0.0
			o.range = 40.0 if i % 2 == 0 else 0.0
			o.phase = rng.randf()
		var drag := Vector2(rng.randf_range(-45.0, 45.0), rng.randf_range(16.0, 130.0))
		var path: Dictionary = run.aim(drag)
		if not bool(path.ok) or not run.throw(drag):
			continue
		var got := -1
		var where := Vector2.ZERO
		for step in 200:
			run.step()
			run._spawns.clear()
			var events: Array = run.take_events().filter(func(e: Dictionary) -> bool: return e.type in ["hit", "land", "miss", "catch_air"])
			if not events.is_empty():
				got = int(events[0].get("object", -1))
				where = Vector2(float(events[0].x), float(events[0].z))
				break
		hits += 1 if got >= 0 else 0
		if got != int(path.target) or where.distance_to(Vector2(float(path.end_x), float(path.end_z))) > 0.01:
			wrong += 1
	check(wrong == 0 and hits > total / 4, "níveis %s: prévia == resultado em %d arremessos (%d diferentes, %d acertos)" % [str(levels), total, wrong, hits])


## Trampolim: bônus de pontaria, salta sozinho ao melhor alvo do fundo, vale o dobro e depois some um tempo.
func _bonus() -> void:
	var run := _empty(4)
	run.plan.waves[0]["tramp_on"] = true
	run.plan.waves[0]["tramp"] = 0.0
	_face(run, "")
	run.dangers = []
	run._add("trampoline", 2, 0.0, 0.0, 46.0, 46.0)
	var balloon := _put(run, "balloon", 3, -90.0, 40.0)
	var star := _put(run, "star", 3, 90.0, 66.0)
	var drag := _drag(run.tramp_x(2, run.time + 0.7), 2.0)
	var path: Dictionary = run.aim(drag)
	check(path.bonus and path.hits_trampoline and path.legs.size() == 2 and path.roll.is_empty() and path.target == int(star.id), "cai no trampolim e vai à estrela (%s)" % str(path.target))
	run.throw(drag)
	var seen := _event_types(run, float(path.seconds) + 0.05)
	var worth := roundi(float(run.d.row_points[2]) * float(run.d.targets.star.factor))
	check(seen.has("bonus") and run.hits == 1 and run.score == roundi(worth * float(run.d.tramp_bonus)) and run.bounce_points == run.score, "vale o dobro (%d)" % run.score)
	check(run.tramp_width(2) == 0.0 and run.trampolines().size() == 1, "usado: some um tempo")
	_steps(run, float(run.d.obstacles.tramp.rest))
	check(run.tramp_width(2) > 0.0 and balloon.state == "idle", "e volta")
	check(run.tramp_width(1) == 0.0 and _empty(2).tramp_width(2) == 0.0, "só no meio e do nível 3 em diante")
	var moving := _empty(10)
	for w: Dictionary in moving.plan.waves:
		w["tramp_on"] = true
	var out := 0
	for i in 1500:
		if absf(moving.tramp_x(2, i / 30.0)) + moving.tramp_width(2, i / 30.0) * 0.5 > motor.call("half_visible", 2.0) and not is_nan(moving.tramp_x(2, i / 30.0)):
			out += 1
	check(out == 0, "trampolim sempre na tela")
	var with_tramp := 0
	var waves := 0
	for seed in 60:
		for level: int in [1, 4, 8]:
			var plan: Dictionary = motor.call("plan", level, seed, {})
			for w: Dictionary in plan.waves:
				waves += 1 if level >= 3 else 0
				with_tramp += 1 if bool(w.tramp_on) else 0
				check(level >= 3 or not bool(w.tramp_on), "sem trampolim antes do 3")
	check(with_tramp > 0 and with_tramp * 100 <= waves * 40, "trampolim em poucas ondas (%d de %d)" % [with_tramp, waves])


## Segundos até a bolinha voltar à almofada.
func _return_time(run: Object, drag: Vector2) -> float:
	run.throw(drag)
	var from: float = run.time
	while run.balls_in_hand() == 0 and run.time < from + 6.0:
		run.step()
	return run.time - from


func _one_ball() -> void:
	var run := _empty()
	check(run.balls.size() == 1 and run.balls_in_hand() == 1, "uma bolinha só")
	check(run.aim(_drag(-60.0, 2.0)).ready and run.throw(_drag(-60.0, 2.0)), "lança")
	var waiting: Dictionary = run.aim(_drag(0.0, 1.0))
	check(waiting.ok and not waiting.ready and run.balls_in_hand() == 0, "almofada vazia: dá para mirar, não para soltar")
	check(not run.throw(_drag(0.0, 1.0)) and run.throws == 1 and run.inputs.size() == 1, "soltar antes não joga nem gasta")
	_steps(run, 0.3)
	check(float(run.dog.x) > -96.0 and float(run.dog.z) > 0.4, "o Tiro já saiu correndo")
	var rows: Array = run.d.trip.rows
	for row: int in [1, 2, 3]:
		var near := _empty()
		_put(near, "bear", row, -80.0)
		var seconds := _return_time(near, _drag(-80.0, float(row)))
		check(near.hits == 1 and seconds <= float(rows[row - 1]) + 0.05, "fileira %d: volta em %.2f s" % [row, seconds])
	var long := _return_time(_empty(), Vector2(0, 130))
	check(long <= 4.65 and long > 2.5, "errada no fundo volta em %.2f s" % long)
	var slow := _empty()
	var plain := _return_time(slow, _drag(-60.0, 2.0))
	var called := _empty()
	called.throw(_drag(-60.0, 2.0))
	_steps(called, 0.2)
	var at: Vector2 = motor.call("project", float(called.dog.x), float(called.dog.z), 25.0)
	check(called.tap(at.x, at.y) == "cheer" and "cheer" in _types(called), "tocar no Tiro = Vem!")
	at = motor.call("project", float(called.dog.x), float(called.dog.z), 25.0)
	check(called.tap(at.x, at.y) == "" and called.cheers == 1, "só uma vez por ida")
	while called.balls_in_hand() == 0:
		called.step()
	check(called.time < plain - 0.15, "e ele chega antes (%.2f x %.2f s)" % [called.time, plain])
	var two: Object = motor.call("new_run", motor.call("plan", 1, 5, {"balls": 2}))
	check(two.balls_in_hand() == 2 and two.throw(_drag(-60.0, 1.0)), "bolinha que apita: duas")
	_steps(two, 0.4)
	check(two.throw(_drag(60.0, 1.0)), "a segunda sai com a primeira fora")
	_steps(two, 6.0)
	check(two.balls_in_hand() == 2 and two.tiro_brought == 2, "as duas voltam trazidas")
	var duo: Object = motor.call("new_run", motor.call("plan", 1, 5, {"duo": "pipoca"}))
	duo.throw(_drag(-60.0, 1.0))
	_steps(duo, 0.4)
	duo.throw(_drag(60.0, 1.0))
	_steps(duo, 6.0)
	check(duo.tiro_brought == 1 and duo.friend_brought == 1, "a dois: um traz cada")


## O Tiro corre como filhote: arranca, freia e nunca passa do limite; e dá para mirar enquanto ele volta.
func _puppy_pace() -> void:
	var run := _empty()
	var limit := float(run.d.run.speed) * float(run.d.run.cheer)
	var fastest := 0.0
	var jerk := 0.0
	for drag: Vector2 in [Vector2(0, 130), Vector2(-40, 70), Vector2(20, 30)]:
		run.throw(drag)
		var was: Vector2 = motor.call("project", float(run.dog.x), float(run.dog.z), 0.0)
		var speed := 0.0
		var ahead := false
		while run.balls_in_hand() == 0:
			run.step()
			var now: Vector2 = motor.call("project", float(run.dog.x), float(run.dog.z), 0.0)
			var next := now.distance_to(was) * 60.0
			fastest = maxf(fastest, next)
			jerk = maxf(jerk, next - speed)
			speed = next
			was = now
			if not ahead and run.balls[0].state == "carry":
				var path: Dictionary = run.aim(drag)
				ahead = path.ok and not path.ready and path.legs.size() > 0 and not run.throw(drag)
		check(ahead, "enquanto ele volta a mira responde e soltar não joga")
		_steps(run, 0.4)
	check(fastest <= limit + 2.0 and jerk <= float(run.d.run.accel) / 60.0 + 2.0, "corre como filhote: máx %.0f u/s, arranque %.0f" % [fastest, jerk])


func _combo_and_catch() -> void:
	var run := _empty()
	check(run.combo_mult(0) == 1.0 and run.combo_mult(2) == 1.5 and run.combo_mult(4) == 2.0 and run.combo_mult(6) == 2.5 and run.combo_mult(9) == 3.0, "degraus do combo")
	# Qualquer acerto seguido sobe; errar zera.
	for i in 3:
		_put(run, "bear", 1 + i, -60.0)
		_return_time(run, _drag(-60.0, float(1 + i)))
	check(run.hits == 3 and run.combo == 3, "três fileiras seguidas: combo %d" % run.combo)
	_return_time(run, _drag(120.0, 2.5))
	check(run.combo == 0, "errar zera")
	# Errada que cai no caminho dele: pega no ar e volta mais cedo.
	run = _empty()
	var seconds := _return_time(run, _drag(-120.0, 1.0))
	check(run.catches == 1 and run.score == int(run.d.catch_points) and seconds <= 1.8, "pegou no ar (%.2f s)" % seconds)
	# Nunca rouba uma bolinha que ia acertar.
	run = _empty()
	_put(run, "bear", 2, 100.0)
	run.throw(_drag(100.0, 2.0))
	_steps(run, 1.0)
	check(run.catches == 0 and run.hits == 1 and run.combo == 1, "o Tiro não rouba o acerto")
	# Bolona: é o Tiro que traz no lugar da comum, e ela derruba a faixa.
	run = _empty()
	run.throw(_drag(-60.0, 2.0))
	run._give_giant()
	check(not run.giant_ready, "a Bolona ainda está vindo")
	while run.balls_in_hand() == 0:
		run.step()
	check(run.giant_ready, "e chega com o Tiro")
	run.score = 0
	run.combo = 0
	for x: float in [40.0, 105.0]:
		_put(run, "bear", 2, x)
	run.throw(_drag(72.0, 2.0))
	check(run.balls.any(func(b: Dictionary) -> bool: return b.giant), "a próxima é a Bolona")
	_steps(run, 1.0)
	check(run.score == 2 * roundi(float(run.d.row_points[1]) * float(run.d.targets.bear.factor)), "a Bolona derruba os dois (%d)" % run.score)


## Passa o tempo até a bolinha voltar; devolve os segundos.
func _face(run: Object, still: String, x: float = 0.0, cat: bool = false) -> void:
	var w: Dictionary = run.plan.waves[0]
	w.erase("cloth")
	w.erase("wind")
	w["cat"] = cat
	if still != "":
		w[still] = x


func _wait_back(run: Object) -> float:
	var from: float = run.time
	while run.balls_in_hand() == 0 and run.time < from + 8.0:
		run.step()
	return run.time - from


func _event_types(run: Object, seconds: float) -> Array:
	var seen: Array = []
	for i in roundi(seconds * 60.0):
		run.step()
		seen.append_array(_types(run))
	return seen


func _obstacles() -> void:
	# Galinha: cisca na frente de um alvo (sem trampolim), leva a bolinha que cai ou rola nela, e um toque espanta.
	var run := _empty(5)
	var seen: Array = []
	while not (str(run.hen_at(run.time).state) == "sit") and run.time < 12.0:
		run.step()
		seen.append_array(_types(run))
	run.step()
	seen.append_array(_types(run))
	var hen: Dictionary = run._one("hen")
	check(seen.has("danger_in") and not hen.is_empty() and bool(hen.danger) and str(hen.state) == "sit" and int(hen.lane) in [1, 2], "a galinha avisa e cisca")
	var drag := _drag(float(hen.x), float(hen.lane))
	var path: Dictionary = run.aim(drag)
	check(str(path.danger.get("kind", "")) == "hen" and path.target == -1, "a mira avisa a galinha")
	check(run.aim(drag, false, true).danger.is_empty(), "quem não olha não vê")
	check(str(run.aim(_drag(float(hen.x), float(hen.lane) - 0.25)).danger.get("kind", "")) == "hen", "rolando nela também")
	run.combo = 6
	run.throw(drag)
	seen = _event_types(run, float(path.seconds) + 0.05)
	check(seen.has("steal") and seen.has("chase") and seen.has("combo_break") and run.combo == 0 and run.dangered == 1, "ela pega: combo zera")
	var chase := _wait_back(run)
	check(chase <= 4.0, "o Tiro persegue e traz (%.2f s)" % chase)
	run = _empty(5)
	while str(run.hen_at(run.time).state) != "sit":
		run.step()
	run.step()
	hen = run._one("hen")
	var point: Vector2 = motor.call("project", float(hen.x), float(hen.z), 30.0)
	check(run.tap(point.x, point.y) == "hen", "toque espanta a galinha")
	run.step()
	check(str(run.hen_at(run.time).state) != "sit" and run.tap(point.x, point.y) != "hen", "um toque a cada 4 s")
	# Com trampolim na onda ela também senta nele.
	run = _empty(5)
	run.plan.waves[0]["tramp_on"] = true
	_face(run, "")
	run._add("trampoline", 2, 0.0, 0.0, 46.0, 46.0)
	while not bool(run.hen_at(run.time).on_tramp) and run.time < 17.0:
		run.step()
	run.step()
	if bool(run.hen_at(run.time).on_tramp):
		check(run.trampolines().any(func(o: Dictionary) -> bool: return str(o.get("blocked_by", "")) == "hen"), "o trampolim fica tomado")
		var taken: Dictionary = run.aim(_drag(run.tramp_x(2, run.time + 0.7), 2.0))
		check(not taken.bonus and str(taken.danger.get("kind", "")) == "hen", "e não há salto")
	else:
		check(false, "a galinha senta no trampolim nas ondas em que ele existe")
	# Varal: bate quando o desenho encosta na roupa; rasteiro passa por baixo, bem alto por cima; a roupa cai por 5 s.
	run = _empty(4)
	_face(run, "cloth")
	var early: float = run.time + 0.2
	check(run.contact(2, run.cloth_x(early), 70.0, early, false).is_empty(), "a roupa ainda aparecendo não segura ninguém")
	_steps(run, 1.0)
	run.objects.clear()
	var hung := {}
	var z_hit := 0.0
	for step in 14:
		var z := 2.0 + 0.1 * step
		var at_lane: Dictionary = run.aim(_drag(run.cloth_x(run.time + 0.6) * z / 2.0, z))
		if at_lane.blocked and hung.is_empty():
			hung = at_lane
			z_hit = z
	check(not hung.is_empty() and str(hung.danger.get("kind", "")) == "cloth" and int(hung.cloth) >= 0 and hung.target == -1 and is_equal_approx(float(hung.end_z), 2.0)
			and float(hung.end_h) > 30.0, "a roupa segura a bolinha onde encosta (%.1f)" % z_hit)
	check(not run.aim(_drag(run.cloth_x(run.time + 0.6), 1.9)).blocked and not run.aim(_drag(run.cloth_x(run.time + 0.6) * 1.6, 3.25)).blocked, "rasteiro passa por baixo; bem alto, por cima")
	run.combo = 5
	var drag_cloth := _drag(run.cloth_x(run.time + 0.6) * z_hit / 2.0, z_hit)
	run.throw(drag_cloth)
	var fell := _event_types(run, 0.8)
	check(fell.has("cloth_fall") and run.combo == 0 and run.dangered == 1, "bateu na roupa: ela cai e o combo zera")
	check((run._cloth_down as Dictionary).values().any(func(v: float) -> bool: return v > run.time + 3.0), "vão aberto por 5 s")
	# Cata-vento puxa para o lado mostrado, quem cai no meio e quem passa por cima.
	for z: float in [2.0, 2.5]:
		run = _empty(7)
		_face(run, "wind", 80.0)
		_steps(run, 1.0)
		run.objects.clear()
		var aimed := 65.0 * z / 2.0
		var turned: Dictionary = run.aim(_drag(aimed, z))
		check(turned.wind and turned.legs.size() == 2 and not turned.deflect.is_empty() and is_equal_approx(float(turned.end_x), float(turned.deflect.to_x)), "o vento desvia (z %.1f)" % z)
		run.combo = 5
		run.throw(_drag(aimed, z))
		seen = _event_types(run, 1.8)
		check(seen.has("pull") and run.combo == 0, "puxada e sem alvo: combo zera")
	# Gatinho: espia, corre e rouba; um toque antes espanta; bolinha perto dele vira presente.
	for tapped: bool in [true, false]:
		run = _empty(8)
		_face(run, "", 0.0, true)
		_steps(run, 2.1)
		run.throw(_drag(-60.0, 2.0))
		var cat: Dictionary = run._one("cat")
		check(not cat.is_empty() and bool(cat.danger) and str(cat.state) == "warn", "o gatinho espia antes")
		if cat.is_empty():
			continue
		if tapped:
			point = motor.call("project", float(cat.x), float(cat.z), 20.0)
			check(run.tap(point.x, point.y) == "cat" and str(cat.state) == "flee", "toque espanta o gatinho")
			_wait_back(run)
			check(run.dangered == 0, "e nada se perde")
		else:
			run.combo = 4
			var seconds := _wait_back(run)
			check(run.dangered == 1 and run.combo == 0 and seconds <= 4.65, "roubou: o Tiro recupera (%.2f s)" % seconds)
	run = _empty(8)
	_face(run, "", 0.0, true)
	_steps(run, 2.1)
	run.throw(_drag(-150.0, 2.0))
	var near: Dictionary = run._one("cat")
	if not near.is_empty():
		near.x = -150.0
		near.z = 2.0
		var before: int = run.score
		run._cat_hit(2, -140.0, 2.0)
		check(run.score == before + int(run.d.obstacles.cat.gift) and str(near.state) == "flee", "quase nele: larga um presente")
	# Pegou a bolinha, não fica parado com ela.
	run = _empty()
	run.throw(Vector2(0, 130))
	var still := 0.0
	var worst := 0.0
	while run.balls_in_hand() == 0 and run.time < 6.0:
		var was := Vector2(run.dog.x, run.dog.z)
		run.step()
		if run.balls[0].state == "carry" and was.distance_to(Vector2(run.dog.x, run.dog.z)) < 0.001:
			still += 1.0 / 60.0
			worst = maxf(worst, still)
		else:
			still = 0.0
	check(worst <= 0.22, "nunca parado com a bolinha (%.2f s)" % worst)
	# Trem e patos atravessam a tela e voltam pelo outro lado.
	run = motor.call("new_run", motor.call("plan", 5, 3, {}))
	var duck: Dictionary = {}
	for o: Dictionary in run.objects:
		if o.kind in ["ducks", "train"]:
			duck = o
	if not duck.is_empty():
		var low := 0.0
		var high := 0.0
		for i in 660:
			var x: float = run._object_x(duck, i / 60.0)
			low = minf(low, x)
			high = maxf(high, x)
		check(low < -220.0 and high > 220.0, "atravessa de ponta a ponta (%.0f a %.0f)" % [low, high])
	# Distração: um toque no Tiro resolve e vale 5.
	run = _empty(2)
	run.dog.distract = "trip"
	var at: Vector2 = motor.call("project", float(run.dog.x), float(run.dog.z), 25.0)
	check(run.tap(at.x, at.y) == "dog" and run.score == 5 and str(run.dog.distract) == "", "toque chama o Tiro")


## Pedido do Tiro: só troca quando cumprido, a contagem não se perde e sempre há um alvo dele.
func _wishes() -> void:
	var swaps_wrong := 0
	var lost := 0
	var worst := 0.0
	var worst_at := ""
	var prizes: Array = []
	for level: int in range(4, 11):   # as fases 1 a 3 têm objetivo próprio, sem pedido
		for seed in 4:
			var run: Object = motor.call("new_run", motor.call("plan", level, 4000 + seed * 53 + level, {}))
			var player: Object = bot.call("run_match", run.plan, "good" if seed > 0 else "bad", seed + level)
			# Refaz passo a passo com os mesmos toques.
			var inputs: Array = player.report().inputs
			var at := 0
			var last := {}
			var gone := 0.0
			while not run.done and run.steps < 6000:
				while at < inputs.size() and int(inputs[at].s) <= run.steps:
					var v := Vector2(float(inputs[at].x), float(inputs[at].y))
					if str(inputs[at].a) == "throw":
						run.throw(v)
					else:
						run.tap(v.x, v.y)
					at += 1
				run.step()
				for e: Dictionary in run.take_events():
					if e.type == "wish_done":
						prizes.append(int(e.points))
						check(int(e.points) == int([60, 90, 120][mini(int(e.count) - 1, 2)]), "prêmio %d do %dº pedido" % [int(e.points), int(e.count)])
				var now: Dictionary = run.wish
				if not last.is_empty():
					if str(now.kind) != str(last.kind) and not bool(last.done):
						swaps_wrong += 1
					if str(now.kind) == str(last.kind) and int(now.have) < int(last.have) and not bool(last.done):
						lost += 1
				last = now.duplicate()
				var present: bool = bool(now.done) or (run.phase == "festa" and str(now.kind) != "balloon") or run.entering > 0.0 or run._wish_present()
				gone = 0.0 if present else gone + 1.0 / 60.0
				if gone > worst:
					worst = gone
					worst_at = "nível %d %s" % [level, str(now.kind)]
			check(run.score == player.score, "nível %d: mesma partida" % level)
	check(swaps_wrong == 0, "o pedido nunca troca sem ser cumprido (%d)" % swaps_wrong)
	check(lost == 0, "a contagem nunca se perde (%d)" % lost)
	check(worst <= 1.5, "sempre há um alvo do pedido (falta máx. %.2f s, %s)" % [worst, worst_at])
	check(prizes.size() > 20, "pedidos cumpridos nas partidas (%d)" % prizes.size())
	var run := _empty(6)
	run.wish = {"kind": "bear", "need": 1, "have": 0, "done": false, "points": 60}
	_put(run, "bear", 1, -60.0)
	run.throw(_drag(-60.0, 1.0))
	while not bool(run.wish.done):
		run.step()
	var from: float = run.time
	while bool(run.wish.done) and run.time < from + 3.0:
		run.step()
	check(absf(run.time - from - 1.5) < 0.05 and "wish_new" in _types(run), "o próximo entra 1,5 s depois (%.2f)" % (run.time - from))


## Festa: bolinhas caem do céu na almofada, uma atrás da outra.
func _party() -> void:
	var run: Object = motor.call("new_run", motor.call("plan", 1, 8, {}))
	var drops := 0
	var seen_falling := false
	while not run.done:
		if run.phase == "festa" and run.can_throw():
			run.throw(_drag(0.0, 2.0))
		run.step()
		for event: Dictionary in run.take_events():
			drops += 1 if event.type == "drop_in" else 0
		seen_falling = seen_falling or run.balls.any(func(b: Dictionary) -> bool: return b.state == "drop" and float(b.h) > 100.0)
	check(drops >= 4 and seen_falling, "festa: caem %d bolinhas" % drops)


## O ursinho espera a bolinha que vem.
func _rare_cases() -> void:
	var peek := _empty(5)
	_face(peek, "")
	peek.dangers = []
	var bear := _put(peek, "bear", 2, 60.0)
	var rules: Dictionary = peek.d.targets.bear
	bear["phase"] = (float(rules.peek_up) - 0.2) / float(rules.peek_period)  # vai se esconder em 0,2 s
	peek.throw(_drag(60.0, 2.0))
	_steps(peek, 0.5)
	check(str(bear.state) == "idle", "o ursinho não se esconde com bolinha a caminho")
	_steps(peek, 0.5)
	check(peek.hits == 1, "e a bolinha acerta")


## Perigos: presentes e nunca fecham tudo.
func _dangers() -> void:
	for level: int in [4, 5, 7, 9, 10]:
		var run: Object = motor.call("new_run", motor.call("plan", level, 300 + level, {}))
		var total := 0
		var present := 0
		var no_good := 0
		while run.phase != "festa":
			run.step()
			total += 1
			present += 1 if run.objects.any(func(o: Dictionary) -> bool: return bool(o.get("danger", false)) and o.state != "leave") else 0
			if total % 90 == 0 and run.entering <= 0.0:
				var good := false
				for drag: Vector2 in bot.call("_candidates"):
					var path: Dictionary = run.aim(drag)
					if path.ok and path.target >= 0 and path.danger.is_empty():
						good = true
						break
				no_good += 0 if good else 1
		# Na onda do trampolim não há varal (leitura do campo): no nível 7, sem galinha, o perigo cobre metade.
		var least := 0.45 if level in [4, 7] else (0.5 if level < 5 else 0.7)
		check(present >= least * total, "nível %d: perigo presente %d%%" % [level, 100 * present / total])
		check(no_good == 0, "nível %d: sempre há um alvo livre (%d)" % [level, no_good])


## Leitura: nada cobre o trampolim, um só grupo andando e um só perigo parado no meio.
func _reading() -> void:
	for level: int in range(1, 11):
		var worst := 0.0
		var what := ""
		var crowded := 0
		var seen_tramp := 0
		for seed in 4:
			var run: Object = motor.call("new_run", motor.call("plan", level, 500 + seed * 31 + level, {}))
			var covered := {}
			while not run.done:
				run.step()
				if run.entering > 0.0:
					continue
				var mid := {}
				var still := {}
				var now_covered := {}
				for o: Dictionary in run.objects:
					if o.state == "leave" or o.state == "hit":
						continue
					if int(o.lane) == 2 and run.phase == "onda" and o.kind in ["ducks", "train"]:
						mid[o.kind] = true
					if o.kind in ["cloth", "wind"]:
						still[o.kind] = true
				crowded += 1 if mid.size() > 1 or still.size() > 1 else 0
				for tramp: Dictionary in run.trampolines():
					if tramp.state == "hide":
						continue
					seen_tramp += 1
					var base := _screen_box(tramp)
					for o: Dictionary in run.objects:
						# A galinha sobe de propósito e os bichos só passam correndo.
						if o.kind in ["trampoline", "hen", "cat"] or o.state in ["leave", "hit", "enter"] or int(o.lane) > int(tramp.lane):
							continue
						var cut_box := base.intersection(_screen_box(o))
						if cut_box.size.x > 8.0 and cut_box.size.y > 6.0:
							now_covered[str(o.kind)] = true
				for key: String in now_covered:
					covered[key] = float(covered.get(key, 0.0)) + 1.0 / 60.0
					if float(covered[key]) > worst:
						worst = covered[key]
						what = key
				for key: String in covered.keys():
					if not now_covered.has(key):
						covered.erase(key)
		check(worst <= 0.3, "nível %d: trampolim coberto %.2f s (%s)" % [level, worst, what])
		check(crowded == 0, "nível %d: meio embolado (%d passos)" % [level, crowded])
		check((level < 3) == (seen_tramp == 0), "nível %d: trampolim (%d passos)" % [level, seen_tramp])


func _screen_box(o: Dictionary) -> Rect2:
	var at: Vector2 = motor.call("project", float(o.x), float(o.lane), float(o.h))
	var s: float = motor.call("scale_at", float(o.lane))
	var size := Vector2(float(o.width), float(o.height)) * s
	return Rect2(at.x - size.x * 0.5, at.y - size.y, size.x, size.y)


## Atirar sem olhar (sempre a mesma força) não compensa: no máximo 45% da mediana do médio.
func _spam() -> void:
	for level: int in [1, 5, 10]:
		var medians := {}
		for skill: String in ["spam", "medium"]:
			var scores: Array = []
			for g in 15:
				scores.append(bot.call("run_match", motor.call("plan", level, 1000 + g * 37 + level, {}), skill, g).score)
			scores.sort()
			medians[skill] = int(scores[7])
		check(medians.spam * 100 <= medians.medium * 45, "nível %d: metralhadora %d x médio %d" % [level, medians.spam, medians.medium])


## Partidas inteiras: sempre um alvo em cada fileira e a espera respeita o limite.
func _invariants() -> void:
	for level: int in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]:
		var run: Object = bot.call("run_match", motor.call("plan", level, 70 + level, {}), "good", level)
		check(run.done and run.time >= run.duration() and run.time <= run.duration() + 2.6, "nível %d: partida de ~35 s (%.1f)" % [level, run.time])
		check(run.max_empty <= 4.65 and run.max_trip <= 4.65, "nível %d: espera sem bolinha %.2f s" % [level, run.max_empty])
		check(run.throws >= 12 and run.throws <= 20 and run.hits * 2 >= run.throws, "nível %d: %d arremessos, %d acertos" % [level, run.throws, run.hits])
		var walk: Object = motor.call("new_run", motor.call("plan", level, 900 + level, {}))
		var poor := {1: 0.0, 2: 0.0, 3: 0.0}
		var worst := 0.0
		var scenes := {}
		while not walk.done:
			if walk.steps % 90 == 0 and walk.can_throw():
				walk.throw(_drag(float((walk.steps / 90) % 5 - 2) * 40.0, [1.0, 2.0, 3.0][(walk.steps / 90) % 3]))
			walk.step()
			for lane: int in [1, 2, 3]:
				poor[lane] = float(poor[lane]) + 1.0 / 60.0 if walk.phase == "onda" and walk.entering <= 0.0 and walk._alive(lane) == 0 else 0.0
				worst = maxf(worst, poor[lane])
		for wave: Dictionary in walk.plan.waves:
			scenes[wave.scene] = true
		check(worst <= 1.5, "nível %d: fileira vazia %.2f s" % [level, worst])
		check(scenes.size() == 2, "nível %d: cenas sem repetir" % level)
	var first: Dictionary = motor.call("plan", 3, 11, {})
	var other: Dictionary = motor.call("plan", 3, 11, {"avoid": first.waves[0].scene})
	check(other.waves[0].scene != first.waves[0].scene, "a cena que abriu a anterior não abre de novo")


func _tutorial() -> void:
	var run: Object = motor.call("new_run", motor.call("tutorial_plan"))
	var steps_seen := {}
	var think := 0
	while not run.done and run.steps < 3600:
		steps_seen[run.tutorial_step] = true
		think -= 1
		if think <= 0 and run.can_throw() and run.balls_in_hand() == 1:
			think = 40
			var want_far: bool = run.tutorial_step >= 2
			for o: Dictionary in run.objects:
				if run.hittable(o) and (int(o.lane) == 3) == want_far:
					run.throw(_drag(float(o.x), float(o.lane)))
					break
		run.step()
	check(run.done and run.tutorial_step == 3 and steps_seen.size() >= 3, "tutorial: puxar, buscar, puxar mais (passo %d)" % run.tutorial_step)
	var lost: Object = motor.call("new_run", motor.call("tutorial_plan"))
	for i in 60 * 60:
		lost.call("step")
		if lost.done:
			break
		if lost.call("can_throw") and int(lost.call("balls_in_hand")) > 0:
			lost.call("throw", Vector2(0, 130))
	check(lost.done and int(lost.throws) <= 8, "tutorial: errar sempre também termina (%d arremessos, %d acertos)" % [lost.throws, lost.hits])


func _determinism() -> void:
	for level: int in [2, 9]:
		var plan: Dictionary = motor.call("plan", level, 4242, {"duo": "pipoca"})
		var played: Object = bot.call("run_match", plan, "medium", 3)
		var report: Dictionary = JSON.parse_string(JSON.stringify(played.report()))
		var again: Object = motor.call("replay", plan, report)
		check(again.score == played.score and again.throws == played.throws and again.friend_brought == played.friend_brought,
				"nível %d: replay = placar (%d x %d)" % [level, again.score, played.score])
		check(played.friend_brought > 0 and played.tiro_brought > 0, "a dois: os dois buscam (%d x %d)" % [played.tiro_brought, played.friend_brought])
	check(motor.call("replay", motor.call("plan", 1, 1, {}), {}).score == 0, "relatório vazio = 0")
	check(str(motor.call("plan", 5, 77, {})) == str(motor.call("plan", 5, 77, {})), "mesma semente, mesma partida")


func _game_state() -> void:
	var state := root.get_node("GameState")
	state.call("reset")
	state.call("dev_week_goto", 7)
	state.call("dev_content_day", 12)
	state.get("week").play = {"best": 30, "daily": {"day": 999, "score": 30, "paid": true}}
	check(state.call("yard_record") == 0 and state.call("yard_ball_level") == 1, "recorde antigo não vale; começa no nível 1")
	var round_data: Dictionary = state.call("start_yard_round", "ball")
	check(round_data.has("plan") and round_data.tutorial and int(round_data.level) == 1, "rodada com nível, semente e plano")
	check(state.call("yard_ball_finish", 999, {}).is_empty(), "id errado é recusado")
	check(state.call("yard_ball_finish", int(round_data.id), {"seed": -5, "level": 1}).is_empty(), "relatório de outra partida é recusado")
	var coins: int = state.get("coins")
	var result: Dictionary = bot.call("play", state, int(round_data.id), "perfect")
	check(result.done and result.score > 0 and result.paws == 3 and result.level_up and result.level == 2, "3 patinhas sobem (%s)" % str(result))
	check(result.level_coins == 6 and state.get("coins") == coins + int(result.coins) and result.coins == 6 + 5 + int(result.challenge_coins), "moedas do nível e do recorde")
	check(state.call("yard_record") == result.score and result.new_record, "recorde salvo")
	check(state.get("progress").stat("play_ball") + state.get("progress").stat("yard:ball") >= 1, "conta a brincadeira")
	round_data = state.call("start_yard_round", "ball")
	result = state.call("yard_ball_finish", int(round_data.id), {})
	check(result.score == 0 and result.paws == 0 and not result.level_up and state.call("yard_ball_level") == 2, "sem jogar: 0 ponto, nível fica")
	state.call("see_yard_ball_tutorial")
	round_data = state.call("start_yard_round", "ball")
	check(not round_data.tutorial, "tutorial visto")
	state.call("cancel_yard_round", int(round_data.id))
	check(state.call("yard_ball_plan", int(round_data.id)).is_empty(), "cancelar não conta")
	state.call("from_dict", JSON.parse_string(JSON.stringify(state.call("to_dict"))))
	check(state.call("yard_ball_level") == 2 and state.call("yard_ball_tutorial_seen"), "nível e tutorial no save")


## Seção 15: barra de nível, bolinhas, desafio do dia, mestre e foto.
func _progression() -> void:
	var state := root.get_node("GameState")
	state.call("reset")
	state.set("_dev_ball_open", true)   # joga no nível escrito à mão, sem montar o caminho
	state.call("dev_week_goto", 7)
	state.call("dev_content_day", 12)
	var play: Dictionary = state.get("week").play
	var list: Array = state.call("ball_skins")
	check(list.size() == 8 and load("res://scripts/state/yard_ball.gd").call("skins").size() == 8, "8 bolinhas")
	check(list[0].owned and not list[0].new and not list[1].owned and state.call("ball_skin") == "red", "começa só com a vermelhinha")
	check(state.call("use_ball_skin", "tennis") != "" and state.call("use_ball_skin", "xyz") != "", "não usa a que não tem")
	var progress: Dictionary = state.call("ball_progress")
	check(progress.level == 1 and progress.xp == 0 and not progress.max and progress.next_text != "", "barra no começo " + str(progress))
	# Desafio: um por dia, fica no save, relógio atrasado não reabre, dia novo sorteia.
	var challenge: Dictionary = state.call("ball_challenge")
	check(challenge.need > 0 and challenge.have == 0 and challenge.kind not in ["hen", "star"], "desafio do nível 1: " + str(challenge))
	var day := int(play.ball_challenge.day)
	play.ball_challenge.day = day + 3
	play.ball_challenge.have = 1
	check(state.call("ball_challenge").have == 1, "relógio atrasado não reabre")
	play.ball_challenge.day = day - 1
	check(state.call("ball_challenge").have == 0 and int(play.ball_challenge.day) == day, "dia novo sorteia outro")
	# Contagem vem do replay.
	var round_data: Dictionary = state.call("start_yard_round", "ball")
	var run: Object = bot.call("run_match", round_data.plan, "perfect", 3)
	var tally: Dictionary = run.call("tally")
	var replayed: Object = load("res://scripts/state/yard_ball.gd").call("replay", round_data.plan, run.call("report"))
	check(replayed.call("tally") == tally and tally.far + tally.balloon + tally.duck > 0, "tally igual no replay " + str(tally))
	play.ball_challenge = {"day": day, "kind": "balloon", "have": 6 - 1, "done": false}
	var balloons := int(tally.balloon)
	var coins: int = state.get("coins")
	var result: Dictionary = state.call("yard_ball_finish", int(round_data.id), run.call("report"))
	for key: String in ["xp_before", "xp_after", "xp_gain", "missing", "challenge", "new_skins", "master_now"]:
		check(result.has(key), "campo " + key)
	check(result.xp_before == 0 and result.xp_gain == 100 and result.xp_after == 0 and result.level_up and result.missing == 0, "3 patinhas: barra cheia " + str(result))
	check(result.challenge.before == 5 and result.challenge.done_now == (balloons >= 1), "desafio junta partidas " + str(result.challenge))
	check(state.get("coins") == coins + int(result.coins) and int(result.challenge_coins) == (10 if balloons >= 1 else 0), "moedas do desafio")
	check(int(state.call("ball_challenge").seals) == (1 if balloons >= 1 else 0), "selo")
	# 2 e 1 patinhas enchem a barra; 1 só com 5 acertos.
	for skill: String in ["medium", "careless", "bad"]:
		for n in 6:
			play.ball_level = 5
			play.ball_xp = 40
			round_data = state.call("start_yard_round", "ball")
			run = bot.call("run_match", round_data.plan, skill, 11 + n)
			result = state.call("yard_ball_finish", int(round_data.id), run.call("report"))
			var expected := 60 if result.paws == 3 else (100 if result.paws == 2 or result.paws == 1 and run.hits >= 5 else 0)   # uma estrela já enche a barra
			check(result.xp_gain == expected and result.level_up == (40 + expected >= 100) and state.call("yard_ball_level") == (6 if result.level_up else 5), "xp %s paws %d acertos %d: %d" % [skill, result.paws, run.hits, result.xp_gain])
			check(result.missing == 0 if result.paws == 3 else result.missing > 0, "pontos que faltaram")
	# Bolinhas derivadas do nível, dos selos e do mestre; save antigo com nível já vale.
	play.ball_level = 7
	play.ball_seals = 3
	var owned: Array = (state.call("ball_skins") as Array).filter(func(x: Dictionary) -> bool: return x.owned).map(func(x: Dictionary) -> String: return x.id)
	check(owned == ["red", "tennis", "watermelon", "rainbow", "star"], "posse derivada " + str(owned))
	check((state.call("ball_skins") as Array)[1].new and state.call("use_ball_skin", "star") == "" and state.call("ball_skin") == "star", "usar")
	state.call("see_ball_skins")
	check((state.call("ball_skins") as Array).all(func(x: Dictionary) -> bool: return not x.new), "vistas")
	play.ball_skin = "galaxy"
	check(state.call("ball_skin") == "red", "escolha inválida = vermelha")
	# Nível 10: sem barra, mestre e foto.
	play.ball_level = 9
	play.ball_xp = 85
	for n in 12:
		round_data = state.call("start_yard_round", "ball")
		result = state.call("yard_ball_finish", int(round_data.id), bot.call("run_match", round_data.plan, "perfect", 40 + n).call("report"))
		if state.get("week").play.get("ball_master", false):
			break
	check(state.call("yard_ball_level") == 10 and state.get("album").call("has_photo", "p_ball_king"), "nível 10 tira a foto")
	# A partida entregue pela tela (sem refazer) vale o mesmo que a refeita pelos toques.
	round_data = state.call("start_yard_round", "ball")
	var live: Object = bot.call("run_match", round_data.plan, "good", 7)
	var again: Object = motor.call("replay", round_data.plan, live.call("report"))
	var before_ms := Time.get_ticks_msec()
	result = state.call("yard_ball_finish", int(round_data.id), live.call("report"), live)
	check(int(result.score) == int(live.score) and int(again.score) == int(live.score) and int(result.throws) == int(again.throws)
			and again.call("tally") == live.call("tally"), "partida da tela = refeita (%d, %d ms)" % [live.score, Time.get_ticks_msec() - before_ms])
	progress = state.call("ball_progress")
	check(progress.max and progress.xp == 0 and progress.master and progress.master_score > 0, "mestre " + str(progress))
	check(state.call("use_ball_skin", "galaxy") == "" and result.xp_gain == 0, "Galáxia liberada")
	state.call("from_dict", JSON.parse_string(JSON.stringify(state.call("to_dict"))))
	check(state.call("ball_skin") == "galaxy" and state.call("ball_progress").master, "fica no save")
	state.call("dev_ball_new_challenge")
	state.call("dev_ball_all_skins")
	check((state.call("ball_skins") as Array).all(func(x: Dictionary) -> bool: return x.owned), "DEV: todas")
