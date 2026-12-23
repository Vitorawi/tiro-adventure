extends SceneTree
## Medida (não é teste): godot --headless --path game -s res://tests/yard_ball_measure.gd -- --levels=1,5 --games=24 --skills=medium,naive
## "Atravessou": no voo, a bolinha encostou no DESENHO (sem folga) e não acertou (alvo) / não bateu (perigo).

var _track := {}  # bola -> {z, h, x, first: {}, throw: n}
var _through := [0, 0]  # alvos, perigos
var _outcome: Array = []  # por arremesso: acertou?
var _throws := 0


func _initialize() -> void:
	var levels := [1, 5, 10]
	var skills := ["medium", "naive"]
	var games := 24
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--levels="):
			levels = Array(arg.substr(9).split(",")).map(func(s: String) -> int: return int(s))
		elif arg.begins_with("--skills="):
			skills = Array(arg.substr(9).split(","))
		elif arg.begins_with("--games="):
			games = int(arg.substr(8))
	var motor: GDScript = load("res://scripts/state/yard_ball.gd")
	var bot: GDScript = load("res://tests/helpers/yard_ball_bot.gd")
	for level: int in levels:
		for skill: String in skills:
			var scores: Array = []
			var sum := {"throws": 0.0, "hits": 0.0, "score": 0.0, "wish": 0.0, "combo": 0.0}
			var rows := [0.0, 0.0, 0.0]
			var by_row := {}
			var by_kind := {}
			_through = [0, 0]
			for g in games:
				var plan: Dictionary = motor.call("plan", level, 1000 + g * 37 + level, {})
				_track = {}
				_outcome = []
				_throws = 0
				var run: Object = bot.call("run_match", plan, skill, g, _watch)
				scores.append(run.score)
				sum.throws += run.throws
				sum.hits += run.hits
				sum.score += run.score
				sum.wish += run.wishes_done
				sum.combo += run.max_combo
				for i in 3:
					rows[i] += run.row_hits[i]
				var intents: Array = run.get_meta("intents", [])
				for i in mini(intents.size(), _outcome.size()):
					_count(by_row, intents[i].row, _outcome[i])
					_count(by_kind, intents[i].kind, _outcome[i])
			scores.sort()
			var third := 0
			var two := 0
			for score: int in scores:
				var paws: int = motor.call("paws_for", level, score)
				third += 1 if paws >= 3 else 0
				two += 1 if paws >= 2 else 0
			print("MED L%d %s atravessou_alvo=%d atravessou_perigo=%d arremessos=%.1f acerto=%.0f%% 2patas=%d%% 3patas=%d%% pedidos=%.2f combo=%.1f p20=%d p35=%d p50=%d p65=%d p80=%d p90=%d media=%d" % [
					level, skill, _through[0], _through[1], sum.throws / games, 100.0 * sum.hits / maxf(1.0, sum.throws),
					roundi(100.0 * two / games), roundi(100.0 * third / games), sum.wish / games, sum.combo / games,
					scores[games / 5], scores[games * 35 / 100], scores[games / 2], scores[games * 65 / 100], scores[games * 4 / 5], scores[games * 9 / 10], roundi(sum.score / games)])
			print("SC L%d %s %s" % [level, skill, str(scores)])
			var total: float = maxf(1.0, rows[0] + rows[1] + rows[2])
			print("FIL L%d %s acertos perto/meio/fundo=%d/%d/%d  mirou->acertou fileira: %s | tipo: %s" % [level, skill,
					roundi(100 * rows[0] / total), roundi(100 * rows[1] / total), roundi(100 * rows[2] / total), _table(by_row), _table(by_kind)])
	quit()


func _count(table: Dictionary, key: Variant, hit: bool) -> void:
	if not table.has(key):
		table[key] = [0, 0]
	table[key][0] += 1
	table[key][1] += 1 if hit else 0


func _table(table: Dictionary) -> String:
	var parts: Array = []
	var keys: Array = table.keys()
	keys.sort()
	for key: Variant in keys:
		parts.append("%s=%d%%(%d)" % [str(key), roundi(100.0 * table[key][1] / table[key][0]), table[key][0]])
	return " ".join(parts)


