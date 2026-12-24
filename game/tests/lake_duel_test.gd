extends SceneTree
## A briga nova da pesca ("argola na patinha"): o motor (cada jeito, o vermelho, o cabo de guerra, a roda, o replay, a
## briga antiga intacta) e a tela com toque de verdade (`push_input`).
## --headless --path game -s res://tests/lake_duel_test.gd

const MEASURE := "res://tests/lake_duel_measure.gd"
const BOT := "res://tests/helpers/lake_bot.gd"
const FISH := {"fish_lambari": [2, "bamboo_rod", "bait_worm", "hops"], "fish_tambaqui": [4, "reel_rod", "bait_dough", "tug"],
		"fish_pintado": [6, "angler_rod", "bait_lure", "orbit"]}

var failures := 0
var state: Node
var main: Control
var game: Control
var bot: GDScript
var motor: GDScript
var measure: GDScript
var _at := Vector2.ZERO


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("BRIGA: " + message)


func _frames(count: int = 3) -> void:
	for i in count:
		await process_frame


# --- Motor ----------------------------------------------------------------------------------------------------------

## Uma corrida já na briga (o robô atrai e fisga), sem o dedo na tela.
func _hooked(id: String) -> RefCounted:
	var cfg: Array = FISH[id]
	for r in 40:
		var plan: Dictionary = motor.call("plan", {"level": int(cfg[0]), "seed": 500 + r * 977, "rod": cfg[1], "bait": cfg[2],
				"hour": "night" if str(motor.call("species_def", id).hour) == "night" else "afternoon", "wanted": [id]})
		var target := -1
		for row: Dictionary in plan.fish:
			if str(row.id) == id:
				target = int(row.i)
		if target < 0:
			continue
		var run: RefCounted = motor.call("new_run", plan)
		var brain: RefCounted = bot.get("Brain").new("medium", bot.get("SKILLS"), r)
		brain.set("target", target)
		while run.get("time") < 120.0 and str(run.get("state")) != "fight" and not run.call("finished"):
			brain.call("think", run)
			run.call("step")
		if str(run.get("state")) == "fight" and str(run.get("fish")[int(run.get("hooked"))].get("id")) == id:
			if run.get("holding"):
				run.call("release")
			run.get("events").clear()
			return run
	check(false, "não fisgou " + id)
	return null


func _steps(run: RefCounted, seconds: float, each := Callable()) -> Array:
	var events: Array = []
	for i in int(seconds * 60.0):
		if run.call("finished") or str(run.get("state")) != "fight":
			break
		if each.is_valid():
			each.call()
		run.call("step")
		events.append_array(run.get("events"))
		run.get("events").clear()
	return events


## Segue a patinha na hora (robô perfeito), sem tratar o vermelho.
func _follow(run: RefCounted) -> void:
	var duel: RefCounted = run.get("duel")
	if not duel.get("holding"):
		run.call("press", 0.0)
	var to: Vector2 = duel.get("paw")
	if str(duel.get("trick")) == "tug":
		to = Vector2(-float(duel.get("_side")) * 36.0, 0.0)
	var move: Vector2 = to - (duel.get("ring") as Vector2)
	run.call("move", move.x, move.y)


func _count(events: Array, type: String) -> int:
	return events.filter(func(e: Dictionary) -> bool: return str(e.type) == type).size()


func _test_tricks() -> void:
	for id: String in FISH:
		var run := _hooked(id)
		if run == null:
			continue
		var duel: RefCounted = run.get("duel")
		check(duel != null and str(duel.get("trick")) == FISH[id][3], id + " briga do jeito dele")
		check(str(duel.get("phase")) == "wait", "começa parado")
		# O dedo que fisgou não conta: sem toque novo, nada anda nem pune.
		var length := float(run.get("line").get("length"))
		_steps(run, 3.0)
		check((duel.get("paw") as Vector2) == Vector2.ZERO and str(duel.get("phase")) == "wait", "parada até o dedo encostar")
		check(float(run.get("line").get("length")) == length and float(run.get("line").get("heat")) == 0.0, "esperar não pune")
		run.call("press", 0.0)
		check((duel.get("ring") as Vector2) == (duel.get("paw") as Vector2), "a argola nasce em cima da patinha")
		var seen := {"left": false, "right": false}
		var events := _steps(run, 60.0, func() -> void:
			var phase := str(duel.get("phase"))
			if phase in ["warn", "red"]:
				run.call("release")
			else:
				_follow(run)
			seen.left = seen.left or (duel.get("paw") as Vector2).x < -40.0
			seen.right = seen.right or (duel.get("paw") as Vector2).x > 40.0)
		check(str(run.get("state")) == "net", "%s vai para a rede (%s, %.2f)" % [id, run.get("state"), run.get("line").get("length")])
		check(seen.left and seen.right, id + ": a patinha anda para os dois lados")
		match str(FISH[id][3]):
			"hops":
				check(_count(events, "duel_hop") >= 3, "o lambari pula (%d)" % _count(events, "duel_hop"))
				check(_count(events, "duel_red") == 1, "um vermelho por briga (%d)" % _count(events, "duel_red"))
			"tug":
				check(_count(events, "duel_goal") >= 4, "cabo de guerra: puxões no verde (%d)" % _count(events, "duel_goal"))
				check(_count(events, "duel_red") >= 2, "cabo de guerra fica vermelho")
			"orbit":
				check(_count(events, "duel_turn") >= 1, "a roda inverte")
		check(_count(events, "duel_let_go") == _count(events, "duel_red"), "soltar no aviso vale em todo vermelho")
		check(int(run.get("lost_knots")) == 0, id + ": quem faz certo não perde nó")


