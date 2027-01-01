class_name CookPlay
extends RefCounted
## Motor puro do Cozinhar junto v3 "Capricha, chef!" (docs/plans/cozinha/JUNTO_V3_JOGO.md): Picar, Mexer e Montar em passo
## fixo, sem nós. Mundo virtual de 360 de largura e `h` de altura; a tela e o robô usam a MESMA `Run`: `step(dt)`,
## `press/move/release(ponto)`, os eventos para a tela (`take_events`), `fraction()` e `stars()`. Números em `data/cook_play.json`.

const CONFIG := "res://data/cook_play.json"
const STEP := 1.0 / 120.0

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
		if parsed is Dictionary:
			_data = parsed
	return _data


static func text(key: String) -> String:
	return str(data().text.get(key, key))


static func ingredient(item: String) -> Dictionary:
	var table: Dictionary = data().ingredients
	return table.get(item, data().default_ingredient)


## Desenho do prato pelo tipo (`dishes.json → types`): papinha = carinha, sopinha = ossinho, o resto = patinha.
static func design_for(dish_type: String) -> String:
	var table: Dictionary = data().designs
	return str(table.get(dish_type, table["default"]))


static func design(id: String) -> Dictionary:
	return data().design_defs.get(id, data().design_defs.paw)


static func design_slots(id: String, level: int) -> Array:
	var result: Array = []
	for slot: Dictionary in design(id).slots:
		if level >= int(slot.get("min", 1)) and level <= int(slot.get("max", 9)):
			result.append(slot)
	return result


## Contorno do creme (unidades "de desenho", já com a perspectiva), um ponto a cada `gap`.
static func design_path(id: String, gap: float = 2.0) -> PackedVector2Array:
	var def := design(id)
	var at := Vector2(float(def.start[0]), float(def.start[1]))
	var raw := PackedVector2Array([at])
	for c: Array in def.curves:
		var c1 := Vector2(float(c[0]), float(c[1]))
		var c2 := Vector2(float(c[2]), float(c[3]))
		var end := Vector2(float(c[4]), float(c[5]))
		for i in range(1, 41):
			raw.append(at.bezier_interpolate(c1, c2, end, i / 40.0))
		at = end
	var x_scale := float(def.get("x_scale", 1.0))
	var out := PackedVector2Array([Vector2(raw[0].x * x_scale, raw[0].y)])
	var acc := 0.0
	for i in range(1, raw.size()):
		var a := Vector2(raw[i - 1].x * x_scale, raw[i - 1].y)
		var b := Vector2(raw[i].x * x_scale, raw[i].y)
		var d := a.distance_to(b)
		while acc + d >= gap:
			a = a.move_toward(b, gap - acc)
			out.append(a)
			d = a.distance_to(b)
			acc = 0.0
		acc += d
	return out


static func combo_mult(combo: int) -> float:
	for row: Array in data().combos:
		if combo >= int(row[0]):
			return float(row[1])
	return 1.0


## Um erro desce UM degrau do multiplicador.
static func combo_drop(combo: int) -> int:
	var mins: Array = (data().combos as Array).map(func(row: Array) -> int: return int(row[0]))
	for i in mins.size():
		if combo >= int(mins[i]):
			return int(mins[i + 1]) if i + 1 < mins.size() else 0
	return 0


static func gain(q: int, weight: int, combo: int) -> float:
	var points: Dictionary = data().points
	var base := float([points.weak, points.good, points.perfect][q])
	return base * combo_mult(combo) * weight


static func by_level(pair: Array, level: int) -> float:
	return lerpf(float(pair[0]), float(pair[1]), float(level - 1) / 8.0)


static func star_cuts(level: int) -> Dictionary:
	var s: Dictionary = data().stars
	return {"first": float(s.first), "second": by_level(s.second, level), "third": by_level(s.third, level)}


static func stars_for(fraction_value: float, level: int) -> int:
	var cuts := star_cuts(level)
	return 1 + int(fraction_value >= float(cuts.second) - 1e-9) + int(fraction_value >= float(cuts.third) - 1e-9)


## `items`: ids de item (repetidos entram uma vez). `options`: {h, scale (folga), design, seen {gesto: true}, seed}.
static func new_run(items: Array, level: int, options: Dictionary = {}) -> Run:
	return Run.new(items, level, options)


