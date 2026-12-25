extends SceneTree
## A pescaria inteira pelo motor (`LakeFishing`): plano (quem está em cada fundo, raridade, sorte), uma partida de cada peixe e
## lenda pelo robô, replay pelos toques, quem não joga não pega, toques aleatórios e a primeira pescaria.
## O motor em si é comparado com o laboratório no `lake_port_test`.

const MOTOR := "res://scripts/state/lake_fishing.gd"
const LakePlay := preload("res://tests/helpers/lake_play.gd")
const RODS := {"raso": "bamboo_rod", "meio": "reel_rod", "fundo": "angler_rod"}
const LIMIT := 60 * 150

var motor: GDScript
var catalog: Dictionary
var data: Dictionary
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Lagoa: " + message)


func _opts(id: String, seed_value: int, extra: Dictionary = {}) -> Dictionary:
	var def: Dictionary = motor.call("species_def", id)
	var legend: bool = motor.call("is_legend", id)
	var opts := {"level": 5, "seed": seed_value, "rod": RODS[str(def.zone)], "bait": str(def.bait), "piece": "", "hour": "afternoon",
			"wanted": [] if legend else [id], "legend": id if legend else ""}
	opts.merge(extra, true)
	return opts


func _ids(plan: Dictionary, rows: Array) -> Array:
	return rows.map(func(i: int) -> String: return str(plan.fish[i].id))


func _play(plan: Dictionary, skill: String) -> Object:
	var run: Object = motor.call("new_run", plan)
	var player := LakePlay.bot(skill)
	while not run.finished() and run.steps < LIMIT:
		player.think(run)
		run.step()
		run.lake.events.clear()
		if run.duel != null:
			run.duel.events.clear()
	return run