func _test_red() -> void:
	# Segurar no vermelho esquenta; soltar a tempo não perde nada e enche a patinha do Tiro.
	for keep: bool in [true, false]:
		var run := _hooked("fish_lambari")
		if run == null:
			return
		var duel: RefCounted = run.get("duel")
		run.call("press", 0.0)
		for i in 60 * 30:
			if str(duel.get("phase")) == "warn":
				break
			_follow(run)
			run.call("step")
		check(str(duel.get("phase")) == "warn", "o aviso vem")
		var paw: Vector2 = duel.get("paw")
		var heat := float(run.get("line").get("heat"))
		var length := float(run.get("line").get("length"))
		var power := float(run.get("fight").get("power"))
		if not keep:
			run.call("release")
			check(float(run.get("fight").get("power")) > power, "soltar a tempo enche a patinha do Tiro")
		var events: Array = []
		for i in 150:
			run.call("step")
			events.append_array(run.get("events"))
			run.get("events").clear()
			if str(duel.get("phase")) in ["warn", "red", "rest"]:
				check((duel.get("paw") as Vector2).distance_to(paw) < 8.0, "a patinha fica parada no vermelho")
		if keep:
			check(float(run.get("line").get("heat")) > heat + 0.3 or int(run.get("lost_knots")) > 0, "segurar no vermelho esquenta")
		else:
			check(_count(events, "duel_red") == 1 and _count(events, "duel_gold") == 1, "vermelho e volta")
			check(float(run.get("line").get("length")) <= length + 0.3, "solto no vermelho o peixe não desce")
			check(int(run.get("lost_knots")) == 0, "solto no vermelho não perde nó")


func _test_off_and_tug() -> void:
	var run := _hooked("fish_pintado")
	if run != null:
		var duel: RefCounted = run.get("duel")
		run.call("press", 0.0)
		var length := float(run.get("line").get("length"))
		_steps(run, 2.0)
		check(not duel.get("on") and float(run.get("line").get("heat")) > 0.2, "parado fora da argola a linha esquenta")
		run.call("release")
		check(not duel.get("holding"), "soltar leva a argola")
		var heat := float(run.get("line").get("heat"))
		length = float(run.get("line").get("length"))
		_steps(run, 1.0)
		check(float(run.get("line").get("length")) > length + 0.2 and float(run.get("line").get("heat")) < heat, "solto o peixe desce e a linha esfria")
	run = _hooked("fish_tambaqui")
	if run != null:
		var duel: RefCounted = run.get("duel")
		run.call("press", 0.0)
		for i in 600:
			_follow(run)
			run.call("step")
			check(duel.get("on") or not duel.get("holding"), "no cabo de guerra a argola vai presa na patinha")
			if int(duel.get("_goals")) >= 1:
				break
		var length := float(run.get("line").get("length"))
		_steps(run, 0.4, func() -> void: _follow(run))
		check(length - float(run.get("line").get("length")) > float(run.get("line").get("total")) * 0.09, "o gol recolhe um pedaço grande")


func _test_replay() -> void:
	for id: String in FISH:
		var played: Dictionary = measure.call("play", id, "medium", 3)
		var tries := 3
		while played.is_empty() and tries < 30:
			tries += 1
			played = measure.call("play", id, "medium", tries)
		if played.is_empty():
			check(false, "sem corrida para o replay de " + id)
			continue
		var run: RefCounted = played.run
		var again: RefCounted = motor.call("replay", run.get("plan"), run.call("report"))
		check(str(again.get("state")) == str(run.get("state")) and str(run.get("state")) == "caught", "replay igual: estado (%s, %s)" % [run.get("state"), again.get("state")])
		check(is_equal_approx(float(again.get("fight").get("time")), float(run.get("fight").get("time"))), "replay igual: tempo")
		check(int(again.get("lost_knots")) == int(run.get("lost_knots")) and int(again.get("steps")) == int(run.get("steps")), "replay igual: nós e passos")
		check((again.get("duel").get("paw") as Vector2).is_equal_approx(run.get("duel").get("paw")), "replay igual: patinha")


