extends SceneTree
## Passeio de plataforma, motor: a física (alturas, pulo duplo em 20 momentos, coiote, toque guardado, mão única, queda,
## abelhão, vento, tábua que cai, mola, resgate) e os trechos da praça (1ª metade) sozinhos nos níveis em que aparecem.
## Demais trechos: `course_park_test` (2ª metade), `course_street_test`/`course_street2_test`; janelas: `course_window_*`.
##   godot --headless --path game -s res://tests/course_test.gd

var course: GDScript
var bot: GDScript
var db: Node
var failures := 0
## [nível, fração do passeio (velocidade), janela mínima em s]
const LEVELS := [[1, 0.0, 0.26], [5, 0.5, 0.2], [10, 1.0, 0.16]]


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("COURSE: " + message)


func _route(chunk: Dictionary) -> String:
	return str(chunk.routes[0]) if chunk.has("routes") else "park_loop"


func _plan(id: String, level: int, frac: float, route: String = "park_loop") -> Dictionary:
	var ids := ["aquecimento", id, "respiro"] if id != "aquecimento" else ["aquecimento", "respiro"]
	return course.call("plan_from_ids", route, ids, level, {"frac": frac, "friend": "pipoca"})


## Trechos de um caminho (`part` de `parts`), sem o treino. Praça = os que não são só da rua.
func _chunks(route: String, part: int, parts: int) -> Array:
	var list: Array = db.get("leash_course").chunks.filter(func(c: Dictionary) -> bool:
		return str(c.role) != "tutorial" and _route(c) == route)
	var out: Array = []
	for i in list.size():
		if i % parts == part:
			out.append(list[i])
	return out


## Níveis em que o trecho pode aparecer (dos três medidos).
func _levels_of(chunk: Dictionary, levels: Array) -> Array:
	return levels.filter(func(e: Array) -> bool: return int(e[0]) >= int(chunk.get("from", 1)))


## Primeiro passo (a partir de `run`, com as entradas) em que há tropeço, tchibum ou susto perdido; -1 = passou até `until`.
func _fail_step(run: Object, step: int, inputs: Array, until: int) -> int:
	var at := 0
	while at < inputs.size() and int(inputs[at].s) < step:
		at += 1
	while not run.done and step < until:
		while at < inputs.size() and int(inputs[at].s) <= step:
			bot.call("apply", run, str(inputs[at].a))
			at += 1
		run.step()
		for event: Dictionary in run.out:
			if str(event.kind) in ["hurt", "splash", "scare_miss"]:
				return step
		step += 1
	return -1


## Jogador simples (um pulo de cada vez): a cada tropeço acha a janela de toques que o evita. Devolve {min, ok}.
func _windows(plan: Dictionary, world: Dictionary, need: float) -> Dictionary:
	var inputs: Array = []
	var smallest := 9.0
	for round_index in 16:
		var fail := _fail_step(course.call("new_run", plan, world), 0, inputs, 100000)
		if fail < 0:
			return {"ok": true, "min": smallest}
		var best := {"len": 0, "tau": -1, "variant": "", "jump": true}
		for back: int in [75, 140]:
			var from := maxi(0, fail - back)
			var base: Object = course.call("new_run", plan, world)
			var at := 0
			for step in from:
				while at < inputs.size() and int(inputs[at].s) <= step:
					bot.call("apply", base, str(inputs[at].a))
					at += 1
				base.step()
			for variant: String in ["full", "tap", "double", "late", "duck"]:
				var run_len := 0
				for tau in range(from, fail + 1):
					var extra := _variant(variant, tau)
					var tried := inputs.filter(func(e: Dictionary) -> bool: return int(e.s) < tau or not str(e.a).begins_with("r"))
					tried.append_array(extra)
					tried.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.s) < int(b.s))
					var clone: Object = base.clone()
					var next := _fail_step(clone, from, tried, fail + 90)
					if next < 0 or next > fail + 14:
						run_len += 1
						if run_len > int(best.len):
							best = {"len": run_len, "tau": tau - run_len / 2, "variant": variant, "jump": variant != "duck"}
					else:
						run_len = 0
				if float(best.len) / 60.0 >= need:
					break
			if float(best.len) / 60.0 >= need:
				break
		if int(best.len) == 0:
			return {"ok": false, "min": 0.0, "at": fail}
		if bool(best.jump):
			smallest = minf(smallest, float(best.len) / 60.0)
		var tau := int(best.tau)
		inputs = inputs.filter(func(e: Dictionary) -> bool: return int(e.s) < tau or not str(e.a).begins_with("r"))
		inputs.append_array(_variant(str(best.variant), tau))
		inputs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.s) < int(b.s))
	return {"ok": false, "min": smallest, "at": -2}


