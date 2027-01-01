extends "res://tests/yard_ball_game_shots.gd"
## Fases 1 a 5 do caminho do quintal, cada uma com o seu objetivo, jogadas pelos robôs. Não é teste.
## xvfb-run godot --fixed-fps 60 --path game --resolution 360x780 -s res://tests/yard_goal_film.gd -- --out=fases
##   [--phases=1,3,5] [--movie] [--from=8 --to=14] (segundos gravados de cada partida; o fim é sempre gravado)

var movie := false
var skill := "good"
var phases: Array = [1, 2, 3, 4, 5]
var from := 0.0
var until := 9.0
var frame := 0


func _initialize() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)  # a conversa da Laís tem teste próprio (path_guide_test)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--phases="):
			phases = Array(arg.trim_prefix("--phases=").split(",")).map(func(v: String) -> int: return int(v))
		elif arg.begins_with("--skill="):
			skill = arg.trim_prefix("--skill=")
		elif arg.begins_with("--from="):
			from = float(arg.trim_prefix("--from="))
		elif arg.begins_with("--to="):
			until = float(arg.trim_prefix("--to="))
	movie = "--movie" in OS.get_cmdline_user_args()
	super()


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	bot = load("res://tests/helpers/yard_ball_bot.gd")
	motor = load("res://scripts/state/yard_ball.gd")
	profile = bot.get("PROFILES")[skill]
	rng.seed = 11
	_fresh(1, true)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 8:
		await process_frame
	_clear_modals()
	for phase: int in phases:
		await _phase(phase)
	quit(0)


## Um passo (1/60) da partida; grava um quadro sim, um não.
func _tick(game: Control, ball: bool, step: int, keep: bool) -> void:
	if ball:
		_step(game)
	else:
		game.call("advance", STEP)
	var draw := keep and movie and step % 2 == 0
	RenderingServer.render_loop_enabled = draw
	if draw:
		await _grab()
	elif step % 6 == 0:
		await process_frame


func _grab() -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(folder.path_join("f_%05d.jpg" % frame), 0.92)
	frame += 1


func _still(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await process_frame
	await save(name)
	RenderingServer.render_loop_enabled = false


func _wait_card(seconds: float, name: String) -> void:
	for i in int(seconds * 30.0):
		RenderingServer.render_loop_enabled = false
		var game: Variant = (load("res://scripts/ui/yard_play.gd") as GDScript).get("current")
		if is_instance_valid(game) and str((game as Node).get("state")) == "done" :
			for k in 2:
				(game as Node).call("advance", STEP)
		await process_frame
		RenderingServer.render_loop_enabled = movie
		if movie:
			await _grab()
		else:
			await process_frame
	await _still(name)


func _phase(phase: int) -> void:
	var ball := phase % 2 == 1
	var level := (phase + 1) / 2 if ball else phase / 2
	var yard: GDScript = load("res://scripts/ui/yard_play.gd")
	var old: Variant = yard.get("current")
	if is_instance_valid(old):
		(old as Node).call("cancel")
		await process_frame
	_fresh(1, true)
	state.call("see_yard_rain_tutorial")
	var path: Dictionary = {}
	for i in phase - 1:
		path[str(i)] = 2
	state.get("week").play["path_stars"] = path
	_clear_modals()
	state.set("_dev_ball_open", true)
	state.set("_dev_rain_open", true)
	state.get("week").play["ball_level" if ball else "rain_level"] = level
	yard.call("start", "ball" if ball else "catch", "")
	for i in 3:
		await process_frame
	var game := yard.get("current") as Control
	if game.has_method("finish_load"):
		game.call("finish_load")
	await _wait_card(0.9, "f%d_a_escolha" % phase)
	game.set("manual", true)
	game.call("skip_start")
	game.set_process(false)
	var run: RefCounted = game.get("run")
	if int(run.get("plan").level) != level:
		push_error("nível errado: %d" % int(run.get("plan").level))
	if not ball:
		var mind: RefCounted = (load("res://tests/helpers/yard_rain_bot.gd") as GDScript).call("brain", {"bad": "careful"}.get(skill, skill), 5, level)
		game.set("robot", func(r: RefCounted) -> float: return mind.call("think", r))
	wait = 0.6
	pending = {}
	var step := 0
	var stars := 0
	while str(game.get("state")) != "done" and step < 60 * 90:
		var now := step / 60.0
		await _tick(game, ball, step, now >= from and now < until)
		step += 1
		if step == 45:
			await _still("f%d_b_comeco" % phase)
		elif step == 60 * 14:
			await _still("f%d_c_meio" % phase)
		var paws := int(run.get("stars_lit"))
		if paws > stars:
			stars = paws
			for i in 14:
				await _tick(game, ball, step, false)
				step += 1
			await _still("f%d_d_estrela%d" % [phase, stars])
	await _wait_card(3.6, "f%d_e_fim" % phase)
	print("fase ", phase, " valor ", run.call("value"), " estrelas ", stars, " segundos ", step / 60.0)
