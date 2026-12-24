extends SceneTree
## Motor da lagoa viva (`LakeFishing`): plano, determinismo, replay, cada jeito chama, cada golpe acontece e pode
## ser vencido, ninguém nasce fora do fundo, peixe pedido sempre presente, toda briga termina, o tutorial não falha,
## no máximo três na água (chegadas), raridade pela tabela e sorte que acumula.

var motor: GDScript
var bot: GDScript
var failures := 0

const RODS := {"raso": "bamboo_rod", "meio": "reel_rod", "fundo": "angler_rod"}


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Lagoa: " + message)


func _opts(id: String, seed_value: int, extra: Dictionary = {}) -> Dictionary:
	var def: Dictionary = motor.call("species_def", id)
	var legend: bool = motor.call("catalog").legends.has(id)
	var opts := {"level": 5, "seed": seed_value, "rod": RODS[str(def.zone)], "bait": str(def.bait), "piece": "",
			"hour": {"night": "night", "morning": "morning"}.get(str(def.hour), "afternoon"),
			"wanted": [] if legend else [id], "legend": id if legend else ""}
	opts.merge(extra, true)
	return opts


func _target(plan: Dictionary, id: String) -> int:
	for row: Dictionary in plan.fish:
		if str(row.id) == id:
			return int(row.i)
	return -1


## Joga anotando o que a tela veria.
func _watch(plan: Dictionary, skill: String, seed_value: int, target: int, max_seconds: float = 240.0) -> Dictionary:
	var run: Object = motor.call("new_run", plan)
	var brain: Object = bot.Brain.new(skill, bot.SKILLS, seed_value)
	brain.target = target
	var moods := {}
	var events := {}
	var matched := false
	var jumped_out := false
	while not run.finished() and run.time < max_seconds:
		brain.think(run)
		run.step()
		for event: Dictionary in run.events:
			events[str(event.type)] = int(events.get(str(event.type), 0)) + 1
			if event.type == "mood":
				moods[str(event.mood)] = true
			if event.type == "warn":
				check(float(event.left) >= 0.35 - 0.001, "aviso curto demais: %s" % str(event))
		run.events.clear()
		if target >= 0 and run.fish[target].matching:
			matched = true
		if run.state == "fight" and run.fish[run.hooked].pos.y < -20.0:
			jumped_out = true
	return {"run": run, "moods": moods, "events": events, "matched": matched, "jumped": jumped_out}


