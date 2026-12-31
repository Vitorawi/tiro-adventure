extends SceneTree
## Motor da Chuva de petiscos "A torre do Tiro" (`YardRain`): controle, quedas alcançáveis, torre e pote, perigos e
## ajudas, pedido, festa, determinismo, aula e a ligação com o `GameState` (rodada, prêmios, nível, cestinhos).

var failures := 0
var checks := 0
var motor: GDScript
var bot: GDScript


func _initialize() -> void:
	_run.call_deferred()
	create_timer(240.0).timeout.connect(func() -> void:
		print("YARD RAIN: TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHOU: ", what)


func _run() -> void:
	motor = load("res://scripts/state/yard_rain.gd")
	bot = load("res://tests/helpers/yard_rain_bot.gd")
	_data()
	_control()
	_tower_and_pot()
	_hazards()
	_tall()
	_escape()
	_powers()
	_wish_and_party()
	_reach()
	_determinism()
	_lesson()
	_game_state()
	_progression()
	print("YARD RAIN: %d verificações, %s" % [checks, "PASS" if failures == 0 else "FAIL (%d)" % failures])
	quit(0 if failures == 0 else 1)


func _data() -> void:
	var d: Dictionary = motor.call("data")
	check((d.levels as Array).size() == 10 and (d.patterns as Array).size() >= 14, "10 níveis e 14 padrões ou mais")
	for row: Dictionary in d.levels:
		var text := str(row.text)
		check(text != "" and text.length() <= 28 and float(row.paws[0]) < float(row.paws[1]), "nível %d: texto e patinhas" % int(row.level))
	var ids: Array = (motor.call("skins") as Array).map(func(s: Dictionary) -> String: return str(s.id))
	check(ids == ["wicker", "straw", "pan", "bucket", "flower", "drum", "crown", "galaxy"], "8 cestinhos na ordem " + str(ids))


## Partida sem esquilos, ajudas, gralha nem vento, para testar uma regra de cada vez.
func _empty(level: int = 1) -> Object:
	var run: Object = motor.call("new_run", motor.call("plan", level, 5, {}))
	for thrower: Dictionary in run.throwers:
		thrower.at = -1.0
		thrower.held = ""
	run._powers.clear()
	run._sky.clear()
	run._thief_at = 1.0e9
	run._wind_at = 1.0e9
	run.wish = {}
	return run


func _steps(run: Object, seconds: float, goal: float = INF) -> void:
	for i in roundi(seconds * 60.0):
		run.step(run.target if goal == INF else goal)


func _types(run: Object) -> Array:
	return run.take_events().map(func(e: Dictionary) -> String: return str(e.type))


## Joga `kind` em cima do Tiro e anda até chegar na boca.
func _drop(run: Object, kind: String, dx: float = 0.0) -> Array:
	var item: Dictionary = run._throw(kind, run.x + dx, -1, false)
	var events: Array = []
	for i in 200:
		run.step(run.target)
		events.append_array(run.take_events())
		if not run.falls.any(func(f: Dictionary) -> bool: return f.id == item.id and f.state == "fall"):
			break
	return events


func _fill(run: Object, count: int, kind: String = "bone") -> void:
	for i in count:
		_drop(run, kind)


func _kinds(events: Array) -> Array:
	return events.map(func(e: Dictionary) -> String: return str(e.type))


func _control() -> void:
	var run := _empty()
	var last := 0.0
	var after_three := 0.0
	var clean := true
	for i in 30:
		run.step(60.0)
		clean = clean and run.x >= last and run.x <= 60.001
		last = run.x
		if i == 5:
			after_three = run.x
	check(clean and after_three > 57.0 and run.x == 60.0, "chega rápido e sem passar (%.1f em 6 passos)" % after_three)
	_steps(run, 0.5, 500.0)
	check(run.target == 195.0 and run.x == 195.0, "limite de 195")
	run.step(185.0)
	check(run.x < 193.0, "voltar da beirada responde no mesmo passo")
	_steps(run, 0.3, 185.0)
	run.step(185.25)
	check(run.x > 185.0, "sem trecho morto (0,25 u)")
	_steps(run, 0.5, -195.0)
	var cross := 0
	while run.x < 194.0 and cross < 120:
		run.step(195.0)
		cross += 1
	check(cross <= 33, "de um lado ao outro em até 0,55 s (%d passos)" % cross)
	run = _empty()
	_steps(run, 0.2, 0.1)
	check(run.inputs.is_empty() and run.target == 0.0, "alvo quantizado em 0,25")
	run.step(-195.0)
	check(absf(run.x + 15.0) < 0.01, "velocidade máxima 900 u/s (%.2f)" % run.x)
	var moved := 0.0
	for i in 20:
		run.step(195.0 if i < 10 else -195.0)
		moved = maxf(moved, absf(run.sway))
	check(moved > 4.0 and moved <= 14.0, "o alto balança até 14 u (%.1f)" % moved)


func _tower_and_pot() -> void:
	var run := _empty()
	check(run.top_y() == 688.0 and run.pot.side == 1.0, "boca do cesto vazio; pote à direita no nível 1")
	var events := _drop(run, "bone")
	check(run.tower.size() == 1 and run.top_y() == 672.0 and "land_on_tower" in _kinds(events), "empilha 16 u")
	_drop(run, "apple", 50.0)
	check(run.tower.size() == 1, "fora da meia largura não pega")
	_fill(run, 3, "cheese")
	check(run.tower_value().mult == 1.5 and run.tower_value().points == roundi(55 * 1.5), "4 coisas: x1,5 " + str(run.tower_value()))
	_fill(run, 3)
	check(run.tower_value().mult == 2.0, "7: x2")
	_fill(run, 2)
	events = _drop(run, "bone")
	check(run.tower.size() == 10 and run.tower_value().mult == 2.5 and "full" in _kinds(events) and run.fulls == 1, "torre cheia: x2,5")
	events = _drop(run, "gold")
	check(run.tower.size() == 10 and run.catches == 10 and "land_on_tower" not in _kinds(events), "cheia não entra mais nada")
	var expected: int = run.tower_value().points
	_steps(run, 1.2, 170.0)
	events = run.take_events()
	var kinds := _kinds(events)
	check(kinds.count("deliver_item") == 10 and "deliver_end" in kinds and run.score == expected and run.pot_count == 10, "entrega uma a uma e soma no fim (%d)" % run.score)
	check(run.towers7 == 1 and run.pot_items == 10 and "pot_leave" not in kinds, "nível 1: o pote fica")
	run = _empty(3)
	run.pot.side = 1.0
	run.pot.x = 205.0
	_fill(run, 4)
	_steps(run, 0.6, 170.0)
	check("pot_leave" in _types(run), "nível 3: entrega de 4 leva o pote embora")
	_steps(run, 1.5)
	check(run.pot.side == -1.0 and run.pot.state == "in" and run.pot.x == -205.0, "volta pela outra beirada " + str(run.pot))
	run = _empty(3)
	run.pot.side = 1.0
	run.pot.x = 205.0
	_fill(run, 3)
	_steps(run, 1.0, 160.0)
	check(run.pot_items == 0, "a 160 ainda não entrega")
	_steps(run, 1.0, 166.0)
	check(run.pot.state == "in" and run.pot_items == 3, "entrega de 3 não move o pote")


func _hazards() -> void:
	var run := _empty(2)
	var events := _drop(run, "pinecone")
	check("stun" in _kinds(events) and run.stun > 0.0 and run.score == 0, "vazio: tonto")
	var from: float = run.x
	run.step(195.0)
	check(run.x - from <= 7.51, "tonto anda na metade")
	for kind: String in ["pinecone", "boot", "bee"]:
		run = _empty(6)
		_fill(run, 5)
		run.take_events()
		# A abelha é jogada de modo a chegar na boca em cima da torre.
		var seen: Array = []
		var speed: float = motor.call("capped_speed", float(run.cfg.speed) * float(run.d.fall.get(kind + "_factor", 1.0)))
		var age: float = motor.call("fall_time", run.top_y() - float(run.d.lines.release), speed)
		var offset := float(run.d.hazard.bee_amp) * sin(TAU * age / float(run.d.hazard.bee_period)) if kind == "bee" else 0.0
		run._throw(kind, run.top_x() - offset, -1, false)
		for i in 150:
			run.step(run.target)
			seen.append_array(run.take_events())
			if run.topples > 0:
				break
		check("topple" in _kinds(seen) and run.tower.is_empty() and run.falls.size() >= 5, kind + " derruba a torre")
		check(run.falls.all(func(f: Dictionary) -> bool: return f.state != "scatter" or float(f.x) * float(run.pot.side) <= 146.0), "leque longe do pote")
		# Segue a coisa mais baixa que está caindo: dá para salvar.
		for i in 200:
			var best := {}
			for f: Dictionary in run.falls:
				if f.state == "scatter" and float(f.vy) > 0.0 and float(f.y) < run.top_y() and (best.is_empty() or float(f.y) > float(best.y)):
					best = f
			run.step(run.target if best.is_empty() else float(best.x))
		check(run.saves >= 2, "%s: salvou %d" % [kind, run.saves])
	# Gralha ladra: rouba 2 de torre com 4 ou mais; fugindo, escapa.
	run = _empty(7)
	_fill(run, 5)
	run._thief_at = run.time
	_steps(run, 3.0)
	check(run.magpie.is_empty(), "torre de 5: a gralha ainda espera")
	run._thief_at = run.time - float(run.d.thief.patience)
	run.step(0.0)
	check(run.magpie.get("kind", "") == "thief" and "warn" in _types(run), "aviso da gralha")
	_steps(run, 2.0)
	check(run.tower.size() == 3 and run.steals == 1, "rouba 2 (%d)" % run.tower.size())
	run = _empty(7)
	_fill(run, 3)
	run._thief_at = 0.0
	_steps(run, 2.0)
	check(run.magpie.is_empty() and run.tower.size() == 3, "torre de 3 não chama a gralha")
	run = _empty(7)
	run.pot.side = 1.0
	run.pot.x = 205.0
	_steps(run, 0.3, 30.0)
	_fill(run, 5)
	run._thief_at = run.time - float(run.d.thief.patience)
	run.step(30.0)
	_steps(run, 2.0, -150.0)
	check(run.tower.size() == 5 and run.steals == 0, "fugir para o outro lado escapa")
	# Ventania empurra tudo que cai.
	run = _empty(8)
	run.wind = {"state": "blow", "dir": 1.0, "t": 0.0}
	var item: Dictionary = run._throw("bone", -60.0, -1, false)
	_steps(run, 1.0)
	check(float(item.x) > -20.0, "o vento leva a coisa (%.1f)" % float(item.x))


## A torre alta: alvo comprido, boca menor, mais balanço e mais perigo.
func _tall() -> void:
	var run := _empty(6)
	check(run.half() == float(run.cfg.half) and run.danger() == float(run.cfg.danger), "torre baixa: boca e perigo do nível")
	_fill(run, 5)
	check(run.half() == float(run.cfg.half), "5 coisas: ainda a boca inteira")
	_fill(run, 1)
	check(is_equal_approx(run.half(), float(run.cfg.half) - 0.8) and is_equal_approx(run.danger(), float(run.cfg.danger) * 1.5), "6: aperta e o perigo sobe")
	_fill(run, 4)
	check(is_equal_approx(run.half(), float(run.cfg.half) - 4.0) and is_equal_approx(run.danger(), float(run.cfg.danger) * 1.8), "cheia: perigo 1,8x")
	var reach := 0.0
	for i in 40:
		run.step(195.0 if (i / 10) % 2 == 0 else -195.0)
		reach = maxf(reach, absf(run.sway))
	check(reach > 14.0 and reach <= 18.0, "cheia balança mais (%.1f)" % reach)
	var low := _empty(1)
	_fill(low, 8)
	check(low.danger() == 0.0, "nível 1 sem perigo mesmo com torre alta")
	# A pinha que passa do alto entra pelo lado mais embaixo: cai dali para cima.
	run = _empty(6)
	_fill(run, 8)
	run.take_events()
	var item: Dictionary = run._throw("pinecone", 150.0, -1, false)
	var at_y := 688.0 - 5.0 * 16.0
	var events: Array = []
	var moved := false
	for i in 200:
		if not moved and float(item.y) >= at_y - 2.0:
			item.base = run.x
			item.x = run.x
			moved = true
		run.step(0.0)
		events.append_array(run.take_events())
		if run.topples > 0:
			break
	var topple: Array = events.filter(func(e: Dictionary) -> bool: return e.type == "topple")
	check(topple.size() == 1 and int(topple[0].from) == run.tower.size() and run.tower.size() > 0 and run.tower.size() < 8
			and int(topple[0].count) == 8 - run.tower.size(), "bateu no meio: ficam %d" % run.tower.size())


## Com a torre cheia (o maior alvo), os perigos de cada partida sempre deixam um caminho sem batida:
## grava por onde cada um passa pela altura da torre e procura o caminho andando no máximo a 900 u/s.
func _escape() -> void:
	var trapped: Array[String] = []
	var hazards := 0
	for level in range(2, 11):
		for seed in 3:
			var run: Object = motor.call("new_run", motor.call("plan", level, 700 + seed * 13, {}))
			run._thief_at = 1.0e9
			var mouth := float(run.d.lines.mouth)
			var top := mouth - 10.0 * float(run.d.lines.item_h)
			var margin: float = run.hazard_half() + float(run.d.sway.max) + 4.0
			var free := PackedByteArray()
			free.resize(79)
			free.fill(1)
			while not run.done:
				while run.tower.size() < 10 and str(run.phase) == "wave":
					run.tower.append({"id": -1, "kind": "bone"})
				run.step(160.0 * sin(run.time * 1.3))
				for event: Dictionary in run.take_events():
					if event.type == "throw" and event.kind in ["pinecone", "boot", "bee"]:
						hazards += 1
				var next := PackedByteArray()
				next.resize(79)
				for i in 79:
					if free[i] == 1:
						for j in range(maxi(0, i - 3), mini(79, i + 4)):
							next[j] = 1
				for item: Dictionary in run.falls:
					if item.kind in ["pinecone", "boot", "bee"] and str(item.state) == "fall" and float(item.y) >= top - 8.0 and float(item.y) <= mouth + 8.0:
						var low := ceili((float(item.x) - margin + 195.0) / 5.0)
						var high := floori((float(item.x) + margin + 195.0) / 5.0)
						for j in range(maxi(0, low), mini(78, high) + 1):
							next[j] = 0
				free = next
				if not free.has(1):
					trapped.append("nível %d semente %d aos %.1f s" % [level, seed, run.time])
					break
	check(trapped.is_empty() and hazards > 300, "sempre dá para escapar (%d perigos): %s" % [hazards, str(trapped)])


func _powers() -> void:
	var run := _empty(5)
	_fill(run, 3)
	var events := _drop(run, "umbrella")
	check(run.umbrella and "power" in _kinds(events) and run.tower.size() == 3, "guarda-chuva não empilha")
	events = _drop(run, "pinecone")
	check("block" in _kinds(events) and not run.umbrella and run.tower.size() == 3, "protege de uma batida")
	run = _empty(3)
	_drop(run, "magnet")
	check(run.magnet > 4.0, "ímã de 5 s")
	_drop(run, "bone", 75.0)
	check(run.tower.size() == 1, "o ímã puxa o que passa a 75 u")
	_drop(run, "bone", 120.0)
	check(run.tower.size() == 1, "mas não de longe")


func _wish_and_party() -> void:
	var run: Object = motor.call("new_run", motor.call("plan", 6, 8, {}))
	for thrower: Dictionary in run.throwers:
		thrower.at = -1.0
		thrower.held = ""
	run._powers.clear()
	var kind := str(run.wish.kind)
	_steps(run, 12.0)
	check(str(run.wish.kind) == kind and int(run.wish.have) == 0, "o pedido não troca com o tempo")
	var got: Array = []
	for n in 3:
		kind = str(run.wish.kind)
		run.pot.state = "in"
		run.pot.side = 1.0
		run.pot.x = 205.0
		_steps(run, 0.4, 0.0)
		_fill(run, 3, kind)
		for thrower: Dictionary in run.throwers:
			thrower.at = -1.0
			thrower.held = ""
		run.take_events()
		_steps(run, 0.6, 170.0)
		for event: Dictionary in run.take_events():
			if event.type == "wish_done":
				got.append(int(event.points))
		for thrower: Dictionary in run.throwers:
			thrower.at = -1.0
			thrower.held = ""
		run.falls.clear()
		if n == 0:
			check(run.gold_rain > 0.0 and bool(run.wish.done), "pedido cumprido: chuva dourada")
			_steps(run, 4.2, 0.0)
			check(not bool(run.wish.done) and str(run.wish.kind) != kind and int(run.wish.points) == 90, "outro pedido depois da pausa")
		elif n == 1:
			_steps(run, 4.2, 0.0)
	_steps(run, 7.0, 0.0)
	check(got == [60, 90, 120] and run.wishes_done == 3 and bool(run.wish.done), "três pedidos por partida " + str(got))
	# Festa: dois esquilos, só coisa boa; no fim a torre vai sozinha.
	run = motor.call("new_run", motor.call("plan", 10, 3, {}))
	var bad := 0
	var hands := {}
	var party_at := 0.0
	var on_head := 0
	while not run.done:
		run.step(run.target)
		for event: Dictionary in run.take_events():
			if event.type == "party":
				party_at = event.t
			elif event.type == "throw" and run.phase == "party":
				hands[event.thrower] = true
				if event.kind in ["pinecone", "boot", "bee"]:
					bad += 1
		if run.phase == "party":
			on_head = maxi(on_head, run.tower.size())
	check(absf(party_at - 28.0) < 0.05 and bad == 0 and hands.size() >= 2, "festa aos 28 s sem perigo, dois esquilos")
	check(run.tower.is_empty() and run.time >= 35.0 and run.time < 36.5 and (on_head == 0 or run.pot_items > 0), "fim: entrega sozinha (%.2f)" % run.time)


## Todas as quedas de várias partidas: alcançáveis, fora do pote, um perigo por vez, pedido presente.
func _reach() -> void:
	var worst := 0.0
	var tight := 9.0
	var near_pot := 0
	var rushed := 0
	var narrow: Array[String] = []
	var worst_third := 1.0
	var crowded := 0
	var wanted := 0
	var goods := 0
	var asked := 0
	var thrown := 0
	var hazards := 0
	var by_level := {}
	for level in range(1, 11):
		var share := [0, 0, 0]
		for seed in 14:
			var mine := [0, 0, 0]
			var run: Object = motor.call("new_run", motor.call("plan", level, 400 + seed * 11, {}))
			var mind: Object = bot.call("brain", "good", seed, level) if seed < 1 else null
			var caught: Array = []
			var bad_at: Array[float] = []
			while not run.done:
				run.step(mind.think(run) if mind != null else 0.0)
				for event: Dictionary in run.take_events():
					if event.type == "pot_enter":
						near_pot += run.falls.filter(func(f: Dictionary) -> bool: return bool(f.good) and str(f.state) == "fall" and float(f.x) * float(run.pot.side) > 145.5).size()
					if event.type != "throw":
						continue
					thrown += 1
					var full: float = float(run.d.lines.mouth) - float(run.d.lines.release) - 160.0
					# A bota cai de mais baixo; o aviso dela é mais longo.
					rushed += 1 if event.kind != "boot" and float(motor.call("fall_time", full, float(event.speed))) < 0.799 else 0
					if int(event.thrower) >= 0 and not (event.kind in ["pinecone", "boot", "bee"]):
						var third := 0 if float(event.x) < -63.4 else (2 if float(event.x) > 63.4 else 1)
						mine[third] += 1
						share[third] += 1
					if event.kind in ["pinecone", "boot", "bee"]:
						hazards += 1
						by_level[level] = int(by_level.get(level, 0)) + 1
						bad_at.append(float(event.arrive))
						continue
					if not (event.kind in ["magnet", "umbrella"]):
						goods += 1
						if not run.wish.is_empty() and not bool(run.wish.done):
							asked += 1
							wanted += 1 if event.kind == str(run.wish.kind) else 0
					# Saindo, o pote espera fora da tela enquanto houver coisa boa na faixa onde vai parar.
					if str(run.pot.state) != "out" and float(event.x) * float(run.pot.side) > 145.5:
						near_pot += 1
					if int(event.thrower) < 0 or bool(event.pair) or event.kind in ["magnet", "umbrella"]:
						continue
					caught.append(event)
			# Na ordem de chegada (o dourado cai mais depressa que os outros).
			caught.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.arrive) < float(b.arrive))
			for i in range(1, caught.size()):
				var seconds := float(caught[i].arrive) - float(caught[i - 1].arrive)
				tight = minf(tight, seconds)
				worst = maxf(worst, absf(float(caught[i].x) - float(caught[i - 1].x)) / maxf(0.001, seconds))
			var all: float = maxf(1.0, mine[0] + mine[1] + mine[2])
			worst_third = minf(worst_third, mine.min() / all)
			# A ordem de soltar não é a de chegar (bota e abelha caem em velocidades diferentes).
			bad_at.sort()
			for i in range(1, bad_at.size()):
				crowded += 1 if bad_at[i] - bad_at[i - 1] < 0.45 else 0
		var total: float = maxf(1.0, share[0] + share[1] + share[2])
		if share.min() / total < 0.25:
			narrow.append("nível %d: %s" % [level, str(share)])
	check(narrow.is_empty(), "cada terço do campo recebe 25%% em média: %s" % str(narrow))
	check(worst_third >= 0.18, "e nenhuma partida deixa um terço abaixo de 18%% (%.0f%%)" % (100.0 * worst_third))
	check(rushed == 0, "torre cheia: nunca menos de 0,8 s de queda (%d)" % rushed)
	print("terço mais vazio: %.0f%%" % (100.0 * worst_third))
	check(worst <= 560.0 and tight >= 0.17, "boas seguidas alcançáveis (pior %.0f u/s, menor intervalo %.2f s)" % [worst, tight])
	check(near_pot == 0, "nada bom nasce em cima do pote (%d)" % near_pot)
	check(crowded == 0 and hazards > 500, "um perigo por vez (%d de %d)" % [crowded, hazards])
	check(float(wanted) / asked >= 0.35, "o pedido é %.0f%% do que cai" % (100.0 * wanted / asked))
	check(not by_level.has(1) and int(by_level.get(10, 0)) > int(by_level.get(2, 0)) * 2, "perigos crescem com o nível " + str(by_level))
	print("quedas: %d, pior %.0f u/s, intervalo %.2f s, pedido %.0f%%, perigos %s" % [thrown, worst, tight, 100.0 * wanted / asked, str(by_level)])


