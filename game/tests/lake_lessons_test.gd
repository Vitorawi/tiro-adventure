extends SceneTree
## As aulas da pesca, jogadas como quem nunca pescou, só com toques de verdade: estreia, o peixe cresce, três estrelas, a
## linha que desce, não enrolar, o cartão do peixe com o almanaque, o raro e as varas. Cada uma aparece uma vez.
## Teste: godot --headless --path game --fixed-fps 30 -s res://tests/lake_lessons_test.gd
## Filme: xvfb-run -a godot --path game --resolution 360x780 --fixed-fps 30 -s res://tests/lake_lessons_test.gd -- /tmp/quadros

const LakeBot := preload("res://tests/helpers/lake_bot.gd")
var state: Node
var game: Control
var map: Control
var guide: Control
var out := ""
var n := 0
var failures := 0
var said: Array[String] = []
var thaw: Object


class Touch:
	extends LakeBot.Finger
	var film: Object

	func touch(kind: String) -> void:
		film.call("finger_u", kind, at)


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Aulas da pesca: " + message)


func _grab() -> void:
	if out == "" or game == null or not is_instance_valid(game):
		return
	root.get_texture().get_image().save_jpg(out.path_join("%05d.jpg" % n), 0.92)
	n += 1


func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		await process_frame
		left -= root.get_process_delta_time()


func finger_u(kind: String, at_u: Vector2) -> void:
	finger(kind, game.call("to_screen", at_u))


## Um dedo de verdade: o toque e o mouse imitado dele, como no celular.
func finger(kind: String, point: Vector2) -> void:
	if kind == "move":
		var drag := InputEventScreenDrag.new()
		drag.position = point
		root.push_input(drag, true)
		return
	var touch := InputEventScreenTouch.new()
	touch.position = point
	touch.pressed = kind == "down"
	root.push_input(touch, true)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = point
	mouse.global_position = point
	mouse.pressed = touch.pressed
	mouse.device = InputEvent.DEVICE_ID_EMULATION
	root.push_input(mouse, true)


func _tap(point: Vector2) -> void:
	finger("down", point)
	await _wait(0.1)
	finger("up", point)
	await _wait(0.1)


func _until(done: Callable, seconds: float, what: String) -> bool:
	var left := seconds
	while left > 0.0:
		if done.call():
			return true
		await process_frame
		left -= root.get_process_delta_time()
		if thaw != null:
			thaw.thaw(game.get("scene"))
	check(false, "não chegou: " + what)
	return false


func _talking() -> bool:
	return bool(guide.call("busy"))


## Segue a vovó até ela parar de falar: toca onde ela pede (ou em qualquer lugar), arrasta quando é de arrastar.
func _follow(lesson: String, beats: int, patience := 9.0) -> void:
	if not await _until(_talking, patience, "a aula " + lesson):
		return
	check(str(guide.get("lesson")) == lesson, "aula %s, veio %s" % [lesson, guide.get("lesson")])
	var talk: Object = guide.get("talk")
	check((guide.get("_beats") as Array).size() == beats, "%s tem %d falas, não %d" % [lesson, (guide.get("_beats") as Array).size(), beats])
	while _talking():
		var index: int = talk.get("index")
		var beat: Dictionary = (guide.get("_beats") as Array)[index]
		said.append(str(beat.text))
		check(str(beat.text).length() <= 44, "fala comprida: " + str(beat.text))
		await _wait(1.7)
		if beat.has("mark"):
			var rect: Rect2 = beat.mark.call()
			check(rect.has_area() and root.get_visible_rect().grow(4.0).encloses(rect), "%s: fora da tela o que ela mostra: %s %s" % [lesson, beat.text, rect])
			var strip: Rect2 = (talk.get("strip") as Control).get_global_rect()
			check(not strip.merge(Rect2(strip.position - Vector2(0, 66), Vector2(104, 66)) if beat.has("low") else strip).intersects(rect.grow(-6.0)), "%s: a faixa cobre o que mostra: %s %s %s" % [lesson, beat.text, strip, rect])
		if beat.has("drag"):
			var from := Vector2(180.0, 560.0)
			finger_u("down", from)
			for i in 24:
				finger_u("move", from - Vector2(0.0, 6.0 * (i + 1)))
				await process_frame
			finger_u("up", from - Vector2(0.0, 144.0))
			await _wait(0.3)
		elif beat.has("target"):
			await _tap(Vector2(20.0, 400.0))
			check(_talking() and int(talk.get("index")) == index, "%s: só passa no alvo" % lesson)
			await _tap((beat.target.call() as Rect2).get_center())
		else:
			await _tap(Vector2(180.0, 400.0))
		if not await _until(func() -> bool: return not _talking() or int(talk.get("index")) != index, 4.0, "passar a fala " + str(beat.text)):
			return _end()
	check(bool(state.call("lake_lesson", "t_" + lesson)), "ficou anotada: " + lesson)