class Run extends RefCounted:
	var d: Dictionary
	var level := 1
	var scale := 1.0
	var h := 780.0
	var design := "paw"
	var seen: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	var events: Array[Dictionary] = []

	var stage := 0
	var clock := 0.0
	var time := 0.0
	var trans := 0.0
	var word_t := 0.0
	var done := false
	## A demonstração do "?" (ou a ajuda da primeira vez) para o relógio até a pessoa começar.
	var demo := false

	var score := 0.0
	var combo := 0
	var mult := 1.0
	var max_total := 1.0
	var max_by: Array[float] = [0.0, 0.0, 0.0]
	var by: Array[float] = [0.0, 0.0, 0.0]
	var counts: Array[int] = [0, 0, 0]
	var weak_streak := 0
	var idle := 0.0

	var finger := Vector2.ZERO
	var down := false

	# --- Picar
	var ings: Array[Dictionary] = []
	var at := 0
	var hit := 0
	var ring_t := 0.0
	var out := 0.0
	var inn := 1.0
	var stroke: Dictionary = {}
	var anim := 0.0
	var open_anim := 0.0
	var fill := 0.0
	var pouring := false
	var scrub := 0.0
	var cleared: Array[bool] = [false, false]
	var pull := 0.0
	var wobble := 0.0
	var ready_latch := false

	# --- Mexer
	var stir_t := 0.0
	var w := 0.0
	var swirl := 0.0
	var ang := -0.6
	var rad := 0.55
	var speed_n := 0.0
	var sgn := 1
	var turns: Array = []
	var last_p := Vector2.INF
	var last_h := INF
	var clk := 0.0
	var away := 0.0
	var win := 0.0
	var win_green := 0.0
	var win_sum := 0.0
	var win_n := 0
	var nwin := 0
	var dir := 0
	var switches: Array[float] = []
	var turn: Dictionary = {}
	var started := false
	var warm := 0.0
	var stir_ended := false
	var end_t := 0.0
	var wrong := 0.0

	# --- Montar
	var pstep := "pour"
	var level_fill := 0.0
	var piece := 0
	var fall: Dictionary = {}
	var wait := 0.0
	var swing_t := 0.0
	var dim := 0.0
	var slots: Array = []
	var path: PackedVector2Array
	var cream: Array = []          # traços: Array de Vector3 (x, y plano, largura)
	var cream_rev := 0
	var pieces: Array[Dictionary] = []
	var extras: Array[Dictionary] = []
	var nozzle := Vector2.ZERO
	var path_at := 0
	var dev: Array = [[0.0, 0.0], [0.0, 0.0]]
	var dev_avg: Array[float] = []
	var halves := 0
	var touch := Vector2.INF
	var cream_idle := 0.0
	var width := 9.5
	var last_at := 0.0
	var load_t := 0.0
	var open_t := 0.0
	var open_pos := Vector2.ZERO
	var pres := 0.0
	var after_cream := false
	var age := 0.0
	var gold_ang := 0.0

	func _init(items: Array, level_value: int, options: Dictionary) -> void:
		d = CookPlay.data()
		level = clampi(level_value, 1, 9)
		h = float(options.get("h", 780.0))
		scale = maxf(1.0, float(options.get("scale", 1.0)))
		design = str(options.get("design", "paw"))
		seen = (options.get("seen", {}) as Dictionary).duplicate()
		rng.seed = int(options.get("seed", randi()))
		for item: Variant in items:
			var id := str(item)
			if ings.any(func(e: Dictionary) -> bool: return str(e.item) == id):
				continue
			var def := CookPlay.ingredient(id).duplicate()
			def["item"] = id
			ings.append(def)
		if ings.is_empty():
			var def := CookPlay.ingredient("carrot").duplicate()
			def["item"] = "carrot"
			ings.append(def)
		slots = CookPlay.design_slots(design, level)
		path = CookPlay.design_path(design)
		_plan_max()
		_enter_stage(0)

	## Máximo do prato: os acertos possíveis, na ordem, todos perfeitos.
	func _plan_max() -> void:
		var list: Array = []
		for ing: Dictionary in ings:
			for i in int(ing.hits):
				list.append([0, 1])
		var s: Dictionary = d.stir
		var n := roundi(float(s.time) / float(s.window))
		for i in n + _tier(s.switches):
			list.append([1, 1])
		list.append_array([[2, 1], [2, 1], [2, 1]])   # despejo e as duas metades do creme
		for i in slots.size():
			list.append([2, int(d.gold_weight) if i == slots.size() - 1 else 1])
		var c := 0
		var total := 0.0
		for row: Array in list:
			c += 1
			var p := CookPlay.gain(2, int(row[1]), c)
			total += p
			max_by[int(row[0])] += p
		max_total = total

	func _tier(table: Dictionary) -> int:
		return int(table["9" if level >= 9 else ("5" if level >= 5 else "1")])

	# --- Consultas -------------------------------------------------------------

	func fraction() -> float:
		return clampf(score / max_total, 0.0, 1.0)

	func stars() -> int:
		return CookPlay.stars_for(fraction(), level)

	func cuts() -> Dictionary:
		return CookPlay.star_cuts(level)

	## Onde o preenchimento fica na barra das 3 estrelas (cada estrela num terço).
	func bar_pos(f: float) -> float:
		var c := cuts()
		var k: Array = [0.0, float(c.first), float(c.second), float(c.third)]
		for i in 3:
			if f < float(k[i + 1]):
				return (i + (f - float(k[i])) / (float(k[i + 1]) - float(k[i]))) / 3.0
		return 1.0

	func part(stage_index: int) -> float:
		return clampf(by[stage_index] / maxf(1.0, max_by[stage_index]), 0.0, 1.0)

	func ing() -> Dictionary:
		return ings[mini(at, ings.size() - 1)]

	## Gesto que a pessoa precisa fazer agora ("" enquanto a tela anima).
	func gesture() -> String:
		if done or trans > 0.0:
			return ""
		if stage == 0:
			if inn > 0.0 or out > 0.0:
				return ""
			var g := str(ing().gesture)
			if g == "egg" and hit == 2:
				return "pull"
			if g == "pumpkin" and hit > 0:
				return "seeds"
			return g
		if stage == 1:
			if stir_ended or end_t < 0.0:
				return ""
			return "turn" if not turn.is_empty() else "stir"
		match pstep:
			"pour": return "pour"
			"cream": return "cream"
			"drop": return "drop" if fall.is_empty() else ""
		return ""

	## Primeira vez do gesto: o tempo para até a pessoa fazer.
	func frozen() -> bool:
		var g := gesture()
		return g != "" and not seen.has(g)

	func is_timed() -> bool:
		return gesture() in ["slice", "egg", "pumpkin"]

	## Hora certa (placa verde).
	func go() -> bool:
		match gesture():
			"slice", "egg", "pumpkin":
				return ready_latch and not frozen()
			"hold":
				return pouring and fill >= float(d.hold.target) - float(d.hold.band) * scale
			"pour":
				return pouring and level_fill >= float(d.plate.pour_target) - float(d.plate.pour_band) * scale
			"turn":
				return true
			"drop":
				return aligned()
		return false

	func ring_p() -> float:
		if frozen():
			return 0.82
		return ring_t / CookPlay.by_level(d.chop.ring, level)

	func counter() -> float:
		return 332.0 - (780.0 - h) * 0.6 if h <= 780.0 else 332.0 + (h - 780.0) * 0.3

	# Picar ---

	func chop_y() -> float:
		return counter() + clampf((h - counter()) * 0.4, 146.0, 174.0)

	func strip() -> Dictionary:
		var hits := int(ing().hits)
		var def: Dictionary = d.strips[str(hits)] if d.strips.has(str(hits)) else d.strips["4"]
		return def

	func line_x(k: int) -> float:
		var def := strip()
		var list: Array = def.cuts
		return float(def.x0) + float(def.w) * float(list[clampi(k, 0, list.size() - 1)])

	func cup_rect() -> Rect2:
		return Rect2(196.0 - 89.0, chop_y() + 14.0 - 73.0, 178.0, 146.0)

	# Mexer ---

	func pot() -> Dictionary:
		var size: Array = d.art.pot
		var ratio := float(size[1]) / float(size[0])
		var avail := h - counter()
		var pw := minf(344.0, (avail - 76.0) / (ratio + 0.24))  # em cima o medidor, embaixo a frente do fogão
		var ph := pw * ratio
		var top := counter() + clampf(76.0 + (avail - 76.0 - pw * (ratio + 0.24)) * 0.4, 76.0, 104.0)
		return {"x": 180.0 - pw * 0.5, "y": top, "w": pw, "h": ph, "cx": 180.0, "cy": top + ph * 0.425, "rx": pw * 0.367, "ry": ph * 0.315}

	func green() -> Vector2:
		var s: Dictionary = d.stir
		var lo := CookPlay.by_level([s.green[0][0], s.green[1][0]], level) / scale
		var hi := CookPlay.by_level([s.green[0][1], s.green[1][1]], level) * scale
		return Vector2(lo, hi)

	func spoon() -> Vector2:
		var q := pot()
		return Vector2(float(q.cx) + cos(ang) * float(q.rx) * rad, float(q.cy) + sin(ang) * float(q.ry) * rad)

	# Montar ---

	func pinch_y() -> float:
		return counter() + 92.0

	func bowl() -> Dictionary:
		var size: Array = d.art.bowl
		var ratio := float(size[1]) / float(size[0])
		var y := counter() + 134.0
		var bw := clampf((h - 86.0 - y) / ratio, 220.0, 316.0)
		var bh := bw * ratio
		return {"x": 180.0 - bw * 0.5, "y": y, "w": bw, "h": bh, "k": bw / 344.0, "cx": 180.0 + bw * 0.008, "cy": y + bh * 0.385, "tray_bottom": y + bh * 1.1}

	func turn_pos(fx: float, fy: float, a: float) -> Vector2:
		return Vector2(fx * cos(a) - fy * sin(a), (fx * sin(a) + fy * cos(a)) * float(d.plate.squash))

	func piece_size(slot: Dictionary) -> Vector2:
		var art: Array = d.art[str(slot.img)]
		var ph := float(slot.h)
		return Vector2(ph * float(art[0]) / float(art[1]), ph)

	func swing_period() -> float:
		return CookPlay.by_level(d.plate.swing, level)

	func pinch_x() -> float:
		if not seen.has("drop"):
			return target().x      # a primeira peça espera bem em cima do lugar e cai sempre certinha
		return 180.0 + cos(swing_t * TAU / swing_period()) * float(d.plate.swing_amp)

	## Lugar da peça atual na tela.
	func target() -> Vector2:
		var q := bowl()
		var slot: Dictionary = slots[mini(piece, slots.size() - 1)]
		var t := turn_pos(float(slot.x), float(slot.y) / float(d.plate.squash), 0.0)
		return Vector2(float(q.cx) + t.x * float(q.k), float(q.cy) + t.y * float(q.k))

	func gold() -> bool:
		return stage == 2 and pstep == "drop" and piece == slots.size() - 1

	func ready_to_drop() -> bool:
		return stage == 2 and pstep == "drop" and fall.is_empty() and load_t <= 0.0

	func aligned() -> bool:
		return ready_to_drop() and absf(pinch_x() - target().x) / float(bowl().k) <= float(d.plate.perfect) * scale

	func pour_zone() -> int:
		var p: Dictionary = d.plate
		if level_fill < float(p.pour_target) - float(p.pour_band) * scale:
			return 0
		return 1 if level_fill <= float(p.pour_target) + float(p.pour_band) * scale else 2

	func path_point(i: float) -> Vector2:
		var q := bowl()
		var p := path[clampi(roundi(i), 0, path.size() - 1)]
		return Vector2(float(q.cx) + p.x * float(q.k), float(q.cy) + p.y * float(q.k))

	func nozzle_point() -> Vector2:
		var q := bowl()
		return Vector2(float(q.cx) + nozzle.x * float(q.k), float(q.cy) + nozzle.y * float(q.k))

	func progress() -> float:
		return float(path_at) / float(path.size() - 1)

	# --- Entrada ---------------------------------------------------------------

	func start_demo() -> void:
		if not done and gesture() != "":
			demo = true
			down = false
			stroke = {}
			pouring = false

	func press(p: Vector2) -> void:
		finger = p
		down = true
		idle = 0.0
		if done or trans > 0.0:
			return
		if demo:
			demo = false
			if stage == 2 and pstep == "drop":
				return   # o toque só fecha a demonstração: soltar a peça é o próximo
		match stage:
			0: _chop_press(p)
			1:
				last_p = Vector2.INF
				last_h = INF
			2: _plate_press(p)

	func move(p: Vector2) -> void:
		if not down:
			return
		finger = p
		idle = 0.0
		if done or trans > 0.0 or demo:
			return
		match stage:
			0: _chop_move(p)
			2: _plate_move(p)

	func release(p: Vector2 = Vector2.INF) -> void:
		if not down:
			return
		if p != Vector2.INF:
			finger = p
		down = false
		if done or trans > 0.0 or demo:
			pouring = false
			return
		match stage:
			0:
				if str(ing().gesture) == "hold":
					_release_hold()
				stroke = {}
				pull = 0.0
			1:
				last_p = Vector2.INF
				last_h = INF
			2:
				if pstep == "pour":
					_end_pour()
				touch = Vector2.INF

	## Solta sem julgar (pausa, janela mudando).
	func drop_finger() -> void:
		down = false
		pouring = false
		stroke = {}
		touch = Vector2.INF
		last_p = Vector2.INF
		last_h = INF
		pull = 0.0

	func take_events() -> Array[Dictionary]:
		var result := events
		events = []
		return result

	func _emit(kind: String, extra: Dictionary = {}) -> void:
		extra["e"] = kind
		events.append(extra)

	func see(key: String) -> void:
		if key != "" and not seen.has(key):
			seen[key] = true
			_emit("seen", {"key": key})

	# --- Pontos ----------------------------------------------------------------

	func judge(q: int, pos: Vector2, word: String = "", weight: int = 1) -> void:
		var f0 := fraction()
		combo = combo + 1 if q > 0 else CookPlay.combo_drop(combo)
		var pts := CookPlay.gain(q, weight, combo)
		score = minf(max_total, score + pts)
		by[stage] += pts
		counts[q] += 1
		weak_streak = weak_streak + 1 if q == 0 else 0
		var f1 := fraction()
		var c := cuts()
		var list: Array = [c.first, c.second, c.third]
		for i in 3:
			if f0 < float(list[i]) and f1 >= float(list[i]) - 1e-9:
				_emit("star", {"i": i})
		var label := word
		if label == "":
			label = CookPlay.text(["weak", "good", "perfect"][q])
		_emit("judge", {"q": q, "pos": pos, "word": label, "combo": combo})
		var m := CookPlay.combo_mult(combo)
		if m > mult:
			_emit("mult")
		mult = m

	# --- Passo -----------------------------------------------------------------

	func step(dt: float) -> void:
		if done:
			return
		clock += dt
		if demo:
			return
		time += dt
		idle += dt
		if word_t > 0.0:
			word_t -= dt
		if trans > 0.0:
			trans -= dt
			return
		match stage:
			0: _chop_step(dt)
			1: _stir_step(dt)
			2: _plate_step(dt)

	func _enter_stage(i: int) -> void:
		stage = i
		trans = float(d.trans)
		word_t = float(d.word)
		down = false
		stroke = {}
		idle = 0.0
		weak_streak = 0
		demo = false
		match i:
			1: _make_stir()
			2: _make_plate()
		_emit("stage", {"i": i})

	func finish() -> void:
		done = true
		_emit("done")

	# --- Etapa 1: picar ---------------------------------------------------------

	func _quality() -> int:
		if frozen():
			return 2
		var c: Dictionary = d.chop
		var total := CookPlay.by_level(c.ring, level)
		var p := ring_t / total
		return 2 if p >= float(c.perfect_from) / scale and ring_t <= total + float(c.grace) * scale else 1

	func _calm() -> int:
		return 2 if frozen() or ring_t <= CookPlay.by_level(d.chop.ring, level) * float(d.chop.calm) * scale else 1

	func _chop_hit(q: int, pos: Vector2, word: String = "") -> void:
		see(gesture_now)
		judge(q, pos, word)
		hit += 1
		ring_t = 0.0
		ready_latch = false
		anim = 1.0
		if hit >= int(ing().hits):
			out = 0.0001

	## Gesto no momento do acerto (o `gesture()` muda depois do acerto).
	var gesture_now := ""

	func _next_ingredient() -> void:
		_emit("next", {"index": at})
		at += 1
		if at >= ings.size():
			at = ings.size() - 1
			_enter_stage(1)
			return
		hit = 0
		ring_t = 0.0
		out = 0.0
		inn = 1.0
		stroke = {}
		fill = 0.0
		scrub = 0.0
		cleared = [false, false]
		open_anim = 0.0
		pouring = false
		pull = 0.0
		ready_latch = false
		down = false

	func _chop_step(dt: float) -> void:
		anim = maxf(0.0, anim - dt * 3.2)
		wobble = maxf(0.0, wobble - dt * 3.2)
		open_anim = maxf(0.0, open_anim - dt * 2.5)
		if inn > 0.0:
			inn = maxf(0.0, inn - dt / float(d.chop.swap))
			return
		if out > 0.0:
			out += dt
			if out > (0.8 if str(ing().gesture) == "egg" else 0.45):
				_next_ingredient()
			return
		if not frozen():
			ring_t += dt
		if is_timed() and not frozen() and ring_t >= CookPlay.by_level(d.chop.ring, level) * float(d.chop.perfect_from):
			ready_latch = true
		if str(ing().gesture) == "hold" and pouring:
			fill = minf(1.0, fill + float(d.hold.speed) * dt)
			_emit("grain")
			if fill >= 1.0:
				_release_hold()

	func _release_hold() -> void:
		if not pouring:
			return
		pouring = false
		var o: Dictionary = d.hold
		var diff := fill - float(o.target)
		if diff < -float(o.band) * scale:
			return                       # cedo demais: pode segurar de novo
		var q := 2 if absf(diff) <= float(o.perfect) * scale else (1 if absf(diff) <= float(o.band) * scale else 0)
		see("hold")
		var at_pos := Vector2(180.0, chop_y() - 112.0)
		judge(q, at_pos, "" if q else CookPlay.text("passed"))
		judge(q, at_pos, "" if q else CookPlay.text("passed"))
		hit = 2
		out = 0.0001

	func _chop_press(p: Vector2) -> void:
		if inn > 0.0 or out > 0.0 or p.y < counter() - 30.0:
			return
		stroke = {"ax": p.x, "ay": p.y, "lx": p.x, "ly": p.y, "dir": 0, "used": false}
		var g := str(ing().gesture)
		var cy := chop_y()
		gesture_now = gesture()
		if g == "hold":
			pouring = true
			return
		if g == "egg":
			if hit < 2:
				var q := _quality()
				wobble = 1.0
				_emit("tap", {"pos": Vector2(180.0, cy)})
				_chop_hit(q, Vector2(180.0, cy - 108.0))
			else:
				stroke["egg"] = p
		if g == "pumpkin" and hit > 0:
			_seed(p)

	func _seed(p: Vector2) -> void:
		var cy := chop_y()
		for k in 2:
			var x := 259.0 if k else 100.0
			if not cleared[k] and p.distance_to(Vector2(x, cy + 8.0)) < 46.0:
				cleared[k] = true
				_emit("seeds", {"pos": Vector2(x, cy)})
				gesture_now = "seeds"
				_chop_hit(_calm(), Vector2(x, cy - 100.0))
				return

	func _chop_move(p: Vector2) -> void:
		if inn > 0.0 or out > 0.0 or stroke.is_empty():
			return
		var g := str(ing().gesture)
		var cy := chop_y()
		var px := float(stroke.lx)
		var py := float(stroke.ly)
		stroke.lx = p.x
		stroke.ly = p.y
		if g == "egg":
			if hit == 2 and stroke.has("egg"):
				var origin: Vector2 = stroke.egg
				var drag := float(d.chop.egg_drag) / scale
				var reach := maxf(absf(p.x - origin.x), p.y - origin.y)
				pull = clampf(reach / drag, 0.0, 1.0)
				if reach >= drag:
					stroke.erase("egg")
					open_anim = 1.0
					_emit("egg_open", {"pos": Vector2(180.0, cy)})
					gesture_now = "pull"
					_chop_hit(_calm(), Vector2(180.0, cy - 108.0))
			return
		if g == "corn":
			_scrub(p, p.x - px)
			return
		if g == "hold":
			return
		if g == "pumpkin" and hit > 0:
			_seed(p)
			return
		# Cortes: cada trecho vertical contínuo conta uma vez.
		var dy := p.y - py
		if dy != 0.0:
			var dir_y := 1 if dy > 0.0 else -1
			if int(stroke.dir) != 0 and dir_y != int(stroke.dir):
				stroke.ax = px
				stroke.ay = py
				stroke.used = false
			stroke.dir = dir_y
		if bool(stroke.used):
			return
		var need := float(d.chop.long_swipe) if g == "pumpkin" else float(d.chop.swipe_min)
		var top := minf(float(stroke.ay), p.y)
		var bot := maxf(float(stroke.ay), p.y)
		if bot - top < need or top > cy - 4.0 or bot < cy + 4.0:
			return
		var k := (cy - float(stroke.ay)) / (p.y - float(stroke.ay))
		var x := float(stroke.ax) + (p.x - float(stroke.ax)) * k
		var tol := CookPlay.by_level(d.chop.tol, level) * scale
		gesture_now = gesture()
		if g == "pumpkin":
			if absf(x - 180.0) > 80.0:
				return
			stroke.used = true
			var good := absf(x - 180.0) <= tol + 12.0
			open_anim = 1.0
			_emit("cut", {"pos": Vector2(180.0, cy)})
			_chop_hit(_quality() if good else 0, Vector2(180.0, cy - 108.0), "" if good else CookPlay.text("crooked"))
			return
		var def := strip()
		var lx := line_x(hit)
		if x < float(def.x0) - 10.0 or x > float(def.x0) + float(def.w) + 10.0:
			return
		stroke.used = true
		var ok := absf(x - lx) <= tol
		_emit("cut", {"pos": Vector2(lx, cy)})
		_chop_hit(_quality() if ok else 0, Vector2(lx + 20.0, cy - 92.0), "" if ok else CookPlay.text("crooked"))

	func _scrub(p: Vector2, dx: float) -> void:
		var cy := chop_y()
		if absf(p.y - cy) > 72.0 or p.x < 40.0 or p.x > 340.0 or hit >= 4:
			return
		scrub += minf(40.0, absf(dx))
		_emit("kernel", {"pos": Vector2(p.x, cy)})
		if scrub >= float(d.chop.corn_dist) / scale:
			scrub = 0.0
			gesture_now = "corn"
			_chop_hit(_calm(), Vector2(p.x, cy - 100.0))

	# --- Etapa 2: mexer ---------------------------------------------------------

	func _make_stir() -> void:
		var c: Dictionary = d.stir
		var ns := _tier(c.switches)
		switches.clear()
		for i in ns:
			switches.append((float(c.time) - 1.0) * (i + 1) / (ns + 1) + rng.randf_range(-0.6, 0.6))
		started = seen.has("stir")
		turn = {}

	func _stir_step(dt: float) -> void:
		var c: Dictionary = d.stir
		var q := pot()
		clk += dt
		var active := down and finger.y > counter() - 20.0
		if active:
			away = 0.0
			if last_p == Vector2.INF:
				last_p = finger
			var m := finger - last_p
			if m.length() >= 5.0:
				var heading := m.angle()
				if last_h != INF:
					var diff := wrapf(heading - last_h, -PI, PI)
					if absf(diff) < 2.2:
						turns.append([clk, diff])
				last_h = heading
				last_p = finger
		else:
			away += dt
		while not turns.is_empty() and clk - float(turns[0][0]) > float(c.turn_window):
			turns.pop_front()
		var raw := 0.0
		for t: Array in turns:
			raw += float(t[1])
		raw /= clampf(clk - float(turns[0][0]), 0.35, float(c.turn_window)) if not turns.is_empty() else 1.0
		if dir != 0:
			sgn = dir
		elif absf(raw) > 1.5:
			sgn = int(signf(raw))
		wrong = wrong + dt if active and dir != 0 and turn.is_empty() and raw * dir < -2.0 else 0.0
		var want := maxf(0.0, raw * dir) if dir != 0 else absf(raw)
		if turn.is_empty():
			if active:
				speed_n += (minf(want, 20.0) - speed_n) * (1.0 - exp(-dt / float(c.rise if want > speed_n else c.fall)))
			elif away > float(c.coast_hold):
				speed_n *= exp(-dt / float(c.coast))
			w = speed_n * sgn
		else:
			w += ((clampf(raw, -9.0, 9.0) if active else 0.0) - w) * minf(1.0, dt * 6.0)
		# A colher segue o dedo dentro da panela; no embalo continua girando sozinha.
		var fx := (finger.x - float(q.cx)) / float(q.rx)
		var fy := (finger.y - float(q.cy)) / float(q.ry)
		var fr := Vector2(fx, fy).length()
		if active and fr < 1.25:
			ang = atan2(fy, fx)
			rad = minf(fr, 0.9)
		else:
			ang += w * dt
			rad += (0.55 - rad) * minf(1.0, dt * 4.0)
		swirl += clampf(w, -12.0, 12.0) * dt * 0.55
		if stir_ended:
			end_t += dt
			if end_t > 0.7:
				stir_ended = false
				end_t = -99.0
				_enter_stage(2)
			return
		if end_t < 0.0:
			return
		var g := green()
		var sp := speed_n
		var ok := sp >= g.x and sp <= g.y
		if not started:                       # primeira vez: relógio parado até girar de verdade
			if sp > 2.0:
				warm += dt
			if warm > 0.45:
				started = true
				see("stir")
			return
		if not turn.is_empty():               # relógio parado até girar mesmo para o outro lado
			turn.t = float(turn.t) + dt
			if active:
				turn.p = float(turn.p) + maxf(0.0, minf(raw * dir, 9.0)) * dt / (TAU * float(c.turn_need) / scale)
			if float(turn.p) >= 1.0:
				var fast: bool = float(turn.t) <= float(c.turn_fast) * scale
				turn = {}
				speed_n = clampf(raw * dir, g.x + 0.8, g.y - 1.5)
				see("turn")
				_emit("turned")
				judge(2 if fast else 1, Vector2(180.0, float(q.cy) - float(q.ry) * 0.45), CookPlay.text("turned") if fast else "")
			return
		_emit("stir", {"ok": ok})
		stir_t += dt
		win += dt
		if ok:
			win_green += dt
		win_sum += sp
		win_n += 1
		var windows := roundi(float(c.time) / float(c.window))
		if not switches.is_empty() and stir_t >= switches[0]:
			switches.pop_front()
			dir = -sgn
			turn = {"t": 0.0, "p": 0.0}
			turns.clear()
			last_h = INF
			_emit("turn")
			return
		if win >= float(c.window) - 1e-6 and nwin < windows:
			var frac := win_green / float(c.window)
			var avg := win_sum / maxf(1.0, float(win_n))
			var r := 2 if frac >= float(c.perfect_frac) else (1 if frac >= float(c.good_frac) else 0)
			var word := ""
			if r == 0:
				word = CookPlay.text("faster" if avg < (g.x + g.y) * 0.5 else "slower")
			judge(r, Vector2(180.0, float(q.cy) - float(q.ry) * 0.45), word)
			nwin += 1
			win -= float(c.window)
			win_green = 0.0
			win_sum = 0.0
			win_n = 0
		if nwin >= windows:
			stir_ended = true
			end_t = 0.0

	func soon_turn() -> bool:
		return turn.is_empty() and not switches.is_empty() and switches[0] - stir_t < float(d.stir.soon) and started

	# --- Etapa 3: montar --------------------------------------------------------

	func _make_plate() -> void:
		pstep = "pour"
		level_fill = 0.0
		nozzle = path[0]
		width = float(d.plate.cream.width)

	func _load_piece() -> void:
		var p: Dictionary = d.plate
		pstep = "drop"
		load_t = float(p.load)
		# O momento em que a pinça passa exatamente em cima do lugar, na mesma conta de `pinch_x`.
		var th := acos(clampf((target().x - 180.0) / float(p.swing_amp), -0.98, 0.98))
		swing_t = th * swing_period() / TAU - float(p.load) - rng.randf_range(float(p.lead[0]), float(p.lead[1]))
		if not seen.has("drop"):
			swing_t = th * swing_period() / TAU      # primeira vez: a pinça espera em cima do lugar

	func _end_pour() -> void:
		if not pouring:
			return
		pouring = false
		var p: Dictionary = d.plate
		var diff := level_fill - float(p.pour_target)
		if diff < -float(p.pour_band) * scale:
			return
		var q := 2 if absf(diff) <= float(p.pour_perfect) * scale else (1 if absf(diff) <= float(p.pour_band) * scale else 0)
		if q:
			see("pour")
		judge(q, Vector2(180.0, float(bowl().y) - 10.0), "" if q else CookPlay.text("full"))
		if not q:
			_emit("spill")
		pstep = "pause"
		wait = 0.4

	func _judge_half() -> void:
		var i := halves
		halves += 1
		var sum := float(dev[i][0])
		var n := float(dev[i][1])
		var dv := sum / n if n > 0.0 else 99.0
		var k: Dictionary = d.plate.cream
		var q := 2 if dv <= CookPlay.by_level(k.perfect, level) * scale else (1 if dv <= CookPlay.by_level(k.good, level) * scale else 0)
		judge(q, nozzle_point() + Vector2(0, -46), "" if q else CookPlay.text("crooked"))
		dev_avg.append(snappedf(dv, 0.01))
		if q:
			see("cream")

	func _move_nozzle(delta: Vector2) -> void:
		var p: Dictionary = d.plate
		var k: Dictionary = p.cream
		var q := bowl()
		var sq := float(p.squash)
		var n := maxi(1, ceili(delta.length() / 3.0))
		var last_index := path.size() - 1
		for s in n:
			if pstep != "cream":
				return
			var next := nozzle + delta / float(n) / float(q.k)
			var rx := float(p.surface[0])
			var ry := float(p.surface[1])
			var e := Vector2(next.x / (rx - 4.0), next.y / (ry - 3.0)).length()
			if e > 1.0:
				next /= e
			var moved := next.distance_to(nozzle)
			nozzle = next
			# Avanço pelo ponto mais próximo à frente (só um pedaço curto).
			var best := INF
			var bj := path_at
			for j in range(path_at, mini(last_index, path_at + int(k.ahead)) + 1):
				var dist := path[j].distance_to(nozzle)
				if dist < best:
					best = dist
					bj = j
			if moved > 0.0:                    # desvio do traço, pesado pela distância andada
				var near := best
				for j in range(maxi(0, path_at - 20), path_at):
					near = minf(near, path[j].distance_to(nozzle))
				var half := 0 if path_at < path.size() / 2 else 1
				dev[half][0] = float(dev[half][0]) + minf(30.0, near * float(q.k)) * moved
				dev[half][1] = float(dev[half][1]) + moved
			if best <= float(k.capture) and bj > path_at:
				path_at = bj
				cream_idle = 0.0
			if not cream.is_empty():
				var line: Array = cream.back()
				var lp: Vector3 = line.back()
				var flat := Vector2(nozzle.x, nozzle.y / sq)
				var total := 0
				for other: Array in cream:
					total += other.size()
				if moved > 0.0 and flat.distance_to(Vector2(lp.x, lp.y)) >= 2.4 and total < 1400:
					var dist := Vector2(nozzle.x - lp.x, nozzle.y - lp.y * sq).length()
					var speed := dist / maxf(1.0 / 60.0, clock - last_at)
					last_at = clock
					var base := float(k.width)
					width += (clampf(base * 1.24 - speed * 0.022, base * 0.8, base * 1.2) - width) * 0.25
					line.append(Vector3(flat.x, flat.y, width))
					cream_rev += 1
			if halves == 0 and path_at >= path.size() / 2:
				_judge_half()
			if path_at >= int(last_index * float(k.done)):
				_finish_cream()

	func _finish_cream() -> void:
		while halves < 2:
			_judge_half()
		# O chef arremata o finzinho.
		var sq := float(d.plate.squash)
		var offset := nozzle - path[path_at]
		if not cream.is_empty():
			var line: Array = cream.back()
			var j := path_at + 2
			while j < path.size():
				var k := 1.0 - float(j - path_at) / float(path.size() - path_at)
				line.append(Vector3(path[j].x + offset.x * k, (path[j].y + offset.y * k) / sq, width))
				j += 2
			cream_rev += 1
		pstep = "pause"
		wait = 0.3
		touch = Vector2.INF
		after_cream = true
		_emit("cream_done")

	func _drop() -> void:
		if not ready_to_drop():
			return
		fall = {"x": pinch_x(), "y": pinch_y(), "t": 0.0}
		see("drop")
		_emit("dropped")

	func _land() -> void:
		var p: Dictionary = d.plate
		var slot: Dictionary = slots[piece]
		var tg := target()
		var q := bowl()
		var k := float(q.k)
		var err := absf(float(fall.x) - tg.x) / k
		var r := 2 if err <= float(p.perfect) * scale else (1 if err <= float(p.good) * scale else 0)
		var last := piece == slots.size() - 1
		# Fica onde caiu, mas dentro da tigela.
		var dx := (float(fall.x) - float(q.cx)) / k
		var dy := (tg.y - float(q.cy)) / k
		var tx := (tg.x - float(q.cx)) / k
		var rx := float(p.surface[0])
		var ry := float(p.surface[1])
		var lim := maxf(absf(tx), rx * sqrt(maxf(0.0, 1.0 - pow(dy / ry, 2.0))) - piece_size(slot).x * 0.34)
		dx = tx if r == 2 and err < 2.0 else clampf(dx, -lim, lim)
		var tilt := (dx - tx) * 0.008 if r else (-0.42 if dx < tx else 0.42)
		pieces.append({"slot": slot, "x": dx, "y": dy, "tilt": tilt, "at": clock, "gold": last})
		var landed := Vector2(float(q.cx) + dx * k, tg.y)
		_emit("land", {"pos": landed, "q": r, "gold": last})
		judge(r, Vector2(float(fall.x), tg.y - 62.0), "" if r else CookPlay.text("crooked"), int(d.gold_weight) if last else 1)
		open_t = 0.22
		open_pos = Vector2(float(fall.x), tg.y - 6.0)
		fall = {}
		piece += 1
		if piece >= slots.size():
			pstep = "end"
			wait = float(p.after_last)
			var i := 0
			for e: Dictionary in CookPlay.design(design).extras:
				extras.append({"slot": e, "x": float(e.x), "y": float(e.y), "tilt": 0.0, "at": clock + 0.15 + i * 0.05, "gold": false})
				i += 1
		else:
			_load_piece()

	func present_time() -> float:
		var c: Dictionary = d.plate.present
		return float(c.down) + float(c.hold) + float(c.up) + float(c.end)

	func _end_present() -> void:
		pstep = "done"
		finish()

	func _plate_press(p: Vector2) -> void:
		match pstep:
			"present":
				_end_present()
			"cream":                          # arrasto relativo: encostar não move nada
				touch = p
				last_at = clock
				cream.append([Vector3(nozzle.x, nozzle.y / float(d.plate.squash), width)])
				cream_rev += 1
			"pour":
				if p.y >= counter() - 40.0:
					pouring = true
			"drop":
				_drop()

	func _plate_move(p: Vector2) -> void:
		if pstep != "cream" or touch == Vector2.INF:
			return
		var delta := (p - touch) * float(d.plate.cream.gain)
		touch = p
		if delta != Vector2.ZERO:
			_move_nozzle(delta)

	func _plate_step(dt: float) -> void:
		age += dt
		dim = clampf(dim + (dt if gold() else -dt) * 3.0, 0.0, 1.0)
		open_t = maxf(0.0, open_t - dt)
		var p: Dictionary = d.plate
		if pouring:
			level_fill = minf(1.0, level_fill + float(p.pour_speed) * dt)
			if level_fill >= 1.0:
				_end_pour()
			return
		match pstep:
			"cream":
				if not down:
					touch = Vector2.INF
				cream_idle += dt
			"pause":
				if not after_cream:
					level_fill += (float(p.pour_target) - level_fill) * minf(1.0, dt * 9.0)   # o chef acerta a altura
				wait -= dt
				if wait <= 0.0:
					if after_cream:
						_load_piece()
					else:
						pstep = "cream"
						cream_idle = 0.0
			"drop":
				if not fall.is_empty():
					fall.t = float(fall.t) + dt
					if float(fall.t) >= float(p.fall):
						_land()
				else:
					load_t = maxf(0.0, load_t - dt)
					if seen.has("drop"):
						swing_t += dt
			"end":
				wait -= dt
				if wait <= 0.0:
					pstep = "present"
					pres = 0.0
			"present":
				var a := pres
				var c: Dictionary = p.present
				pres += dt
				if a < float(c.down) and pres >= float(c.down):
					_emit("cloche_down")
				if a < float(c.down) + float(c.hold) and pres >= float(c.down) + float(c.hold):
					_emit("cloche_up")
				if pres >= present_time():
					_end_present()