func _watch(run: Object) -> void:
	for event: Dictionary in run.take_events():
		if not event.has("id") or not _track.has(int(event.id)):
			continue
		var t: Dictionary = _track[int(event.id)]
		if str(event.type) == "hit":
			t.hit = int(event.object)
		elif str(event.type) in ["steal", "pull"]:
			t.danger = true
	for ball: Dictionary in run.balls:
		var id := int(ball.id)
		var flying := str(ball.state) == "fly"
		if not _track.has(id):
			if flying:
				_track[id] = {"z": 0.0, "h": 30.0, "x": 0.0, "first": {}, "hit": -1, "danger": false, "wind": false, "blocked": false}
			else:
				continue
		var t: Dictionary = _track[id]
		if flying and not t.has("done"):
			t.wind = bool(ball.path.wind)
			t.blocked = bool(ball.path.blocked) or str((ball.path.danger as Dictionary).get("kind", "")) in ["hen", "wind"]
			var bonus := str((ball.legs[int(ball.leg)] as Dictionary).get("kind", "")) == "bonus"
			for lane in [1, 2, 3]:
				# O passo de chegada também conta (a bolinha pode parar bem na fileira).
				if float(t.z) < lane - 0.001 and float(ball.z) >= lane - 0.001 and (t.first as Dictionary).is_empty() and not bonus:
					var s := clampf((lane - float(t.z)) / maxf(0.0001, float(ball.z) - float(t.z)), 0.0, 1.0)
					t.first = _touched(run, lane, lerpf(float(t.x), float(ball.x), s), lerpf(float(t.h), float(ball.h), s), bool(ball.giant))
			t.z = ball.z
			t.x = ball.x
			t.h = ball.h
		elif not t.has("done"):
			# Fim do voo (o passo que chegou).
			for lane in [1, 2, 3]:
				var path: Dictionary = ball.path
				if float(t.z) < lane - 0.001 and float(path.end_z) >= lane - 0.001 and (t.first as Dictionary).is_empty() and not bool(path.bonus):
					t.first = _touched(run, lane, float(path.end_x), float(path.end_h), false)
			t.done = true
			var first: Dictionary = t.first
			if not first.is_empty():
				var ok_target: bool = int(t.hit) >= 0
				var ok_danger: bool = bool(first.danger) and (t.danger or t.wind or t.blocked)
				if not ok_target and not ok_danger and not t.blocked and not t.wind:
					if OS.get_environment("BOLM_DEBUG") != "":
						print("THRU ", first, " end=", [ball.path.end_x, ball.path.end_z, ball.path.end_h, ball.path.contact_lane, ball.path.target, ball.path.bonus], " state=", ball.state, " objs=", run.objects.filter(func(o: Dictionary) -> bool: return (first.targets as Array).has(int(o.id))).map(func(o: Dictionary) -> String: return "%s l%d x=%.0f h=%.0f %s" % [o.kind, o.lane, o.x, o.h, o.state]))
					_through[1 if bool(first.danger) else 0] += 1
			_outcome.append(int(t.hit) >= 0)
			_track.erase(id)


## O que o desenho da bolinha (13 u) cobre nesta fileira: {} = nada, senão {targets: [ids], danger}.
func _touched(run: Object, lane: int, x: float, h: float, giant: bool) -> Dictionary:
	var bodies: Dictionary = run.d.bodies
	var radius := 26.0 if giant else 13.0
	var centre := Vector2(x, h + radius * 0.8)
	var targets: Array = []
	var danger := false
	for o: Dictionary in run.objects:
		if int(o.lane) != lane or str(o.state) in ["hit", "leave", "hide", "enter", "fallen"]:
			continue
		var kind := str(o.kind)
		var box := Rect2()
		# A bolona passa pela roupa e pelo cata-vento (regra do jogo).
		if giant and kind in ["cloth", "wind"]:
			continue
		if kind in ["cloth", "hen", "wind"]:
			if kind == "hen" and (int(o.ball) >= 0 or str(o.state) == "off"):
				continue
			var b: Array = bodies[kind]
			box = Rect2(float(o.x) - float(b[0]), float(b[1]), 2.0 * float(b[0]), float(b[2]) - float(b[1]))
			# O cata-vento é redondo: o aro vale como círculo (mais o cabinho).
			var touching := _covers(box, centre, radius)
			if kind == "wind":
				var stick: Array = bodies.stick
				touching = centre.distance_to(Vector2(float(o.x), float(run.d.obstacles.wind.h))) <= float(b[0]) + radius - 1.0 \
						or _covers(Rect2(float(o.x) - float(stick[0]), float(stick[1]), 2.0 * float(stick[0]), float(stick[2]) - float(stick[1])), centre, radius)
			if touching:
				danger = true
		elif run.hittable(o):
			var key: String = kind if kind != "train" else ("train_blue" if int(o.id) % 2 == 0 else "train_pink")
			var b: Array = bodies[key]
			var top := float(b[2]) if kind != "blocks" else float(bodies.block_tops[clampi(int(o.hp), 1, 3)])
			var size := float(o.size)
			var shift := 46.0 if kind == "party" else 0.0
			box = Rect2(float(o.x) - float(b[0]) * size, float(o.h) + shift + (float(b[1]) - shift) * size, 2.0 * float(b[0]) * size, (top - float(b[1])) * size)
			if _covers(box, centre, radius):
				targets.append(int(o.id))
	return {} if targets.is_empty() and not danger else {"targets": targets, "danger": danger}


func _covers(box: Rect2, centre: Vector2, radius: float) -> bool:
	return centre.distance_to(centre.clamp(box.position, box.end)) <= radius - 1.0
