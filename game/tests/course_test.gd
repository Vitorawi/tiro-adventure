extends SceneTree
## Passeio de plataforma, motor: cada trecho sozinho nos níveis 1 e 5 (o robô passa sem tropeçar, pega todo osso e toda
## trilha) e a física (alturas, coiote, toque guardado, mão única, resgate). Nível 10 e janelas: `course_window_test`.
##   godot --headless --path game -s res://tests/course_test.gd

var course: GDScript
var bot: GDScript
var db: Node
var failures := 0
const LEVELS := [[1, 0.0, 0.24], [5, 0.5, 0.2], [10, 1.0, 0.16]]


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("COURSE: " + message)


func _plan(id: String, level: int, frac: float) -> Dictionary:
	var ids := ["aquecimento", id, "respiro"] if id != "aquecimento" else ["aquecimento", "respiro"]
	return course.call("plan_from_ids", "park_loop", ids, level, {"frac": frac, "friend": "pipoca"})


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
	for round_index in 14:
		var fail := _fail_step(course.call("new_run", plan, world), 0, inputs, 100000)
		if fail < 0:
			return {"ok": true, "min": smallest}
		var from := maxi(0, fail - 75)
		var base: Object = course.call("new_run", plan, world)
		var at := 0
		for step in from:
			while at < inputs.size() and int(inputs[at].s) <= step:
				bot.call("apply", base, str(inputs[at].a))
				at += 1
			base.step()
		var best := {"len": 0, "tau": -1, "extra": [], "jump": true}
		for variant: String in ["full", "tap", "double", "duck"]:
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
	return [{"s": tau, "a": "pd"}, {"s": tau + 40, "a": "rd"}]


func _setup() -> void:
	db = root.get_node("Database")
	course = load("res://scripts/state/leash_course.gd")
	bot = load("res://tests/helpers/course_bot.gd")


## O robô passa o trecho sozinho sem tropeçar e pega todo osso e toda trilha.
func _solve_checks(levels: Array) -> void:
	for chunk: Dictionary in db.get("leash_course").chunks:
		var id := str(chunk.id)
		for entry: Array in levels:
			var plan := _plan(id, int(entry[0]), float(entry[1]))
			var world: Dictionary = course.call("world", plan)
			var r: Object = (bot.call("solve", plan, world, 20) as Dictionary).run
			var label := "%s L%d" % [id, entry[0]]
			check(r.hurts == 0 and r.splashes == 0, "%s: robô passa sem tropeçar (%d/%d)" % [label, r.hurts, r.splashes])
			check(r.bones == world.bones.size(), "%s: osso alcançável (%d/%d)" % [label, r.bones, world.bones.size()])
			check(r.trails == world.digs.size(), "%s: trilha alcançável (%d/%d)" % [label, r.trails, world.digs.size()])


