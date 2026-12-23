extends SceneTree
## Motor da Bolinha "Vai buscar!" (`YardBall`): física, quique, combo, buscas, obstáculos, determinismo, relatório e a
## ligação com o `GameState` (rodada, prêmios, nível, recorde).

var failures := 0
var checks := 0
var motor: GDScript
var bot: GDScript


func _initialize() -> void:
	_run.call_deferred()
	create_timer(240.0).timeout.connect(func() -> void:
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
	_projection_and_aim()
	_bounce()
	_one_ball()
	_combo_and_catch()
	_obstacles()
	_invariants()
	_party()
	_rare_cases()
	_spam()
	_dangers()
	_reading()
	_tutorial()
	_determinism()
	_game_state()
	_progression()
	print("YARD BALL: %d verificações, %s" % [checks, "PASS" if failures == 0 else "FAIL (%d)" % failures])
	quit(0 if failures == 0 else 1)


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


## Puxão (u) que manda a bolinha para (x, z).
func _drag(x: float, z: float) -> Vector2:
	var table: Array = motor.call("data").aim.pull
	var length := float(table[0][0])
	for i in range(1, table.size()):
		if z <= float(table[i][1]):
			length = lerpf(float(table[i - 1][0]), float(table[i][0]), inverse_lerp(float(table[i - 1][1]), float(table[i][1]), z))
			break
	var run_y: float = motor.call("lane_y", 0.0) - motor.call("lane_y", z)
	var slope: float = x * motor.call("scale_at", z) / run_y
	return Vector2(-slope, 1.0).normalized() * length


func _projection_and_aim() -> void:
	check(motor.call("project", 0.0, 0.0, 0.0) == Vector2(180, 650) and motor.call("project", 100.0, 1.0, 0.0) == Vector2(280, 500), "projeção das fileiras")
	check(is_equal_approx(motor.call("lane_y", 2.0), 372.0) and is_equal_approx(motor.call("scale_at", 3.0), 0.64), "fundo e meio")
	var run := _empty()
	check(not run.aim(Vector2(0, -60)).ok and not run.throw(Vector2(0, -60)) and run.throws == 0, "dedo para cima cancela sem gastar")
	var tap: Dictionary = run.aim(Vector2.ZERO)
	check(tap.ok and tap.tap and tap.lane == 1 and tap.x == 0.0, "toque curto = jogada curta para a frente")
	for row: int in [1, 2]:
		var near: Dictionary = run.aim(_drag(60.0, row - 0.1 if row == 2 else 1.1))
		check(near.lane == row and absf(float(near.x) - 60.0) < 8.0, "puxão encaixa na fileira %d (x %.1f)" % [row, float(near.x)])
	var predicted: Dictionary = run.aim(_drag(-80.0, 2.0))
	check(run.throw(_drag(-80.0, 2.0)), "lança")
	check(not run.can_throw(), "trava curta entre arremessos")
	_steps(run, float(predicted.seconds) + 0.02)
	var land: Array = run.take_events().filter(func(e: Dictionary) -> bool: return e.type in ["land", "miss", "catch_air"])
	check(not land.is_empty() and absf(float(land[0].x) - float(predicted.end_x)) < 0.01, "cai exatamente no anel")


func _bounce() -> void:
	var run := _empty()
	var tx: float = run.tramp_x(1, 1.0)
	var long: Dictionary = run.aim(_drag(tx, 1.1))
	check(long.hits_trampoline and long.bounces == 1 and long.end_lane == 3 and long.legs.size() == 2 and not long.bounce.is_empty(), "quique longo vai ao fundo")
	var short: Dictionary = run.aim(_drag(tx, 0.9))
	check(short.hits_trampoline and short.end_lane == 2, "força curta cai no meio")
	var side: Dictionary = run.aim(_drag(tx + 40.0, 1.1))
	check(float(side.end_x) - tx * 1.5 > 80.0, "a beirada desvia o quique")
	# Balão no fundo: direto não chega, com um quique vale dobrado.
	var balloon: Dictionary = run._add("balloon", 3, tx * 1.5, 44.0, 40.0, 52.0)
	balloon.merge({"speed": 0.0, "range": 0.0, "phase": 0.0, "item": {}, "group": "g"}, true)
	balloon.item = {"kind": "balloon", "lane": 3, "x": 0.0, "range": 0.0, "speed": 0.0, "phase": 0.0}
	check(run.aim(_drag(tx * 1.5, 2.0)).target == -1, "o fundo não se alcança direto")
	check(run.aim(_drag(tx, 1.1)).target == int(balloon.id), "o quique alcança o balão")
	run.throw(_drag(tx, 1.1))
	_steps(run, 1.3)
	check(run.score == roundi(float(run.d.targets.balloon.points) * float(run.d.bounce.mult[1])) and run.bounce_points == run.score, "um quique vale mais (%d)" % run.score)
	# Dois quiques: trampolim de perto e o do meio sobem à estrela.
	var six := _empty(6)
	six.plan.waves[0]["tramp2_on"] = true
	_face(six, "")
	var star: Dictionary = {}
	var found := {}
	for i in 600:
		for length: float in [24.0, 30.0, 36.0, 40.0]:
			for k in 41:
				var path: Dictionary = six.aim(Vector2(sin(deg_to_rad(-40.0 + 2.0 * k)), cos(deg_to_rad(-40.0 + 2.0 * k))) * length)
				if path.ok and path.bounces == 2 and path.high:
					found = path
					break
			if not found.is_empty():
				break
		if not found.is_empty():
			break
		six.step()
		six.objects.clear()
	check(not found.is_empty() and found.end_lane == 3 and found.legs.size() == 3, "dois quiques sobem ao alto")
	if not found.is_empty():
		star = six._add("star", 3, float(found.end_x), 120.0, 66.0, 66.0)
		star.merge({"speed": 0.0, "range": 0.0, "phase": 0.0, "group": "g", "item": {"kind": "star", "lane": 3, "x": 0.0, "range": 0.0, "speed": 0.0, "phase": 0.0}}, true)
		var again: Dictionary = {}
		for length: float in [24.0, 30.0, 36.0, 40.0]:
			for k in 81:
				var drag := Vector2(sin(deg_to_rad(-40.0 + k)), cos(deg_to_rad(-40.0 + k))) * length
				if six.aim(drag).target == int(star.id):
					again = {"drag": drag}
		check(not again.is_empty(), "a estrela se alcança com dois quiques")
		if not again.is_empty():
			six.throw(again.drag)
			_steps(six, 2.0)
			check(six.stars == 1 and six.score == roundi(float(six.d.targets.star.points) * float(six.d.bounce.mult[2])), "estrela com dois quiques (%d)" % six.score)
	# O trampolim em movimento nunca sai da tela.
	var moving := _empty(10)
	for w: Dictionary in moving.plan.waves:
		w["tramp2_on"] = true
	var out := 0
	for i in 1500:
		var at := i / 30.0
		for lane: int in [1, 2]:
			if absf(moving.tramp_x(lane, at)) + moving.tramp_width(lane) * 0.5 > motor.call("half_visible", float(lane)):
				out += 1
	check(out == 0, "trampolim sempre na tela")


## Segundos até a bolinha voltar à almofada.
func _return_time(run: Object, drag: Vector2) -> float:
	run.throw(drag)
	var from: float = run.time
	while run.balls_in_hand() == 0 and run.time < from + 6.0:
		run.step()
	return run.time - from


func _one_ball() -> void:
	var run := _empty()
	run.plan.waves[0]["tramp"] = 100.0
	check(run.balls.size() == 1 and run.balls_in_hand() == 1, "uma bolinha só")
	check(run.aim(_drag(-60.0, 2.0)).ready and run.throw(_drag(-60.0, 2.0)), "lança")
	var waiting: Dictionary = run.aim(_drag(0.0, 1.0))
	check(waiting.ok and not waiting.ready and run.balls_in_hand() == 0, "almofada vazia: dá para mirar, não para soltar")
	check(not run.throw(_drag(0.0, 1.0)) and run.throws == 1 and run.inputs.size() == 1, "soltar antes não joga nem gasta")
	_steps(run, 0.3)
	check(float(run.dog.x) > -96.0 and float(run.dog.z) > 0.4, "o Tiro já saiu correndo")
	var trip: Dictionary = run.d.trip
	for row: int in [1, 2]:
		var near := _empty()
		near.plan.waves[0]["tramp"] = 100.0
		near.plan.waves[0]["tramp2"] = 100.0
		var bear: Dictionary = near._add("bear", row, -100.0, 0.0, 62.0, 74.0)
		bear.merge({"speed": 0.0, "range": 0.0, "phase": 0.0, "group": "g", "item": {"kind": "bear", "lane": 2, "x": -60.0, "range": 0.0, "speed": 0.0, "phase": 0.0}}, true)
		var seconds := _return_time(near, _drag(-100.0, float(row)))
		check(near.hits == 1 and seconds <= float(trip.rows[row - 1]) + 0.05, "fileira %d: volta em %.2f s" % [row, seconds])
	var far := _empty()
	var tx: float = far.tramp_x(1, 0.6)
	var long := _return_time(far, _drag(tx, 1.1))
	check(long <= float(trip.rows[2]) + float(far.d.miss.seconds) + 0.05 and long > 1.9, "errada no fundo volta em %.2f s" % long)
	# "Vem!": 30% mais rápido no que falta, uma vez por ida.
	var slow := _empty()
	slow.plan.waves[0]["tramp"] = 100.0
	var plain := _return_time(slow, _drag(-60.0, 2.0))
	var called := _empty()
	called.plan.waves[0]["tramp"] = 100.0
	called.throw(_drag(-60.0, 2.0))
	_steps(called, 0.2)
	var at: Vector2 = motor.call("project", float(called.dog.x), float(called.dog.z), 25.0)
	check(called.tap(at.x, at.y) == "cheer" and "cheer" in _types(called), "tocar no Tiro = Vem!")
	at = motor.call("project", float(called.dog.x), float(called.dog.z), 25.0)
	check(called.tap(at.x, at.y) == "" and called.cheers == 1, "só uma vez por ida")
	while called.balls_in_hand() == 0:
		called.step()
	check(called.time < plain - 0.15, "e ele chega antes (%.2f x %.2f s)" % [called.time, plain])
	# Bolinha que apita: duas; a dois: cada um busca a sua.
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


func _combo_and_catch() -> void:
	var run := _empty()
	check(run.combo_mult(0) == 1.0 and run.combo_mult(2) == 1.5 and run.combo_mult(4) == 2.0 and run.combo_mult(6) == 2.5 and run.combo_mult(9) == 3.0, "degraus do combo")
	run.plan.waves[0]["tramp"] = -100.0
	run.combo = 7
	run.throw(_drag(120.0, 2.0))
	_steps(run, 0.9)
	check(run.combo == 2 and "combo_down" in _types(run), "errar derruba dois degraus (%d)" % run.combo)
	# Errada que cai no caminho dele: pega no ar, combo intacto, volta mais cedo.
	run = _empty()
	run.plan.waves[0]["tramp"] = 100.0
	run.combo = 7
	var seconds := _return_time(run, _drag(-120.0, 1.0))
	check(run.catches == 1 and run.combo == 7 and run.score == int(run.d.catch_points) and seconds <= 1.15, "pegou no ar (%.2f s)" % seconds)
	# Acerto direto não sobe o combo além do primeiro degrau; o quique sobe.
	run = _empty()
	run.plan.waves[0]["tramp2"] = 100.0
	for i in 3:
		var toy: Dictionary = run._add("bear", 2, -60.0, 0.0, 62.0, 74.0)
		toy.merge({"speed": 0.0, "range": 0.0, "phase": 0.0, "group": "g", "item": {"kind": "bear", "lane": 2, "x": -60.0, "range": 0.0, "speed": 0.0, "phase": 0.0}}, true)
		_return_time(run, _drag(-60.0, 2.0))
	check(run.hits == 3 and run.combo == int(run.d.direct_combo), "direto trava o combo (%d)" % run.combo)
	# Nunca rouba uma bolinha que ia acertar.
	run = _empty()
	var bear: Dictionary = run._add("bear", 2, 100.0, 0.0, 62.0, 74.0)
	bear.merge({"speed": 0.0, "range": 0.0, "phase": 0.0, "group": "g", "item": {"kind": "bear", "lane": 2, "x": 100.0, "range": 0.0, "speed": 0.0, "phase": 0.0}}, true)
	run.throw(_drag(100.0, 2.0))
	_steps(run, 0.7)
	check(run.catches == 0 and run.hits == 1 and run.combo == 1, "o Tiro não rouba o acerto")
	# Bolona: é o Tiro que traz no lugar da comum, e ela derruba a faixa.
	run = _empty()
	run.plan.waves[0]["tramp"] = 100.0
	run.throw(_drag(-60.0, 2.0))
	run._give_giant()
	check(not run.giant_ready, "a Bolona ainda está vindo")
	while run.balls_in_hand() == 0:
		run.step()
	check(run.giant_ready, "e chega com o Tiro")
	run.score = 0
	run.combo = 0
	var ids: Array = []
	for x: float in [40.0, 105.0]:
		var o: Dictionary = run._add("bear", 2, x, 0.0, 62.0, 74.0)
		o.merge({"speed": 0.0, "range": 0.0, "phase": 0.0, "group": "g", "item": {"kind": "bear", "lane": 2, "x": x, "range": 0.0, "speed": 0.0, "phase": 0.0}}, true)
		ids.append(o.id)
	run.throw(_drag(72.0, 2.0))
	check(run.balls.any(func(b: Dictionary) -> bool: return b.giant), "a próxima é a Bolona")
	_steps(run, 0.7)
	check(run.score == 2 * int(run.d.targets.bear.points), "a Bolona derruba os dois (%d)" % run.score)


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
	# Galinha: avisa, senta no trampolim (sem quique), e um toque tira.
	var run := _empty(2)
	run._add("trampoline", 1, 0.0, 0.0, 110.0, 46.0)
	var seen: Array = []
	while run.time < 3.0:
		run.step()
		seen.append_array(_types(run))
	check(seen.has("danger_in"), "a galinha avisa que vem")
	while not bool(run.hen_at(run.time).on_tramp) and run.time < 12.0:
		run.step()
		seen.append_array(_types(run))
	run.step()
	seen.append_array(_types(run))
	var hen: Dictionary = run._one("hen")
	check(not hen.is_empty() and bool(hen.danger) and str(hen.state) == "sit" and seen.has("hen_on_tramp"), "a galinha sobe no trampolim")
	check(run.trampolines().any(func(o: Dictionary) -> bool: return str(o.get("blocked_by", "")) == "hen"), "o trampolim fica tomado")
	var drag := _drag(run.tramp_x(1, run.time + 0.5), 1.0)
	var path: Dictionary = run.aim(drag)
	check(str(path.danger.get("kind", "")) == "hen" and path.bounces == 0, "a mira avisa a galinha")
	check(run.aim(drag, false, true).danger.is_empty(), "quem não olha não vê")
	run.combo = 6
	run.throw(drag)
	seen = _event_types(run, float(path.seconds) + 0.05)
	check(seen.has("steal") and seen.has("chase") and seen.has("combo_break") and run.combo == 0 and run.dangered == 1, "ela pega: combo quebra")
	var chase := _wait_back(run)
	check(chase <= 2.5 and "rescued" in _types(run) or chase <= 2.5, "o Tiro persegue e traz (%.2f s)" % chase)
	run = _empty(2)
	while not bool(run.hen_at(run.time).on_tramp):
		run.step()
	run.step()
	hen = run._one("hen")
	var point: Vector2 = motor.call("project", float(hen.x), float(hen.z), 30.0)
	check(run.tap(point.x, point.y) == "hen", "toque espanta a galinha")
	run.step()
	check(not bool(run.hen_at(run.time).on_tramp) and run.tap(point.x, point.y) != "hen", "trampolim livre; um toque a cada 4 s")
	# Varal barra o que vai direto ao meio, quebra o combo e a roupa cai, abrindo o vão por 5 s.
	run = _empty(4)
	_face(run, "cloth")
	var cloth_at: float = run.cloth_x(run.time + 0.62)
	var blocked: Dictionary = run.aim(_drag(cloth_at, 2.0))
	check(blocked.blocked and str(blocked.danger.get("kind", "")) == "cloth" and int(blocked.cloth) >= 0, "varal barra o arremesso ao meio")
	check(not run.aim(_drag(cloth_at + float(run.d.obstacles.cloth.gap) * 0.5, 2.0)).blocked, "o vão deixa passar")
	run.combo = 5
	run.throw(_drag(cloth_at, 2.0))
	seen = _event_types(run, 0.7)
	check(seen.has("cloth_fall") and run.combo == 0 and run.dangered == 1, "bateu na roupa: ela cai e o combo quebra")
	check(run._cloth_at(run.cloth_x(run.time), run.time) == -1 and run._cloth_at(run.cloth_x(run.time + 6.0), run.time + 6.0) >= 0, "vão aberto por 5 s")
	# Cata-vento puxa para o lado mostrado.
	run = _empty(7)
	_face(run, "wind", 100.0)
	var turned: Dictionary = run.aim(_drag(65.0, 2.0))
	check(turned.wind and turned.deflect.side == run.wind_side(run.time + 0.62) and is_equal_approx(float(turned.end_x), run.wind_exit(run.time + 0.62)), "o vento desvia quem passa perto")
	run.combo = 5
	run.throw(_drag(65.0, 2.0))
	seen = _event_types(run, 1.4)
	check(seen.has("pull") and run.combo == 0, "puxada e sem alvo: combo quebra")
	# Gatinho: espia, corre e rouba; um toque antes espanta; bolinha perto dele vira presente.
	for tapped: bool in [true, false]:
		run = _empty(8)
		_face(run, "", 0.0, true)
		run.plan.waves[0]["tramp"] = 100.0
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
			check(run.dangered == 1 and run.combo == 0 and seconds <= 3.85, "roubou: o Tiro recupera (%.2f s)" % seconds)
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
	run.plan.waves[0]["tramp"] = 100.0
	var far_x: float = run.tramp_x(1, 0.6)
	run.plan.waves[0]["tramp"] = far_x
	run.throw(_drag(run.tramp_x(1, 0.6), 1.1))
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


## Alvo previsto que some no voo: a bolinha que cai no trampolim quica; o ursinho espera a bolinha que vem.
func _rare_cases() -> void:
	var run := _empty()
	var tx: float = run.tramp_x(1, 0.6)
	var bear: Dictionary = run._add("bear", 1, tx, 0.0, 62.0, 74.0)
	bear.merge({"speed": 0.0, "range": 0.0, "phase": 0.0, "group": "g", "item": {"kind": "bear", "lane": 2, "x": -60.0, "range": 0.0, "speed": 0.0, "phase": 0.0}}, true)
	check(run.aim(_drag(tx, 1.1)).target == int(bear.id), "o alvo na frente vence o trampolim")
	run.throw(_drag(tx, 1.1))
	run.objects.erase(bear)
	_steps(run, 0.56)
	check(run.balls[0].state == "fly" and "bounce" in _types(run), "alvo sumiu: a bolinha quica no trampolim")
	_steps(run, 0.8)
	check(run.balls[0].state != "fly", "e cai no fundo")
	var peek := _empty(5)
	_face(peek, "")
	bear = peek._add("bear", 2, 60.0, 0.0, 62.0, 74.0)
	bear.merge({"speed": 0.0, "range": 0.0, "group": "g", "item": {"kind": "bear", "lane": 2, "x": 60.0, "range": 0.0, "speed": 0.0, "phase": 0.0}, "state": "idle"}, true)
	var rules: Dictionary = peek.d.targets.bear
	bear["phase"] = (float(rules.peek_up) - 0.2) / float(rules.peek_period)  # vai se esconder em 0,2 s
	peek.throw(_drag(60.0, 2.0))
	_steps(peek, 0.5)
	check(str(bear.state) == "idle", "o ursinho não se esconde com bolinha a caminho")
	_steps(peek, 0.3)
	check(peek.hits == 1, "e a bolinha acerta")


## Perigos: sempre presentes, nunca fecham tudo, e quem os ignora perde.
func _dangers() -> void:
	for level: int in [2, 4, 5, 7, 9, 10]:
		var run: Object = motor.call("new_run", motor.call("plan", level, 300 + level, {}))
		var total := 0
		var present := 0
		var free := 0
		var both := 0
		var no_good := 0
		while run.phase != "festa":
			run.step()
			total += 1
			var kinds := {}
			for o: Dictionary in run.objects:
				if bool(o.get("danger", false)) and o.state != "leave":
					kinds[o.kind] = true
			present += 1 if not kinds.is_empty() else 0
			both += 1 if kinds.size() >= 2 else 0
			free += 0 if bool(run.hen_at(run.time).on_tramp) else 1
			if total % 45 == 0 and run.entering <= 0.0:
				var good := false
				for drag: Vector2 in bot.call("_candidates"):
					var path: Dictionary = run.aim(drag)
					if path.ok and path.target >= 0 and path.danger.is_empty():
						good = true
						break
				no_good += 0 if good else 1
		var least := 0.5 if level < 5 else 0.7
		check(present >= least * total, "nível %d: perigo presente %d%%" % [level, 100 * present / total])
		check(free >= 0.55 * total, "nível %d: trampolim livre %d%%" % [level, 100 * free / total])
		check(no_good == 0, "nível %d: sempre há um alvo livre (%d)" % [level, no_good])
		if level >= 9:
			check(both >= 0.4 * total, "nível %d: dois perigos juntos %d%%" % [level, 100 * both / total])
	for level: int in [5, 9]:
		var careful := 0
		var careless := 0
		for g in 12:
			var seed := 1000 + g * 37 + level
			careful += bot.call("run_match", motor.call("plan", level, seed, {}), "good", g).score
			careless += bot.call("run_match", motor.call("plan", level, seed, {}), "careless", g).score
		check(careless <= careful * 0.85, "nível %d: ignorar os perigos custa caro (%d x %d)" % [level, careless / 12, careful / 12])


## Leitura: nada cobre um trampolim, um só grupo andando e um só perigo parado no meio.
func _reading() -> void:
	for level: int in range(1, 11):
		var worst := 0.0
		var what := ""
		var crowded := 0
		var doubles := 0
		for seed in 4:
			var run: Object = motor.call("new_run", motor.call("plan", level, 500 + seed * 31 + level, {}))
			var covered := {}
			while not run.done:
				run.step()
				if run.entering > 0.0:
					continue
				var mid := {}
				var still := {}
				var near_covered := {}
				for o: Dictionary in run.objects:
					if o.state == "leave" or o.state == "hit":
						continue
					if int(o.lane) == 2 and run.phase == "onda" and o.kind in ["ducks", "train", "bear"]:
						mid[o.kind] = true
					if o.kind in ["cloth", "wind"]:
						still[o.kind] = true
				crowded += 1 if mid.size() > 1 or still.size() > 1 else 0
				for tramp: Dictionary in run.trampolines():
					doubles += 1 if int(tramp.lane) == 2 else 0
					var base := _screen_box(tramp)
					for o: Dictionary in run.objects:
						# A galinha sobe de propósito e os bichos só passam correndo.
						if o.kind in ["trampoline", "hen", "cat"] or o.state in ["leave", "hit", "enter"] or int(o.lane) > int(tramp.lane):
							continue
						var cut_box := base.intersection(_screen_box(o))
						if cut_box.size.x > 8.0 and cut_box.size.y > 6.0:
							near_covered["%d:%s" % [int(tramp.lane), o.kind]] = true
				for key: String in near_covered:
					covered[key] = float(covered.get(key, 0.0)) + 1.0 / 60.0
					if float(covered[key]) > worst:
						worst = covered[key]
						what = key
				for key: String in covered.keys():
					if not near_covered.has(key):
						covered.erase(key)
		check(worst <= 0.3, "nível %d: trampolim coberto %.2f s (%s)" % [level, worst, what])
		check(crowded == 0, "nível %d: meio embolado (%d passos)" % [level, crowded])
		check(level < 6 or doubles > 0, "nível %d: o 2º trampolim aparece" % level)


func _screen_box(o: Dictionary) -> Rect2:
	var at: Vector2 = motor.call("project", float(o.x), float(o.lane), float(o.h))
	var s: float = motor.call("scale_at", float(o.lane))
	var size := Vector2(float(o.width), float(o.height)) * s
	return Rect2(at.x - size.x * 0.5, at.y - size.y, size.x, size.y)


## Atirar sem olhar não compensa: no máximo 60% da mediana de quem mira, e quase nunca 2 patinhas.
func _spam() -> void:
	for level: int in [1, 5, 10]:
		var medians := {}
		var two := 0
		for skill: String in ["spam", "medium"]:
			var scores: Array = []
			for g in 15:
				var run: Object = bot.call("run_match", motor.call("plan", level, 1000 + g * 37 + level, {}), skill, g)
				scores.append(run.score)
				if skill == "spam" and int(motor.call("paws_for", level, run.score)) >= 2:
					two += 1
			scores.sort()
			medians[skill] = int(scores[7])
		check(medians.spam * 100 <= medians.medium * 60, "nível %d: metralhadora %d x médio %d" % [level, medians.spam, medians.medium])
		check(two <= 2, "nível %d: metralhadora quase nunca tem 2 patinhas (%d de 15)" % [level, two])


## Partidas inteiras: sempre há o que acertar, o trampolim está sempre à mão e a espera respeita o limite.
func _invariants() -> void:
	for level: int in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]:
		var run: Object = bot.call("run_match", motor.call("plan", level, 70 + level, {}), "good", level)
		check(run.done and run.time >= run.duration() and run.time <= run.duration() + 2.6, "nível %d: partida de ~42 s (%.1f)" % [level, run.time])
		check(run.max_empty <= 3.85 and run.max_trip <= 3.85, "nível %d: espera sem bolinha %.2f s" % [level, run.max_empty])
		check(run.throws >= 18 and run.throws <= 28 and run.hits * 2 >= run.throws, "nível %d: %d arremessos, %d acertos" % [level, run.throws, run.hits])
		var walk: Object = motor.call("new_run", motor.call("plan", level, 900 + level, {}))
		var poor := 0
		var no_tramp := 0
		var scenes := {}
		while not walk.done:
			if walk.steps % 90 == 0 and walk.can_throw():
				walk.throw(_drag(float((walk.steps / 90) % 5 - 2) * 55.0, [1.0, 2.0][(walk.steps / 90) % 2]))
			walk.step()
			# Com o 2º trampolim o meio é dele: sobra o grupo de perto.
			if walk._alive(true) < (1 if bool(walk.plan.waves[walk.wave].get("tramp2_on", false)) else 2) or walk._alive(false) < 1:
				poor += 1
			if walk.trampolines().is_empty():
				no_tramp += 1
		for wave: Dictionary in walk.plan.waves:
			scenes[wave.scene] = true
		check(poor == 0 and no_tramp == 0, "nível %d: campo nunca vazio (%d/%d)" % [level, poor, no_tramp])
		check(scenes.size() == 3, "nível %d: cenas sem repetir" % level)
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
			var want_bounce: bool = run.tutorial_step >= 2
			for o: Dictionary in run.objects:
				if not run.hittable(o) or (int(o.lane) == 3) != want_bounce:
					continue
				var picked: Dictionary = bot.call("choose", run, bot.PROFILES.perfect, RandomNumberGenerator.new())
				for drag: Vector2 in bot.call("_candidates"):
					var path: Dictionary = run.aim(drag)
					if path.ok and path.target >= 0 and (path.bounces > 0) == want_bounce:
						run.throw(drag)
						break
				break
		run.step()
	check(run.done and run.tutorial_step == 3 and steps_seen.size() >= 3, "tutorial: puxar, buscar, quicar (passo %d)" % run.tutorial_step)
	# Quem só erra não fica preso: três arremessos por passo e a aula termina.
	var lost: Object = motor.call("new_run", motor.call("tutorial_plan"))
	for i in 60 * 60:
		lost.call("step")
		if lost.done:
			break
		if lost.call("can_throw") and int(lost.call("balls_in_hand")) > 0:
			for drag: Vector2 in bot.call("_candidates"):
				var way: Dictionary = lost.call("aim", drag)
				if way.ok and int(way.target) < 0 and int(way.bounces) == 0:
					lost.call("throw", drag)
					break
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
	check(result.score == 0 and result.paws == 1 and not result.level_up and state.call("yard_ball_level") == 2, "sem jogar: 0 ponto, nível fica")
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
	check(replayed.call("tally") == tally and tally.bounce + tally.balloon + tally.duck > 0, "tally igual no replay " + str(tally))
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
			var expected := 60 if result.paws == 3 else (50 if result.paws == 2 else (15 if run.hits >= 5 else 0))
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
