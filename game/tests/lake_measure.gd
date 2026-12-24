extends SceneTree
## Medida (não é teste): godot --headless --path game -s res://tests/lake_measure.gd -- --bot=medium --zone=raso --rounds=40 [--level=3] [--fish=fish_cara]
## Imprime por peixe: % de captura, duração mediana da briga, tempo mediano até a mordida e por que escapou.
## Zonas: raso, meio, fundo, lenda. Cada peixe é jogado com a vara do seu fundo, a isca certa e sem peça.

const RODS := {"raso": "bamboo_rod", "meio": "reel_rod", "fundo": "angler_rod"}
const BAITS := {"raso": "bait_worm", "meio": "bait_dough", "fundo": "bait_lure"}


func _initialize() -> void:
	var bot_name := "medium"
	var zone := "raso"
	var rounds := 30
	var level := 0
	var only := ""
	var piece := ""
	var test := "fight"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--test="):
			test = arg.substr(7)
		elif arg.begins_with("--bot="):
			bot_name = arg.substr(6)
		elif arg.begins_with("--zone="):
			zone = arg.substr(7)
		elif arg.begins_with("--rounds="):
			rounds = int(arg.substr(9))
		elif arg.begins_with("--level="):
			level = int(arg.substr(8))
		elif arg.begins_with("--fish="):
			only = arg.substr(7)
		elif arg.begins_with("--piece="):
			piece = arg.substr(8)
	var motor: GDScript = load("res://scripts/state/lake_fishing.gd")
	var bot: GDScript = load("res://tests/helpers/lake_bot.gd")
	var ids: Array = []
	var catalog: Dictionary = motor.call("catalog")
	if zone == "lenda":
		ids = catalog.legends.keys()
	else:
		for id: String in catalog.fish:
			if str(catalog.fish[id].zone) == zone:
				ids.append(id)
	if only != "":
		ids = [only]
	if test == "lure":
		_lure_test(motor, bot, ids, rounds)
		quit()
		return
	var started := Time.get_ticks_msec()
	for id: String in ids:
		var def: Dictionary = motor.call("species_def", id)
		var band := str(def.zone)
		var legend: bool = catalog.legends.has(id)
		var lv: int = level if level > 0 else (5 if legend else int({"raso": 2, "meio": 4, "fundo": 6}[band]))
		var caught := 0
		var hooked := 0
		var fights: Array = []
		var bites: Array = []
		var why := {}
		var knots := 0.0
		var played := 0
		var other := 0
		for r in rounds * 3:
			if played - other >= rounds:
				break
			if Time.get_ticks_msec() - started > 55000:
				break
			var opts := {"level": lv, "seed": 100 + r * 613 + hash(id) % 997, "rod": RODS[band], "bait": str(def.bait), "piece": piece,
					"hour": "night" if str(def.hour) == "night" else ("morning" if str(def.hour) == "morning" else "afternoon"),
					"wanted": [] if legend else [id], "legend": id if legend else ""}
			var plan: Dictionary = motor.call("plan", opts)
			var target := -1
			for row: Dictionary in plan.fish:
				if str(row.id) == id:
					target = int(row.i)
					break
			if target < 0:
				continue
			played += 1
			var out: Dictionary = bot.call("play", plan, bot_name, r, target)
			var run: Object = out.run
			if float(out.bite_at) >= 0.0:
				bites.append(float(out.bite_at))
			if run.hooked >= 0:
				if str(run.fish[run.hooked].id) != id:
					other += 1
					continue
				hooked += 1
				if run.state == "caught":
					caught += 1
					fights.append(run.fight.time)
				else:
					why[run.reason] = int(why.get(run.reason, 0)) + 1
				knots += run.lost_knots
			else:
				why["sem_fisgar"] = int(why.get("sem_fisgar", 0)) + 1
		fights.sort()
		bites.sort()
		print("MED bot=%s fish=%s level=%d n=%d outro=%d pegou=%d%% briga=%.1f (%.1f-%.1f) morde=%.1f nos=%.2f falhas=%s" % [bot_name, id, lv, played - other, other,
				roundi(100.0 * caught / maxf(1.0, played - other)), fights[fights.size() / 2] if not fights.is_empty() else -1.0,
				fights[fights.size() / 10] if not fights.is_empty() else -1.0, fights[fights.size() * 9 / 10] if not fights.is_empty() else -1.0,
				bites[bites.size() / 2] if not bites.is_empty() else -1.0, knots / maxf(1.0, hooked), str(why)])
	quit()