func _determinism() -> void:
	for level: int in [1, 3, 5, 7, 8, 10]:
		var plan: Dictionary = motor.call("plan", level, 900 + level, {})
		var live: Object = bot.call("run_match", plan, "good", level)
		var report: Dictionary = JSON.parse_string(JSON.stringify(live.call("report")))
		var again: Object = motor.call("replay", plan, report)
		check(again.score == live.score and again.steps == live.steps and again.call("tally") == live.call("tally") and again.x == live.x,
				"nível %d: refeita = jogada (%d / %d)" % [level, again.score, live.score])
		var twin: Object = bot.call("run_match", plan, "good", level)
		check(twin.score == live.score and twin.steps == live.steps, "mesma semente, mesma partida")
	var nobody: Object = motor.call("replay", motor.call("plan", 1, 4, {}), {})
	check(nobody.done and nobody.score == 0 and nobody.pot_items == 0, "relatório vazio: ninguém jogou")


func _lesson() -> void:
	var run: Object = motor.call("new_run", motor.call("tutorial_plan"))
	var seen: Array = []
	var swing := 0
	while not run.done and run.steps < 3600:
		var goal: float = run.target
		match str(run.lesson.step):
			"walk":
				swing += 1
				goal = 70.0 if swing % 90 < 45 else -70.0
			"catch":
				for f: Dictionary in run.falls:
					if f.state == "fall":
						goal = float(f.x)
			"deliver":
				goal = 195.0
		run.step(goal)
		for event: Dictionary in run.take_events():
			if event.type == "lesson":
				seen.append(event.step)
	check(run.done and seen == ["catch", "deliver", "go"] and run.pot_items == 3 and run.time < 25.0, "aula: anda, pega 3, entrega (%.1f s, %s)" % [run.time, str(seen)])
	run = motor.call("new_run", motor.call("tutorial_plan"))
	_steps(run, 60.0, 0.0)
	check(run.done and run.time < 40.0, "parado, a aula passa sozinha (%.1f s)" % run.time)