func _click(node_name: String) -> void:
	await _until(func() -> bool:
		var found := game.find_child(node_name, true, false) as Button
		return found != null and found.is_visible_in_tree(), 8.0, node_name)
	var button := game.find_child(node_name, true, false) as Button
	check(button != null and button.is_visible_in_tree(), "botão " + node_name)
	if button != null:
		await _tap(button.get_global_rect().get_center())


func _play(on: bool) -> void:
	if not on:
		game.set("robot", Callable())
		thaw = null
		return
	var hand := Touch.new()
	hand.scene = game.get("scene")
	hand.film = self
	var player: Object = LakeBot.new("bom")
	player.hand = hand
	game.set("robot", func(run: Object) -> void:
		if not _talking():
			player.think(run))
	thaw = player


func _settle(id: String, quality := 0.9) -> void:
	var run: Object = game.get("run")
	var target := -1
	for i: int in run.plan.front.raso + run.plan.front.meio + run.plan.front.fundo:
		if str(run.plan.fish[i].id) == id and (target < 0 or bool(run.plan.fish[i].get("shiny", false))):
			target = i
	state.call("lake_hook", target)
	run.perfect_hook = true
	run.settle(target, true, 0, quality)
	game.get("scene").mode = "lake"
	game.set("phase", "over")
	game.set("outcome", state.call("lake_finish", run.report(), run))
	game.call("fight_over")


func _phase(want: String) -> Callable:
	return func() -> bool: return str(game.get("phase")) == want


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if not args.is_empty() else ""
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		process_frame.connect(_grab)
	else:
		root.size = Vector2i(430, 932) if OS.get_environment("TIRO_BIG") != "" else Vector2i(360, 780)
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("growth").set("taste_seed", 11)
	state.get("progress").seen["intro"] = true
	state.call("_mark_all_seen")
	state.call("dev_week_goto", 3)
	state.call("dev_week_hour", 14)
	state.call("dev_content_day", 6)
	state.call("give_rod", "bamboo_rod")
	state.call("_dev_path", "path_stars", 6)
	state.call("_sync_path_stats")
	state.get("inventory").call("from_dict", {"bait_worm": 40})
	game = (load("res://scripts/ui/lake_game.gd") as GDScript).call("open", root)
	await _until(func() -> bool: return game.get("scene") != null and game.get("_cover") == null, 30.0, "abrir a lagoa")
	map = game.get("map")
	guide = game.get("guide")
	# 1. Estreia: o convite e a briga com as aulas dos gestos; no descanso, o peixe cresceu.
	check(bool(game.get("tutorial")), "estreia")
	await _wait(1.6)
	_play(true)
	await _follow("bar", 1, 80.0)
	if not await _until(_phase("card"), 90.0, "o cartão do primeiro peixe"):
		return _end()
	_play(false)
	await _follow("stars", 3)
	check(game.find_child("ResultAgain", true, false) == null, "na estreia o caminho é o mapa")
	await _click("ResultMap")
	# 2. O mapa: as estrelas abrem mais fundo, a linha desce, quem acende é quem vem.
	await _follow("map", 5)
	check(str(game.get("phase")) == "play", "Pescar começou outra")
	# 3. Não enrolar: o desenho, antes da segunda.
	await _until(func() -> bool: return game.find_child("GrowDemoGo", true, false) != null, 3.0, "o desenho de não enrolar")
	await _wait(3.8)
	await _click("GrowDemoGo")
	await _wait(0.3)
	check(game.get("helps") == null, "a lagoa volta a andar")
	_settle("fish_lambari")
	await _wait(4.0)
	check(not _talking(), "as estrelas só se explicam uma vez")
	await _click("ResultMap")
	# 4. O cartão do peixe e o almanaque.
	await _follow("fish", 4)
	var almanac: GDScript = load("res://scripts/ui/fish_almanac.gd")
	await _wait(1.6)
	check(almanac.call("current") != null, "abriu o almanaque")
	if almanac.call("current") != null:
		(almanac.call("current") as Node).call("close")
	await _wait(0.6)
	# 5. O raro.
	state.get("fishing").places.assign(["juncos"])
	state.get("fishing").shiny["visit"] = "fish_lambari"
	map.set("card", "")
	map.call("enter", {})
	guide.call("map_entered")
	await _follow("rare", 2)
	check(str(map.get("card")) == "visit", "o cartão do raro")
	await _wait(1.0)
	# 6. A vara nova.
	state.get("fishing").places.assign(["juncos", "toca", "meio"])
	state.get("fishing").shiny["visit"] = ""
	state.call("give_rod", "reel_rod")
	map.call("enter", {})
	guide.call("map_entered")
	await _follow("rod", 2)
	await _wait(1.0)
	check(int(map.get("rod")) == 1, "trocou de vara")
	# 7. Nada se repete sozinho; o "?" repete.
	map.call("enter", {})
	guide.call("map_entered")
	await _wait(1.5)
	check(not _talking(), "nada se repete")
	map.call("press", "help")
	await _until(_talking, 3.0, "o ? repete")
	_end()


func _end() -> void:
	print("LAKE LESSONS TEST %s (%d falhas)\n  %s" % ["PASS" if failures == 0 else "FAIL", failures, "\n  ".join(said)])
	quit(1 if failures > 0 else 0)
