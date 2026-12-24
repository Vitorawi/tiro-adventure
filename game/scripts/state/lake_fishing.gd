class_name LakeFishing
extends RefCounted
## Motor puro da pesca v2 "A lagoa viva" (docs/plans/pesca_v2): plano por semente e pescaria em passo fixo (`Run`).
## Mundo em unidades `u` (px a 360 de largura): `x` de lado (-170..170), `y` 0 = superfície, positivo para baixo.
## Catálogo em `data/fishing.json`, números em `data/lake_fishing.json`. Sem estado global e sem tela: a tela, o
## robô e o `replay` usam a MESMA `Run`. Toda entrada é gravada no passo em que acontece.

const STEP := 1.0 / 60.0
const CONFIG := "res://data/lake_fishing.json"
const CATALOG := "res://data/fishing.json"
const MAX_STEPS := 36000
const BANDS := ["raso", "meio", "fundo"]
const HISTORY := 90  ## passos guardados do movimento da isca (1,5 s)

static var _data: Dictionary = {}
static var _catalog: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
		if parsed is Dictionary:
			_data = parsed
	return _data


static func catalog() -> Dictionary:
	if _catalog.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
		if parsed is Dictionary:
			_catalog = parsed
	return _catalog


static func level_cfg(level: int) -> Dictionary:
	var table: Array = data().levels
	return table[clampi(level, 1, table.size()) - 1]


static func feature(name: String, level: int) -> bool:
	return level >= int(data().features.get(name, 1))


static func class_index(f: float) -> int:
	var classes: Array = catalog().classes
	var index := 0
	for i in classes.size():
		if f >= float(classes[i].min):
			index = i
	return index


## Ficha do catálogo (peixe ou lenda) com o que o motor precisa.
static func species_def(id: String) -> Dictionary:
	var fish: Dictionary = catalog().fish
	if fish.has(id):
		return fish[id]
	var legend: Dictionary = catalog().get("legends", {}).get(id, {})
	if legend.is_empty():
		return {}
	var base: Dictionary = (fish[str(legend.species)] as Dictionary).duplicate()
	base.merge(legend, true)
	return base


# --- Plano ----------------------------------------------------------------------------------------

## `opts`: {level, seed, rod, bait, piece, hour ("morning"/"afternoon"/"night"), streak, wanted: [ids],
## want_large, pity, tutorial, legend ("" = nenhuma), chest_ok, help}. Mesma entrada = mesmo plano.
static func plan(opts: Dictionary) -> Dictionary:
	var cfg := data()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("lake:%d" % int(opts.get("seed", 0)))
	var level := clampi(int(opts.get("level", 1)), 1, (cfg.levels as Array).size())
	var rod := str(opts.get("rod", "bamboo_rod"))
	var bait := str(opts.get("bait", "bait_worm"))
	var piece := str(opts.get("piece", ""))
	var hour := str(opts.get("hour", "afternoon"))
	var streak := clampi(int(opts.get("streak", 0)), 0, int(cfg.plan.streak_max))
	var tutorial := bool(opts.get("tutorial", false))
	var wanted: Array = opts.get("wanted", [])
	var legend := str(opts.get("legend", ""))
	var help: Dictionary = opts.get("help", {})  ## {id: {knots, warn}}: ajuda pela tentativa
	var depth := float(cfg.rods.get(rod, cfg.rods.bamboo_rod).depth)
	var golden := bait == "golden_worm"
	var target_band := str(cfg.bait_band.get(bait, "raso"))

	var total := rng.randi_range(int(cfg.plan.fish[0]), int(cfg.plan.fish[1]))
	var matching := mini(total - 1, rng.randi_range(int(cfg.plan.matching[0]), int(cfg.plan.matching[1])))
	var picks: Array[String] = []
	if tutorial:
		picks.assign(["fish_lambari", "fish_lambari", "fish_lambari"])
		matching = 3
		total = 5
	elif golden:
		picks.append(str(cfg.get("golden_id", "fish_golden")))
		matching = 1
	else:
		# Pedidos primeiro (hora ignorada), depois o sorteio por peso entre os da isca.
		for id: String in wanted:
			var def: Dictionary = catalog().fish.get(id, {})
			if not def.is_empty() and str(def.bait) == bait and id not in picks:
				picks.append(id)
		var pool := _pool(target_band, hour, piece)
		while picks.size() < matching and not pool.is_empty():
			var fresh := pool.filter(func(entry: Dictionary) -> bool: return str(entry.id) not in picks)
			picks.append(_draw(fresh if not fresh.is_empty() else pool, picks, rng))
	# Vultos e peixes de outra isca: dão vida à lagoa, olham e vão embora.
	var others: Array[String] = []
	for id: String in wanted:
		var def: Dictionary = catalog().fish.get(id, {})
		if not def.is_empty() and str(def.bait) != bait and id not in picks and id not in others and others.size() + picks.size() < total:
			others.append(id)
	var other_bands: Array = []
	for band: String in ["fundo", "meio", "raso"]:
		if golden or band != target_band:
			other_bands.append(band)
	var turn := 0
	while picks.size() + others.size() < total:
		var band := str(other_bands[turn % other_bands.size()])
		turn += 1
		var pool := _pool(band, hour, piece)
		if not pool.is_empty():
			others.append(_draw(pool, others, rng))
		elif turn > 20:
			break

	var ids: Array[String] = []
	ids.append_array(picks)
	ids.append_array(others)
	if legend != "" and not tutorial and not golden:
		var spec := species_def(legend)
		if not spec.is_empty() and str(spec.bait) == bait and float(cfg.bands[str(spec.zone)].y[0]) < depth:
			ids.append(legend)

	var fish: Array = []
	var forced_large := bool(opts.get("want_large", false)) or bool(opts.get("pity", false))
	var bonus: float = float(cfg.plan.streak_size) * streak + float(level_cfg(level).size)
	for i in ids.size():
		var id := ids[i]
		var def := species_def(id)
		var is_legend: bool = catalog().get("legends", {}).has(id)
		var band := str(def.zone)
		var ok := str(def.bait) == bait
		var f := clampf(pow(rng.randf(), float(cfg.plan.size_curve)) + bonus, 0.0, 1.0)
		if forced_large and ok and i == 0:
			f = maxf(f, rng.randf_range(0.72, 0.86))
			forced_large = false
		if tutorial:
			f = 0.3
		var cm_range: Array = def.cm
		var cm := snappedf(lerpf(float(cm_range[0]), float(cm_range[1]), f), 0.5)
		if is_legend:
			cm = float(def.cm[1])
			f = 1.0
		var home := _pick_home(def, fish, rng)
		var x := home.x
		var y := home.y
		fish.append({"i": i, "id": id, "legend": is_legend, "band": band, "ok": ok, "size_class": str(catalog().classes[class_index(f)].id),
				"class_index": class_index(f), "f": f, "cm": cm, "x": snappedf(x, 1.0), "y": snappedf(y, 1.0),
				"home": [snappedf(x, 1.0), snappedf(y, 1.0)], "speed": snappedf(rng.randf_range(20.0, 36.0), 1.0),
				"extra_knots": int(help.get(id, {}).get("knots", 0)), "warn_scale": float(help.get(id, {}).get("warn", 1.0))})

	var result := {
		"seed": int(opts.get("seed", 0)), "level": level, "rod": rod, "bait": bait, "piece": piece, "hour": hour,
		"streak": streak, "tutorial": tutorial, "legend": legend, "depth": depth, "fish": fish,
		"plants": cfg.scenery.plants, "rocks": cfg.scenery.rocks, "logs": cfg.scenery.logs,
		"snags": [], "bubbles": [], "critters": [], "current": 0.0, "chest": false,
	}
	if tutorial:
		return result
	if feature("branches", level):
		for band: String in BANDS:
			if float(cfg.bands[band].top) < depth:
				var spots: Array = cfg.scenery.branches[band]
				var spot: Array = spots[rng.randi_range(0, spots.size() - 1)]
				result.snags.append({"x": float(spot[0]), "y": float(spot[1]), "r": 24.0, "kind": "branch" if band == "raso" else "rock"})
	if feature("bubbles", level):
		var count := rng.randi_range(int(cfg.bubbles.count[0]), int(cfg.bubbles.count[1]))
		for i in count:
			var band: Dictionary = cfg.bands[target_band]
			var prize := _bubble_prize(rng)
			prize.merge({"id": i, "x": snappedf(rng.randf_range(-90.0, 90.0), 1.0), "y": snappedf(rng.randf_range(40.0, float(band.y[0]) + 40.0), 1.0), "chest": false})
			result.bubbles.append(prize)
	if bool(opts.get("chest_ok", false)) and rng.randf() < float(cfg.plan.chest_chance):
		result.chest = true
		result.bubbles.append({"id": result.bubbles.size(), "x": snappedf(rng.randf_range(-70.0, 70.0), 1.0),
				"y": snappedf(float(cfg.bands[target_band].y[0]) - 10.0, 1.0), "coins": 0, "items": {}, "chest": true})
	if feature("current", level):
		result.current = -1.0 if rng.randf() < 0.5 else 1.0
	if feature("turtle", level) and rng.randf() < 0.5:
		result.critters.append({"kind": "turtle", "x": 185.0 if rng.randf() < 0.5 else -185.0, "y": float(cfg.bands[target_band].y[0]) + 60.0, "at": rng.randf_range(3.0, 8.0)})
	if feature("otter", level):
		result.critters.append({"kind": "otter", "x": 190.0, "y": 60.0, "at": rng.randf_range(float(cfg.otter.every[0]), float(cfg.otter.every[1]))})
	return result


