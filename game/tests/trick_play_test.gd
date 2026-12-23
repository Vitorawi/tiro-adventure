extends SceneTree
## Motor dos truques (`TrickPlay`): reconhecimento de desenhos tortos, pintura, plano e replay determinísticos,
## novidades por nível, pedido, "Fica!", dobradinha, memória, final sem castigo, Aula, gesto único e antitrapaça.

const TRICKS := ["sit", "lie_down", "paw", "roll", "spin", "talk", "jump"]
const GESTURES := ["up", "down", "hook", "cw", "ccw", "zigzag", "double_up"]

var failures := 0
var checks := 0
var motor: GDScript
var bot: GDScript
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_run.call_deferred()
	create_timer(120.0).timeout.connect(func() -> void:
		print("TRICK PLAY: TEMPO ESGOTADO")
		quit(1))


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHOU: ", what)


func _run() -> void:
	motor = load("res://scripts/state/trick_play.gd")
	bot = load("res://tests/helpers/trick_play_bot.gd")
	rng.seed = 20261223
	for step: Callable in [_data, _recognition, _painting, _determinism, _novelties, _specials, _final, _lesson, _single, _cheat]:
		var from := Time.get_ticks_msec()
		step.call()
		print("  ", step.get_method(), " ", Time.get_ticks_msec() - from, " ms")
	print("TRICK PLAY: %d verificações, %s" % [checks, "PASS" if failures == 0 else "FAIL (%d)" % failures])
	quit(0 if failures == 0 else 1)


func _data() -> void:
	var d: Dictionary = motor.call("data")
	check((d.levels as Array).size() == 10 and (d.hats as Array).size() == 8, "10 níveis e 8 fantasias")
	for id: String in TRICKS:
		var def: Dictionary = motor.call("trick_def", id)
		check(GESTURES.has(def.gesture) and Color.html_is_valid(def.color), "truque " + id)
	for gesture: String in GESTURES:
		var trail: PackedVector2Array = motor.call("path", gesture)
		var inside := true
		var even := true
		var gap := trail[0].distance_to(trail[1])
		for i in trail.size():
			inside = inside and absf(trail[i].x) <= 1.0 and absf(trail[i].y) <= 1.0
			if i > 0:
				even = even and trail[i - 1].distance_to(trail[i]) <= gap * 1.15
		check(trail.size() >= 48 and inside and even, "trilha " + gesture)
	for level in range(2, 11):
		var now: Dictionary = motor.call("level_cfg", level)
		var before: Dictionary = motor.call("level_cfg", level - 1)
		check(float(now.ring) < float(before.ring) and float(now.gap) < float(before.gap) \
				and float(now.tolerance) <= float(before.tolerance), "nível %d aperta" % level)
		check(float(now.paws[0]) < float(now.paws[1]) and float(now.paws[1]) < float(now.paws[2]), "patinhas do nível %d" % level)


# ---- desenhos ----

## Desenho torto de uma trilha: tamanho 0,6 a 1,5, giro de ±18 graus e tremor, em qualquer canto da tela.
func _sketch(trail: PackedVector2Array, center: Vector2, size: float = 87.0) -> PackedVector2Array:
	var scale := rng.randf_range(0.6, 1.5) * size
	var turn := deg_to_rad(rng.randf_range(-18.0, 18.0))
	var out := PackedVector2Array()
	var wobble := Vector2.ZERO
	for i in trail.size():
		wobble = wobble * 0.7 + Vector2(rng.randfn(0.0, 2.2), rng.randfn(0.0, 2.2))
		if i % 2 == 0 or i == trail.size() - 1:
			out.append(center + (trail[i] * scale).rotated(turn) + wobble)
	return out


## Uma partida de um disco só, sem tempo.
func _single_run(trick: String, limit: float = 12.0) -> Object:
	var run: Object = motor.call("new_run", motor.call("plan", "single", 1, 1, {"trick": trick, "limit": limit}))
	run.step()
	return run


