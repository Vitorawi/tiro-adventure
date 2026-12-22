extends RefCounted
## Jogador-robô do percurso de plataforma (só testes e medidas): busca em feixe sobre `LeashCourse.Run.clone()`.
## Entradas = [{s: passo, a: "pj"|"rj"|"pd"|"rd"}]; a ação `s` vale antes do passo de número `s` (o primeiro é 0).
## `play` repete as entradas com erro de tempo e esquecimentos (jogador médio).

const EVERY := 5  # decide a cada 5 passos (1/12 s)


static func _course() -> GDScript:
	return load("res://scripts/state/leash_course.gd")


static func apply(run: Object, action: String) -> void:
	match action:
		"pj":
			run.press_jump()
		"rj":
			run.release_jump()
		"pd":
			run.press_duck()
		"rd":
			run.release_duck()


## Melhor corrida encontrada: {run, inputs}. `width` = largura do feixe.
static func solve(plan: Dictionary, world: Dictionary = {}, width: int = 24, press_cost: float = 0.5) -> Dictionary:
	var course := _course()
	if world.is_empty():
		world = course.call("world", plan)
	var beam: Array = [{"run": course.call("new_run", plan, world), "path": [], "value": 0.0}]
	var step := 0
	var guard := 0
	while not bool(beam[0].run.done) and guard < 1500:
		guard += 1
		var next := {}
		for node: Dictionary in beam:
			for actions: Array in _options(node.run):
				var run: Object = node.run.clone()
				for a: String in actions:
					apply(run, a)
				for i in EVERY:
					run.step()
				var key := _key(run)
				var value := _value(run) + float(node.get("paid", 0.0))
				var paid := float(node.get("paid", 0.0))
				if actions.has("pj") or actions.has("pd"):
					paid -= press_cost
					value -= press_cost
				if not next.has(key) or value > float(next[key].value):
					next[key] = {"run": run, "value": value, "paid": paid, "path": node.path if actions.is_empty() else [node.path, step, actions]}
		var list: Array = next.values()
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.value) > float(b.value))
		if list.size() > width:
			# Reserva um terço para quem está no alto: o osso de cima só rende depois de um tempo.
			var keep := list.slice(0, width - width / 3)
			var rest := list.slice(width - width / 3)
			for node: Dictionary in rest:
				if keep.size() >= width:
					break
				if node.run.y > 80.0:
					keep.append(node)
			list = keep
		beam = list
		step += EVERY
	var inputs: Array = []
	var path: Array = beam[0].path
	while not path.is_empty():
		for i in range((path[2] as Array).size() - 1, -1, -1):
			inputs.append({"s": int(path[1]), "a": str(path[2][i])})
		path = path[0]
	inputs.reverse()
	return {"run": beam[0].run, "inputs": inputs}


static func _options(run: Object) -> Array:
	var result: Array = [[]]
	if run.state == "rescue":
		return result
	var can: bool = run.grounded or run.air_jumps > 0 or run.vy < 0.0
	if run.jump_held:
		result.append(["rj"])
		if can:
			result.append(["rj", "pj"])
	elif can:
		result.append(["pj"])
		result.append(["pj", "rj"])
	result.append(["rd"] if run.duck_held else ["pd"])
	return result


static func _key(run: Object) -> int:
	var k := roundi(run.y / 7.0) * 1000 + roundi(run.vy / 90.0)
	k = k * 4 + int(run.air_jumps) * 2 + (1 if run.grounded else 0)
	k = k * 4 + (2 if run.jump_held else 0) + (1 if run.duck_held else 0)
	return k


static func _value(run: Object) -> float:
	var puffs := 0
	for n: int in run.puffs_got:
		puffs += mini(n, 4)
	return float(run.score) + 150.0 * run.bones + 100.0 * run.trails + 25.0 * puffs + 40.0 * run.held.size() \
			- 800.0 * (run.hurts + run.splashes) + float(run.chain)


## Corre o plano com estas entradas (sem busca) e devolve a `Run` no fim.
static func replay(plan: Dictionary, inputs: Array, world: Dictionary = {}) -> Object:
	var course := _course()
	if world.is_empty():
		world = course.call("world", plan)
	var run: Object = course.call("new_run", plan, world)
	var at := 0
	var step := 0
	while not run.done and step < 20000:
		while at < inputs.size() and int(inputs[at].s) <= step:
			apply(run, str(inputs[at].a))
			at += 1
		run.step()
		step += 1
	return run


## Jogador com erro: cada toque (apertar + soltar) anda junto um erro gaussiano `sigma` (s) e é esquecido com chance
## `lapse`. `ideal` = o `inputs` do `solve`. Devolve a `Run` no fim.
static func play(plan: Dictionary, ideal: Array, sigma: float, lapse: float, rng: RandomNumberGenerator, world: Dictionary = {}) -> Object:
	var noisy: Array = []
	var shift := {"j": 0, "d": 0}
	var dropped := {"j": false, "d": false}
	var order := 0
	for input: Dictionary in ideal:
		var a := str(input.a)
		var button := a.substr(1)
		if a.begins_with("p"):
			dropped[button] = rng.randf() < lapse
			shift[button] = roundi(rng.randfn(0.0, sigma) * 60.0)
		if not dropped[button]:
			noisy.append({"s": maxi(0, int(input.s) + int(shift[button])), "a": a, "n": order})
			order += 1
	noisy.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.s) < int(y.s) or (int(x.s) == int(y.s) and int(x.n) < int(y.n)))
	return replay(plan, noisy, world)
