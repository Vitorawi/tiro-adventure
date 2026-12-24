extends SceneTree
## Medida da briga nova (não é teste): % na rede depois de fisgado, duração da briga e por que escapou.
## godot --headless --path game -s res://tests/lake_duel_measure.gd -- [--rounds=60] [--bot=medium] [--fish=fish_pintado]

const ZONES := {"fish_lambari": ["bamboo_rod", "bait_worm", 2], "fish_tambaqui": ["reel_rod", "bait_dough", 4],
		"fish_pintado": ["angler_rod", "bait_lure", 6]}


func _initialize() -> void:
	var rounds := 60
	var bots: Array = ["beginner", "medium", "good", "holder", "untouched"]
	var ids: Array = ZONES.keys()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--rounds="):
			rounds = int(arg.substr(9))
		elif arg.begins_with("--bot="):
			bots = [arg.substr(6)]
		elif arg.begins_with("--fish="):
			ids = [arg.substr(7)]
	for id: String in ids:
		for bot_name: String in bots:
			print(measure(id, bot_name, rounds))
	quit()


static func measure(id: String, bot_name: String, rounds: int) -> String:
	var fights: Array = []
	var why := {}
	var knots := 0.0
	var hooked := 0
	var caught := 0
	var lets := 0
	var goals := 0
	var turns := 0
	var reds := 0
	for r in rounds * 3:
		if hooked >= rounds:
			break
		var out := play(id, bot_name, r)
		if out.is_empty():
			continue
		hooked += 1
		var run: Object = out.run
		knots += run.lost_knots
		lets += int(out.count.get("duel_let_go", 0))
		goals += int(out.count.get("duel_goal", 0))
		turns += int(out.count.get("duel_turn", 0))
		reds += int(out.count.get("duel_red", 0))
		if run.state == "caught":
			caught += 1
			fights.append(run.fight.time)
		else:
			why[run.reason] = int(why.get(run.reason, 0)) + 1
	fights.sort()
	var n := maxf(1.0, hooked)
	return "MED bot=%s fish=%s n=%d rede=%d%% briga=%.1f (%.1f-%.1f) nos=%.2f vermelhos=%.1f soltou=%.1f gols=%.1f viradas=%.1f falhas=%s" % [
			bot_name, id, hooked, roundi(100.0 * caught / n), fights[fights.size() / 2] if not fights.is_empty() else -1.0,
			fights[fights.size() / 10] if not fights.is_empty() else -1.0, fights[fights.size() * 9 / 10] if not fights.is_empty() else -1.0,
			knots / n, reds / n, lets / n, goals / n, turns / n, str(why)]


## Joga uma linha: atrai como o robô médio e briga como `bot_name`. {} = não fisgou o peixe pedido.
static func play(id: String, bot_name: String, r: int) -> Dictionary:
	var motor: GDScript = load("res://scripts/state/lake_fishing.gd")
	var bot: GDScript = load("res://tests/helpers/lake_bot.gd")
	var cfg: Array = ZONES[id]
	var def: Dictionary = motor.call("species_def", id)
	var hour := "night" if str(def.hour) == "night" else ("morning" if str(def.hour) == "morning" else "afternoon")
	var plan: Dictionary = motor.call("plan", {"level": int(cfg[2]), "seed": 100 + r * 613 + hash(id) % 997, "rod": cfg[0],
			"bait": cfg[1], "hour": hour, "wanted": [id]})
	var target := -1
	for row: Dictionary in plan.fish:
		if str(row.id) == id:
			target = int(row.i)
			break
	if target < 0:
		return {}
	var run: Object = motor.call("new_run", plan)
	var brain: Object = bot.Brain.new("medium", bot.SKILLS, r)
	brain.target = target
	brain.duel_skill = bot_name
	var count := {}
	var fought := false
	while not run.finished() and run.time < 240.0:
		brain.think(run)
		run.step()
		for event: Dictionary in run.events:
			count[event.type] = int(count.get(event.type, 0)) + 1
		run.events.clear()
		if run.hooked >= 0 and not fought:
			fought = true
			if str(run.fish[run.hooked].id) != id:
				return {}
	return {"run": run, "count": count} if fought else {}