## Passa o dedo pelos pontos; `speed` em u/s (rápido = saltos grandes entre quadros).
func _swipe(run: Object, points: PackedVector2Array, speed: float = 600.0, lift: bool = true) -> void:
	run.finger_down(points[0])
	run.step()
	var gap := speed / 60.0
	var walked := 0.0
	for i in range(1, points.size()):
		walked += points[i - 1].distance_to(points[i])
		if walked >= gap or i == points.size() - 1:
			walked = 0.0
			run.finger_move(points[i])
			run.step()
	if lift:
		run.finger_up(points[points.size() - 1])
		run.step()


func _trick_of(gesture: String) -> String:
	for id: String in TRICKS:
		if str(motor.call("trick_def", id).gesture) == gesture:
			return id
	return ""


func _recognition() -> void:
	var total := 0
	var right := 0
	var wrong := 0
	var wrong_total := 0
	var table: Array[String] = []
	for gesture: String in GESTURES:
		var trail: PackedVector2Array = motor.call("path", gesture)
		var ok := 0
		var confused := {}
		for i in 200:
			var drawn := _sketch(trail, Vector2(rng.randf_range(-60, 60), rng.randf_range(380, 640)))
			var run := _single_run(_trick_of(gesture))
			_swipe(run, drawn, rng.randf_range(300.0, 1100.0))
			ok += 1 if run.done and run.results[0] > 0 else 0
			# A mesma mão num disco de outra forma.
			var others := GESTURES.duplicate()
			others.erase(gesture)
			var other: String = others[i % others.size()]
			# Começo que já é a outra forma fecha "na hora", antes de o resto do desenho existir (inevitável).
			if (other == "up" and gesture == "double_up") or (other == "down" and gesture == "hook"):
				continue
			var miss := _single_run(_trick_of(other))
			_swipe(miss, drawn)
			wrong_total += 1
			if miss.done and miss.results[0] > 0:
				wrong += 1
				confused[other] = int(confused.get(other, 0)) + 1
		total += 200
		right += ok
		table.append("%s %.1f%%%s" % [gesture, ok / 2.0, "" if confused.is_empty() else " (aceito como %s)" % str(confused)])
		check(ok >= 190, "%s torto reconhecido: %d/200" % [gesture, ok])
	print("  reconhecimento: certas %.2f%%, forma errada %.2f%% | %s" % [100.0 * right / total, 100.0 * wrong / wrong_total, ", ".join(table)])
	check(right >= total * 0.97, "97%% dos desenhos tortos aceitos: %d/%d" % [right, total])
	check(wrong <= wrong_total * 0.01, "no máximo 1%% numa forma errada: %d/%d" % [wrong, wrong_total])


