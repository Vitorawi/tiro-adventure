extends "res://tests/yard_goal_film.gd"
## O capítulo 10 inteiro jogado com toques: da Laís pedir a fase 3 até o portão, o show e o Para crescer. Não é teste.
## xvfb-run -a godot --fixed-fps 60 --path game --resolution 360x780 -s res://tests/quintal_journey.gd -- --out=jornada [--skill=medium]
## Sai uma foto numerada a cada tela nova; o texto diz o pedido da vez e o que foi tocado.

var shots := 0
var last := ""
var matches := 0


func _run() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)  # a conversa da Laís tem teste próprio (path_guide_test)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	bot = load("res://tests/helpers/yard_ball_bot.gd")
	motor = load("res://scripts/state/yard_ball.gd")
	profile = bot.get("PROFILES")[skill]
	rng.seed = 11
	state.reset()
	state.progress.seen["intro"] = true
	state.dev_set_phase("puppy")
	state._dev_complete_quest("week_bath")
	state.take_prizes()
	state.news.clear()
	state.dev_week_hour(9)
	state.inventory.add("dish_biscoito_aveia+maca_1", 30)
	for npc: String in root.get_node("Database").npcs:
		state.progress.seen["npc_intro:" + npc] = true
	state.progress.stats["trick:sit"] = 3
	state.progress.tricks["sit"] = true
	for need: String in state.dog.needs:
		state.dog.needs[need] = 95.0
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _pause(3.0)
	for turn in 60:
		if not await _turn():
			break
	print("partidas ", matches, " estrelas ", state.progress.stat("path_stars"), " moedas ", state.coins)
	quit()


func _pause(seconds: float) -> void:
	RenderingServer.render_loop_enabled = false
	for i in int(seconds * 60.0):
		await process_frame


func _photo(what: String) -> void:
	shots += 1
	await _still("%02d_%s" % [shots, what])


func _touch(name: String) -> bool:
	var node := main.find_child(name, true, false) as Control
	if node == null or not node.is_visible_in_tree():
		return false
	var point := node.get_global_rect().get_center()
	if not Rect2(Vector2.ZERO, Vector2(root.size)).has_point(point):
		return false
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		event.global_position = point
		root.push_input(event, true)
		await _pause(0.08)
	return true


## Uma decisão: olha a tela de cima e toca no que a pessoa tocaria.
func _turn() -> bool:
	var quest := str(state.progress.current_main_quest())
	if str(state.progress.stat("trick_show")) != "0" and quest != "week_show":
		await _pause(4.0)
		await _photo("depois_do_show")
		(load("res://scripts/ui/growth_ui.gd") as GDScript).call("open", "stars")
		await _pause(3.0)
		await _photo("crescer")
		return false
	var game: Variant = (load("res://scripts/ui/yard_play.gd") as GDScript).get("current")
	if is_instance_valid(game):
		await _match(game)
		return true
	var trick: Variant = (load("res://scripts/ui/trick_game.gd") as GDScript).get("current")
	if is_instance_valid(trick):
		await _trick(trick)
		return true
	for name: String in _wanted(quest):
		if await _touch(name):
			print(quest, " toca ", name)
			await _pause(5.0 if name == "StepClaim" else 2.6)
			await _photo("%s_%s" % [quest, name])
			last = name
			return true
	print("PRESO em ", quest)
	await _photo("preso")
	return false


func _wanted(quest: String) -> Array:
	var box: Variant = (load("res://scripts/ui/play_box.gd") as GDScript).call("current")
	if box != null and is_instance_valid(box):
		if quest in ["week_paw", "week_down"]:
			return ["LessonTrain_paw" if quest == "week_paw" else "LessonTrain_lie_down"] if main.find_child("LessonTrain_paw", true, false) != null else ["CloseBox"]
		if quest == "week_show":
			return ["OpenTrickShow", "CloseBox"]
		if main.find_child("LessonTrain_paw", true, false) != null:
			return ["CloseBox"]
		if quest == "week_gate" and last == "Gate_0":
			return ["CloseBox"]
		if quest == "week_gate" and int(state.progress.stat("path_stars")) >= 12:
			return ["Gate_0", "CloseBox"]
		var path: Dictionary = state.yard_path()
		var names := ["StagePlay"]
		for i in range(4, -1, -1):
			if bool(path.stages[i].open) and (quest != "week_gate" or int(path.stages[i].stars) < 3):
				names.append("Stage_%d" % i)
		return names
	return ["CloseSelector", "StepClaim", "StepBox", "StepGo", "MapTab", "TiroTab"]


func _match(game: Control) -> void:
	matches += 1
	if game.has_method("finish_load"):
		game.call("finish_load")
	await _photo("partida%d_escolha" % matches)
	game.set("manual", true)
	game.call("skip_start")
	await process_frame
	game.set_process(false)
	var ball := game.has_method("set_aim") or str(game.get_script().resource_path).contains("ball")
	var run: RefCounted = game.get("run")
	var level := int(run.get("plan").level)
	if not ball:
		var mind: RefCounted = (load("res://tests/helpers/yard_rain_bot.gd") as GDScript).call("brain", {"bad": "careful"}.get(skill, skill), 5 + matches, level)
		game.set("robot", func(r: RefCounted) -> float: return mind.call("think", r))
	wait = 0.6
	pending = {}
	var step := 0
	while str(game.get("state")) != "done" and step < 60 * 120:
		await _tick(game, ball, step, false)
		step += 1
	for i in 200:
		game.call("advance", STEP)
		await process_frame
	await _photo("partida%d_fim" % matches)
	run = game.get("run")
	print("partida ", matches, " nivel ", level, " bolinha ", ball, " estrelas ", run.get("stars_lit"), " passos ", step)
	for later: String in ["NewBallLater", "NewBasketLater"]:
		if await _touch(later):
			await _pause(1.5)
			await _photo("partida%d_fim2" % matches)
	if not (await _touch("BallClose") or await _touch("RainClose")):
		print("sem saída no fim")
		game.call("cancel")
	await _pause(3.2)
	await _photo("partida%d_volta" % matches)


func _trick(game: Control) -> void:
	matches += 1
	await _photo("truque%d_a" % matches)
	if game.has_method("skip_start"):
		game.call("skip_start")
	var brain: RefCounted = (load("res://tests/helpers/trick_play_bot.gd").get("Brain") as GDScript).new("bom", 3 + matches)
	game.set("robot", func(run: Object) -> void: brain.call("act", run))
	for i in 60 * 110:
		if not is_instance_valid(game) or str(game.get("state")) == "done":
			break
		await process_frame
		if i == 900:
			await _photo("truque%d_b" % matches)
	await _pause(3.5)
	await _photo("truque%d_fim" % matches)
	for name: String in ["LessonDone", "ShowDone", "TrickExit", "LessonExit", "ShowExit", "Close"]:
		if await _touch(name):
			print("truque fecha por ", name)
			break
	await _pause(2.5)