func _variant(variant: String, tau: int) -> Array:
	match variant:
		"full":
			return [{"s": tau, "a": "pj"}, {"s": tau + 26, "a": "rj"}]
		"tap":
			return [{"s": tau, "a": "pj"}, {"s": tau + 1, "a": "rj"}]
		"double":
			return [{"s": tau, "a": "pj"}, {"s": tau + 18, "a": "rj"}, {"s": tau + 22, "a": "pj"}, {"s": tau + 40, "a": "rj"}]
		"late":
			return [{"s": tau, "a": "pj"}, {"s": tau + 30, "a": "rj"}, {"s": tau + 34, "a": "pj"}, {"s": tau + 56, "a": "rj"}]
	return [{"s": tau, "a": "pd"}, {"s": tau + 40, "a": "rd"}]


func _setup() -> void:
	db = root.get_node("Database")
	course = load("res://scripts/state/leash_course.gd")
	bot = load("res://tests/helpers/course_bot.gd")


## O robô passa o trecho sozinho sem tropeçar e pega todo osso e toda trilha (feixe curto; se falhar, um mais largo).
func _solve_checks(chunks: Array, levels: Array) -> void:
	for chunk: Dictionary in chunks:
		var id := str(chunk.id)
		for entry: Array in _levels_of(chunk, levels):
			var plan := _plan(id, int(entry[0]), float(entry[1]), _route(chunk))
			var world: Dictionary = course.call("world", plan)
			var r: Object = (bot.call("solve", plan, world, 20) as Dictionary).run
			if r.hurts > 0 or r.splashes > 0 or r.bones != world.bones.size() or r.trails != world.digs.size():
				r = (bot.call("solve", plan, world, 64) as Dictionary).run
			var label := "%s L%d" % [id, entry[0]]
			check(r.hurts == 0 and r.splashes == 0, "%s: robô passa sem tropeçar (%d/%d)" % [label, r.hurts, r.splashes])
			check(r.bones == world.bones.size(), "%s: osso alcançável (%d/%d)" % [label, r.bones, world.bones.size()])
			check(r.trails == world.digs.size(), "%s: trilha alcançável (%d/%d)" % [label, r.trails, world.digs.size()])


## Janela humana de cada pulo obrigatório, por trecho e nível.
func _window_checks(chunks: Array) -> void:
	var lines: PackedStringArray = []
	var worst := {1: 9.0, 5: 9.0, 10: 9.0}
	for chunk: Dictionary in chunks:
		var id := str(chunk.id)
		for entry: Array in _levels_of(chunk, LEVELS):
			var plan := _plan(id, int(entry[0]), float(entry[1]), _route(chunk))
			var window := _windows(plan, course.call("world", plan), float(entry[2]))
			var label := "%s L%d" % [id, entry[0]]
			check(bool(window.ok), "%s: existe um jeito simples de passar (passo %s)" % [label, window.get("at", "")])
			if bool(window.ok):
				check(float(window.min) >= float(entry[2]) - 0.001, "%s: janela de %.2f s (pede %.2f)" % [label, window.min, entry[2]])
				worst[int(entry[0])] = minf(float(worst[int(entry[0])]), float(window.min))
				if float(window.min) < 0.34:
					lines.append("%s %.2f" % [label, window.min])
	print("Janela mínima (s): L1 %.2f, L5 %.2f, L10 %.2f. Apertadas: %s" % [worst[1], worst[5], worst[10], ", ".join(lines)])