func _painting() -> void:
	var run := _single_run("sit")
	var disc: Dictionary = run.discs[0]
	var size := float(disc.size)
	var trail: PackedVector2Array = disc.path
	var on := func(index: int, offset: Vector2 = Vector2.ZERO) -> Vector2:
		return Vector2(disc.x, disc.y) + trail[index] * size + offset
	# Na trilha: fecha perto dos 88%, sem soltar.
	var points := PackedVector2Array()
	for i in trail.size():
		points.append(on.call(i))
	_swipe(run, points.slice(0, int(trail.size() * 0.93)), 600.0, false)
	check(run.done and run.results[0] == 2, "fecha em 88% sem soltar, Perfeito")
	# Dedo muito rápido: saltos de 70 u entre quadros.
	for gesture: String in GESTURES:
		var fast := _single_run(_trick_of(gesture))
		var all: PackedVector2Array = motor.call("path", gesture)
		var big := PackedVector2Array()
		for p in all:
			big.append(Vector2(0, 600) + p * size)
		_swipe(fast, big, 4200.0)
		check(fast.done and fast.results[0] > 0, "dedo rápido fecha " + gesture)
	# Longe da patinha, menor e maior.
	for scale: float in [1.0, 0.62, 1.45]:
		for gesture: String in GESTURES:
			var far := _single_run(_trick_of(gesture))
			var drawn := PackedVector2Array()
			for p: Vector2 in motor.call("path", gesture):
				drawn.append(Vector2(-55, 420) + p * size * scale)
			_swipe(far, drawn)
			check(far.done, "longe da patinha, tamanho %.2f: %s" % [scale, gesture])
	# Solta no meio, escorre e tenta de novo.
	var again := _single_run("sit")
	disc = again.discs[0]
	_swipe(again, points.slice(0, int(trail.size() * 0.45)))
	check(not again.done and float(disc.progress) > 0.3, "soltou no meio: ainda pintado")
	for i in 24:
		again.step()
	check(float(disc.progress) == 0.0, "a pintura escorre em 0,35 s")
	_swipe(again, points)
	check(again.done and again.results[0] == 1, "tenta de novo: vale Boa")
	# Outra forma: avisa e não encerra.
	var no := _single_run("sit")
	var side := PackedVector2Array()
	for i in 20:
		side.append(Vector2(-90 + i * 9, 600))
	no.events.clear()
	_swipe(no, side)
	check(not no.done and no.events.any(func(e: Dictionary) -> bool: return e.type == "wrong"), "\"não é esse\"")
	# Riscar reto não faz o zigue-zague, nem devagar nem rápido.
	for speed: float in [500.0, 2500.0]:
		var flat := _single_run("talk")
		var straight := PackedVector2Array()
		for i in 40:
			straight.append(Vector2(-90 + i * 5, 600))
		_swipe(flat, straight, speed)
		check(not flat.done, "traço reto não fala")
	# Pula à moda antiga: dois deslizes curtos para cima.
	var old := _single_run("jump")
	for x: float in [-25.0, 25.0]:
		var short := PackedVector2Array()
		for i in 7:
			short.append(Vector2(x, 640 - i * 10))
		_swipe(old, short)
	check(old.done and old.results[0] == 1, "duas vezes para cima ainda vale no Pula")
	# Emenda um disco no outro sem levantar o dedo.
	var chain: Object = motor.call("new_run", motor.call("plan", "lesson", 1, 3, {"trick": "sit"}))
	chain.step()
	var at := Vector2(0, 760)
	chain.finger_down(at)
	for card in 3:
		while chain.discs.filter(func(x: Dictionary) -> bool: return x.state == "in" or x.state == "live").is_empty():
			chain.step()
		for i in 22:
			at += Vector2(0, -9)
			chain.finger_move(at)
			chain.step()
		check(chain.results[card] == 2, "emendado: cartão %d" % card)
	# Recua para pegar impulso e sobe: ainda vale.
	var back := _single_run("sit")
	var way := PackedVector2Array()
	for i in 10:
		way.append(Vector2(0, 640 + i * 7))
	for i in 30:
		way.append(Vector2(0, 703 - i * 8))
	_swipe(back, way)
	check(back.done, "pegar impulso não estraga o gesto")


# ---- show ----

func _plan(level: int, seed: int, extra := {}) -> Dictionary:
	var options := {"tricks": TRICKS}
	options.merge(extra, true)
	return motor.call("plan", "show", level, seed, options)


func _determinism() -> void:
	check(JSON.stringify(_plan(7, 33)) == JSON.stringify(_plan(7, 33)), "mesma semente, mesmo plano")
	for row: Array in [["show", 1, {"tricks": TRICKS}], ["show", 10, {"tricks": TRICKS}], ["show", 8, {"tricks": ["sit", "paw", "jump"]}],
			["lesson", 1, {"trick": "roll", "fresh": true}], ["single", 1, {"trick": "paw"}]]:
		var plan: Dictionary = motor.call("plan", row[0], row[1], 41, row[2])
		var live: Object = bot.call("run", plan, "medio", 9)
		var sent: Dictionary = JSON.parse_string(JSON.stringify(live.report()))
		var wire: Dictionary = JSON.parse_string(JSON.stringify(plan))
		var back: Object = motor.call("replay", wire, sent)
		check(back.score == live.score and back.results == live.results and back.tick == live.tick and back.done \
				and back.counts == live.counts, "replay = ao vivo (%s %d): %d/%d" % [row[0], row[1], back.score, live.score])
		check(motor.call("validate", wire, sent) == "", "validate aceita o relatório honesto " + str(row[0]))