func _test_old_fight() -> void:
	var plan: Dictionary = motor.call("plan", {"level": 2, "seed": 41, "rod": "bamboo_rod", "bait": "bait_worm", "hour": "afternoon", "wanted": ["fish_tilapia"]})
	for row: Dictionary in plan.fish:
		if str(row.id) != "fish_tilapia":
			continue
		var run: RefCounted = motor.call("new_run", plan)
		run.set("suitor", int(row.i))
		run.call("_hook")
		check(run.get("duel") == null, "tilápia continua na briga antiga")
		var events := _steps(run, 4.0)
		check(_count(events, "warn") > 0, "a tilápia ainda avisa os golpes")
		break
	for tutorial: bool in [true, false]:
		var lesson: Dictionary = motor.call("plan", {"level": 1, "seed": 9, "rod": "bamboo_rod", "bait": "bait_worm", "hour": "afternoon", "tutorial": tutorial, "wanted": ["fish_lambari"]})
		for row: Dictionary in lesson.fish:
			if str(row.id) != "fish_lambari":
				continue
			var run: RefCounted = motor.call("new_run", lesson)
			run.set("suitor", int(row.i))
			run.call("_hook")
			check((run.get("duel") == null) == tutorial, "a aula fica na briga antiga (%s)" % tutorial)
			break


# --- Tela -----------------------------------------------------------------------------------------------------------

func _touch(at: Vector2, down: bool) -> void:
	_at = at
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.pressed = down
	event.position = at
	root.push_input(event, true)


func _drag_to(at: Vector2) -> void:
	var steps := 6
	var from := _at
	for i in steps:
		var next := from.lerp(at, float(i + 1) / steps)
		var event := InputEventScreenDrag.new()
		event.index = 0
		event.position = next
		event.relative = next - _at
		_at = next
		root.push_input(event, true)


func _advance(count: int = 1) -> void:
	for i in count:
		game.call("advance", 1.0 / 60.0)


func _open_hooked(id: String) -> bool:
	var cfg: Array = FISH[id]
	for attempt in 60:
		if is_instance_valid(game):
			game.call("cancel")
		await _frames()
		state.call("cancel_lake")
		state.call("dev_lake_ready", int(cfg[0]), str(cfg[1]), str(cfg[2]), "", "")
		game = (load("res://scripts/ui/lake_game.gd") as GDScript).call("open", main, {"manual": true})
		await _frames()
		var target := -1
		for row: Dictionary in game.get("run").get("plan").fish:
			if str(row.id) == id:
				target = int(row.i)
		if target < 0:
			continue
		var brain: RefCounted = bot.get("Brain").new("medium", bot.get("SKILLS"), attempt)
		brain.set("target", target)
		game.set("robot", func(run: Object) -> void: if str(run.get("state")) != "fight": brain.call("think", run))
		for i in 60 * 60:
			if str(game.get("run").get("state")) == "fight" or str(game.get("phase")) != "play":
				break
			_advance()
		var run: RefCounted = game.get("run")
		game.set("robot", Callable())
		if str(run.get("state")) == "fight" and str(run.get("fish")[int(run.get("hooked"))].get("id")) == id:
			if run.get("holding"):
				run.call("release")
			return true
	check(false, "a tela não fisgou " + id)
	return false


func _fish_low() -> float:
	var stage: Node = game.get("stage")
	var view: Node2D = stage.call("fish_view", int(game.get("run").get("hooked")))
	return view.position.y


