extends SceneTree
## Capturas da Chuva de petiscos "A torre do Tiro" (`YardRainGame`), jogada pelo robô do motor. Não é teste.
## Rodar SEM --headless, uma resolução por vez:
##   godot --path game --resolution 360x780 -s res://tests/yard_rain_shots.gd [-- --gif] [--perf] [--out=chuva_v3]

const T0 := 1791936000.0
const STEP := 1.0 / 60.0

var state: Node
var main: Node
var yard: GDScript
var bot: GDScript
var folder := ""
var mode := "shots"


func _initialize() -> void:
	var out := "chuva_v3"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg == "--gif":
			mode = "gif"
		elif arg == "--perf":
			mode = "perf"
	folder = ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	create_timer(500).timeout.connect(func() -> void:
		push_error("CHUVA SHOTS: tempo excedido")
		quit(1))
	_run.call_deferred()


func save(name: String, sub: String = "") -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if sub != "":
		DirAccess.make_dir_recursive_absolute(folder.path_join(sub))
		image.save_png(folder.path_join(sub).path_join(name + ".png"))
	else:
		image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	seed(11)
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	yard = load("res://scripts/ui/yard_play.gd")
	bot = load("res://tests/helpers/yard_rain_bot.gd")
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.call("finish_fishing_tutorial")
	state.get("growth").phase = (OS.get_environment("SHOT_PHASE") if OS.has_environment("SHOT_PHASE") else "puppy")
	state.call("dev_content_day", 15)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 8:
		await process_frame
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	match mode:
		"gif":
			await _gif()
		"perf":
			await _perf()
		_:
			await _shots()
	print("CAPTURAS: ", folder)
	quit(0)


var _current: Control


func _open(level: int, tutorial: bool = false) -> Control:
	if is_instance_valid(_current):
		_current.call("cancel")
		await process_frame
	if tutorial:
		state.get("progress").seen.erase("yard_rain_tutorial")
	else:
		state.call("see_yard_rain_tutorial")
	state.call("dev_rain_ready", level)
	yard.call("start", "catch")
	for i in 3:
		await process_frame
	_current = yard.get("current")
	_current.set("manual", true)
	_current.call("skip_start")
	_current.set_process(false)
	_current.call("finish_load")
	var notice: Variant = main.get("_notice")
	if notice != null:
		(notice as Object).call("finish_current")
	for i in 3:
		_current.call("advance", STEP)
		await process_frame
	return _current


func _robot(game: Control, skill: String, mind_seed: int) -> void:
	var mind: RefCounted = bot.call("brain", skill, mind_seed, int(game.get("run").level))
	game.set("robot", func(run: RefCounted) -> float: return mind.call("think", run))


## Avança até a condição valer (com um quadro desenhado a cada passo). Devolve se valeu.
func _until(game: Control, condition: Callable, seconds: float = 50.0, after: int = 0) -> bool:
	for i in int(seconds * 60.0):
		game.call("advance", STEP)
		if i % 3 == 0:
			await process_frame
		if condition.call(game.get("run")):
			for j in after:
				game.call("advance", STEP)
				await process_frame
			return true
		if (game.get("run") as Object).get("done"):
			break
	push_warning("condição não alcançada")
	return false


func _play(game: Control, seconds: float) -> void:
	for i in int(seconds * 60.0):
		game.call("advance", STEP)
		if i % 2 == 0:
			await process_frame