func _finish() -> void:
	print("COURSE: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(mini(1, failures))


func _run() -> void:
	_setup()
	check((db.call("leash_course_problems") as Array).is_empty(), "leash_course.json coerente: %s" % [db.call("leash_course_problems")])
	_physics()
	_solve_checks([LEVELS[0], LEVELS[1]])
	_finish()


# --- física ------------------------------------------------------------------------------------------------------------

## Corre `ids` com as entradas e devolve a lista [x relativo ao 2º trecho, y, grounded, estado] por passo e os acontecimentos.
func _trace(ids: Array, inputs: Array, steps: int) -> Dictionary:
	var plan: Dictionary = course.call("plan_from_ids", "park_loop", ids, 1, {"frac": 0.0})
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
		rows.append({"x": run.x - x0, "y": run.y, "g": run.grounded, "state": run.state, "duck": run.ducking, "vy": run.vy})
		for event: Dictionary in run.out:
			events.append({"kind": event.kind, "step": step, "x": run.x - x0, "y": run.y})
	return {"rows": rows, "events": events, "world": world, "plan": plan}


func _peak(trace: Dictionary) -> float:
	var best := 0.0
	for row: Dictionary in trace.rows:
		best = maxf(best, float(row.y))
	return best


func _physics() -> void:
	var flat := ["aquecimento", "respiro"]
	var tap := _peak(_trace(flat, [{"s": 10, "a": "pj"}, {"s": 10, "a": "rj"}], 70))
	var held := _peak(_trace(flat, [{"s": 10, "a": "pj"}], 70))
	var double := _peak(_trace(flat, [{"s": 10, "a": "pj"}, {"s": 30, "a": "rj"}, {"s": 31, "a": "pj"}], 90))
	check(tap > 25.0 and tap < held - 25.0 and held > 90.0 and double > held + 40.0, "toque < segurado < duplo (%.0f %.0f %.0f)" % [tap, held, double])
	# Toques curtos de durações diferentes (até `min_hold`) dão a mesma altura.
	check(absf(_peak(_trace(flat, [{"s": 10, "a": "pj"}, {"s": 13, "a": "rj"}], 70)) - tap) < 0.5, "o toque curto tem altura fixa")
	# Coiote: sai do degrau alto e ainda pula.
	var walk := _trace(["aquecimento", "degrau"], [{"s": 0, "a": "pj"}], 1)
	var world: Dictionary = walk.world
	var edge := 0.0
	for block: Dictionary in world.blocks:
		if float(block.top) > 0.0:
			edge = float(block.x1) + 10.0
	var speed := float(world.chunks[1].speed)
	var edge_step := int(ceil(edge / speed * 60.0))
	var climb := [{"s": 0, "a": "rj"}]
	var course_step := int(ceil((float(world.chunks[1].x0) + 100.0) / speed * 60.0))
	climb = [{"s": course_step, "a": "pj"}, {"s": course_step + 30, "a": "rj"}, {"s": edge_step + 3, "a": "pj"}]
	var coyote := _trace(["aquecimento", "degrau"], climb, edge_step + 30)
	var jumped: Array = coyote.events.filter(func(e: Dictionary) -> bool: return e.kind == "jump")
	check(jumped.size() == 2 and float(jumped[-1].y) > 30.0, "coiote: pula logo depois de sair da borda")
	# Toque guardado: apertar pouco antes de pousar vira pulo ao pousar.
	var first := _trace(flat, [{"s": 10, "a": "pj"}], 90)
	var land := -1
	for event: Dictionary in first.events:
		if event.kind == "land":
			land = event.step
	var buffered := _trace(flat, [{"s": 10, "a": "pj"}, {"s": 40, "a": "rj"}, {"s": land - 4, "a": "pj"}], land + 20)
	check(buffered.events.filter(func(e: Dictionary) -> bool: return e.kind == "double").is_empty() and buffered.events.filter(func(e: Dictionary) -> bool: return e.kind == "jump").size() == 2, "toque guardado vira pulo ao pousar")
	# Mão única: sobe por baixo do banco e pousa em cima.
	var bench := _trace(["aquecimento", "banco"], [{"s": 0, "a": "rj"}], 1)
	var plank: Dictionary = bench.world.plats[0]
	var press := int((float(plank.x0) + 8.0) / float(bench.world.chunks[1].speed) * 60.0)
	var under := _trace(["aquecimento", "banco"], [{"s": press - 14, "a": "pj"}], press + 60)
	check(under.rows.any(func(r: Dictionary) -> bool: return bool(r.g) and absf(float(r.y) - float(plank.top)) < 0.5), "mão única: pousa em cima do banco vindo de baixo")
	# Queda rápida e agachar.
	var fast := _trace(flat, [{"s": 10, "a": "pj"}, {"s": 30, "a": "pd"}], 80)
	var slow := _trace(flat, [{"s": 10, "a": "pj"}], 80)
	var lands := func(t: Dictionary) -> int:
		for event: Dictionary in t.events:
			if event.kind == "land":
				return event.step
		return 999
	check(lands.call(fast) < lands.call(slow) - 6, "agachar no ar desce rápido")
	check(bool(fast.rows[lands.call(fast) + 2].duck), "pousa agachado com o botão apertado")
	check(_trace(flat, [{"s": 10, "a": "pd"}, {"s": 11, "a": "rd"}], 40).rows[18].duck, "toque curto agacha o mínimo")
	# Lago: caiu, resgate e volta ao chão; a combinação recomeça.
	var lake := _trace(["aquecimento", "lago", "respiro"], [], 400)
	var names: Array = lake.events.map(func(e: Dictionary) -> String: return str(e.kind))
	check("splash" in names and "rescued" in names and names.find("splash") < names.find("rescued"), "tchibum e resgate")
	check(float(lake.rows[-1].y) < 1.0 and bool(lake.rows[-1].g), "depois do resgate volta a correr no chão")