func _test_screen() -> void:
	var height := 780.0
	for id: String in FISH:
		if not await _open_hooked(id):
			continue
		var run: RefCounted = game.get("run")
		var duel: RefCounted = run.get("duel")
		var view: Control = game.get("duel_view")
		check(view != null, "a tela da briga nova existe")
		if view == null:
			continue
		_advance(20)
		check(view.visible and str(view.call("word")) == "Segure!", "espera com 'Segure!' (%s)" % view.call("word"))
		var center: Vector2 = view.call("center")
		check(center.is_equal_approx(Vector2(180.0, height - 215.0)), "o quadro fica embaixo, no meio")
		var fx: Node = game.get("stage").get("fx")
		check(fx.get("hush"), "as palavras antigas ficam caladas")

		# A argola nasce na patinha em qualquer ponto tocado, até nos cantos.
		for at: Vector2 in [Vector2(30, 700), Vector2(336, 735), Vector2(180, 330), center]:
			_touch(at, true)
			check(duel.get("holding") and (duel.get("ring") as Vector2) == (duel.get("paw") as Vector2), "argola na patinha tocando em %s" % at)
			_touch(at, false)
			check(not duel.get("holding"), "soltar tira a argola")
		if str(duel.get("phase")) != "play":
			check(false, "o primeiro toque começa a briga")

		# O curso alcança os dois lados mesmo com o dedo perto da borda.
		for x: float in [24.0, 336.0]:
			_touch(Vector2(x, 700), true)
			_drag_to(Vector2(0.0, 700))
			check((duel.get("ring") as Vector2).x <= -99.0, "de x=%d alcança a esquerda (%.0f)" % [x, (duel.get("ring") as Vector2).x])
			_drag_to(Vector2(360.0, 700))
			check((duel.get("ring") as Vector2).x >= 99.0, "de x=%d alcança a direita (%.0f)" % [x, (duel.get("ring") as Vector2).x])
			_touch(Vector2(360, 700), false)
		# Perto do fim de baixo (barra do iPhone livre) ainda desce a argola inteira.
		_touch(Vector2(180, height - 60.0), true)
		_drag_to(Vector2(180, height - 45.0))
		check((duel.get("ring") as Vector2).y >= (66.0 if str(duel.get("trick")) == "orbit" else 49.0), "desce com o dedo lá embaixo (%.0f)" % (duel.get("ring") as Vector2).y)
		# Voltar responde na hora depois de passar do fim.
		_drag_to(Vector2(180, height))
		var low := (duel.get("ring") as Vector2).y
		_drag_to(Vector2(180, height - 12.0))
		check((duel.get("ring") as Vector2).y < low - 5.0, "voltar responde na hora")
		_touch(Vector2(180, height - 12.0), false)

		# A briga inteira pela tela: nada da briga antiga e o peixe nunca desce para o quadro.
		var worst := 0.0
		var words := {}
		for i in 60 * 80:
			if str(run.get("state")) != "fight":
				break
			var phase := str(duel.get("phase"))
			if phase in ["warn", "red"]:
				if run.get("holding"):
					_touch(_at, false)
			elif not run.get("holding"):
				_touch(center + Vector2(10, 110), true)
			else:
				var want: Vector2 = duel.get("paw")
				if str(duel.get("trick")) == "tug":
					want = Vector2(-float(duel.get("_side")) * 36.0, 0.0)
				var move: Vector2 = (want - (duel.get("ring") as Vector2)).limit_length(7.0) / 1.2
				_drag_to(_at + move)
			_advance()
			if str(run.get("state")) == "fight":
				worst = maxf(worst, _fish_low())
				words[str(view.call("word"))] = true
				check(float(run.get("fight").get("warn_left")) == 0.0 and str(run.get("fight").get("mood")) in ["calm", "tired"], "sem golpes da briga antiga")
		check(worst <= height - 300.0 + 0.5, "%s: o peixe nunca passa de altura - 300 (%.0f)" % [id, worst])
		check(str(run.get("state")) == "net", "%s: pela tela vai para a rede (%s)" % [id, run.get("state")])
		check(words.has("Solte!"), "%s: a palavra do vermelho apareceu (%s)" % [id, words.keys()])
		_advance(30)
		check(not view.visible, "a tela da briga some na rede")
		if _is_held():
			_touch(_at, false)
		# O dedo que estava segurando sai e um toque puxa a rede, como sempre.
		_touch(_at, false)
		for i in 60 * 20:
			if str(run.get("state")) != "net":
				break
			if bool(run.call("in_net")):
				_touch(Vector2(190, 690), true)
				_touch(Vector2(190, 690), false)
			_advance()
		check(str(run.get("state")) == "caught", "%s: o toque na rede pega o peixe (%s)" % [id, run.get("state")])


func _is_held() -> bool:
	return bool(game.get("run").get("holding"))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	bot = load(BOT)
	motor = load("res://scripts/state/lake_fishing.gd")
	measure = load(MEASURE)

	_test_tricks()
	_test_red()
	_test_off_and_tug()
	_test_replay()
	_test_old_fight()

	Motion.reduced = true
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	state.call("dev_week_hour", 14)
	state.call("dev_know_all_fish")
	var tips: Array[String] = ["lake_tip:personality"]
	for key: String in (load("res://scripts/ui/lake_tutorial.gd") as GDScript).get_script_constant_map().TIPS:
		tips.append("lake_tip:" + key)
	state.call("mark_seen", tips)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(4)
	main.call("_on_world_requested", "farm", "")
	main.call("show_screen", &"map")
	await _frames(4)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	await _test_screen()
	if is_instance_valid(game):
		game.call("cancel")
	await _frames()
	print("LAKE_DUEL_TEST: %s" % ("PASS" if failures == 0 else "%d FALHAS" % failures))
	quit(1 if failures else 0)
