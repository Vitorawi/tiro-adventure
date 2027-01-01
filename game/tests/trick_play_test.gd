extends SceneTree
## Motor dos truques (`TrickPlay`): reconhecimento de desenhos tortos, pintura, plano e replay determinísticos,
## novidades por nível, pedido, "Fica!", dobradinha, memória, final sem castigo, Aula, gesto único e antitrapaça.

const TRICKS := ["sit", "lie_down", "paw", "roll", "spin", "talk", "jump"]
const GESTURES := ["up", "down", "hook", "cw", "ccw", "zigzag", "double_up"]
## Os outros desenhos do mesmo truque (só entram como variação).
const SHAPES := ["up_slant", "up_arc", "down_slant", "down_arc", "hook_left", "smile", "cw_spiral", "ccw_spiral",
		"wave", "zigzag_down", "hop"]
const TOUCH := ["tap", "cat", "rub", "pops"]

var failures := 0
var checks := 0
var motor: GDScript
var bot: GDScript
var round_bot: GDScript
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	_run.call_deferred()
	create_timer(280.0).timeout.connect(func() -> void:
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
	round_bot = load("res://tests/helpers/trick_round.gd")
	rng.seed = 20261223
	for step: Callable in [_data, _recognition, _shapes, _painting, _determinism, _novelties, _rhythm, _specials, _touches,
			_final, _lesson, _single, _cheat]:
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
	for gesture: String in GESTURES + SHAPES:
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
	var down := false
	var glued := 0
	var last := Vector2.ZERO
	while chain.card < 8:
		var live: Array = chain.discs.filter(func(x: Dictionary) -> bool: return x.state == "in" or x.state == "live")
		if live.is_empty():
			chain.step()
			continue
		var card: int = chain.card
		if str(live[0].kind) not in ["trick", "gold"]:
			chain.finger_up(Vector2.ZERO)
			down = false
			round_bot.call("touch", chain, live[0])
			chain.step()
			continue
		if down:
			glued += 1
			var from: Vector2 = last
			for i in range(1, 9):
				chain.finger_move(from.lerp(_trace(live[0])[0], i / 8.0))
				chain.step()
		for point: Vector2 in _trace(live[0]):
			if down:
				chain.finger_move(point)
			else:
				chain.finger_down(point)
				down = true
			last = point
			if chain.card != card:
				break
			chain.step()
		check(chain.results[card] == 2, "emendado: cartão %d (%s)" % [card, live[0].gesture])
		if chain.results[card] != 2:
			break
	check(glued > 0, "emendou sem levantar o dedo")
	# Recua para pegar impulso e sobe: ainda vale.
	var back := _single_run("sit")
	var way := PackedVector2Array()
	for i in 10:
		way.append(Vector2(0, 640 + i * 7))
	for i in 30:
		way.append(Vector2(0, 703 - i * 8))
	_swipe(back, way)
	check(back.done, "pegar impulso não estraga o gesto")


## Cada desenho novo, torto, fecha no disco que o mostra.
func _shapes() -> void:
	var listed: Array = []
	for id: String in TRICKS:
		var def: Dictionary = motor.call("trick_def", id)
		check(str((def.shapes as Array)[0]) == str(def.gesture), "o de sempre vem primeiro: " + id)
		listed.append_array((def.shapes as Array).slice(1))
	check(listed.size() == SHAPES.size() and SHAPES.all(func(g: String) -> bool: return listed.has(g)), "todos os desenhos novos têm dono")
	var total := 0
	var right := 0
	var table: Array[String] = []
	for id: String in TRICKS:
		for gesture: String in (motor.call("trick_def", id).shapes as Array).slice(1):
			var trail: PackedVector2Array = motor.call("path", gesture)
			var ok := 0
			for i in 200:
				var run: Object = motor.call("new_run", motor.call("plan", "single", 1, 1, {"trick": id, "gesture": gesture}))
				run.step()
				_swipe(run, _sketch(trail, Vector2(rng.randf_range(-60, 60), rng.randf_range(380, 640))), rng.randf_range(300.0, 1100.0))
				ok += 1 if run.done and run.results[0] > 0 else 0
			total += 200
			right += ok
			table.append("%s %.1f%%" % [gesture, ok / 2.0])
			check(ok >= 190, "%s torto reconhecido: %d/200" % [gesture, ok])
	print("  desenhos novos: %.2f%% | %s" % [100.0 * right / total, ", ".join(table)])
	check(right >= total * 0.97, "97%% dos desenhos novos aceitos: %d/%d" % [right, total])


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
							# Uma especial forçada pode abrir o ato (depois de 2 gestos no anterior).
							novelty = disc.kind == "gold" or disc.kind == "double"
						if disc.memory:
							out.kinds["memory"] = true
							novelty = true
						if disc.vx != 0.0 and not disc.cross:
							out.kinds["drift"] = true
							novelty = true
						if disc.locked != "":
							novelty = true
						if not (disc.path as PackedVector2Array).is_empty() and disc.tricks.size() == 1 and disc.gesture != motor.call("trick_def", disc.trick).gesture:
							out.kinds["shape"] = true
							check(disc.kind == "trick" and not disc.memory and not disc.waiting and batch.size() == 1, "variação só no disco simples")
			if batch.size() == 2:
				out.kinds["pair"] = true
				novelty = true
			if in_act < 2 and novelty:
				out.first.append(in_act)
			in_act += 1
		run.events.clear()
	return out


func _novelties() -> void:
	var since := {"tap": 1, "cat": 1, "rub": 2, "pops": 3, "butterfly_land": 2, "pair": 3, "stay": 4, "drift": 5, "double": 6, "hen_enter": 7, "memory": 8, "dark_on": 9}
	var seen := {}
	for level in range(1, 11):
		var kinds := {}
		for seed in 4:
			var out := _watch(level, seed + 1, true)
			kinds.merge(out.kinds)
			check(not out.together, "nunca borboleta e galinha juntas (nível %d)" % level)
			check(out.first.is_empty(), "nada especial nos 2 primeiros do ato (nível %d)" % level)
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
	for kind: String in ["gold", "stay", "double", "pair", "memory", "drift", "hen_enter", "butterfly_land", "dark_on", "shape",
			"tap", "cat", "rub", "pops"]:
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


## 100 sementes por nível, sem jogar: no máximo 2 gestos seguidos, nunca a mesma especial seguida, cantos e final.
func _rhythm() -> void:
	var share := {}
	for level in range(1, 11):
		var run_max := 0
		var repeats := 0
		var same := 0
		var corners := 0
		var finals: Array = []
		var gestures := 0
		var total := 0
		for seed in 100:
			var run: Object = motor.call("new_run", _plan(level, seed + 1))
			var row := 0
			var shape := ""
			var last := ""
			var corner := Vector2.INF
			while not run.done:
				run.step()
				var counted := false
				for event: Dictionary in run.events:
					if event.type == "cat_hop":
						corners += 1 if Vector2(event.x, event.y) == Vector2(event.from_x, event.from_y) else 0
					if event.type != "spawn":
						continue
					var kind := str(event.kind)
					total += 0 if counted else 1
					if kind == "stay" or TOUCH.has(kind):
						repeats += 1 if kind == last else 0
						last = kind
						row = 0
						if run.act == 2:
							finals.append(kind)
						for disc: Dictionary in run.discs:
							if int(disc.id) == int(event.disc) and kind == "cat" and not disc.cross:
								corners += 1 if Vector2(disc.x, disc.y) == corner else 0
								corner = Vector2(disc.x, disc.y)
								if run.act == 2 and int(disc.need) != 2:
									finals.append("gato de %d toques" % int(disc.need))
					elif not counted:
						counted = true
						gestures += 1
						for disc: Dictionary in run.discs:
							if int(disc.id) == int(event.disc):
								# Par, dobradinha, dourado e memória usam só o desenho de sempre.
								var free: bool = kind == "trick" and int(disc.r) > 100 and not disc.memory and not disc.waiting
								same += 1 if free and disc.gesture == shape else 0
								shape = str(disc.gesture) if kind == "gold" or (kind == "trick" and int(disc.r) > 100) else ""
						row += 1
						run_max = maxi(run_max, row)
				run.events.clear()
		share[level] = roundi(100.0 * gestures / total)
		check(run_max <= 2, "no máximo 2 gestos seguidos (nível %d: %d)" % [level, run_max])
		check(repeats == 0, "nunca a mesma especial seguida (nível %d: %d)" % [level, repeats])
		check(same == 0, "nunca o mesmo desenho seguido (nível %d: %d)" % [level, same])
		check(corners == 0, "o gato não repete o canto (nível %d: %d)" % [level, corners])
		check(finals.all(func(k: String) -> bool: return ["tap", "cat", "pops"].has(k)), "final só com rápidas (nível %d): %s" % [level, str(finals.filter(func(k: String) -> bool: return not ["tap", "cat", "pops"].has(k)))])
		check(share[level] >= 40 and share[level] <= 65, "gestos são cerca de metade (nível %d: %d%%)" % [level, share[level]])
	print("  gestos por nível (%): ", share)


## Deixa a jogada `kind` na tela (seguindo o robô) e devolve {run, disc}.
func _touch_run(level: int, kind: String, want: Callable = Callable()) -> Array:
	var run := _find(level, func(r: Object, x: Dictionary) -> bool: return x.kind == kind and (not want.is_valid() or bool(want.call(r, x))))
	check(run != null, "aparece %s no nível %d" % [kind, level])
	var disc: Dictionary = run.discs.filter(func(x: Dictionary) -> bool: return x.kind == kind and x.state == "in")[0]
	return [run, disc]


func _tap_at(run: Object, pos: Vector2) -> void:
	run.finger_down(pos)
	run.finger_up(pos)
	run.step()


func _wait(run: Object, disc: Dictionary) -> void:
	var guard := 0
	while (disc.state == "in" or disc.state == "live") and guard < 1200:
		guard += 1
		run.step()


func _touches() -> void:
	# Tap: toque fora não pune; os toques contam e fecham em Perfeito.
	for row: Array in [[1, 1], [5, 2], [8, 3]]:
		var got := _touch_run(row[0], "tap")
		var run: Object = got[0]
		var disc: Dictionary = got[1]
		var center := Vector2(disc.x, disc.y)
		check(int(disc.need) == row[1], "toques no nível %d: %d" % [row[0], int(disc.need)])
		var misses := int(run.counts.missed)
		var chain := int(run.chain)
		_tap_at(run, center + Vector2(0, -float(disc.r) - 40.0))
		check(disc.made == 0.0 and disc.state != "done" and run.counts.missed == misses and run.chain == chain, "toque fora não pune")
		var points := int(run.score)
		for i in row[1]:
			_tap_at(run, center + Vector2(float(disc.r) + 18.0, 0))
		check(disc.state == "done" and run.score >= points + 15 and run.chain == chain + 1 and _types(run).has("tap"), "tap acerta")
		got = _touch_run(row[0], "tap")
		run = got[0]
		disc = got[1]
		misses = int(run.counts.missed)
		_wait(run, disc)
		check(disc.state == "missed" and run.counts.missed == misses + 1, "tap erra por tempo")
	# Gatinho: pula de canto, nunca o mesmo, e conta quando pego; escapou é erro.
	var got := _touch_run(1, "cat")
	var run: Object = got[0]
	var disc: Dictionary = got[1]
	check(int(disc.need) >= 2 and int(disc.need) <= 3, "1 ou 2 pulos no nível 1: %d" % int(disc.need))
	var cats := int(run.counts.cat)
	_tap_at(run, Vector2(0, 300))
	check(disc.made == 0.0, "tocar longe do gato não faz nada")
	run.events.clear()
	while disc.state == "in" or disc.state == "live":
		var spot := Vector2(disc.x, disc.y)
		_tap_at(run, spot + Vector2(60, 0))
		if disc.state != "done":
			check(Vector2(disc.x, disc.y) != spot and absf(float(disc.x)) <= 106.0 and float(disc.y) >= 535.0 and float(disc.y) <= 680.0, "pulou para outro canto")
	check(disc.state == "done" and run.counts.cat == cats + 1 and _types(run).has("cat_hop") and _types(run).has("cat_caught"), "gato pego")
	got = _touch_run(1, "cat")
	run = got[0]
	disc = got[1]
	cats = int(run.counts.cat)
	run.events.clear()
	_wait(run, disc)
	check(disc.state == "missed" and run.counts.cat == cats and _types(run).has("cat_escape") and _types(run).has("miss"), "gato escapou")
	# Atravessando: um toque só, do nível 4 em diante.
	got = _touch_run(4, "cat", func(_r: Object, x: Dictionary) -> bool: return x.cross)
	run = got[0]
	disc = got[1]
	check(int(disc.need) == 1 and absf(float(disc.x)) > 190.0, "entra por um lado")
	var side := signf(float(disc.x))
	while absf(float(disc.x)) > 40.0:
		run.step()
	check(signf(float(disc.x)) == side and disc.state != "missed", "atravessa a tela")
	_tap_at(run, Vector2(disc.x, disc.y))
	check(disc.state == "done", "um toque pega o que corre")
	# Escova: parado ou fora não enche; vai e vem dentro da bolha completa.
	got = _touch_run(2, "rub")
	run = got[0]
	disc = got[1]
	var center := Vector2(disc.x, disc.y)
	_tap_at(run, center)
	run.finger_down(center + Vector2(-170, -170))
	run.step()
	run.finger_move(center + Vector2(170, -170))
	run.step()
	run.finger_up(center)
	run.step()
	check(disc.made == 0.0 and disc.state != "done", "por fora não escova")
	run.finger_down(center)
	run.step()
	for i in 4:
		run.finger_move(center + Vector2(45 if i % 2 == 0 else -45, 0))
		run.step()
	check(float(disc.made) > 200.0 and disc.state != "done", "meio escovado")
	for i in 60:
		run.step()
	check(float(disc.progress) > 0.4, "a escova não escorre parada")
	for i in 5:
		run.finger_move(center + Vector2(45 if i % 2 == 0 else -45, 0))
		run.step()
	check(disc.state == "done" and _types(run).has("rub"), "escovou 520 u")
	run.finger_up(center)
	got = _touch_run(2, "rub")
	_wait(got[0], got[1])
	check(got[1].state == "missed", "escova erra por tempo")
	# Bolhas: uma por uma, todas num risco só e erro por tempo.
	for row: Array in [[3, 3], [5, 4], [8, 5]]:
		got = _touch_run(row[0], "pops")
		run = got[0]
		disc = got[1]
		check((disc.targets as Array).size() == row[1], "bolhas no nível %d" % row[0])
		var first: Dictionary = disc.targets[0]
		_tap_at(run, Vector2(first.x, first.y))
		check(first.popped and disc.made == 1.0 and disc.state != "done", "estoura uma")
		var moved := Vector2(disc.targets[1].x, disc.targets[1].y)
		for i in 20:
			run.step()
		check(Vector2(disc.targets[1].x, disc.targets[1].y) != moved, "as bolhas boiam")
		for target: Dictionary in disc.targets:
			_tap_at(run, Vector2(target.x, target.y))
		check(disc.state == "done", "uma por uma")
		got = _touch_run(row[0], "pops")
		run = got[0]
		disc = got[1]
		# Só dois pontos por trecho: o dedo passa por cima, sem amostrar dentro da bolha.
		run.finger_down(Vector2(disc.targets[0].x - 90.0, disc.targets[0].y))
		run.step()
		for target: Dictionary in disc.targets:
			run.finger_move(Vector2(target.x, target.y))
			run.step()
		run.finger_up(Vector2.ZERO)
		run.step()
		check(disc.state == "done", "passando o dedo estoura todas")
		got = _touch_run(row[0], "pops")
		_wait(got[0], got[1])
		check(got[1].state == "missed", "bolhas erram por tempo")
	# Dedo que já estava na tela só conta depois de andar.
	var stale := _find(1, func(_r: Object, x: Dictionary) -> bool: return x.kind == "trick")
	var before: Dictionary = stale.discs.filter(func(x: Dictionary) -> bool: return x.state == "in")[0]
	stale.finger_down(Vector2(-150, 760))
	stale.step()
	var guard := 0
	while guard < 3000 and not stale.done:
		guard += 1
		stale.step()
		var taps: Array = stale.discs.filter(func(x: Dictionary) -> bool: return x.kind == "tap" and x.state == "in")
		if not taps.is_empty():
			check(taps[0].made == 0.0, "dedo parado não toca")
			break
	check(before.state != "done", "o disco de antes venceu")
	# Ensino: o anel (e o gato) esperam.
	for kind: String in TOUCH:
		var teach := _find(4, func(_r: Object, x: Dictionary) -> bool: return x.kind == kind and x.waiting, {"teach": [kind]})
		var taught: Dictionary = teach.discs.filter(func(x: Dictionary) -> bool: return x.kind == kind and x.state == "in")[0]
		for i in 400:
			teach.step()
		check(float(taught.left) == 1.0 and not taught.cross, "primeira vez de %s: anel parado" % kind)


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
	# Primeiro treino de todos: o primeiro desenho espera, o segundo é um toque, nada se repete e as três partes passam.
	var options := {"trick": "sit", "fresh": true, "first_ever": true, "teach": ["cat", "rub", "pops"]}
	var run: Object = motor.call("new_run", motor.call("plan", "lesson", 1, 4, options))
	for i in 1200:
		run.step()
	check(run.card == 0 and run.results[0] == -1, "o primeiro desenho espera a pessoa")
	var seen := _watch_lesson(run)
	check(seen.kinds[0] == "trick" and seen.kinds[1] == "tap", "desenho e logo um toque: " + str(seen.kinds.slice(0, 4)))
	check(seen.parts == [0, 1, 2], "aquecer, treinar e turbo")
	check(not seen.butterfly and not seen.kinds.has("double") and not seen.kinds.has("stay"), "primeiro treino sem borboleta, par nem Fica")
	check(motor.call("paws", run.plan, run) == 3 and run.card >= 20, "sem errar, 3 estrelas (%d jogadas)" % run.card)
	# Variedade: em qualquer truque, desde o começo.
	for trick: String in ["sit", "paw", "lie_down"]:
		for seed_value in 6:
			run = motor.call("new_run", motor.call("plan", "lesson", 1 + seed_value % 4, 30 + seed_value,
					{"trick": trick, "tricks": ["sit", "paw", "lie_down"]}))
			seen = _watch_lesson(run)
			var early := {}
			for shape: String in seen.shapes.slice(0, 5):
				early[shape] = true
			check(early.size() >= 4, "%s: quatro desenhos diferentes nos cinco primeiros %s" % [trick, str(seen.shapes.slice(0, 5))])
			for i in range(1, seen.shapes.size()):
				check(seen.shapes[i] != seen.shapes[i - 1], "nunca o mesmo desenho seguido")
			check(seen.longest <= 2, "no máximo dois desenhos seguidos sem outra jogada (%d)" % seen.longest)
	# Quem não encosta: o relógio acaba e fica com 1 estrela.
	run = round_bot.call("run", motor.call("plan", "lesson", 2, 7, {"trick": "sit"}), false)
	check(run.done and run.score == 0 and run.tick < 60 * 60 and motor.call("paws", run.plan, run) == 1, "sem encostar acaba em menos de um minuto")


## Joga com o dedo perfeito e anota o que apareceu.
func _watch_lesson(run: Object) -> Dictionary:
	var seen := {"kinds": [], "shapes": [], "parts": [], "butterfly": false, "longest": 0}
	var known := {}
	var plain := 0
	var at := 0
	while not run.done and at < 20000:
		at += 1
		if not seen.parts.has(run.act):
			seen.parts.append(run.act)
		seen.butterfly = seen.butterfly or run.butterfly.on
		var live: Array = run.discs.filter(func(x: Dictionary) -> bool: return x.state == "in" or x.state == "live")
		for disc: Dictionary in live:
			if known.has(disc.id):
				continue
			known[disc.id] = true
			seen.kinds.append(str(disc.kind))
			if str(disc.kind) in ["trick", "gold"]:
				seen.shapes.append(str(disc.gesture))
				plain += 1
			else:
				plain = 0
			seen.longest = maxi(seen.longest, plain)
		if live.is_empty():
			run.step()
		elif str(live[0].kind) in ["tap", "cat", "rub", "pops"]:
			round_bot.call("touch", run, live[0])
			for i in 6:
				run.step()
		elif live[0].kind == "stay" or live[0].locked != "":
			run.step()
		else:
			_swipe(run, _trace(live[0]))
		run.events.clear()
	return seen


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