func _game_state() -> void:
	var state := root.get_node("GameState")
	state.call("reset")
	state.call("dev_week_goto", 7)
	state.call("dev_content_day", 12)
	state.get("week").play = {"best_catch": 30, "daily_catch": {"day": 999, "score": 30, "paid": true}}
	check(state.call("yard_record", "catch") == 0 and state.call("yard_rain_level") == 1, "recorde antigo não vale; começa no nível 1")
	var round_data: Dictionary = state.call("start_yard_round", "catch")
	check(round_data.has("plan") and round_data.tutorial and int(round_data.level) == 1 and not (state.call("yard_rain_plan", int(round_data.id)) as Dictionary).is_empty(), "rodada com nível, semente e plano")
	var id := int(round_data.id)
	check(state.call("yard_arcade_finish", id, 20).is_empty(), "o fim antigo não vale para a Chuva")
	check(state.call("yard_rain_finish", 999, {}).is_empty(), "id errado é recusado")
	check(state.call("yard_rain_finish", id, {"seed": -5, "level": 1}).is_empty(), "relatório de outra partida é recusado")
	var coins: int = state.get("coins")
	var plays: int = state.get("progress").stat("play_catch")
	var result: Dictionary = bot.call("play", state, id, "good")
	check(result.done and result.score > 0 and result.paws == 3 and result.level_up and result.level == 2, "3 patinhas sobem (%s)" % str(result))
	check(result.level_coins == 6 and state.get("coins") == coins + int(result.coins) and result.coins == 6 + 5 + int(result.challenge_coins), "moedas do nível e do recorde")
	check(state.call("yard_record", "catch") == result.score and result.new_record and state.get("week").play.rain_v == 1, "recorde salvo")
	check(state.get("progress").stat("play_catch") == plays + 1 and state.get("progress").stat("yard:catch") >= 1, "conta a brincadeira")
	check(state.call("yard_rain_finish", id, {}).is_empty(), "rodada encerrada não aceita de novo")
	var rewarded: Array = []
	for n in 3:
		round_data = state.call("start_yard_round", "catch")
		result = state.call("yard_rain_finish", int(round_data.id), {})
		rewarded.append(result.rewarded)
		check(result.score == 0 and result.paws == 0 and not result.level_up and result.xp_gain == 0 and result.coins == 0, "sem jogar: 0 ponto " + str(result))
	check(rewarded == [true, true, false] and state.call("yard_rewards_left", "catch") == 0, "três prêmios por período " + str(rewarded))
	state.call("see_yard_rain_tutorial")
	round_data = state.call("start_yard_round", "catch")
	check(not round_data.tutorial, "tutorial visto")
	state.call("cancel_yard_round", int(round_data.id))
	check((state.call("yard_rain_plan", int(round_data.id)) as Dictionary).is_empty(), "cancelar não conta")
	state.call("from_dict", JSON.parse_string(JSON.stringify(state.call("to_dict"))))
	check(state.call("yard_rain_level") == 2 and state.call("yard_rain_tutorial_seen"), "nível e tutorial no save")
	state.call("dev_rain_ready", 9)
	check(state.call("yard_rain_level") == 9 and state.call("yard_open", "catch"), "DEV: pronta no nível pedido")