func _run() -> void:
	motor = load(MOTOR)
	catalog = motor.call("catalog")
	data = motor.call("data")
	_plans()
	_rarity()
	_everyone()
	_lazy()
	_noise()
	_first_time()
	print("LAKE_FISHING " + ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(0 if failures == 0 else 1)


## 1. Mesma entrada, mesmo plano; três na água em cada fundo e fila atrás; o pedido sempre está lá.
func _plans() -> void:
	check(catalog.fish.size() == 19 and catalog.legends.size() == 3 and catalog.pieces.size() == 6, "1: 19 peixes, 3 lendas e 6 ajudas")
	var one: Dictionary = motor.call("plan", _opts("fish_cara", 77))
	check(str(one) == str(motor.call("plan", _opts("fish_cara", 77))) and str(one.fish) != str(motor.call("plan", _opts("fish_cara", 78)).fish), "1: semente")
	for id: String in catalog.fish.keys() + catalog.legends.keys():
		var def: Dictionary = motor.call("species_def", id)
		var golden := bool(def.get("secret", false))
		for n in 12:
			var plan: Dictionary = motor.call("plan", _opts(id, 1000 + n * 31, {"level": 1 + n % 10, "hour": ["morning", "afternoon", "night"][n % 3], "streak": n % 5}))
			check(id in _ids(plan, plan.front[str(def.zone)]), "1: %s pedido e ausente" % id)
			for band: String in plan.front:
				check((plan.front[band] as Array).size() == (1 if golden and band == "raso" else int(data.plan.fish)), "1: quantos no %s" % band)
				for i: int in plan.front[band] + plan.queue[band]:
					var row: Dictionary = plan.fish[i]
					var cm: Array = motor.call("species_def", str(row.id)).cm
					check(str(row.band) == band and str(motor.call("species_def", str(row.id)).zone) == band, "1: %s fora do fundo" % row.id)
					check(float(row.cm) >= float(cm[0]) and float(row.cm) <= float(cm[1]) and float(row.diff) >= 0.0 and float(row.diff) <= 2.0, "1: ficha de " + str(row.id))
		if not golden and not motor.call("is_legend", id):
			var large: Dictionary = motor.call("plan", _opts(id, 5, {"want_large": true}))
			check((large.front[str(def.zone)] as Array).any(func(i: int) -> bool: return int(large.fish[i].class_index) >= 2), "1: pedido de peixe grande em " + str(def.zone))
	var lit := 0
	for n in 30:
		var plan: Dictionary = motor.call("plan", _opts("fish_lambari", n, {"wanted": [], "piece": "glow"}))
		lit += (plan.fish as Array).filter(func(row: Dictionary) -> bool: return str(motor.call("species_def", str(row.id)).hour) == "night").size()
		for bubble: Dictionary in plan.bubbles:
			check(float(bubble.x) >= 40.0 and float(bubble.x) <= 320.0 and float(bubble.y) >= 90.0 and float(bubble.y) <= float(data.call.base.floor), "1: bolha fora da água")
	check(lit > 0, "1: o vaga-lume traz os da noite")


## 2. Raridade pela tabela (±2 pontos), sorte que acumula e a hora como preferência.
func _rarity() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	for band: String in ["raso", "meio", "fundo"]:
		var pool: Array = motor.call("_pool", band, "morning", "glow")
		var seen := [0, 0, 0, 0]
		for n in 3000:
			seen[int(motor.call("species_def", str(motor.call("_draw", pool, [], rng))).rarity)] += 1
		for tier in 4:
			check(absf(seen[tier] / 30.0 - float(data.rarity.weights[tier])) <= 2.0, "2: %s raridade %d = %.1f%%" % [band, tier, seen[tier] / 30.0])
	var late := (float(data.rarity.weights[2]) + float(data.rarity.weights[3])) / 100.0 * float(data.rarity.off_hour)
	for bait: String in ["bait_worm", "bait_dough", "bait_lure"]:
		var total := 0.0
		var rare := 0.0
		for row: Dictionary in motor.call("rarity_chances", bait, "afternoon", ""):
			total += float(row.chance)
			rare += float(row.chance) if int(row.rarity) >= 2 else 0.0
		check(absf(total - 1.0) < 0.001 and absf(rare - late) < 0.002, "2: %s soma %.3f, raro à tarde %.3f" % [bait, total, rare])
	for n in 20:
		var plan: Dictionary = motor.call("plan", _opts("fish_tilapia", 1700 + n, {"wanted": [], "rare_wait": 19}))
		check(bool(plan.rare), "2: a sorte cheia não trouxe raro (semente %d)" % n)


## 3. Cada peixe e cada lenda: chega, briga, termina, e o replay pelos toques dá o mesmo.
func _everyone() -> void:
	var caught := 0
	var n := 0
	for id: String in catalog.fish.keys() + catalog.legends.keys():
		n += 1
		var plan: Dictionary = motor.call("trial_plan", id, 40 + n, 0.6)
		plan.fish[0].extra_knots = 2 if n == 3 else 0
		var run := _play(plan, "good")
		check(run.finished() and run.plan.fish[run.hooked].id == id, "3: %s não terminou (%s)" % [id, run.state])
		if not run.finished():
			continue
		caught += int(run.state == "caught")
		if n % 3 == 0:
			var again: Object = motor.call("replay", plan, JSON.parse_string(JSON.stringify(run.report())))
			check(again.state == run.state and again.steps == run.steps and str(again.result()) == str(run.result()), "3: replay diferente em " + id)
		if n == 3 and run.hooked == 0:
			check(run.duel.knots_max == int(data.duel.base.knots) + 2, "3: nós da ajuda pela tentativa")
	check(caught >= 16, "3: o bom jogador pegou só %d de 22" % caught)


## 4. Quem não toca não pega nada; quem chama e na briga só segura perde quase sempre.
func _lazy() -> void:
	var held := 0
	for n in 6:
		var plan: Dictionary = motor.call("plan", _opts("fish_lambari", 400 + n))
		var idle: Object = motor.call("new_run", plan)
		for k in 60 * 25:
			idle.step()
			idle.lake.events.clear()
		check(idle.state == "lake" and idle.hooked < 0, "4: pegou sem tocar")
		held += int(_play(plan, "holder").state == "caught")
	check(held <= 1, "4: só segurando pegou %d de 6" % held)


## 5. Toques aleatórios nunca travam nem levam a isca para fora do mundo.
func _noise() -> void:
	var rng := RandomNumberGenerator.new()
	for n in 6:
		rng.seed = n
		var run: Object = motor.call("new_run", motor.call("plan", _opts("fish_tilapia", 600 + n, {"level": 10})))
		if n >= 3:
			run.start_fight(int(run.plan.front.raso[0]))
		for k in 60 * 40:
			var roll := rng.randf()
			if roll < 0.06:
				run.press()
			elif roll < 0.1:
				run.release()
			elif roll < 0.2:
				run.stick(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
				run.move(rng.randf_range(-40.0, 40.0), rng.randf_range(-40.0, 40.0))
			elif roll < 0.21:
				run.poke(rng.randf_range(0.0, 360.0), rng.randf_range(0.0, 900.0))
				run.tap()
				run.tap_dog()
			elif roll < 0.215:
				run.reel()
			elif roll < 0.22:
				run.set_bait(["bait_worm", "bait_dough", "bait_lure"][rng.randi_range(0, 2)])
				run.set_help(["", "float", "sinker"][rng.randi_range(0, 2)])
			run.step()
			run.lake.events.clear()
			check(is_finite(run.lake.bait_x) and is_finite(run.lake.bait_y) and run.lake.bait_x >= 0.0 and run.lake.bait_x <= 360.0, "5: isca fora do mundo")
			if run.finished():
				break


## 6. Primeira pescaria: só lambari no raso e até quem joga mal pega.
func _first_time() -> void:
	for n in 4:
		var plan: Dictionary = motor.call("plan", _opts("fish_lambari", 700 + n, {"tutorial": true, "level": 1, "wanted": []}))
		check(_ids(plan, plan.front.raso) == ["fish_lambari", "fish_lambari"] and (plan.bubbles as Array).is_empty(), "6: quem está na água")
		var run := _play(plan, "beginner")
		check(run.state == "caught" and run.result().id == "fish_lambari" and int(run.result().qty) == 1, "6: a primeira falhou (%s)" % run.state)