func _shots() -> void:
	var game := await _open(1, true)
	await _play(game, 1.0)
	await save("t1_arraste")
	game.set("robot", _lesson_target)
	await _until(game, func(run: RefCounted) -> bool: return str(run.lesson.get("step")) == "catch", 30.0, 45)
	await save("t2_pegue")
	await _until(game, func(run: RefCounted) -> bool: return str(run.lesson.get("step")) == "deliver", 30.0, 6)
	await save("t3_leve")

	game = await _open(4)
	await _play(game, 0.3)
	await save("a_comeco_faixa")
	_robot(game, "greedy", 5)
	await _play(game, 3.2)
	await save("b_comeco")
	await _until(game, func(run: RefCounted) -> bool: return run.tower.size() >= 5 and run.delivering.is_empty(), 40.0, 6)
	await save("c_torre5")
	await _until(game, func(run: RefCounted) -> bool: return run.tower.size() >= 10, 40.0, 20)
	await save("d_torre_cheia")
	await _until(game, func(run: RefCounted) -> bool: return not run.delivering.is_empty() and run.delivering.size() <= 7, 40.0, 5)
	await save("e_entregando")
	await _play(game, 0.6)
	await save("e2_soma")

	# Derrubada: o dedo leva o Tiro para debaixo da pinha.
	game = await _open(5)
	_robot(game, "greedy", 3)
	await _until(game, func(run: RefCounted) -> bool: return run.tower.size() >= 6, 40.0)
	game.set("robot", _chase_bad)
	var before := [0]
	before[0] = int(game.get("run").tower.size())
	await _until(game, func(run: RefCounted) -> bool: return run.tower.size() < before[0] and run.delivering.is_empty(), 30.0, 12)
	await save("f_derrubada")

	game = await _open(6)
	_robot(game, "good", 2)
	await _until(game, func(run: RefCounted) -> bool: return str(run.magpie.get("kind", "")) == "boot" and str(run.magpie.state) == "warn", 45.0, 30)
	await save("g_gralha_bota")
	await _until(game, func(run: RefCounted) -> bool:
		return run.falls.any(func(item: Dictionary) -> bool: return str(item.kind) == "boot" and float(item.y) > 420.0), 20.0)
	await save("g2_bota_caindo")

	game = await _open(8)
	_robot(game, "good", 4)
	await _until(game, func(run: RefCounted) -> bool: return str(run.wind.state) == "blow", 45.0, 40)
	await save("h_ventania")

	game = await _open(9)
	_robot(game, "good", 6)
	await _until(game, func(run: RefCounted) -> bool: return str(run.phase) == "party", 45.0, 150)
	await save("i_festa")

	game = await _open(10)
	_robot(game, "greedy", 8)
	await _until(game, func(run: RefCounted) -> bool: return str(run.magpie.get("kind", "")) == "thief" and str(run.magpie.state) == "fly", 45.0, 25)
	await save("j_gralha_ladra")
	await _until(game, func(run: RefCounted) -> bool: return run.falls.size() >= 3 and run.tower.size() >= 4, 30.0)
	await save("k_nivel10")
	await _until(game, func(run: RefCounted) -> bool: return run.done, 60.0)
	await _play(game, 0.5)
	await save("l_fim_festa")
	await _play(game, 1.4)
	for i in 70:
		await process_frame
	await save("m_cartao_fim")


func _lesson_target(run: RefCounted) -> float:
	var limit := float(run.d.move.limit)
	match str(run.lesson.get("step", "done")):
		"walk":
			return limit * 0.7 if int(run.steps / 70) % 2 == 0 else -limit * 0.5
		"catch":
			for item: Dictionary in run.falls:
				if bool(item.good) and str(item.state) != "ground":
					return float(item.x)
			return float(run.throwers[0].x)
		"deliver":
			return float(run.pot.side) * limit
	return float(run.target)


func _chase_bad(run: RefCounted) -> float:
	for item: Dictionary in run.falls:
		if not bool(item.good) and str(item.state) == "fall":
			return float(item.x)
	for thrower: Dictionary in run.throwers:
		if str(thrower.held) == "pinecone":
			return float(thrower.x)
	return float(run.x)