## Toca de um peixe: perto do que ele gosta e longe das outras (`plan.spread`).
static func _pick_home(def: Dictionary, placed: Array, rng: RandomNumberGenerator) -> Vector2:
	var cfg := data()
	var likes := str(def.get("likes", ""))
	var band := str(def.zone)
	var span: Dictionary = cfg.bands[band]
	var spots: Array = []
	match likes:
		"still_plants":
			spots = cfg.scenery.plants
		"still_rock":
			spots = cfg.scenery.rocks
		"still_wood":
			spots = cfg.scenery.logs.filter(func(spot: Array) -> bool: return float(spot[1]) >= float(span.top) and float(spot[1]) < float(span.bottom))
	var best := Vector2.ZERO
	var best_gap := -1.0
	for attempt in 60:
		var point := Vector2(rng.randf_range(-140.0, 160.0), _home_y(band, likes, bool(def.get("surface", false)), rng))
		if not spots.is_empty() and attempt < 30:
			var spot: Array = spots[rng.randi_range(0, spots.size() - 1)]
			point = Vector2(clampf(float(spot[0]) + rng.randf_range(-50.0, 50.0), -140.0, 160.0),
					clampf(float(spot[1]) - rng.randf_range(10.0, 60.0), float(span.y[0]), float(span.y[1])))
		var gap := INF
		for row: Dictionary in placed:
			gap = minf(gap, point.distance_to(Vector2(float(row.x), float(row.y))))
		if gap > best_gap:
			best = point
			best_gap = gap
		if gap >= float(cfg.plan.spread):
			break
	return best


static func _bubble_prize(rng: RandomNumberGenerator) -> Dictionary:
	var table: Array = data().bubbles.prizes
	var total := 0
	for entry: Dictionary in table:
		total += int(entry.weight)
	var roll := rng.randi_range(0, total - 1)
	for entry: Dictionary in table:
		roll -= int(entry.weight)
		if roll < 0:
			if entry.has("coins"):
				return {"coins": rng.randi_range(int(entry.coins[0]), int(entry.coins[1])), "items": {}}
			var items := {}
			for id: String in entry.items:
				items[id] = int(entry.items[id])
			return {"coins": 0, "items": items}
	return {"coins": 3, "items": {}}


## Peixes de um fundo que aparecem nesta hora (o vaga-lume traz os da noite a qualquer hora).
static func _pool(band: String, hour: String, piece: String) -> Array:
	var list: Array = []
	for id: String in catalog().fish:
		var def: Dictionary = catalog().fish[id]
		if str(def.get("zone", "")) != band or bool(def.get("secret", false)):
			continue
		var when := str(def.get("hour", "any"))
		if when == "night" and hour != "night" and piece != "glow":
			continue
		if when == "morning" and hour != "morning":
			continue
		list.append({"id": id, "weight": float(data().species.get(id, {}).get("spawn", 10))})
	return list