func _progression() -> void:
	var state := root.get_node("GameState")
	state.call("reset")
	state.call("dev_week_goto", 7)
	state.call("dev_content_day", 12)
	var play: Dictionary = state.get("week").play
	var list: Array = state.call("rain_skins")
	check(list.size() == 8 and list[0].owned and not list[0].new and not list[1].owned and state.call("rain_skin") == "wicker", "começa só com o cestinho")
	check(state.call("use_rain_skin", "straw") != "" and state.call("use_rain_skin", "xyz") != "", "não usa o que não tem")
	var progress: Dictionary = state.call("rain_progress")
	check(progress.level == 1 and progress.xp == 0 and not progress.max and progress.next_text != "", "barra no começo " + str(progress))
	var challenge: Dictionary = state.call("rain_challenge")
	check(challenge.need > 0 and challenge.have == 0 and challenge.kind != "save", "desafio do nível 1: " + str(challenge))
	var day := int(play.rain_challenge.day)
	play.rain_challenge.day = day + 3
	play.rain_challenge.have = 1
	check(state.call("rain_challenge").have == 1, "relógio atrasado não reabre")
	play.rain_challenge.day = day - 1
	check(state.call("rain_challenge").have == 0 and int(play.rain_challenge.day) == day, "dia novo sorteia outro")
	play.rain_challenge = {"day": day, "kind": "pot", "have": 29, "done": false}
	var coins: int = state.get("coins")
	state.set("_dev_rain_open", true)   # joga no nível escrito à mão, sem montar o caminho
	var round_data: Dictionary = state.call("start_yard_round", "catch")
	var result: Dictionary = bot.call("play", state, int(round_data.id), "good", 3)
	for key: String in ["xp_before", "xp_after", "xp_gain", "missing", "challenge", "new_skins", "master_now", "record", "new_record", "played_level", "happiness", "smart", "rewarded"]:
		check(result.has(key), "campo " + key)
	check(result.xp_before == 0 and result.xp_gain == 100 and result.xp_after == 0 and result.missing == 0, "3 patinhas: barra cheia " + str(result))
	check(result.challenge.before == 29 and result.challenge.done_now and result.challenge_coins == 10 and state.get("coins") == coins + int(result.coins), "desafio do dia")
	check(int(state.call("rain_challenge").seals) == 1, "selo")
	for skill: String in ["medium", "careful"]:
		for n in 3:
			play.rain_level = 10 if n == 2 else 5
			play.rain_xp = 40
			round_data = state.call("start_yard_round", "catch")
			var run: Object = bot.call("run_match", round_data.plan, skill, 11 + n)
			result = state.call("yard_rain_finish", int(round_data.id), run.call("report"))
			var expected := 0
			if n < 2:
				expected = 60 if result.paws == 3 else (100 if result.paws == 2 or run.pot_items >= 8 else 0)   # uma estrela já enche a barra
			check(result.xp_gain == expected and result.level_up == (n < 2 and 40 + expected >= 100), "barra %s patinhas %d: %d" % [skill, result.paws, result.xp_gain])
			check(result.missing == 0 if result.paws == 3 else result.missing > 0, "pontos que faltaram")
	play.rain_level = 7
	play.rain_seals = 3
	var owned: Array = (state.call("rain_skins") as Array).filter(func(x: Dictionary) -> bool: return x.owned).map(func(x: Dictionary) -> String: return x.id)
	check(owned == ["wicker", "straw", "pan", "bucket", "flower"], "posse derivada " + str(owned))
	check((state.call("rain_skins") as Array)[1].new and state.call("use_rain_skin", "flower") == "" and state.call("rain_skin") == "flower", "usar")
	state.call("see_rain_skins")
	check((state.call("rain_skins") as Array).all(func(x: Dictionary) -> bool: return not x.new), "vistos")
	play.rain_skin = "galaxy"
	check(state.call("rain_skin") == "wicker", "escolha inválida = cestinho")
	play.rain_level = 10
	# Só para a regra: a marca de mestre baixa em memória (o número de verdade é calibrado na medida).
	var rules: Dictionary = (motor.call("data") as Dictionary).progress
	var real_score: int = rules.master_score
	rules.master_score = 800
	for n in 8:
		round_data = state.call("start_yard_round", "catch")
		bot.call("play", state, int(round_data.id), "good", 40 + n)
		if play.get("rain_master", false):
			break
	progress = state.call("rain_progress")
	check(progress.max and progress.xp == 0 and progress.master and progress.master_score > 0, "mestre " + str(progress))
	rules.master_score = real_score
	check(state.call("use_rain_skin", "galaxy") == "", "Galáxia liberada")
	state.call("from_dict", JSON.parse_string(JSON.stringify(state.call("to_dict"))))
	check(state.call("rain_skin") == "galaxy" and state.call("rain_progress").master, "fica no save")