## Roteiro do GIF: junta 8+, entrega, junta de novo e corre para debaixo de um perigo.
class Script8 extends RefCounted:
	var mind: RefCounted
	var chase: Callable
	var phase := 0
	var delivered := -1
	var last := 0

	func target(run: RefCounted) -> float:
		var count: int = run.tower.size()
		var aim: float = mind.call("think", run)
		match phase:
			0:
				if count >= 8:
					phase = 1
					delivered = run.deliveries
			1:
				aim = float(run.pot.side) * float(run.d.move.limit) if str(run.pot.state) == "in" else float(run.x)
				if run.deliveries > delivered and run.delivering.is_empty():
					phase = 2
			2:
				if count >= 3:
					phase = 3
					last = count
			3:
				aim = chase.call(run)
				if count < last and run.delivering.is_empty():
					phase = 4
				last = count
		mind.set("target", aim)
		return aim


func _script8(run_level: int, mind_seed: int) -> Script8:
	var script := Script8.new()
	script.mind = bot.call("brain", "greedy", mind_seed, run_level)
	script.chase = _chase_bad
	return script


## Procura, só no motor, uma semente em que a entrega de 8+ e a derrubada caibam em 8 s.
func _find_take() -> Dictionary:
	var motor: GDScript = load("res://scripts/state/yard_rain.gd")
	for number in 400:
		var plan: Dictionary = motor.call("plan", 4, 100 + number, {})
		var run: RefCounted = motor.call("new_run", plan)
		var script := _script8(4, number)
		var from := -1
		var toppled := -1
		var delivered := 0
		while not run.done and run.steps < 3000:
			run.step(script.target(run))
			if from < 0 and run.tower.size() >= 7:
				from = run.steps
			for event: Dictionary in run.events:
				if str(event.type) == "deliver_end" and int(event.count) >= 8 and from >= 0:
					delivered = run.steps
				if str(event.type) == "topple" and delivered > 0 and toppled < 0:
					toppled = run.steps
			run.events.clear()
			if toppled > 0:
				break
		if toppled > 0 and toppled - from < 430:
			return {"plan": plan, "mind": number, "from": from, "topple": toppled, "deliver": delivered}
	return {}


func _gif() -> void:
	var take := _find_take()
	if take.is_empty():
		push_error("sem tomada para o GIF")
		return
	print("GIF semente=%d de=%d entrega=%d derruba=%d" % [take.plan.seed, take.from, take.deliver, take.topple])
	var game := await _open(4)
	var round: Dictionary = state.get("_yard_round")
	round["plan"] = take.plan
	round["seed"] = int(take.plan.seed)
	game.call("_start_match", false)
	game.set("state", "play")
	var banner := game.find_child("RainBanner", true, false) as Control
	banner.hide()
	var script := _script8(4, int(take.mind))
	game.set("robot", script.target)
	var run: RefCounted = game.get("run")
	while int(run.steps) < int(take.from):
		game.call("advance", STEP)
		if int(run.steps) % 4 == 0:
			await process_frame
	for i in 240:
		game.call("advance", STEP * 2.0)
		await process_frame
		await save("%03d" % i, "gif")


## Uma partida inteira em tempo real: mede o tempo de cada quadro da tela (sem gravar).
func _perf() -> void:
	var game := await _open(9)
	_robot(game, "good", 1)
	var times: Array[float] = []
	var after := 0
	while after < 4:
		if str(game.get("state")) == "done":
			after += 1
		var from := Time.get_ticks_usec()
		game.call("_tick", STEP)
		times.append((Time.get_ticks_usec() - from) / 1000.0)
		if times[-1] > 8.0:
			print("PERF lento %.1f ms no quadro %d, estado %s, t=%.2f" % [times[-1], times.size(), game.get("state"), game.get("run").time])
		await process_frame
	times.sort()
	var sum := 0.0
	for value: float in times:
		sum += value
	print("PERF quadros=%d media=%.3f ms p95=%.3f ms p99=%.3f ms max=%.3f ms process=%.2f ms" % [times.size(), sum / times.size(),
			times[int(times.size() * 0.95)], times[int(times.size() * 0.99)], times[-1], Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