func _run() -> void:
	motor = load("res://scripts/state/lake_fishing.gd")
	bot = load("res://tests/helpers/lake_bot.gd")
	var catalog: Dictionary = motor.call("catalog")
	var data: Dictionary = motor.call("data")
	var species: Array = catalog.fish.keys()
	var everything: Array = species + catalog.legends.keys()
	check(species.size() == 19 and catalog.legends.size() == 3 and catalog.pieces.size() == 6, "19 peixes, 3 lendas e 6 peças")

	# 1. Mesmo plano para a mesma entrada; semente muda a lagoa.
	var a: Dictionary = motor.call("plan", _opts("fish_cara", 77))
	check(str(a) == str(motor.call("plan", _opts("fish_cara", 77))), "1: plano determinístico")
	check(str(a.fish) != str(motor.call("plan", _opts("fish_cara", 78)).fish), "1: outra semente, outra lagoa")

	# 2. Lagoa: 2 ou 3 na água (1 ou 2 querem a isca), cada um no seu fundo; pedido sempre presente, mesmo fora da hora.
	for id: String in everything:
		var def: Dictionary = motor.call("species_def", id)
		var legend: bool = catalog.legends.has(id)
		for n in 25:
			var opts := _opts(id, 1000 + n * 31, {"level": 1 + n % 10, "hour": ["morning", "afternoon", "night"][n % 3], "streak": n % 5})
			if legend:
				opts.hour = "afternoon"
			var plan: Dictionary = motor.call("plan", opts)
			var inside: Array = (plan.fish as Array).filter(func(row: Dictionary) -> bool: return bool(row.present))
			var liked := inside.filter(func(row: Dictionary) -> bool: return bool(row.ok)).size()
			check(inside.size() >= 2 and inside.size() <= 3 and liked >= 1 and liked <= 2, "2: %d na água, %d da isca (%s)" % [inside.size(), liked, id])
			check(_target(plan, id) >= 0, "2: pedido %s ausente (semente %d)" % [id, n])
			for row: Dictionary in plan.fish:
				var band: Dictionary = data.bands[str(row.band) if bool(row.ok) else str(data.bait_band.get(str(plan.bait), "raso"))]
				check(float(row.y) >= float(band.top) and float(row.y) <= float(band.bottom), "2: %s nasceu fora do fundo (%.0f)" % [row.id, float(row.y)])
				check(float(row.x) >= -170.0 and float(row.x) <= 170.0, "2: fora da lagoa")
				var cm: Array = motor.call("species_def", str(row.id)).cm
				check(float(row.cm) >= float(cm[0]) and float(row.cm) <= float(cm[1]), "2: tamanho de " + str(row.id))
		if not legend and not bool(def.get("secret", false)):
			var large: Dictionary = motor.call("plan", _opts(id, 5, {"want_large": true}))
			check(int(large.fish[_target(large, id)].class_index) >= 2, "2: pedido de peixe grande " + id)
	var gold: Dictionary = motor.call("plan", _opts("fish_golden", 9))
	check((gold.fish as Array).filter(func(row: Dictionary) -> bool: return bool(row.ok)).size() == 1, "2: minhoca gorda só chama o dourado")
	# Sem pedido, peixe de hora errada não aparece; o vaga-lume traz os da noite.
	var night_seen := 0
	var glow_seen := 0
	for n in 40:
		var day: Dictionary = motor.call("plan", _opts("fish_lambari", n, {"wanted": [], "hour": "afternoon"}))
		night_seen += (day.fish as Array).filter(func(row: Dictionary) -> bool: return str(motor.call("species_def", str(row.id)).hour) != "any" and int(motor.call("species_def", str(row.id)).rarity) >= 2).size()
		var lit: Dictionary = motor.call("plan", _opts("fish_lambari", n, {"wanted": [], "hour": "afternoon", "piece": "glow"}))
		glow_seen += (lit.fish as Array).filter(func(row: Dictionary) -> bool: return str(motor.call("species_def", str(row.id)).hour) == "night").size()
	check(night_seen > 0, "2: o raro nunca vem fora da hora")
	check(glow_seen > 0, "2: o vaga-lume traz os da noite")

	# 3. Replay = partida ao vivo.
	for id: String in ["fish_lambari", "fish_cara", "fish_matrinxa", "fish_traira", "legend_vovo"]:
		for n in 3:
			var plan: Dictionary = motor.call("plan", _opts(id, 300 + n, {"level": 10}))
			var live: Object = _watch(plan, "medium", n, _target(plan, id)).run
			var report: Dictionary = JSON.parse_string(JSON.stringify(live.report()))
			var again: Object = motor.call("replay", plan, report)
			check(again.state == live.state and again.steps == live.steps and str(again.result()) == str(live.result()),
					"3: replay diferente em %s #%d: %s / %s" % [id, n, str(again.result()), str(live.result())])

	# 4. Cada jeito chama o seu peixe, e cada golpe acontece e pode ser vencido.
	for id: String in everything:
		var def: Dictionary = motor.call("species_def", id)
		var wanted_moods := {}
		var moves: Array = [str(def.move)]
		if catalog.legends.has(id):
			moves = data.legend_phases[id]
		# Quem tem a briga nova (lake_duel_test) não usa mais os golpes antigos.
		if data.duel.species.has(id):
			moves = []
		for move: String in moves:
			for step: Dictionary in data.moves[move].steps:
				wanted_moods[str(step.a)] = true
		var moods := {}
		var matched := false
		var caught := 0
		var tried := 0
		for n in 40:
			var plan: Dictionary = motor.call("plan", _opts(id, 2000 + n * 13, {"level": 4}))
			var out := _watch(plan, "good", n, _target(plan, id))
			var run: Object = out.run
			check(run.finished(), "4: %s não terminou (%s em %.0f s)" % [id, run.state, run.time])
			check(run.fight.time <= 120.0, "4: briga longa demais " + id)
			matched = matched or bool(out.matched)
			if run.hooked >= 0 and run.fish[run.hooked].id == id:
				tried += 1
				moods.merge(out.moods, true)
				if run.state == "caught":
					caught += 1
			var all_moods := wanted_moods.keys().all(func(mood: String) -> bool: return moods.has(mood))
			if matched and caught >= 2 and all_moods:
				break
		check(matched, "4: o jeito de %s (%s) nunca chamou" % [id, def.likes])
		check(tried > 0 and caught > 0, "4: %s nunca foi pego (fisgado %d)" % [id, tried])
		for mood: String in wanted_moods:
			check(moods.has(mood), "4: golpe %s de %s nunca aconteceu" % [mood, id])

	# 5. Toda briga termina em até 120 s, com quem só segura e com quem solta e nunca mais toca.
	for id: String in ["fish_lambari", "fish_carp", "fish_pintado", "legend_barriguda"]:
		for n in 4:
			var plan: Dictionary = motor.call("plan", _opts(id, 400 + n))
			var held: Object = _watch(plan, "holder", n, _target(plan, id)).run
			check(held.finished() and held.fight.time <= 120.0, "5: só segura não termina " + id)
			var run: Object = motor.call("new_run", plan)
			var brain: Object = bot.Brain.new("good", bot.SKILLS, n)
			brain.target = _target(plan, id)
			while run.state != "fight" and run.time < 200.0:
				brain.think(run)
				run.step()
			run.release()
			var guard := 0
			while not run.finished() and guard < 60 * 130:
				run.step()
				guard += 1
			check(run.finished() and run.fight.time <= 120.0, "5: briga parada não termina " + id)

	# 6. Toques aleatórios nunca travam o motor.
	var rng := RandomNumberGenerator.new()
	for n in 12:
		rng.seed = n
		var plan: Dictionary = motor.call("plan", _opts("fish_tilapia", 600 + n, {"level": 10}))
		var run: Object = motor.call("new_run", plan)
		for k in 60 * 90:
			if rng.randf() < 0.05:
				run.press(rng.randf_range(-170, 170))
			if rng.randf() < 0.04:
				run.release()
			if rng.randf() < 0.1:
				run.move(rng.randf_range(-40, 40), rng.randf_range(-40, 40))
			if rng.randf() < 0.01:
				run.tap_at(Vector2(rng.randf_range(-170, 170), rng.randf_range(0, 900)))
				run.tap_dog()
			run.step()
			check(run.lure.is_finite() and absf(run.lure.x) <= 200.0, "6: isca fora do mundo")
			if run.finished():
				break
		check(run.fight.time <= 120.0, "6: briga > 120 s")

	# 7. Tutorial: só lambari, a janela da mordida não acaba e a primeira captura não falha.
	for skill: String in ["holder", "medium"]:
		for n in 8:
			var plan: Dictionary = motor.call("plan", _opts("fish_lambari", 700 + n, {"tutorial": true, "level": 1, "wanted": []}))
			var run: Object = _watch(plan, skill, n, -1).run
			check(run.state == "caught" and run.fish[run.hooked].id == "fish_lambari", "7: tutorial falhou (%s %s)" % [skill, run.state])

	# 8. Mordida: passar da hora solta, ele continua ali e volta a morder; mexer na beliscada não espanta.
	var plan8: Dictionary = motor.call("plan", _opts("fish_tilapia", 81, {"level": 1}))
	var run8: Object = motor.call("new_run", plan8)
	var brain8: Object = bot.Brain.new("good", bot.SKILLS, 1)
	brain8.target = _target(plan8, "fish_tilapia")
	while run8.state != "nibble" and run8.state != "bite" and run8.time < 120.0:
		brain8.think(run8)
		run8.step()
	for k in 20:
		run8.release()
		run8.press()
		run8.move(6.0 if k % 2 == 0 else -6.0, 0.0)
		run8.step()
		if run8.state == "bite":
			break
	check(run8.misses == 0, "8: mexer na beliscada espantou")
	run8.release()
	while run8.state != "bite" and run8.time < 120.0:
		run8.step()
	for k in 150:
		run8.step()
	check(run8.state == "lure" and run8.misses == 1 and run8.hooked < 0 and run8.fish[brain8.target].present, "8: perdeu a hora (%s)" % run8.state)
	for k in 600:
		if run8.state == "bite":
			break
		run8.step()
	check(run8.state == "bite", "8: ele volta a morder")
	# Fisgar puxando para cima, sem tocar de novo.
	var plan8b: Dictionary = motor.call("plan", _opts("fish_tilapia", 82))
	var run8b: Object = motor.call("new_run", plan8b)
	var brain8b: Object = bot.Brain.new("good", bot.SKILLS, 2)
	brain8b.target = _target(plan8b, "fish_tilapia")
	while run8b.state != "bite" and run8b.time < 120.0:
		brain8b.think(run8b)
		run8b.step()
	if not run8b.holding:
		run8b.press()
	for k in 6:
		if run8b.state == "bite":
			run8b.move(0.0, -5.0)
			run8b.step()
	check(run8b.state == "fight", "8: puxar para cima fisga (%s)" % run8b.state)
	for k in 600:
		if run8.state == "lure":
			break
		run8.step()
	run8.recast()
	check(run8.state == "aim", "8: recolher volta a mirar")

	# 9. A isca desce sozinha e para; boinha segura em cima; chumbada desce mais rápido.
	var depths := {}
	for piece: String in ["", "float", "sinker"]:
		var plan: Dictionary = motor.call("plan", _opts("fish_carp", 3, {"piece": piece}))
		var run: Object = motor.call("new_run", plan)
		run.press()
		run.release()
		for k in 60:
			run.step()
		depths[piece + " meio"] = run.lure.y
		for k in 240:
			run.step()
		depths[piece] = run.lure.y
		check(run.state == "lure", "9: desce e para (%s)" % run.state)
	check(depths["float"] <= 120.0 and depths[""] > 400.0 and depths[""] < 640.0 and depths["sinker meio"] > depths[" meio"] + 20.0, "9: descida %s" % str(depths))

	# 10. Só o jeito certo faz morder: isca largada e só reposicionar não fisgam; com pouco tempo de gesto, fisga.
	for id: String in ["fish_lambari", "fish_cara", "fish_mandi", "fish_carp", "fish_cascudo", "fish_matrinxa", "fish_tucunare", "fish_pintado"]:
		var bites := {"good": 0, "idle": 0, "mover": 0}
		for skill: String in bites:
			for n in 4:
				var plan: Dictionary = motor.call("plan", _opts(id, 900 + n * 17, {"level": 4}))
				var run: Object = motor.call("new_run", plan)
				var brain: Object = bot.Brain.new(skill, bot.SKILLS, n)
				brain.target = _target(plan, id)
				while run.time < 45.0 and run.state != "bite":
					brain.think(run)
					run.step()
					run.events.clear()
				if run.state == "bite" and (skill != "good" or run.suitor == brain.target):
					bites[skill] += 1
		check(bites.idle == 0 and bites.mover == 0, "10: %s morde sem o jeito %s" % [id, str(bites)])
		check(bites.good >= 2, "10: %s não morde com o jeito certo %s" % [id, str(bites)])

	# 11. Sem o jeito, o "?" para na curiosidade e o peixe desiste (eventos bored/leave); o que a tela lê.
	var plan11: Dictionary = motor.call("plan", _opts("fish_tambaqui", 41))
	var run11: Object = motor.call("new_run", plan11)
	var one: Object = run11.fish[_target(plan11, "fish_tambaqui")]
	check(one.want == one.likes and one.hates == "fast" and not one.curious and not one.hating and one.present and one.wrong == "" and one.rarity == 1, "11: campos do peixe")
	run11.press()
	run11.drag((one.pos.x - run11.aim_x) / 1.5)
	run11.release()
	var bored := 0
	var left := 0
	var peak := 0.0
	for k in 60 * 25:
		if k == 120:
			run11.press()
			run11.move(8.0, 4.0)
		run11.step()
		peak = maxf(peak, one.interest)
		for event: Dictionary in run11.events:
			bored += int(event.type == "bored" and event.i == one.i)
			left += int(event.type == "leave" and event.i == one.i)
		run11.events.clear()
	check(peak <= 0.4 and bored == 1 and left == 1, "11: sem o jeito só fica curioso (%.2f, %d, %d)" % [peak, bored, left])
	# Isca errada: olha, não enche o "?" e vai embora.
	for row: Dictionary in plan11.fish:
		if not bool(row.ok) and bool(row.present):
			var run11b: Object = motor.call("new_run", plan11)
			var other: Object = run11b.fish[int(row.i)]
			check(other.wrong in ["bait", "rod"] and other.right_bait != "bait_dough" and other.right_rod != "", "11: aviso de isca errada")
			run11b.press()
			run11b.drag((other.home.x - run11b.aim_x) / 1.5)
			run11b.release()
			var refused := 0
			for k in 60 * 20:
				run11b.step()
				if other.present:
					check(other.interest <= 0.0, "11: isca errada encheu o ?")
				for event: Dictionary in run11b.events:
					refused += int(event.type == "refuse" and event.i == other.i)
				run11b.events.clear()
			check(refused >= 1, "11: isca errada não foi recusada (%s)" % other.id)
			break

	# 12. Lagoa espalhada e sem repetir espécie da isca; ajuda pela tentativa vai no plano e no replay.
	for n in 20:
		var plan: Dictionary = motor.call("plan", _opts("fish_tilapia", 1200 + n))
		var near := INF
		var shown: Array = (plan.fish as Array).filter(func(row: Dictionary) -> bool: return bool(row.present))
		for a_row: Dictionary in shown:
			for b_row: Dictionary in shown:
				if int(a_row.i) < int(b_row.i):
					near = minf(near, Vector2(a_row.x, a_row.y).distance_to(Vector2(b_row.x, b_row.y)))
		check(near >= 60.0, "12: peixes amontoados (%.0f)" % near)
		var picks: Array = shown.filter(func(row: Dictionary) -> bool: return bool(row.ok)).map(func(row: Dictionary) -> String: return str(row.id))
		check(picks.size() >= 1 and picks.size() <= 2, "12: peixes da isca na água %s" % str(picks))
	var helped: Dictionary = motor.call("plan", _opts("fish_carp", 7, {"help": {"fish_carp": {"knots": 2, "warn": 1.3}}}))
	var live12: Object = _watch(helped, "good", 3, _target(helped, "fish_carp")).run
	if live12.hooked >= 0 and live12.fish[live12.hooked].id == "fish_carp":
		check(live12.line.knots_max == 5, "12: dois nós a mais (%d)" % live12.line.knots_max)
	var again12: Object = motor.call("replay", helped, JSON.parse_string(JSON.stringify(live12.report())))
	check(str(again12.result()) == str(live12.result()), "12: replay com ajuda")

	# 13. Chegadas: nunca mais de três na água, sempre volta alguém que quer a isca, e o replay dá o mesmo.
	for n in 4:
		var plan: Dictionary = motor.call("plan", _opts("fish_tilapia", 1500 + n, {"level": 6, "wanted": []}))
		var live: Object = motor.call("new_run", plan)
		var brain: Object = bot.Brain.new("mover", bot.SKILLS, n)
		var arrived := 0
		var without := 0
		var worst := 0
		for k in 60 * 180:
			brain.think(live)
			live.step()
			var inside := 0
			var liked := 0
			for fish: Object in live.fish:
				inside += int(fish.present)
				liked += int(fish.present and fish.ok and fish.state != "leave")
			check(inside <= 3, "13: %d na água" % inside)
			without = 0 if liked > 0 else without + 1
			worst = maxi(worst, without)
			for event: Dictionary in live.events:
				arrived += int(event.type == "arrive")
			live.events.clear()
		check(arrived >= 4, "13: a lagoa não se renova (%d)" % arrived)
		check(worst <= 60 * 6, "13: %.1f s sem ninguém da isca" % (worst / 60.0))
		var again: Object = motor.call("replay", plan, JSON.parse_string(JSON.stringify(live.report())))
		var here := func(run: Object) -> String: return str(run.fish.map(func(fish: Object) -> Array: return [fish.present, fish.pos.snapped(Vector2.ONE)]))
		check(here.call(again) == here.call(live), "13: replay das chegadas diferente")

	# 14. Raridade pela tabela (±2 pontos) e sorte que acumula (no vigésimo lançamento vem um raro).
	var table: Array = data.rarity.weights
	var rng14 := RandomNumberGenerator.new()
	rng14.seed = 14
	for band: String in ["raso", "meio", "fundo"]:
		var pool: Array = motor.call("_pool", band, "morning", "glow")
		var seen := [0, 0, 0, 0]
		for n in 4000:
			seen[int(motor.call("species_def", str(motor.call("_draw", pool, [], rng14))).rarity)] += 1
		for tier in 4:
			check(absf(seen[tier] / 40.0 - float(table[tier])) <= 2.0, "14: %s raridade %d = %.1f%%" % [band, tier, seen[tier] / 40.0])
		var bait: String = {"raso": "bait_worm", "meio": "bait_dough", "fundo": "bait_lure"}[band]
		var total := 0.0
		for row: Dictionary in motor.call("rarity_chances", bait, "morning", "glow"):
			total += float(row.chance)
		check(absf(total - 1.0) < 0.001, "14: chances somam %.3f" % total)
	for n in 30:
		var plan: Dictionary = motor.call("plan", _opts("fish_tilapia", 1700 + n, {"wanted": [], "piece": "glow", "hour": "morning", "rare_wait": 19}))
		check(bool(plan.rare), "14: a sorte cheia não trouxe raro (semente %d)" % n)

	# 15. Sorte alta não some com os comuns quando não há raro na hora.
	var common := 0
	for n in 200:
		common += int(str(motor.call("_draw", motor.call("_pool", "raso", "afternoon", ""), [], rng14, 200)) in ["fish_lambari", "fish_tilapia"])
	check(common > 90, "15: comuns sumiram com a sorte alta (%d de 200)" % common)

	# 16. A hora é preferência: à tarde o raro vem com um terço do peso e a sorte cheia vale.
	for bait: String in ["bait_worm", "bait_dough", "bait_lure"]:
		var rare_share := 0.0
		for row: Dictionary in motor.call("rarity_chances", bait, "afternoon", ""):
			if int(row.rarity) >= 2:
				rare_share += float(row.chance)
		check(absf(rare_share - 0.04) < 0.002, "16: %s raro à tarde %.3f" % [bait, rare_share])
	for n in 20:
		var late: Dictionary = motor.call("plan", _opts("fish_tilapia", 1900 + n, {"wanted": [], "hour": "afternoon", "rare_wait": 19}))
		check(bool(late.rare), "16: a sorte cheia falhou à tarde (semente %d)" % n)

	print("LAKE_FISHING " + ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(0 if failures == 0 else 1)