## Joga e anota o que nasceu; `taps` = o robô joga, senão os discos só vencem.
func _watch(level: int, seed: int, play: bool, extra := {}) -> Dictionary:
	var run: Object = motor.call("new_run", _plan(level, seed, extra))
	var brain: RefCounted = bot.Brain.new("bom", seed)
	var out := {"kinds": {}, "tricks": [], "first": [], "together": false, "run": run}
	var in_act := 0
	while not run.done:
		if play:
			brain.act(run)
		run.step()
		if run.butterfly.on and run.hen.on:
			out.together = true
		var batch: Array = []
		for event: Dictionary in run.events:
			match str(event.type):
				"act":
					in_act = 0
				"spawn":
					batch.append(event)
				"butterfly_land", "hen_enter", "dark_on":
					out.kinds[event.type] = true
		if not batch.is_empty():
			var novelty := false
			for event: Dictionary in batch:
				out.tricks.append_array(event.tricks)
				for disc: Dictionary in run.discs:
					if int(disc.id) == int(event.disc):
						if disc.kind != "trick":
							out.kinds[disc.kind] = true
							novelty = true
						if disc.memory:
							out.kinds["memory"] = true
							novelty = true
						if disc.vx != 0.0:
							out.kinds["drift"] = true
							novelty = true
						if disc.locked != "":
							novelty = true
			if batch.size() == 2:
				out.kinds["pair"] = true
				novelty = true
			if in_act < 3 and novelty:
				out.first.append(in_act)
			in_act += 1
		run.events.clear()
	return out


func _novelties() -> void:
	var since := {"butterfly_land": 2, "pair": 3, "stay": 4, "drift": 5, "double": 6, "hen_enter": 7, "memory": 8, "dark_on": 9}
	var seen := {}
	for level in range(1, 11):
		var kinds := {}
		for seed in 4:
			var out := _watch(level, seed + 1, true)
			kinds.merge(out.kinds)
			check(not out.together, "nunca borboleta e galinha juntas (nível %d)" % level)
			check(out.first.is_empty(), "nada especial nos 3 primeiros do ato (nível %d)" % level)
			var list: Array = out.tricks
			var triple := false
			var poor := false
			for i in range(2, list.size()):
				triple = triple or (list[i] == list[i - 1] and list[i] == list[i - 2])
				if i >= 5:
					var distinct := {}
					for t: String in list.slice(i - 5, i + 1):
						distinct[t] = true
					poor = poor or distinct.size() < 3
			check(not triple and not poor, "truques variados (nível %d, semente %d)" % [level, seed + 1])
		for kind: String in since:
			if level < int(since[kind]):
				check(not kinds.has(kind), "%s antes do nível %d (no %d)" % [kind, int(since[kind]), level])
			elif level == 10:
				check(kinds.has(kind), "%s aparece no nível 10" % kind)
		seen.merge(kinds)
	for kind: String in ["gold", "stay", "double", "pair", "memory", "drift", "hen_enter", "butterfly_land", "dark_on"]:
		check(seen.has(kind), "apareceu: " + kind)


## Avança até aparecer um disco que atenda `want`, deixando os outros vencerem (ou jogando quando `clear`).
func _find(level: int, want: Callable, extra := {}) -> Object:
	for seed in range(1, 60):
		var run: Object = motor.call("new_run", _plan(level, seed, extra))
		var brain: RefCounted = bot.Brain.new("bom", seed)
		while not run.done:
			brain.act(run)
			run.step()
			for disc: Dictionary in run.discs:
				if (disc.state == "in") and not brain._down and want.call(run, disc):
					run.events.clear()
					return run
			run.events.clear()
	return null