## Sorteio por peso; repetir uma espécie fica bem menos provável.
static func _draw(pool: Array, taken: Array[String], rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for entry: Dictionary in pool:
		total += float(entry.weight) * pow(0.3, taken.count(str(entry.id)))
	var roll := rng.randf() * total
	for entry: Dictionary in pool:
		roll -= float(entry.weight) * pow(0.3, taken.count(str(entry.id)))
		if roll <= 0.0:
			return str(entry.id)
	return str(pool.back().id)


static func _home_y(band: String, likes: String, surface: bool, rng: RandomNumberGenerator) -> float:
	var span: Array = data().bands[band].y
	var low := float(span[0])
	var high := float(span[1])
	if surface or likes == "near_top":
		return rng.randf_range(low, low + 80.0)
	if likes == "still_bottom" or likes == "drag_bottom" or likes == "still_rock":
		return rng.randf_range(high - 80.0, high)
	return rng.randf_range(low + 20.0, high - 40.0)


static func new_run(p_plan: Dictionary) -> Run:
	return Run.new(p_plan)


## Refaz a pescaria pelos toques gravados. Entrada inválida é ignorada; nunca passa de `MAX_STEPS`.
static func replay(p_plan: Dictionary, report: Dictionary) -> Run:
	var run := Run.new(p_plan)
	var inputs: Array = report.get("inputs", [])
	var steps := clampi(int(report.get("steps", 0)), 0, MAX_STEPS)
	var at := 0
	while true:
		while at < inputs.size() and int(inputs[at][0]) <= run.steps:
			var entry: Array = inputs[at]
			at += 1
			match str(entry[1]):
				"p": run.press(float(entry[2]))
				"d": run.drag(float(entry[2]))
				"r": run.release()
				"g": run.tap_dog()
				"t": run.tap_at(Vector2(float(entry[2]), float(entry[3])))
				"c": run.recast()
		if run.steps >= steps or run.finished():
			break
		run.step()
	return run


# --- Peças da pescaria ------------------------------------------------------------------------------

class Swimmer:
	extends RefCounted
	var i := 0
	var id := ""
	var legend := false
	var ok := true  ## a isca serve para ele
	var band := "raso"
	var likes := ""
	var piece := ""
	var cm := 10.0
	var size_class := "small"
	var class_index := 0
	var f := 0.0
	var surface := false
	var home := Vector2.ZERO
	var pos := Vector2.ZERO
	var prev := Vector2.ZERO
	var vel := Vector2.ZERO
	var dir := 1  ## para onde olha
	var state := "swim"  ## swim | look ("?") | approach | nibble | bite | hooked | flee
	var interest := 0.0
	var cooldown := 0.0
	var speed := 28.0
	var wander := Vector2.ZERO
	var wander_left := 0.0
	var matching := false  ## a isca está se mexendo do jeito que ele gosta
	var want := ""  ## o gesto que ele quer (igual a `likes`), para a tela desenhar ao lado do "?"
	var hates := ""  ## "fast" | "still" | "off_bottom" | "deep"
	var hating := false  ## a isca está fazendo o que ele detesta
	var curious := false  ## "?" cinza: viu a isca, mas falta o jeito
	var ready := false  ## já decidiu morder
	var bored_time := 0.0
	var linger := 0.0  ## o gesto parou há pouco: ainda conta
	var chase := 0.0  ## perseguição de quem gosta de fuga (s)
	var extra_knots := 0
	var warn_scale := 1.0


class Line:
	extends RefCounted
	var heat := 0.0  ## 0..1 (creme, amarela, laranja, vermelha)
	var knots := 3
	var knots_max := 3
	var grace := 0.0
	var length := 0.0  ## quanto falta recolher (segundos de linha calma)
	var total := 1.0  ## comprimento na fisgada


class Fight:
	extends RefCounted
	var i := -1  ## peixe fisgado
	var mood := "calm"  ## calm | run | jerk | dive | jump | shock | stuck | cry | sleep | wrap | tired
	var mud := false  ## o mergulho levanta lodo
	var hidden := false
	var dark := false
	var warn_left := 0.0  ## > 0: o golpe vem aí
	var warn_dir := 0
	var warn_kind := ""
	var run_dir := 0
	var mood_left := 1.0
	var mood_dur := 1.0
	var breath := 1.0
	var power := 0.0  ## patinha do Tiro 0..1
	var power_left := 0.0
	var lean := 0.0  ## -1..1
	var countering := false
	var snagged := false
	var snag_side := 0
	var wiggles := 0
	var phase := 0  ## fase da lenda (0..2)
	var time := 0.0
	var progress := 0.0  ## 0..1 recolhido
	var tired_count := 0
	var jump_tapped := false


class Net:
	extends RefCounted
	var active := false
	var pos := Vector2.ZERO
	var prev := Vector2.ZERO
	var center := -35.0
	var half := 25.0
	var misses := 0
	var time := 0.0


class Critter:
	extends RefCounted
	var kind := ""
	var pos := Vector2.ZERO
	var prev := Vector2.ZERO
	var dir := 1
	var active := false
	var leaving := false
	var at := 0.0  ## quando aparece
	var hit := false


# --- A pescaria -------------------------------------------------------------------------------------

class Run:
	extends RefCounted

	var plan: Dictionary
	var d: Dictionary
	var level := 1
	var state := "aim"  ## aim | cast | lure | nibble | bite | fight | net | caught | escaped
	var time := 0.0
	var steps := 0
	var state_time := 0.0
	var events: Array = []  ## {type, ...}: a tela consome e limpa
	var inputs: Array = []

	var aim_x := 40.0
	var lure := Vector2.ZERO
	var lure_prev := Vector2.ZERO
	var lure_vel := Vector2.ZERO
	var lure_target_x := 40.0
	var holding := false
	var fish: Array[Swimmer] = []
	var suitor := -1
	var line := Line.new()
	var fight := Fight.new()
	var net := Net.new()
	var critters: Array[Critter] = []
	var bubbles: Array = []  ## {id, x, y, coins, items, chest, taken}
	var snags: Array = []
	var current := 0.0

	var hooked := -1
	var misses := 0  ## toques antes da hora ou depois da janela
	var perfect_hook := false
	var lost_knots := 0
	var net_first := false
	var reason := ""  ## por que escapou: line | far | time | gnaw
	var nibbles_left := 0
	var bite_time := 0.0

	var _rng := RandomNumberGenerator.new()
	var _acc := 0.0
	var _nibble_clock := 0.0
	var _hist_x := PackedFloat32Array()
	var _hist_y := PackedFloat32Array()
	var _hist_n := 0
	var _rise_start := -1.0
	var _rise_y := 0.0
	var _hops: Array[float] = []
	var _still_since := -1.0
	var why := ""  ## causa do último nó perdido: heat | side | snag | gnaw (ou o motivo da fuga)
	var _touched := false  ## já mexeu na isca desta linha (largada sem tocar não chama ninguém)
	var _leg_x := 0.0
	var _leg_y := 0.0
	var _prev_leg_x := 0.0
	var _turn_time := -10.0
	var _turn_before := -10.0  ## a virada anterior: vai e vem pede duas
	var _move_x_time := -10.0
	var _move_y_time := -10.0
	var _top_since := -1.0
	var _fast_up := -10.0
	var _side_drag_at := -10.0  ## último arrasto de lado (dedo andando não puxa a isca para cima)
	var _last_still := -10.0
	var _last_pull := -10.0
	var _move: Dictionary = {}
	var _step_i := 0
	var _calm_left := 1.0
	var _side := 1
	var _feint_at := -1.0
	var _feint_flip := -1.0
	var _gnaw := 0.0
	var _far := 0.0
	var _snag_immune := 0.0
	var _stuck_sign := 0
	var _depth_base := 200.0
	var _phase_move := ""

	func _init(p_plan: Dictionary) -> void:
		plan = p_plan
		d = LakeFishing.data()
		level = int(plan.level)
		_rng.seed = hash("lake_run:%d" % int(plan.seed))
		current = float(plan.get("current", 0.0))
		aim_x = float(d.world.aim_x)
		for row: Dictionary in plan.fish:
			var one := Swimmer.new()
			one.i = int(row.i)
			one.id = str(row.id)
			one.legend = bool(row.legend)
			one.ok = bool(row.ok)
			one.band = str(row.band)
			var def := LakeFishing.species_def(one.id)
			one.likes = str(def.get("likes", ""))
			one.piece = str(def.get("piece", ""))
			one.want = one.likes
			one.hates = str(def.get("hates", ""))
			one.extra_knots = int(row.get("extra_knots", 0))
			one.warn_scale = float(row.get("warn_scale", 1.0))
			one.surface = bool(def.get("surface", false))
			one.cm = float(row.cm)
			one.size_class = str(row.size_class)
			one.class_index = int(row.class_index)
			one.f = float(row.f)
			one.home = Vector2(float(row.home[0]), float(row.home[1]))
			one.pos = one.home
			one.prev = one.home
			one.wander = one.home
			one.speed = float(row.speed)
			one.dir = 1 if _rng.randf() < 0.5 else -1
			fish.append(one)
		for row: Dictionary in plan.get("bubbles", []):
			var bubble := row.duplicate()
			bubble["taken"] = false
			bubbles.append(bubble)
		snags = plan.get("snags", [])
		for row: Dictionary in plan.get("critters", []):
			var critter := Critter.new()
			critter.kind = str(row.kind)
			critter.pos = Vector2(float(row.x), float(row.y))
			critter.prev = critter.pos
			critter.at = float(row.at)
			critters.append(critter)
		_hist_x.resize(LakeFishing.HISTORY)
		_hist_y.resize(LakeFishing.HISTORY)
		lure = Vector2(float(d.world.tip[0]), float(d.world.tip[1]))
		lure_prev = lure

	func finished() -> bool:
		return state == "caught" or state == "escaped"

	func _emit(type: String, extra: Dictionary = {}) -> void:
		extra["type"] = type
		events.append(extra)

	func _record(code: String, a: float = 0.0, b: float = 0.0) -> void:
		inputs.append([steps, code, a, b])

	func _set_state(next: String) -> void:
		state = next
		state_time = 0.0
		_emit("state", {"state": next})

	# --- Entradas -------------------------------------------------------------------------------

	## Dedo encostou (`x` em u, só informativo). Também vale como toque na mordida, no salto e na rede.
	func press(x: float = 0.0) -> void:
		if finished():
			return
		_record("p", snappedf(x, 0.5))
		if holding:
			return
		holding = true
		match state:
			"nibble":
				_scare("early")
			"bite":
				_hook()
			"net":
				_net_tap()
			"fight":
				_jump_tap()
			"lure":
				_rise_start = time
				_rise_y = lure.y
				_touched = true

	## Arrasto relativo, em u de dedo (o motor aplica o ganho).
	func drag(dx: float) -> void:
		var move := snappedf(dx, 0.25)
		if finished() or move == 0.0:
			return
		_record("d", move)
		if not holding:
			return
		match state:
			"aim":
				aim_x = clampf(aim_x + move * float(d.control.gain), float(d.lure.x_min), float(d.lure.x_max))
			"cast", "lure", "nibble", "bite":
				if absf(move) >= float(d.lure.drag_dead):
					_side_drag_at = time
				lure_target_x = clampf(lure_target_x + move * float(d.control.gain), float(d.lure.x_min), float(d.lure.x_max))
			"fight":
				var before := fight.lean
				fight.lean = clampf(fight.lean + move / float(d.control.lean_u), -1.0, 1.0)
				if fight.mood == "stuck":
					_wiggle(before)

	func release() -> void:
		if finished() or not holding:
			return
		_record("r")
		holding = false
		if state == "aim":
			_set_state("cast")
			lure_target_x = aim_x
			_emit("cast", {"x": aim_x})
		elif state == "lure" and _rise_start >= 0.0:
			if time - _rise_start <= 0.5 and _rise_y - lure.y >= 6.0:
				_hops.append(time)
			_rise_start = -1.0

	## Toque no Tiro: patinha cheia = puxão sem esquentar.
	func tap_dog() -> void:
		if finished():
			return
		_record("g")
		if state == "fight" and fight.power >= 1.0:
			fight.power = 0.0
			fight.power_left = float(d.fight.power_seconds)
			_emit("power")

	## Toque num ponto da água: espanta os bichos.
	func tap_at(at: Vector2) -> void:
		if finished():
			return
		var point := Vector2(snappedf(at.x, 0.5), snappedf(at.y, 0.5))
		_record("t", point.x, point.y)
		for critter in critters:
			var radius := float(d[critter.kind].tap)
			if critter.active and not critter.leaving and critter.pos.distance_to(point) <= radius:
				critter.leaving = true
				_emit("critter_gone", {"kind": critter.kind, "x": critter.pos.x, "y": critter.pos.y})

	## Recolhe a isca e volta a mirar (só na parte calma).
	func recast() -> void:
		if state != "lure":
			return
		_record("c")
		_drop_suitor(0.0)
		for one in fish:
			one.interest = 0.0
			one.state = "swim"
		holding = false
		lure = Vector2(float(d.world.tip[0]), float(d.world.tip[1]))
		lure_prev = lure
		_hist_n = 0
		_hops.clear()
		_leg_x = 0.0
		_leg_y = 0.0
		_prev_leg_x = 0.0
		_top_since = -1.0
		_touched = false
		for one in fish:
			_calm_down(one)
		_set_state("aim")

	func report() -> Dictionary:
		return {"seed": int(plan.seed), "level": level, "rod": str(plan.rod), "bait": str(plan.bait), "steps": steps, "inputs": inputs.duplicate()}

	# --- Passo ----------------------------------------------------------------------------------

	## Anda o tempo real da tela em passos fixos. `alpha()` diz quanto falta para o próximo (interpolação).
	func advance(delta: float) -> void:
		_acc += minf(delta, 0.25)
		while _acc >= LakeFishing.STEP:
			_acc -= LakeFishing.STEP
			step()

	func alpha() -> float:
		return clampf(_acc / LakeFishing.STEP, 0.0, 1.0)

	func step() -> void:
		if finished() or steps >= LakeFishing.MAX_STEPS:
			return
		steps += 1
		time += LakeFishing.STEP
		state_time += LakeFishing.STEP
		lure_prev = lure
		for one in fish:
			one.prev = one.pos
		for critter in critters:
			critter.prev = critter.pos
		net.prev = net.pos
		match state:
			"aim":
				_swim_all()
			"cast":
				_step_cast()
				_swim_all()
			"lure", "nibble", "bite":
				_step_lure()
				_step_attract()
				_swim_all()
				_step_turtle()
			"fight":
				_step_fight()
				_swim_all()
				_step_otter()
			"net":
				_step_net()
				_swim_all()

	func _step_cast() -> void:
		var k := clampf(state_time / float(d.cast.seconds), 0.0, 1.0)
		var tip := Vector2(float(d.world.tip[0]), float(d.world.tip[1]))
		lure = tip.lerp(Vector2(aim_x, float(d.lure.min_y)), k)
		lure.y -= sin(PI * k) * 60.0
		if k >= 1.0:
			lure = Vector2(aim_x, float(d.lure.min_y))
			lure_vel = Vector2.ZERO
			_hist_n = 0
			_still_since = -1.0
			_set_state("lure")
			_emit("splash", {"x": aim_x, "y": 0.0})

	# --- Isca ------------------------------------------------------------------------------------

	func _max_depth() -> float:
		var depth := float(plan.depth)
		return minf(depth, float(d.lure.float_depth)) if str(plan.piece) == "float" else depth

	func _step_lure() -> void:
		var cfg: Dictionary = d.lure
		var sink := float(cfg.sink) * (1.0 if _touched else float(d.rods.get(str(plan.rod), {}).get("sink", 1.0))) * (float(cfg.sinker_mult) if str(plan.piece) == "sinker" else 1.0)
		# Dedo encostado e parado puxa para cima; andando de lado, leva a isca sem subir (dá para arrastar pelo chão).
		var want_y := sink
		if holding:
			want_y = sink * float(cfg.drag_sink) if time - _side_drag_at <= float(cfg.drag_window) else -float(cfg.rise)
		var want_x := clampf((lure_target_x - lure.x) * 8.0, -float(cfg.side), float(cfg.side))
		lure_vel.y = move_toward(lure_vel.y, want_y, float(cfg.accel) * LakeFishing.STEP)
		lure_vel.x = move_toward(lure_vel.x, want_x, float(cfg.accel) * 2.0 * LakeFishing.STEP)
		var before := lure
		lure += lure_vel * LakeFishing.STEP
		if current != 0.0:
			lure.x += current * float(cfg.current) * LakeFishing.STEP
			lure_target_x = clampf(lure_target_x + current * float(cfg.current) * LakeFishing.STEP, float(cfg.x_min), float(cfg.x_max))
		lure.x = clampf(lure.x, float(cfg.x_min), float(cfg.x_max))
		var bottom := _max_depth()
		if lure.y >= bottom:
			lure.y = bottom
			lure_vel.y = minf(lure_vel.y, 0.0)
		if lure.y <= float(cfg.min_y):
			lure.y = float(cfg.min_y)
			lure_vel.y = maxf(lure_vel.y, 0.0)
		_hist_x[_hist_n % LakeFishing.HISTORY] = lure.x
		_hist_y[_hist_n % LakeFishing.HISTORY] = lure.y
		_hist_n += 1
		_read_still()
		_read_gesture(before)

	## Parada = a isca não saiu de uma caixinha nos últimos 0,6 s (toques curtos que seguram a altura contam).
	func _read_still() -> void:
		var window := int(float(d.lure.still_seconds) / LakeFishing.STEP)
		if _hist_n < window:
			_still_since = -1.0
			return
		var box := float(d.lure.still_box)
		var at := (_hist_n - 1) % LakeFishing.HISTORY
		var x0 := _hist_x[at]
		var x1 := x0
		var y0 := _hist_y[at]
		var y1 := y0
		for back in range(3, window, 3):
			var index := (_hist_n - 1 - back) % LakeFishing.HISTORY
			var px := _hist_x[index]
			var py := _hist_y[index]
			x0 = minf(x0, px)
			x1 = maxf(x1, px)
			y0 = minf(y0, py)
			y1 = maxf(y1, py)
		if x1 - x0 <= box and y1 - y0 <= box:
			if _still_since < 0.0:
				_still_since = time
			_last_still = time
		else:
			if _still_since >= 0.0:
				if time - _still_since >= float(d.gesture.pull_after):
					_last_pull = time
			_still_since = -1.0

	## Quanto a isca andou (em u) nos últimos `seconds`.
	func _moved(seconds: float) -> Vector2:
		var back := mini(int(seconds / LakeFishing.STEP), mini(_hist_n, LakeFishing.HISTORY) - 1)
		if back <= 0:
			return Vector2.ZERO
		var index := (_hist_n - 1 - back) % LakeFishing.HISTORY
		return Vector2(lure.x - _hist_x[index], lure.y - _hist_y[index])

	## Lê o que o dedo está fazendo com a isca: trechos (para separar gesto de "viagem"), parada no alto e subida rápida.
	func _read_gesture(before: Vector2) -> void:
		var step_move := lure - before
		if absf(step_move.x) > 0.35:
			if _leg_x != 0.0 and signf(step_move.x) != signf(_leg_x):
				if absf(_leg_x) >= 12.0:
					_prev_leg_x = _leg_x
					_turn_before = _turn_time
					_turn_time = time
				_leg_x = 0.0
			_leg_x += step_move.x
			_move_x_time = time
		elif time - _move_x_time > 0.25 and _leg_x != 0.0:
			if absf(_leg_x) >= 12.0:
				_prev_leg_x = _leg_x
			_leg_x = 0.0
		if absf(step_move.y) > 0.35:
			if _leg_y != 0.0 and signf(step_move.y) != signf(_leg_y):
				_leg_y = 0.0
			_leg_y += step_move.y
			_move_y_time = time
		elif time - _move_y_time > 0.25:
			_leg_y = 0.0
		if _moved(0.2).y < -20.0:
			_fast_up = time
		if lure.y < float(d.attract.near_top_y) and _moved(1.0).y < 30.0:
			if _top_since < 0.0:
				_top_since = time
		else:
			_top_since = -1.0

	## A isca só está indo para algum lugar (trecho longo num sentido só): ninguém se anima.
	func _traveling() -> bool:
		var cfg: Dictionary = d.gesture
		return absf(_leg_x) > float(cfg.travel_x) or (_leg_y > float(cfg.travel_down) and _moved(0.5).y > 20.0) \
				or (_leg_y < -float(cfg.travel_up) and time - _fast_up < 0.3)

	## Vai e vem curto de lado (um trecho longo não conta).
	func _side_gesture() -> bool:
		var cfg: Dictionary = d.gesture
		return time - _turn_before <= float(cfg.turn_window) and absf(_prev_leg_x) <= float(cfg.travel_x) and absf(_leg_x) <= float(cfg.travel_x)

	## Maior queda da isca nos últimos `seconds` (o "cai" de um pulinho).
	func _dip(seconds: float) -> float:
		var count := mini(int(seconds / LakeFishing.STEP), mini(_hist_n, LakeFishing.HISTORY))
		var top := INF
		var fall := 0.0
		for back in range(count - 1, -1, -3):
			var y := _hist_y[(_hist_n - 1 - back) % LakeFishing.HISTORY]
			top = minf(top, y)
			fall = maxf(fall, y - top)
		return fall

	func _near(spots: Array, radius: float) -> bool:
		for spot: Array in spots:
			if lure.distance_to(Vector2(float(spot[0]), float(spot[1]))) <= radius:
				return true
		return false

	## Tocos e galhos à vista no fundo `band`.
	func _woods(band: String) -> Array:
		var spots: Array = []
		var span: Dictionary = d.bands[band]
		for spot: Array in plan.logs:
			if float(spot[1]) >= float(span.top) and float(spot[1]) < float(span.bottom):
				spots.append(spot)
		for snag: Dictionary in snags:
			if float(snag.y) >= float(span.top) and float(snag.y) < float(span.bottom):
				spots.append([snag.x, snag.y])
		return spots

	func _floor(one: Swimmer) -> float:
		return minf(float(d.bands[one.band].bottom), _max_depth())

	## A isca está se mexendo do jeito que este peixe gosta?
	func _likes(one: Swimmer, dt: float) -> bool:
		var still := _still_since >= 0.0 and _touched and absf(_moved(1.5).y) < 14.0 and _dip(1.2) < 18.0 and time - _move_x_time > 0.5
		if not _touched:
			return false  # isca largada nunca agrada ninguém
		var chasing := one.likes == "flee" or one.likes == "fast_flee"
		if (absf(_leg_x) > float(d.gesture.flee_leg)) if chasing else _traveling():
			one.linger = 0.0
			one.chase = 0.0 if chasing else one.chase
			return false
		match one.likes:
			"hops":
				while not _hops.is_empty() and time - _hops[0] > 1.9:
					_hops.remove_at(0)
				return _hops.size() >= 2 and _dip(1.6) >= (8.0 if bool(plan.tutorial) else 14.0) and absf(_moved(1.5).y) < 40.0
			"near_top":
				return _top_since >= 0.0 and time - _top_since >= float(d.gesture.top_seconds)
			"still_plants":
				if not still or lure.y > _floor(one) - 35.0 or _near(_woods(one.band), 55.0):
					return false
				for plant: Array in plan.plants:
					if absf(lure.x - float(plant[0])) <= 45.0 and lure.y >= float(plant[1]) - 100.0 and lure.y <= float(plant[1]) - 10.0:
						return true
				return false
			"still_wood":
				return still and _near(_woods(one.band), 55.0)
			"still_rock":
				return still and _near(plan.rocks, 60.0)
			"slow_rise":
				var rise := -_moved(1.5).y
				return rise >= 22.0 and rise <= 110.0 and absf(_moved(1.5).x) < 60.0 and time - _fast_up > 1.0 and _dip(1.2) < 14.0
			"still_bottom":
				return still and lure.y >= _floor(one) - 30.0 and not _near(plan.rocks, 62.0) and not _near(_woods(one.band), 60.0)
			"drag_bottom":
				return lure.y >= _floor(one) - 60.0 and absf(_moved(0.6).x) >= 14.0 and _side_gesture()
			"fast_side":
				return lure.y < _floor(one) - 90.0 and absf(_moved(0.5).x) >= 35.0 and _side_gesture()
			"flee":
				var side := 1.0 if lure.x >= one.pos.x else -1.0
				var speed := side * _moved(0.6).x / 0.6
				var away: bool = speed >= 20.0 and speed < 110.0 and lure.distance_to(one.pos) <= float(d.attract.notice) + 60.0
				one.chase = clampf(one.chase + (dt if away else -dt * 0.25), 0.0, 1.4)
				return away and one.chase >= float(d.gesture.chase_seconds)
			"fast_flee":
				# Rápida e sem parar: vai e vem longo e veloz (um trecho só, de um lado ao outro, é viagem).
				var cfg: Dictionary = d.gesture
				return absf(_moved(0.5).x) >= 45.0 and time - _turn_before <= float(cfg.turn_window) + 1.0 and absf(_prev_leg_x) <= float(cfg.flee_leg)
			"still_then_pull":
				return lure.y < _floor(one) - 60.0 and time - _last_pull <= 1.6 and _last_pull - _last_still <= 0.2 and _last_still > 0.0 \
						and time - _fast_up <= 1.7
		return false

	## O que este peixe detesta (só vale quando não está sendo agradado).
	func _hates(one: Swimmer) -> bool:
		match one.hates:
			"fast":
				return absf(_moved(0.5).x) >= 35.0
			"still":
				return _still_since >= 0.0 and time - _still_since >= 1.2
			"off_bottom":
				return lure.y < _floor(one) - 180.0
			"deep":
				return lure.y > float(d.attract.near_top_y) + 90.0
		return false

	func _notices(one: Swimmer) -> bool:
		var reach := float(d.attract.notice) + (60.0 if one.likes.ends_with("flee") else 0.0)
		var near := one.pos.distance_to(lure) <= reach
		if one.surface or one.likes == "near_top":
			return near or (absf(one.pos.x - lure.x) <= reach and lure.y <= float(d.attract.surface_y))
		return near

	## Quem leva a isca: quem está sendo agradado, o mais interessado e o que mora mais perto dela.
	func _score(one: Swimmer) -> float:
		var score := one.interest - lure.distance_to(one.home) / 400.0
		if one.matching or one.ready:
			score += 1.0
		if one.legend:
			score += 0.3
		return score

	func _calm_down(one: Swimmer) -> void:
		one.interest = 0.0
		one.ready = false
		one.curious = false
		one.bored_time = 0.0
		one.chase = 0.0
		one.linger = 0.0

	func _drop_suitor(cooldown: float) -> void:
		if suitor >= 0:
			var one := fish[suitor]
			one.state = "swim"
			_calm_down(one)
			one.cooldown = cooldown
		suitor = -1

	## O peixe se afasta da isca por um tempo.
	func _leave(one: Swimmer, cooldown: float) -> void:
		var away := -1.0 if one.pos.x < lure.x else 1.0
		_calm_down(one)
		one.state = "flee"
		one.cooldown = cooldown
		one.wander = Vector2(clampf(one.pos.x + away * 90.0, -160.0, 160.0), one.home.y)
		one.wander_left = cooldown
		if suitor == one.i:
			suitor = -1

	func _scare(why: String) -> void:
		if suitor < 0:
			return
		var one := fish[suitor]
		if why == "early" or why == "late":
			misses += 1
		_leave(one, float(d.attract.scare))
		_emit("scare", {"i": one.i, "why": why})
		_set_state("lure")

	## Enche (ou esvazia) o "?" de um peixe que está vendo a isca. Devolve false se ele foi embora.
	func _feed_interest(one: Swimmer) -> bool:
		var cfg: Dictionary = d.attract
		var dt := LakeFishing.STEP
		var look := float(cfg.look)
		var tutorial := bool(plan.tutorial)
		var doing := one.ok and _likes(one, dt)
		one.linger = float(d.gesture.linger_rise if one.likes == "slow_rise" else d.gesture.linger) if doing else maxf(0.0, one.linger - dt)
		one.matching = doing or (one.linger > 0.0 and not _traveling())
		one.hating = one.ok and not one.matching and not tutorial and _hates(one)
		if not one.ok:
			if not _traveling():
				one.interest = minf(look + 0.05, one.interest + float(cfg.base) * dt)
			if one.interest < look:
				return true
			# Isca errada: olha, faz que não e vai embora.
			_leave(one, float(cfg.refuse))
			one.wander_left = 3.0
			_emit("refuse", {"i": one.i})
			return false
		if one.ready:
			return true
		var like := float((d.species.get(one.id, {}) as Dictionary).get("like", cfg.like))
		if one.piece == str(plan.piece) and str(plan.piece) != "":
			like *= float(cfg.piece)
		if str(plan.piece) == "tiny_hook" and one.band == "raso":
			like *= float(cfg.tiny_hook_raso)
		if tutorial:
			one.interest = minf(1.0, one.interest + (float(cfg.base) + (like if one.matching else 0.0)) * dt)
		elif one.matching:
			one.interest = minf(1.0, one.interest + like * dt)
		elif one.hating:
			var had := one.interest
			one.interest = maxf(0.0, one.interest - float(cfg.hate) * dt)
			if had > 0.0 and one.interest <= 0.0:
				_leave(one, float(cfg.hate_rest))
				return false
		elif one.interest > float(cfg.curious) or _traveling():
			one.interest = maxf(0.0 if one.interest <= float(cfg.curious) else float(cfg.curious), one.interest - float(cfg.slip) * dt)
		else:
			one.interest = minf(float(cfg.curious), one.interest + float(cfg.base) * dt)
		one.ready = one.interest >= 1.0
		one.curious = one.interest >= look and not one.matching
		# Curioso sem o jeito certo cansa e volta para casa.
		if one.curious and not tutorial:
			one.bored_time += dt
			if one.bored_time >= float(cfg.bored_seconds):
				_calm_down(one)
				one.cooldown = float(cfg.bored_rest)
				one.state = "swim"
				one.wander = one.home
				one.wander_left = float(cfg.bored_rest)
				if suitor == one.i:
					suitor = -1
				_emit("bored", {"i": one.i})
				return false
		elif one.matching:
			one.bored_time = 0.0
		return true

	func _step_attract() -> void:
		var cfg: Dictionary = d.attract
		var dt := LakeFishing.STEP
		var look := float(cfg.look)
		for one in fish:
			if one.cooldown > 0.0:
				one.cooldown -= dt
				one.matching = false
				one.hating = false
				continue
			if state != "lure":
				if one.i != suitor:
					one.interest = maxf(0.0, one.interest - float(cfg.decay) * dt)
					one.matching = false
					one.curious = false
				continue
			# Ninguém segue a isca para muito longe de casa (dá para escolher outro); quem caça quem foge, segue.
			var strayed := absf(lure.x - one.home.x) > float(cfg.leash) and not one.likes.ends_with("flee")
			if not _notices(one) or strayed:
				one.matching = false
				one.hating = false
				one.curious = false
				one.ready = false
				one.chase = 0.0
				one.interest = maxf(0.0, one.interest - float(cfg.decay) * dt)
				if strayed and suitor == one.i:
					one.interest = minf(one.interest, look - 0.01)
			elif not _feed_interest(one):
				continue
			if one.interest >= look and one.ok:
				if one.state == "swim":
					one.state = "look"
					_emit("interest", {"i": one.i})
			elif one.state != "swim" and one.state != "flee":
				one.state = "swim"
				if suitor == one.i:
					suitor = -1
		# Vai à isca um de cada vez: fazer o jeito de outro troca o escolhido.
		if state == "lure":
			var best := suitor
			for one in fish:
				if not one.ok or one.cooldown > 0.0 or one.interest < look or one.i == best:
					continue
				if best < 0 or _score(one) > _score(fish[best]) + float(cfg.switch):
					best = one.i
			if best != suitor:
				if suitor >= 0:
					fish[suitor].state = "look"
				suitor = best
		if suitor < 0:
			return
		var chosen := fish[suitor]
		match state:
			"lure":
				chosen.state = "approach" if chosen.interest >= 0.6 else "look"
				if chosen.ready and chosen.pos.distance_to(lure) <= float(cfg.bite_reach) + 4.0:
					var span: Array = cfg.nibbles_piau if chosen.id == "fish_piau" else cfg.nibbles
					nibbles_left = 0 if bool(plan.tutorial) else _rng.randi_range(int(span[0]), int(span[1]))
					chosen.state = "nibble"
					_nibble_clock = float(cfg.nibble_gap)
					_set_state("nibble")
			"nibble":
				_nibble_clock -= dt
				if _nibble_clock <= 0.0:
					if nibbles_left > 0:
						nibbles_left -= 1
						_nibble_clock = float(cfg.nibble_gap) + _rng.randf_range(0.0, 0.25)
						_emit("nibble", {"i": suitor})
					else:
						chosen.state = "bite"
						bite_time = 0.0
						_set_state("bite")
						_emit("bite", {"i": suitor, "window": bite_window()})
			"bite":
				bite_time += dt
				if bite_time > bite_window() and not bool(plan.tutorial):
					_scare("late")

	## Janela para tocar depois da mordida.
	func bite_window() -> float:
		var cfg: Dictionary = d.attract
		var steps_n := float((d.levels as Array).size() - 1)
		var window := lerpf(float(cfg.window_first), float(cfg.window_last), float(level - 1) / steps_n)
		if str(plan.piece) == "tiny_hook":
			window += float(cfg.tiny_hook_window)
		return window

	# --- Nado livre -------------------------------------------------------------------------------

	func _swim_all() -> void:
		var dt := LakeFishing.STEP
		for one in fish:
			if one.i == hooked:
				continue
			var goal := one.wander
			var max_speed := one.speed
			var accel := 80.0
			if one.i == suitor and (state == "lure" or state == "nibble" or state == "bite"):
				var side := -1.0 if one.pos.x < lure.x else 1.0
				if state == "bite":
					goal = lure
				elif state == "nibble":
					goal = lure + Vector2(side * (6.0 + 6.0 * absf(sin(time * 12.0))), 0.0)
				elif one.ready:
					goal = lure
				else:
					goal = lure + Vector2(side * lerpf(70.0, 26.0, one.interest), 0.0)
				max_speed = 150.0 if one.ready else (70.0 if one.interest >= 0.6 else 46.0)
				accel = 180.0
			else:
				one.wander_left -= dt
				if one.wander_left <= 0.0:
					one.wander_left = _rng.randf_range(1.6, 3.6)
					one.wander = one.home + Vector2(_rng.randf_range(-70.0, 70.0), _rng.randf_range(-24.0, 24.0))
					one.wander.x = clampf(one.wander.x, -160.0, 160.0)
					if one.state == "flee":
						one.state = "swim"
				if one.state == "flee":
					max_speed = 110.0
					accel = 320.0
			var to := goal - one.pos
			var wanted := to.normalized() * minf(max_speed, to.length() * 2.4) if to.length() > 0.5 else Vector2.ZERO
			one.vel = one.vel.move_toward(wanted, accel * dt)
			one.pos += one.vel * dt
			one.pos.y = maxf(one.pos.y, 14.0)
			if one.i == suitor and state != "aim" and absf(lure.x - one.pos.x) > 4.0:
				one.dir = 1 if lure.x > one.pos.x else -1
			elif absf(one.vel.x) > 5.0:
				one.dir = 1 if one.vel.x > 0.0 else -1

	# --- Bichos -----------------------------------------------------------------------------------

	func _walk_critter(critter: Critter, goal: Vector2, speed: float) -> void:
		if critter.leaving:
			goal = Vector2(230.0 if critter.pos.x > 0.0 else -230.0, critter.pos.y)
			speed *= 4.0
		var next := critter.pos.move_toward(goal, speed * LakeFishing.STEP)
		if absf(next.x - critter.pos.x) > 0.05:
			critter.dir = 1 if next.x > critter.pos.x else -1
		critter.pos = next
		if critter.leaving and absf(critter.pos.x) >= 220.0:
			critter.active = false

	func _step_turtle() -> void:
		for critter in critters:
			if critter.kind != "turtle" or critter.hit:
				continue
			if not critter.active:
				if time >= critter.at and not critter.leaving:
					critter.active = true
					_emit("critter", {"kind": "turtle", "x": critter.pos.x, "y": critter.pos.y})
				continue
			_walk_critter(critter, lure, float(d.turtle.speed))
			if not critter.leaving and state != "bite" and critter.pos.distance_to(lure) <= float(d.turtle.reach):
				# Encostou na isca: os interessados desistem um pouco e ela vai embora satisfeita.
				critter.leaving = true
				critter.hit = false
				for one in fish:
					one.interest = 0.0
				if suitor >= 0:
					_scare("turtle")
				_emit("turtle_bite", {"x": lure.x, "y": lure.y})

	func _step_otter() -> void:
		var one := fish[hooked]
		for critter in critters:
			if critter.kind != "otter":
				continue
			if not critter.active:
				if time >= critter.at:
					critter.active = true
					critter.leaving = false
					critter.pos = Vector2(200.0 if one.pos.x < 0.0 else -200.0, maxf(30.0, one.pos.y - 40.0))
					critter.prev = critter.pos
					_emit("critter", {"kind": "otter", "x": critter.pos.x, "y": critter.pos.y})
				continue
			_walk_critter(critter, one.pos, float(d.otter.speed))
			if not critter.leaving and critter.pos.distance_to(one.pos) <= float(d.otter.reach):
				critter.leaving = true
				_heat_up(float(d.otter.heat))
				line.length = minf(line.total * float(d.fight.line_max), line.length + line.total * 0.1)
				_emit("otter_steal", {"x": critter.pos.x, "y": critter.pos.y})
			if not critter.active:
				critter.at = time + _rng.randf_range(float(d.otter.every[0]), float(d.otter.every[1]))

	# --- Fisgada ----------------------------------------------------------------------------------

	func _species_num(id: String, key: String) -> float:
		return float(d.species.get(id, {}).get(key, 1.0))

	func _hook() -> void:
		var one := fish[suitor]
		hooked = suitor
		suitor = -1
		perfect_hook = bite_time <= float(d.attract.perfect_hook)
		one.state = "hooked"
		for other in fish:
			other.interest = 0.0
			if other.i != hooked:
				other.state = "swim"
				other.cooldown = 999.0
		var size_mult := 1.0 if one.legend else 0.85 + 0.3 * one.f
		line.total = _species_num(one.id, "pull") * size_mult
		line.length = line.total
		line.knots_max = int(d.rods[str(plan.rod)].knots) if d.rods.has(str(plan.rod)) else 3
		line.knots_max += fish[hooked].extra_knots
		line.knots = line.knots_max
		line.heat = 0.0
		_depth_base = maxf(one.pos.y, 90.0)
		fight.i = hooked
		fight.breath = 1.0 - (float(d.fight.perfect_breath) if perfect_hook else 0.0)
		var def := LakeFishing.species_def(one.id)
		_phase_move = str(def.move)
		if one.legend:
			_phase_move = str(d.legend_phases[one.id][0])
		_move = d.moves[_phase_move]
		_step_i = 0
		_side = 1 if one.pos.x < 0.0 else -1
		_calm_left = 0.9
		holding = true
		_set_state("fight")
		_emit("hooked", {"i": hooked, "perfect": perfect_hook})

	# --- Briga -----------------------------------------------------------------------------------

	func _feature(name: String) -> bool:
		return LakeFishing.feature(name, level)

	func _heat_mult(one: Swimmer) -> float:
		var mult := _species_num(one.id, "power") * float(d.zone_heat["lenda" if one.legend else one.band])
		if not one.legend:
			mult *= 0.9 + 0.2 * one.f
		if d.rods.has(str(plan.rod)):
			mult *= float(d.rods[str(plan.rod)].heat)
		if one.piece == str(plan.piece) and str(plan.piece) != "":
			mult *= float(d.fight.piece_move)
		return mult

	func _heat_up(amount: float) -> void:
		if line.grace <= 0.0 and fight.power_left <= 0.0:
			line.heat += amount

	func _next_action() -> void:
		var list: Array = _move.steps
		var act: Dictionary = list[_step_i % list.size()]
		var span: Array = act.dur
		fight.warn_kind = str(act.a)
		fight.mood_dur = _rng.randf_range(float(span[0]), float(span[1]))
		if bool(act.get("alt", false)):
			_side = -_side
		else:
			_side = -1 if _rng.randf() < 0.5 else 1
		# Na parede, corre para o outro lado.
		var x := fish[hooked].pos.x
		if x > 110.0:
			_side = -1
		elif x < -110.0:
			_side = 1
		fight.warn_dir = _side if str(act.a) in ["run", "jerk", "wrap"] else 0
		var warn := float(d.fight.warn) - (float(d.fight.warn) - float(d.fight.warn_min)) * float(level - 1) / 9.0
		if str(act.a) in ["cry", "sleep"]:
			warn = 0.35
		warn *= fish[hooked].warn_scale
		fight.warn_left = warn
		_emit("warn", {"kind": fight.warn_kind, "dir": fight.warn_dir, "left": warn})

	func _start_action() -> void:
		var list: Array = _move.steps
		var act: Dictionary = list[_step_i % list.size()]
		fight.mood = str(act.a)
		fight.mood_left = fight.mood_dur
		fight.run_dir = fight.warn_dir
		fight.mud = bool(act.get("mud", false))
		fight.hidden = false
		fight.jump_tapped = false
		fight.wiggles = 0
		_stuck_sign = 0
		_feint_at = -1.0
		_feint_flip = -1.0
		var feint := bool(act.get("feint", false)) or (fight.mood == "run" and _feature("feint") and _rng.randf() < float(d.feint_chance))
		if feint and fight.mood == "run":
			_feint_at = fight.mood_dur * 0.62
		if fight.mud:
			_emit("mud")
		_emit("mood", {"mood": fight.mood, "dir": fight.run_dir})

	func _end_action() -> void:
		var list: Array = _move.steps
		var act: Dictionary = list[_step_i % list.size()]
		var gap: Array = _move.calm
		_calm_left = float(act.calm) if act.has("calm") else _rng.randf_range(float(gap[0]), float(gap[1]))
		_step_i += 1
		fight.mood = "calm"
		fight.run_dir = 0
		fight.hidden = false
		fight.mud = false

	func _wiggle(before: float) -> void:
		for mark: float in [-0.5, 0.5]:
			var sign_now := 1 if mark > 0.0 else -1
			var crossed := (before < mark and fight.lean >= mark) if mark > 0.0 else (before > mark and fight.lean <= mark)
			if crossed and _stuck_sign != sign_now:
				_stuck_sign = sign_now
				fight.wiggles += 1
				_emit("wiggle", {"count": fight.wiggles})
				if fight.wiggles >= int(d.fight.stuck_wiggles):
					_emit("unstuck")
					_end_action()

	func _jump_tap() -> void:
		if fight.mood != "jump" or fight.jump_tapped or not _feature("jump_tap"):
			return
		if absf(fight.mood_dur - fight.mood_left - fight.mood_dur * 0.5) <= float(d.fight.jump_tap):
			fight.jump_tapped = true
			fight.breath = maxf(0.0, fight.breath - float(d.fight.perfect_breath))
			_emit("perfect_jump", {"x": fish[hooked].pos.x, "y": fish[hooked].pos.y})

	func _snap(cause: String) -> void:
		if cause == "gnaw":
			why = "gnaw"
		elif fight.snagged:
			why = "snag"
		elif fight.run_dir != 0 and fight.lean * fight.run_dir > -0.2:
			why = "side"
		else:
			why = "heat"
		line.knots -= 1
		lost_knots += 1
		if bool(plan.tutorial):
			line.knots = maxi(1, line.knots)
		line.heat = float(d.fight.snap_heat)
		line.grace = float(d.fight.grace)
		line.length = minf(line.total * float(d.fight.line_max), line.length + line.total * float(d.fight.snap_back))
		_gnaw = 0.0
		_emit("snap", {"knots": line.knots, "why": cause})
		if line.knots <= 0:
			_escape("line" if cause != "gnaw" else "gnaw")

	func _escape(why: String) -> void:
		reason = why
		if why == "far" or why == "time":
			self.why = why
		fish[hooked].state = "flee"
		_set_state("escaped")
		_emit("escaped", {"i": hooked, "why": why})

	func _step_fight() -> void:
		var cfg: Dictionary = d.fight
		var dt := LakeFishing.STEP
		var one := fish[hooked]
		var tutorial := bool(plan.tutorial)
		fight.time += dt
		line.grace = maxf(0.0, line.grace - dt)
		if not holding:
			fight.lean = move_toward(fight.lean, 0.0, float(d.control.lean_back) * dt)
		var powered := fight.power_left > 0.0
		fight.power_left = maxf(0.0, fight.power_left - dt)

		# Fases da lenda: golpe novo a cada terço recolhido.
		if one.legend:
			var phase := clampi(int((1.0 - line.length / line.total) * 3.0), 0, 2)
			if phase > fight.phase:
				fight.phase = phase
				_phase_move = str(d.legend_phases[one.id][phase])
				_move = d.moves[_phase_move]
				_step_i = 0
				fight.mood = "calm"
				fight.warn_left = 0.0
				_calm_left = 1.2
				_emit("phase", {"phase": phase})
		fight.dark = bool(_move.get("dark", false))

		# Roteiro do golpe: calmaria -> aviso -> golpe.
		if fight.mood == "tired":
			fight.mood_left -= dt
			if fight.mood_left <= 0.0:
				var refill: Array = cfg.breath_refill
				fight.breath = float(refill[mini(fight.tired_count, refill.size()) - 1])
				fight.mood = "calm"
				_calm_left = 0.7
		elif fight.warn_left > 0.0:
			fight.warn_left -= dt
			if fight.warn_left <= 0.0:
				fight.warn_left = 0.0
				if fight.warn_kind == "feint":
					fight.run_dir = fight.warn_dir
					_emit("mood", {"mood": "run", "dir": fight.run_dir})
				else:
					_start_action()
		elif fight.mood == "calm":
			_calm_left -= dt
			if _calm_left <= 0.0:
				_next_action()
		if fight.mood != "calm" and fight.mood != "tired":
			fight.mood_left -= dt
			var done := fight.mood_dur - fight.mood_left
			if _feint_at >= 0.0 and done >= _feint_at:
				# Finta: avisa o lado novo enquanto ainda corre para o antigo.
				_feint_at = -1.0
				fight.warn_kind = "feint"
				fight.warn_dir = -fight.run_dir
				fight.warn_left = float(cfg.warn_min)
				fight.mood_left = maxf(fight.mood_left, float(cfg.warn_min) + 0.55)
				fight.mood_dur = maxf(fight.mood_dur, done + fight.mood_left)
				_emit("warn", {"kind": "feint", "dir": fight.warn_dir, "left": fight.warn_left})
			if fight.mood == "stuck" and fight.mood_left <= 0.0:
				_emit("unstuck")
			if fight.mood_left <= 0.0:
				if fight.warn_kind == "feint":
					fight.warn_left = 0.0
				_end_action()

		# Quem está puxando como.
		var pull := fight.lean * float(fight.run_dir)
		fight.countering = holding and fight.run_dir != 0 and pull <= -float(cfg.counter)
		var mult := _heat_mult(one)
		var list: Array = _move.steps
		var act_heat := float((list[_step_i % list.size()] as Dictionary).get("heat", 1.0))
		var reel := 0.0
		var flee := 0.0
		var heating := 0.0
		match fight.mood:
			"run", "jerk", "wrap":
				var run_mult := mult * act_heat
				if str(plan.piece) == "swivel":
					run_mult *= float(cfg.swivel)
				if not holding:
					flee = float(cfg.flee_run)
				elif fight.countering:
					reel = float(cfg.run_reel)
					fight.breath -= float(cfg.drain) / _species_num(one.id, "stamina") * dt
					fight.power = minf(1.0, fight.power + float(cfg.power_gain) * dt)
				elif pull >= float(cfg.same):
					heating = float(cfg.run_same) * run_mult
				else:
					heating = float(cfg.run_neutral) * run_mult
			"dive":
				if holding:
					heating = float(cfg.dive) * mult
				else:
					flee = float(cfg.flee_dive)
			"jump":
				if holding:
					heating = float(cfg.jump) * mult
			"shock":
				if holding:
					heating = float(cfg.shock) * mult
			"stuck":
				if holding:
					heating = float(cfg.stuck) * mult
			"cry":
				if holding:
					reel = float(cfg.cry_reel)
			"sleep":
				# Cochilando: recolher a acorda mais cedo.
				if holding:
					reel = 0.35
					fight.mood_left -= dt * 1.5
					heating = 0.18 * mult
			"tired":
				if holding:
					reel = float(cfg.tired_reel)
			_:
				if holding:
					reel = 1.0 - float(cfg.reel_breath) * clampf(fight.breath, 0.0, 1.0)
					heating = -float(cfg.calm_cool)
					fight.breath = minf(1.0, fight.breath + float(cfg.calm_recover) * dt)
				else:
					flee = float(cfg.flee_calm)
		if powered:
			reel = float(cfg.power_reel)
			flee = 0.0
			heating = 0.0

		# Galho e pedra: enroscou, puxe para longe.
		_snag_immune = maxf(0.0, _snag_immune - dt)
		if not fight.snagged and _snag_immune <= 0.0 and not powered:
			for snag: Dictionary in snags:
				if one.pos.distance_to(Vector2(float(snag.x), float(snag.y))) <= float(snag.r):
					fight.snagged = true
					fight.snag_side = 1 if float(snag.x) >= one.pos.x else -1
					_gnaw = 0.0
					_far = 0.0
					_snag_immune = float(cfg.snag_seconds)
					_emit("snag", {"x": float(snag.x), "y": float(snag.y), "side": fight.snag_side})
					break
		if fight.snagged:
			if (holding and fight.lean * fight.snag_side <= -float(cfg.counter)) or _snag_immune <= 0.0 or powered:
				fight.snagged = false
				_snag_immune = float(cfg.snag_immune)
				_emit("unsnag")
			else:
				_heat_up(float(cfg.snag) * dt)
				reel = 0.0

		if not holding and not powered:
			line.heat -= float(cfg.cool) * dt
		elif heating > 0.0:
			_heat_up(heating * dt)
		else:
			line.heat += heating * dt
		line.heat = maxf(0.0, line.heat)
		if tutorial:
			line.heat = minf(line.heat, 0.9)

		# Traíra rói a linha laranja.
		if one.likes == "flee" and str(plan.piece) != "steel_line" and line.heat >= float(cfg.gnaw_heat):
			_gnaw += dt
			if _gnaw >= float(cfg.gnaw_seconds):
				_emit("gnaw")
				_snap("gnaw")
				if finished():
					return
		else:
			_gnaw = maxf(0.0, _gnaw - dt)
		if line.heat >= 1.0:
			_snap("heat")
			if finished():
				return

		line.length += (flee - reel) * dt
		line.length = minf(line.length, line.total * float(cfg.line_max))
		fight.progress = clampf(1.0 - line.length / line.total, 0.0, 1.0)
		if fight.breath <= 0.0 and fight.mood != "tired":
			fight.breath = 0.0
			fight.tired_count += 1
			fight.mood = "tired"
			fight.mood_left = float(cfg.tired)
			fight.warn_left = 0.0
			fight.run_dir = 0
			_step_i += 1
			_emit("tired")

		_move_hooked(one)
		_collect(one)

		# Toda briga termina.
		_far = _far + dt if line.length >= line.total * (float(cfg.line_max) - 0.05) else 0.0
		var limit := float(cfg.legend_seconds) if one.legend else float(cfg.max_seconds)
		if line.length <= 0.0 or (tutorial and fight.time >= float(cfg.tutorial_seconds)):
			_start_net()
		elif not tutorial and _far >= float(cfg.far_seconds):
			_escape("far")
		elif not tutorial and fight.time >= limit:
			_escape("time")

	## Posição do peixe fisgado: a altura vem da linha; o lado, do golpe (com aceleração, sem teleporte).
	func _move_hooked(one: Swimmer) -> void:
		var dt := LakeFishing.STEP
		var k := clampf(line.length / line.total, 0.0, float(d.fight.line_max))
		var depth := _depth_base * pow(k, 0.85) + 18.0
		depth = minf(depth, float(plan.depth) + 20.0)
		var goal_x := lerpf(float(d.world.net_x), one.home.x, clampf(k, 0.0, 1.0)) + sin(fight.time * 2.1) * 16.0
		var want := clampf((goal_x - one.pos.x) * 1.4, -45.0, 45.0)
		var accel := 260.0
		var speed_mult := float(LakeFishing.level_cfg(level).speed)
		var list: Array = _move.steps
		var act: Dictionary = list[_step_i % list.size()]
		var t := 0.0 if fight.mood == "calm" else clampf((fight.mood_dur - fight.mood_left) / maxf(0.1, fight.mood_dur), 0.0, 1.0)
		var jump_y := 0.0
		match fight.mood:
			"run", "jerk", "wrap":
				var speed := float(act.get("speed", 80)) * speed_mult
				# Curva de velocidade: arranca, voa e freia.
				want = fight.run_dir * speed * (0.45 + 0.75 * sin(PI * clampf(t, 0.05, 0.95)))
				accel = 520.0
				if fight.countering:
					want *= 0.55
				if fight.mood == "wrap":
					depth += sin(t * TAU) * 28.0
			"dive":
				depth = minf(depth + 90.0 * sin(PI * t), float(plan.depth) + 20.0)
				want *= 0.4
				fight.hidden = fight.mud and t > 0.15 and t < 0.75
			"jump":
				jump_y = sin(PI * t)
				want = one.dir * 30.0
			"shock":
				want = sin(fight.time * 40.0) * 20.0
				accel = 900.0
			"stuck":
				want = sin(fight.time * 14.0) * 14.0
				depth += 12.0
			"cry", "sleep":
				want *= 0.15
			"tired":
				want *= 0.5
		if float(_move.get("current", 0.0)) != 0.0:
			want += current_dir() * 24.0
		elif current != 0.0:
			want += current * 10.0
		if fight.countering:
			want += fight.lean * 30.0
		elif holding:
			want += fight.lean * 45.0
		if fight.snagged:
			want = 0.0
		one.vel.x = move_toward(one.vel.x, want, accel * dt)
		one.pos.x = clampf(one.pos.x + one.vel.x * dt, -162.0, 162.0)
		var max_rise := 420.0 * dt
		if jump_y > 0.0:
			var height := float(d.fight.jump_height) * float(act.get("height", 1.0))
			# Sobe até a superfície, faz o arco no ar e volta.
			var target := lerpf(depth, -height, jump_y)
			one.pos.y = move_toward(one.pos.y, target, 900.0 * dt)
		else:
			one.pos.y = move_toward(one.pos.y, depth, max_rise)
		one.vel.y = (one.pos.y - one.prev.y) / dt
		if absf(one.vel.x) > 8.0:
			one.dir = 1 if one.vel.x > 0.0 else -1
		lure_vel = one.pos - lure
		lure = one.pos

	func current_dir() -> float:
		return current if current != 0.0 else 1.0

	func _collect(one: Swimmer) -> void:
		var reach := float(d.fight.bubble_reach)
		for bubble: Dictionary in bubbles:
			if not bubble.taken and one.pos.distance_to(Vector2(float(bubble.x), float(bubble.y))) <= reach:
				bubble.taken = true
				_emit("bubble", {"id": bubble.id, "coins": bubble.coins, "items": bubble.items, "chest": bubble.chest, "x": bubble.x, "y": bubble.y})

	# --- Rede -----------------------------------------------------------------------------------

	func _start_net() -> void:
		var one := fish[hooked]
		net.active = true
		net.center = float(d.world.net_x)
		net.half = float(d.world.net_half)
		net.pos = Vector2(net.center, 0.0)
		net.prev = net.pos
		net.time = 0.0
		line.length = 0.0
		line.heat = 0.0
		fight.progress = 1.0
		fight.mood = "calm"
		fight.warn_left = 0.0
		fight.snagged = false
		fight.hidden = false
		fight.dark = false
		fight.run_dir = 0
		one.vel = Vector2.ZERO
		holding = false
		_set_state("net")
		_emit("net")

	## O peixe está em cima do puçá?
	func in_net() -> bool:
		return state == "net" and absf(fish[hooked].pos.x - net.center) <= net.half

	func _step_net() -> void:
		var one := fish[hooked]
		var dt := LakeFishing.STEP
		net.time += dt
		var target := Vector2(net.center + float(d.net.amp) * sin(net.time * float(d.net.speed) + PI * 0.5), 10.0 + 4.0 * sin(net.time * 5.0))
		var next := one.pos.move_toward(target, 240.0 * dt)
		if absf(next.x - one.pos.x) > 0.2:
			one.dir = 1 if next.x > one.pos.x else -1
		one.vel = (next - one.pos) / dt
		one.pos = next
		lure = one.pos
		if net.time >= float(d.net.timeout):
			_land(false)

	func _net_tap() -> void:
		if in_net():
			_land(net.misses == 0)
			return
		net.misses += 1
		_emit("net_miss", {"misses": net.misses})
		if net.misses >= int(d.net.misses) or bool(plan.tutorial):
			_land(false)

	func _land(first_try: bool) -> void:
		net_first = first_try
		net.active = false
		_set_state("caught")
		_emit("caught", {"i": hooked, "paws": paws()})

	# --- Resultado --------------------------------------------------------------------------------

	func paws() -> int:
		return int(perfect_hook) + int(lost_knots == 0) + int(net_first)

	func result() -> Dictionary:
		var caught := state == "caught"
		var taken: Array = []
		var chest := false
		for bubble: Dictionary in bubbles:
			if bubble.taken:
				if bubble.chest:
					chest = true
				else:
					taken.append({"coins": int(bubble.coins), "items": bubble.items})
		var out := {"caught": caught, "done": finished(), "i": hooked, "id": "", "legend": false, "cm": 0.0, "class": "", "class_index": 0,
				"qty": 0, "perfect_hook": perfect_hook, "knots_lost": lost_knots, "net_first": net_first,
				"paws": paws() if caught else 0, "perfect": caught and paws() == 3, "bubbles": taken, "chest": chest,
				"reason": reason, "why": "" if caught else why, "seconds": fight.time}
		if hooked < 0:
			return out
		var one := fish[hooked]
		var cls: Dictionary = LakeFishing.catalog().classes[one.class_index]
		var qty := int(LakeFishing.species_def(one.id).get("qty", cls.get("qty", 1)))
		if one.id == str(d.fight.school_fish) and not bool(plan.tutorial):
			# O cardume vem atrás: fisgada no ponto e linha inteira trazem 2 ou 3.
			qty = maxi(qty, 1 + int(lost_knots == 0) + int(perfect_hook))
		if one.legend:
			qty = 0
		out.merge({"id": one.id, "legend": one.legend, "cm": one.cm, "class": one.size_class, "class_index": one.class_index, "qty": qty if caught else 0}, true)
		return out