func _finish() -> void:
	print("COURSE: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(mini(1, failures))


func _run() -> void:
	_setup()
	check((db.call("leash_course_problems") as Array).is_empty(), "leash_course.json coerente: %s" % [db.call("leash_course_problems")])
	_physics()
	_double_jump()
	_mechanics()
	_solve_checks(_chunks("park_loop", 0, 2), LEVELS)
	_finish()


# --- física ------------------------------------------------------------------------------------------------------------

## Corre `ids` com as entradas e devolve a lista [x relativo ao 2º trecho, y, grounded, estado] por passo e os acontecimentos.
func _trace(ids: Array, inputs: Array, steps: int, route: String = "park_loop") -> Dictionary:
	var plan: Dictionary = course.call("plan_from_ids", route, ids, 1, {"frac": 0.0})
	var world: Dictionary = course.call("world", plan)
	var run: Object = course.call("new_run", plan, world)
	var x0 := float(world.chunks[1].x0)
	var rows: Array = []
	var events: Array = []
	var at := 0
	for step in steps:
		while at < inputs.size() and int(inputs[at].s) <= step:
			bot.call("apply", run, str(inputs[at].a))
			at += 1
		run.step()
		rows.append({"x": run.x - x0, "y": run.y, "g": run.grounded, "state": run.state, "duck": run.ducking, "vy": run.vy, "wind": run.in_wind})
		for event: Dictionary in run.out:
			events.append({"kind": event.kind, "step": step, "x": run.x - x0, "y": run.y})
	return {"rows": rows, "events": events, "world": world, "plan": plan, "run": run}


func _peak(trace: Dictionary) -> float:
	var best := 0.0
	for row: Dictionary in trace.rows:
		best = maxf(best, float(row.y))
	return best


func _kinds(trace: Dictionary) -> Array:
	return trace.events.map(func(e: Dictionary) -> String: return str(e.kind))


func _land_step(trace: Dictionary) -> int:
	for event: Dictionary in trace.events:
		if event.kind == "land":
			return event.step
	return 999


func _physics() -> void:
	var flat := ["aquecimento", "respiro"]
	var tap := _peak(_trace(flat, [{"s": 10, "a": "pj"}, {"s": 10, "a": "rj"}], 70))
	var held := _peak(_trace(flat, [{"s": 10, "a": "pj"}], 70))
	var double := _peak(_trace(flat, [{"s": 10, "a": "pj"}, {"s": 30, "a": "rj"}, {"s": 31, "a": "pj"}], 100))
	check(tap > 40.0 and tap < held - 25.0 and held > 90.0 and double > held + 60.0, "toque < segurado < duplo (%.0f %.0f %.0f)" % [tap, held, double])
	print("alturas: toque %.0f, segurado %.0f, duplo %.0f u" % [tap, held, double])
	# Toques curtos de durações diferentes (até `min_hold`) dão a mesma altura.
	check(absf(_peak(_trace(flat, [{"s": 10, "a": "pj"}, {"s": 13, "a": "rj"}], 70)) - tap) < 0.5, "o toque curto tem altura fixa")
	# Soltar e tocar no mesmo quadro: os dois toques contam (pulo curto e, no passo seguinte, o duplo).
	var both := _trace(flat, [{"s": 10, "a": "pj"}, {"s": 10, "a": "rj"}, {"s": 10, "a": "pj"}], 90)
	check("jump" in _kinds(both) and "double" in _kinds(both), "dois toques entre dois passos não se perdem")
	# Coiote: sai do degrau alto e ainda pula.
	var walk := _trace(["aquecimento", "degrau"], [], 1)
	var world: Dictionary = walk.world
	var edge := 0.0
	for block: Dictionary in world.blocks:
		if float(block.top) > 0.0:
			edge = float(block.x1) + 10.0
	var speed := float(world.chunks[1].speed)
	var edge_step := int(ceil(edge / speed * 60.0))
	var course_step := int(ceil((float(world.chunks[1].x0) + 100.0) / speed * 60.0))
	var climb := [{"s": course_step, "a": "pj"}, {"s": course_step + 30, "a": "rj"}, {"s": edge_step + 3, "a": "pj"}]
	var coyote := _trace(["aquecimento", "degrau"], climb, edge_step + 30)
	var jumped: Array = coyote.events.filter(func(e: Dictionary) -> bool: return e.kind == "jump")
	check(jumped.size() == 2 and float(jumped[-1].y) > 30.0, "coiote: pula logo depois de sair da borda")
	# Toque guardado: apertar pouco antes de pousar vira pulo ao pousar (há chão no pouso).
	var land := _land_step(_trace(flat, [{"s": 10, "a": "pj"}], 90))
	var buffered := _trace(flat, [{"s": 10, "a": "pj"}, {"s": 40, "a": "rj"}, {"s": land - 2, "a": "pj"}], land + 20)
	check(not "double" in _kinds(buffered) and _kinds(buffered).count("jump") == 2, "toque guardado vira pulo ao pousar")
	# Mão única: sobe por baixo do banco e pousa em cima.
	var bench := _trace(["aquecimento", "banco"], [], 1)
	var plank: Dictionary = bench.world.plats[0]
	var press := int((float(plank.x0) + 8.0) / float(bench.world.chunks[1].speed) * 60.0)
	var under := _trace(["aquecimento", "banco"], [{"s": press - 14, "a": "pj"}], press + 60)
	check(under.rows.any(func(r: Dictionary) -> bool: return bool(r.g) and absf(float(r.y) - float(plank.top)) < 0.5), "mão única: pousa em cima do banco vindo de baixo")
	# Queda rápida e agachar.
	var fast := _trace(flat, [{"s": 10, "a": "pj"}, {"s": 30, "a": "pd"}], 80)
	var slow := _trace(flat, [{"s": 10, "a": "pj"}], 80)
	check(_land_step(fast) < _land_step(slow) - 6, "agachar no ar desce rápido")
	check(bool(fast.rows[_land_step(fast) + 2].duck), "pousa agachado com o botão apertado")
	check(_trace(flat, [{"s": 10, "a": "pd"}, {"s": 11, "a": "rd"}], 40).rows[18].duck, "toque curto agacha o mínimo")
	# Lago: caiu, resgate e volta ao chão.
	var lake := _trace(["aquecimento", "lago", "respiro"], [], 400)
	var names := _kinds(lake)
	check("splash" in names and "rescued" in names and names.find("splash") < names.find("rescued"), "tchibum e resgate")
	check(float(lake.rows[-1].y) < 1.0 and bool(lake.rows[-1].g), "depois do resgate volta a correr no chão")


## 20 momentos do ar: o pulo duplo sempre acontece e sempre soma pelo menos 70 u acima do ponto do toque.
func _double_jump() -> void:
	var flat := ["aquecimento", "respiro"]
	for held: bool in [true, false]:
		var first: Array = [{"s": 10, "a": "pj"}]
		if not held:
			first.append({"s": 11, "a": "rj"})
		var land := _land_step(_trace(flat, first, 100))
		var from := 11 if not held else 12
		var last := land - 5  # até quase o chão (os últimos 0,06 s viram pulo ao pousar)
		var least := 999.0
		for n in 20:
			var at := from + int(round(float(last - from) * float(n) / 19.0))
			var inputs := first.duplicate()
			if held:
				inputs.append({"s": at, "a": "rj"})
			inputs.append({"s": at, "a": "pj"})
			var trace := _trace(flat, inputs, at + 80)
			var doubles: Array = trace.events.filter(func(e: Dictionary) -> bool: return e.kind == "double")
			check(doubles.size() == 1, "duplo no passo %d (%s)" % [at, "segurado" if held else "toque"])
			var y_touch := float(trace.rows[at - 1].y)
			var peak := 0.0
			for i in range(at, trace.rows.size()):
				peak = maxf(peak, float(trace.rows[i].y))
			least = minf(least, peak - y_touch)
		check(least >= 70.0, "o duplo soma pelo menos 70 u (%s: %.0f)" % ["segurado" if held else "toque", least])
		print("duplo (%s): sobe no mínimo %.0f u em 20 momentos" % ["segurado" if held else "toque", least])
	# Perto do chão mas sem chão no pouso (lago): é pulo duplo, não toque guardado.
	var lake := _trace(["aquecimento", "lago_grande"], [], 1, "park_loop")
	var water: Dictionary = lake.world.waters[0]
	var speed := float(lake.world.chunks[1].speed)
	var jump := int((float(water.x0) - 75.0) / speed * 60.0)
	var probe := _trace(["aquecimento", "lago_grande", "respiro"], [{"s": jump, "a": "pj"}], jump + 120)
	var low := jump + 30
	while low < probe.rows.size() and float(probe.rows[low].y) > 6.0:
		low += 1
	var saved := _trace(["aquecimento", "lago_grande", "respiro"], [{"s": jump, "a": "pj"}, {"s": low - 2, "a": "rj"}, {"s": low - 1, "a": "pj"}], low + 60)
	check("double" in _kinds(saved), "quase na água o toque é pulo duplo")


## Mecânicas novas: tábua que cai, abelhão, vento, girassol-mola e `clone`.
func _mechanics() -> void:
	var phys: Dictionary = db.get("leash_course").physics
	# Tábua rachada: treme, cai 0,45 s depois do pouso e deixa de segurar o Tiro.
	var probe := _trace(["aquecimento", "novo_rachada"], [], 1)
	var cracked: Dictionary = probe.world.plats.filter(func(p: Dictionary) -> bool: return bool(p.drop))[0]
	var speed := float(probe.world.chunks[1].speed)
	var press := int((float(cracked.x0) - 55.0) / speed * 60.0)
	var trace := _trace(["aquecimento", "novo_rachada", "respiro"], [{"s": press, "a": "pj"}], press + 200)
	var names := _kinds(trace)
	check("crack" in names and "drop" in names, "tábua: estala e cai (%s)" % [names])
	var crack := int(trace.events[names.find("crack")].step)
	var fall := int(trace.events[names.find("drop")].step)
	check(absf(float(fall - crack) / 60.0 - float(phys.drop_delay)) < 0.04, "cai %.2f s depois do pouso" % (float(fall - crack) / 60.0))
	var run: Object = trace.run
	var index := int(cracked.i)
	check(run.plat_state(index) == "fall" and run.plat_fall(index) > 50.0, "a tábua despenca (%.0f u)" % run.plat_fall(index))
	var copy: Object = run.clone()
	check(copy.drops == run.drops and copy.plat_fall(index) == run.plat_fall(index), "clone copia as tábuas")
	# Abelhão: baixo (`v`) e alto (`V`) quando o Tiro passa; correndo, o baixo pega e o alto não.
	var bees: Array = _trace(["aquecimento", "novo_abelha"], [], 1).world.hazards.filter(func(h: Dictionary) -> bool: return h.kind == "bee")
	check(bees.size() == 2 and not bool(bees[0].high) and bool(bees[1].high), "um abelhão baixo e um alto")
	for bee: Dictionary in bees:
		var at: float = course.call("hazard_y", bee, float(bee.t_col))
		check(absf(at - (float(bee.y) + (float(bee.amp) if bee.high else 0.0))) < 0.5, "o abelhão chega %s" % ["alto" if bee.high else "baixo"])
	var idle := _trace(["aquecimento", "novo_abelha", "respiro"], [], 300)
	check(_kinds(idle).count("hurt") == 1, "correndo, só o abelhão baixo pega")
	# Vento de pétalas: planando, cai devagar.
	var windy := _trace(["aquecimento", "rua_vento", "respiro"], [], 420, "flower_street")
	check(windy.rows.any(func(r: Dictionary) -> bool: return bool(r.wind)), "o vento segura")
	check(windy.rows.all(func(r: Dictionary) -> bool: return not bool(r.wind) or float(r.vy) >= -float(phys.wind_fall) - 0.1), "no vento cai no máximo %d u/s" % int(phys.wind_fall))
	check(not "splash" in _kinds(windy) and "bounce" in _kinds(windy), "o girassol joga e o vento atravessa o canal sem apertar nada")
	# Girassol mais alto que o toldo.
	var flower := _peak(_trace(["aquecimento", "rua_mel", "respiro"], [], 300, "flower_street"))
	var awning := _peak(_trace(["aquecimento", "toldo_duplo"], [{"s": 0, "a": "rj"}], 1))
	var spring := _trace(["aquecimento", "rua_mel", "respiro"], [], 300, "flower_street")
	check("bounce" in _kinds(spring) and flower > 220.0, "girassol: do chão ao telhado (%.0f u)" % maxf(flower, awning))
	# Tema: a rua recebe os desenhos já traduzidos.
	var street: Dictionary = _trace(["aquecimento", "rua_basico", "respiro"], [], 1, "flower_street").world
	check(street.theme == "flower_street" and street.plats.any(func(p: Dictionary) -> bool: return p.skin == "crates" and p.kind == "bench"), "rua: caixotes no lugar do banco")