func _trace(disc: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in disc.path:
		out.append(Vector2(disc.x, disc.y) + p * float(disc.size))
	return out


func _types(run: Object) -> Array:
	return run.events.map(func(e: Dictionary) -> String: return str(e.type))


func _specials() -> void:
	# Pedido da plateia: fazer o pedido dá o bônus e o outro disco estoura.
	var run := _find(3, func(r: Object, disc: Dictionary) -> bool: return disc.requested and disc.locked == "")
	check(run != null and run.discs.size() >= 2, "par com pedido")
	var wanted: Dictionary = run.discs.filter(func(x: Dictionary) -> bool: return x.requested and x.state == "in")[0]
	check(run.wish.disc == wanted.id and ["bloblo", "lais"].has(run.wish.who), "balão diz quem pede")
	var before := int(run.counts.wish)
	var points := int(run.score)
	_swipe(run, _trace(wanted))
	check(run.counts.wish == before + 1 and run.score >= points + 30 and _types(run).has("pop"), "pedido vale +20 e o resto estoura")
	# "Fica!": segurar 1 s vale; soltar cedo ele come e não quebra a sequência.
	run = _find(4, func(_r: Object, disc: Dictionary) -> bool: return disc.kind == "stay")
	var disc: Dictionary = run.discs.filter(func(x: Dictionary) -> bool: return x.kind == "stay" and x.state == "in")[0]
	var chain := int(run.chain)
	run.finger_down(Vector2(disc.x, disc.y))
	for i in 30:
		run.step()
	check(disc.state != "done" and float(disc.hold) > 0.3, "segurando enche")
	for i in 40:
		run.step()
	check(disc.state == "done" and run.counts.stay >= 1 and run.chain == chain + 1, "segurou 1 s")
	run.finger_up(Vector2(disc.x, disc.y))
	run = _find(4, func(_r: Object, x: Dictionary) -> bool: return x.kind == "stay")
	disc = run.discs.filter(func(x: Dictionary) -> bool: return x.kind == "stay" and x.state == "in")[0]
	chain = int(run.chain)
	points = int(run.score)
	run.finger_down(Vector2(disc.x, disc.y))
	for i in 20:
		run.step()
	run.finger_up(Vector2(disc.x, disc.y))
	run.step()
	check(_types(run).has("stay_eat") and run.chain == chain and run.score == points, "soltou cedo: come o biscoito")
	# Dobradinha: meia trilha, solta, e a segunda parte.
	run = _find(6, func(_r: Object, x: Dictionary) -> bool: return x.kind == "double" and x.locked == "")
	disc = run.discs.filter(func(x: Dictionary) -> bool: return x.kind == "double" and x.state == "in")[0]
	var trail := _trace(disc)
	check((disc.tricks as Array).size() == 2 and int(disc.mid) > 10, "dobradinha com segunda patinha")
	_swipe(run, trail.slice(0, int(disc.mid) + 3))
	check(disc.half and disc.state != "done" and _types(run).has("half"), "primeira metade feita")
	_swipe(run, trail.slice(int(disc.mid)))
	check(disc.state == "done", "segunda metade fecha")
	# Memória: a trilha some e o desenho solto ainda vale.
	run = _find(8, func(_r: Object, x: Dictionary) -> bool: return x.memory and x.locked == "")
	disc = run.discs.filter(func(x: Dictionary) -> bool: return x.memory and x.state == "in")[0]
	for i in 60:
		run.step()
	check(disc.hidden, "a trilha some em 0,9 s")
	points = int(run.score)
	_swipe(run, _sketch(disc.path, Vector2(30, 500), 66.0))
	check(disc.state == "done" and run.score >= points + 20, "de memória vale dobrado")
	# Borboleta: não desenha enquanto ela está lá; um toque espanta sem começar traço.
	run = _find(2, func(r: Object, x: Dictionary) -> bool: return x.locked == "butterfly" and r.butterfly.on and x.kind == "trick")
	disc = run.discs.filter(func(x: Dictionary) -> bool: return x.locked == "butterfly" and x.state == "in")[0]
	var left := float(disc.left)
	_swipe(run, _trace(disc))
	check(disc.state != "done" and float(disc.left) == left, "com borboleta o disco não acende e o anel espera")
	var shoo := int(run.counts.shoo)
	run.finger_down(Vector2(run.butterfly.x, run.butterfly.y))
	run.step()
	check(run.counts.shoo == shoo + 1 and disc.locked == "" and run.stroke.is_empty(), "tocou e ela voou")
	# Galinha: o acerto não conta para a plateia.
	run = _find(7, func(r: Object, x: Dictionary) -> bool: return r.hen.on and x.locked == "hen" and x.kind == "trick")
	disc = run.discs.filter(func(x: Dictionary) -> bool: return x.locked == "hen" and x.state == "in")[0]
	points = int(run.score)
	chain = int(run.chain)
	_swipe(run, _trace(disc))
	check(disc.state == "done" and run.score == points and run.chain == chain, "com a galinha não conta")
	# Ensino: o anel espera o primeiro acerto da novidade.
	run = _find(4, func(_r: Object, x: Dictionary) -> bool: return x.kind == "stay" and x.waiting, {"teach": ["stay"]})
	disc = run.discs.filter(func(x: Dictionary) -> bool: return x.kind == "stay" and x.state == "in")[0]
	for i in 300:
		run.step()
	check(float(disc.left) == 1.0, "primeira vez: anel parado")


func _final() -> void:
	var run: Object = motor.call("new_run", _plan(5, 12))
	var brain: RefCounted = bot.Brain.new("bom", 1)
	while run.act < 2:
		brain.act(run)
		run.step()
	check(run.events.any(func(e: Dictionary) -> bool: return e.type == "finale"), "Grande final anunciado")
	check(run.crowd >= 1, "os bichos chegam com os aplausos")
	var chain := int(run.chain)
	run.events.clear()
	while not run.done:
		run.step()
	check(chain > 0 and run.chain == chain and _types(run).has("miss") and not _types(run).has("chain_break"), "final sem castigo")
	check(is_equal_approx(run.time, 45.0) or absf(run.time - 45.0) < 0.05, "o show dura 45 s: %.2f" % run.time)


func _lesson() -> void:
	var plan: Dictionary = motor.call("plan", "lesson", 1, 4, {"trick": "sit", "fresh": true, "first_ever": true,
			"sequence": ["sit", "sit", "sit", "paw", "sit", "roll", "sit", "sit", "talk", "sit"]})
	var run: Object = motor.call("new_run", plan)
	for i in 1200:
		run.step()
	check(run.card == 0 and run.results[0] == -1, "sem anel: o primeiro gesto nunca falha")
	var qualities: Array = []
	var butterfly := false
	var gold := false
	while not run.done:
		var live: Array = run.discs.filter(func(x: Dictionary) -> bool: return x.state == "in" or x.state == "live")
		if not live.is_empty():
			gold = gold or (live[0].gold and run.card == 9)
			_swipe(run, _trace(live[0]))
		else:
			run.step()
		butterfly = butterfly or run.butterfly.on
		for event: Dictionary in run.events:
			if event.type == "attempt":
				qualities.append(event.quality)
		run.events.clear()
	check(qualities == ["clumsy", "almost", "good"], "o Tiro aprende: " + str(qualities))
	check(not butterfly and gold and motor.call("paws", plan, run) == 3, "primeira aula sem borboleta, final dourado, 3 estrelas")
	# Retomada e veterano.
	var resumed: Dictionary = motor.call("plan", "lesson", 1, 4, {"trick": "sit", "start": 7, "previous": [2, 2, 2, 1, 1, 0, 2]})
	run = motor.call("new_run", resumed)
	run.step()
	check(run.card == 7 and run.results.slice(0, 7) == [2, 2, 2, 1, 1, 0, 2] and run.butterfly.on, "retoma no gesto 8, com a borboleta")
	while not run.done:
		run.step()
	check(run.results.slice(7) == [0, 0, 0] and run.tick < 60 * 60, "gestos com tempo passam em branco: " + str(run.results))
	run = motor.call("new_run", motor.call("plan", "lesson", 1, 4, {"trick": "sit", "veteran": true}))
	run.step()
	check(run.discs[0].timed, "veterano já começa com o anel")


func _single() -> void:
	var run := _single_run("paw", 12.0)
	for i in 800:
		run.step()
	check(run.done and run.results[0] == 0 and absf(run.time - 12.0) < 0.05, "12 s sem nada: serve sozinho")


func _cheat() -> void:
	var plan := _plan(4, 8)
	var live: Object = bot.call("run", plan, "medio", 3)
	var report: Dictionary = live.report()
	for change: Array in [["score", live.score + 500], ["steps", live.tick - 100], ["results", [2]], ["inputs", []]]:
		var fake: Dictionary = report.duplicate(true)
		fake[change[0]] = change[1]
		check(motor.call("validate", plan, fake) != "", "validate recusa " + str(change[0]))