## Atração: quem faz o gesto certo é mordido em quanto tempo; gesto de outro peixe, isca largada e
## reposicionar sem parar não podem fisgar.
func _lure_test(motor: GDScript, bot: GDScript, ids: Array, rounds: int) -> void:
	var catalog: Dictionary = motor.call("catalog")
	for id: String in ids:
		var def: Dictionary = motor.call("species_def", id)
		var band := str(def.zone)
		var others: Array[String] = []
		for other: String in catalog.fish:
			var likes := str(catalog.fish[other].likes)
			if str(catalog.fish[other].zone) == band and other != "fish_golden" and likes != str(def.likes) and likes not in others:
				others.append(likes)
		var right := _bites(motor, bot, id, "beginner", "", rounds, 45.0)
		var wrong: Array = []
		var wrong_total := 0.0
		for likes: String in others:
			var share: Dictionary = _bites(motor, bot, id, "beginner", likes, maxi(4, rounds / 3), 30.0)
			wrong_total += float(share.target)
			if float(share.target) > 0.0:
				wrong.append("%s=%d%%" % [likes, roundi(share.target)])
		var idle := _bites(motor, bot, id, "idle", "", rounds, 45.0)
		var mover := _bites(motor, bot, id, "mover", "", rounds, 45.0)
		print("LURE fish=%s certo=%d%% tempo=%.1f errado=%.1f%% %s nada=%d%% reposiciona=%d%% %s" % [id, roundi(right.target), right.time,
				wrong_total / maxf(1.0, others.size()), str(wrong), roundi(idle.any), roundi(mover.any), str(mover.who)])


## {target: % em que o peixe pedido mordeu, any: % em que algum mordeu, time: mediana até ele morder}
func _bites(motor: GDScript, bot: GDScript, id: String, skill: String, gesture: String, rounds: int, seconds: float) -> Dictionary:
	var def: Dictionary = motor.call("species_def", id)
	var band := str(def.zone)
	var legend: bool = motor.call("catalog").legends.has(id)
	var target_hits := 0
	var any := 0
	var who := {}
	var times: Array = []
	for r in rounds:
		var plan: Dictionary = motor.call("plan", {"level": 5 if legend else int({"raso": 2, "meio": 4, "fundo": 6}[band]),
				"seed": 100 + r * 613 + hash(id) % 997, "rod": RODS[band], "bait": str(def.bait),
				"hour": "night" if str(def.hour) == "night" else ("morning" if str(def.hour) == "morning" else "afternoon"),
				"wanted": [] if legend else [id], "legend": id if legend else ""})
		var target := -1
		for row: Dictionary in plan.fish:
			if str(row.id) == id:
				target = int(row.i)
				break
		var run: Object = motor.call("new_run", plan)
		var brain: Object = bot.Brain.new(skill, bot.SKILLS, r)
		brain.target = target
		brain.gesture = gesture
		while run.time < seconds and run.state != "bite":
			brain.think(run)
			run.step()
			run.events.clear()
		if run.state == "bite":
			any += 1
			var liked := str(run.fish[run.suitor].likes)
			who[liked] = int(who.get(liked, 0)) + 1
			if run.suitor == target:
				target_hits += 1
				times.append(run.time)
	times.sort()
	return {"who": who, "target": 100.0 * target_hits / rounds, "any": 100.0 * any / rounds, "time": times[times.size() / 2] if not times.is_empty() else -1.0}
