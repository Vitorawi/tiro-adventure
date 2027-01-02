extends SceneTree
## Capturas e filme da Corrida do quintal (`YardRunGame`), jogada pelo robô do motor. Não é teste.
##   godot --path game --resolution 360x780 -s res://tests/yard_run_shots.gd -- [--out=corrida] [--only=aula,jogo,fim]
## Filme: junte --movie=aula|jogo (um quadro PNG a cada 2 passos) e monte o MP4 com tools/quadros_video.py.

const T0 := 1791936000.0
const STEP := 1.0 / 60.0

var state: Node
var main: Node
var yard: GDScript
var bot: GDScript
var folder := ""
var only := ["aula", "jogo", "fim"]
var movie := ""
var level := 3
var skill := "good"
var frames := 0
var limit := 60.0


func _initialize() -> void:
	var out := "corrida"
	for arg: String in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--out": out = value
			"--only": only = Array(value.split(","))
			"--movie": movie = value
			"--level": level = int(value)
			"--skill": skill = value
			"--limit": limit = float(value)
	folder = out if out.begins_with("/") else ProjectSettings.globalize_path("res://../build/screenshots/" + out)
	DirAccess.make_dir_recursive_absolute(folder)
	_run.call_deferred()


func save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name]))


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	seed(11)
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	yard = load("res://scripts/ui/yard_play.gd")
	bot = load("res://tests/helpers/yard_run_bot.gd")
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.call("finish_fishing_tutorial")
	state.get("growth").phase = (OS.get_environment("SHOT_PHASE") if OS.has_environment("SHOT_PHASE") else "puppy")
	state.call("dev_content_day", 11)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 8:
		await process_frame
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	if movie != "":
		await _movie()
	else:
		if "aula" in only: await _lesson()
		if "jogo" in only: await _match()
		if "fim" in only: await _end()
	print("CAPTURAS: ", folder)
	quit(0)


func _open(at_level: int, tutorial: bool = false) -> Control:
	var old: Variant = yard.get("current")
	if is_instance_valid(old):
		old.call("cancel")
		await process_frame
	if tutorial:
		state.get("progress").seen.erase("yard_run_tutorial")
	else:
		state.call("see_yard_run_tutorial")
	state.call("dev_run_ready", at_level)
	yard.call("start", "run")
	for i in 3:
		await process_frame
	var game: Control = yard.get("current")
	game.set("manual", true)
	game.set_process(false)
	game.call("finish_load")
	var notice: Variant = main.get("_notice")
	if notice != null:
		(notice as Object).call("finish_current")
	return game


func _robot(game: Control, who: String, mind_seed: int) -> void:
	var mind: RefCounted = bot.get("Brain").new(game.get("run"), who, mind_seed)
	game.set("robot", func() -> Array: return mind.call("acts"))


## Avança; com filme, grava um quadro a cada dois passos.
func _play(game: Control, seconds: float, stop: Callable = Callable()) -> bool:
	for i in int(seconds * 60.0):
		game.call("advance", STEP)
		if movie != "":
			if i % 2 == 0:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg(folder.path_join("q_%05d.jpg" % frames), 0.93)
				frames += 1
		elif i % 4 == 0:
			await process_frame
		if stop.is_valid() and stop.call(game.get("run")):
			return true
	return not stop.is_valid()


func _lesson() -> void:
	var game := await _open(1, true)
	for i in 9:
		await _play(game, 1.6)
		await save("aula_%d" % i)
		_answer(game)


## Faz o gesto que a aula pede.
func _answer(game: Control) -> void:
	var act := str(game.get("_need"))
	if act != "":
		game.call("gesture", act)


func _match() -> void:
	var game := await _open(level)
	await _play(game, 0.4)
	await save("jogo_0_faixa")
	_robot(game, skill, 5)
	for i in 8:
		await _play(game, 4.0)
		await save("jogo_%d" % (i + 1))


func _end() -> void:
	var game := await _open(level)
	_robot(game, skill, 5)
	await _play(game, 60.0, func(run: RefCounted) -> bool: return str(run.phase) == "home")
	await _play(game, 0.5)
	await save("fim_a_arco")
	await _play(game, 60.0, func(run: RefCounted) -> bool: return bool(run.done))
	await save("fim_b_chegou")
	await _play(game, 3.0)
	for i in 40:
		await process_frame
	await save("fim_c_cartao")


func _movie() -> void:
	var game := await _open(1 if movie == "aula" else level, movie == "aula")
	if movie != "aula":
		_robot(game, skill, 5)
	var t := 0.0
	while t < limit and is_instance_valid(game):
		await _play(game, 0.5)
		t += 0.5
		if movie == "aula": _answer(game)
