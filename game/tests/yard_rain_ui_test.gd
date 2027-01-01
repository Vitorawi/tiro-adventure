extends SceneTree
## Tela da Chuva de petiscos "A torre do Tiro" (`YardRainGame`) com toques de verdade: aula, controle relativo (sem salto,
## sem trecho morto, dois dedos), tela cheia e devolução de abas e HUD, placar, confirmação, fim com prêmio contado uma vez
## e todas as saídas sem contar.

const T0 := 1791936000.0
const STEP := 1.0 / 60.0

var state: Node
var main: Node
var yard: GDScript
var bot: GDScript
var failures := 0


func _initialize() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)  # a conversa da Laís tem teste próprio (path_guide_test)
	create_timer(240).timeout.connect(func() -> void:
		push_error("YARD RAIN UI: tempo excedido")
		quit(1))
	_run.call_deferred()


func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error("FALHOU: " + label)


func frames(count: int = 2) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	root.size = Vector2i(360, 780)
	seed(7)
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	yard = load("res://scripts/ui/yard_play.gd")
	bot = load("res://tests/helpers/yard_rain_bot.gd")
	_fresh()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(8)
	_clear_modals()

	await _tutorial()
	await _control()
	_poses()
	await _match()
	await _exits()

	print("YARD RAIN UI: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _fresh() -> void:
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.call("finish_fishing_tutorial")
	state.get("growth").phase = "puppy"
	state.call("dev_content_day", 15)


func _clear_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func _game() -> Control:
	var current: Variant = yard.get("current")
	return current as Control if is_instance_valid(current) else null


func _touch(point: Vector2, pressed: bool, index: int = 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = point
	root.push_input(event, true)


func _drag(point: Vector2, index: int = 0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	root.push_input(event, true)


func _mouse(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = point
	event.global_position = point
	root.push_input(event, true)


func _click(control: Control) -> void:
	if control == null:
		check(false, "botão ausente para clicar")
		return
	var point := control.get_global_rect().get_center()
	_mouse(point, true)
	await frames(1)
	_mouse(point, false)
	await frames(2)


func _manual(game: Control) -> void:
	game.set("manual", true)
	game.call("skip_start")
	game.set_process(false)


func _hidden() -> bool:
	return bool(main.call("tabs_hidden")) and bool(main.call("hud_hidden"))


func _restored() -> bool:
	return not bool(main.call("tabs_hidden")) and not bool(main.call("hud_hidden"))


func _open(level: int = 0) -> Control:
	if level > 0:
		state.call("dev_rain_ready", level)
	yard.call("start", "catch")
	await frames(3)
	var game := _game()
	if game != null:
		game.call("finish_load")
	check(game != null and game.find_child("RainStage", true, false) != null, "abre a tela nova da Chuva")
	if game != null:
		_manual(game)
	return game


## Cumpre cada passo da aula como uma pessoa faria.
func _lesson_target(run: RefCounted) -> float:
	var limit := float(run.d.move.limit)
	match str(run.lesson.get("step", "done")):
		"walk":
			return limit if int(run.steps / 90) % 2 == 0 else -limit
		"catch":
			for item: Dictionary in run.falls:
				if bool(item.good) and str(item.state) != "ground":
					return float(item.x)
			return float(run.throwers[0].x)
		"deliver":
			return float(run.pot.side) * limit
	return float(run.target)


func _tutorial() -> void:
	var game := await _open(1)
	if game == null:
		return
	check(str(game.get("state")) == "tutorial", "primeira vez começa pela aula")
	check(_hidden(), "sem abas e sem HUD durante a brincadeira")
	check(bool(game.find_child("RainTutorial", true, false).visible), "balão da aula")
	game.call("advance", 0.5)
	check(str((game.find_child("TutorialText", true, false) as Label).text) == "Arraste aqui embaixo!", "frase do primeiro passo")
	check((game.find_child("TutorialHand", true, false) as Control).visible, "mãozinha na grama")
	check(not (game.find_child("RainClock", true, false) as Control).visible, "sem placar na aula")
	game.set("robot", _lesson_target)
	var seen: Array = []
	var left := 60.0
	while str(game.get("state")) == "tutorial" and left > 0.0:
		var text := str((game.find_child("TutorialText", true, false) as Label).text)
		if not seen.has(text):
			seen.append(text)
		game.call("advance", 0.1)
		left -= 0.1
	check(str(game.get("state")) in ["banner", "play"], "depois da aula vem a partida: %s %s" % [game.get("state"), seen])
	check(seen.size() == 4, "as quatro frases: %s" % [seen])
	check(bool(state.call("yard_rain_tutorial_seen")), "a aula fica vista")
	game.set("robot", Callable())
	check(int(game.get("run").score) == 0, "a partida começa do zero")


func _control() -> void:
	var game := _game()
	if game == null:
		return
	game.call("advance", 10.0)
	check(str(game.get("state")) == "play", "a faixa do nível some")
	var gain := float(game.get("run").d.move.gain)
	var px_u := 360.0 / 440.0
	# Encostar não move.
	_touch(Vector2(60, 700), true)
	game.call("advance", 0.2)
	check(is_zero_approx(float(game.get("target"))) and is_zero_approx(float(game.get("run").x)), "encostar não move nada")
	check(float(game.get("_finger_alpha")) > 0.9, "marca sob o dedo")
	_drag(Vector2(90, 700))
	check(absf(float(game.get("target")) - 30.0 * gain / px_u) < 0.1, "arrasto relativo com ganho: %.1f" % float(game.get("target")))
	# Beirada: o excesso é descartado e a volta responde na hora.
	_drag(Vector2(900, 700))
	check(is_equal_approx(float(game.get("target")), 195.0), "preso na beirada")
	_drag(Vector2(890, 700))
	check(absf(float(game.get("target")) - (195.0 - 10.0 * gain / px_u)) < 0.1, "volta sem trecho morto: %.1f" % float(game.get("target")))
	# Segundo dedo ignorado; o primeiro sai e o segundo assume sem salto.
	var before := float(game.get("target"))
	_touch(Vector2(300, 600), true, 1)
	_drag(Vector2(200, 600), 1)
	check(is_equal_approx(float(game.get("target")), before), "segundo dedo ignorado")
	game.call("advance", 0.5)
	_touch(Vector2(890, 700), false, 0)
	before = float(game.get("target"))
	_drag(Vector2(190, 600), 1)
	check(absf(float(game.get("target")) - (before - 10.0 * gain / px_u)) < 0.1, "trocar de dedo não salta")
	_touch(Vector2(190, 600), false, 1)
	var stop := float(game.get("run").x)
	game.call("advance", 0.4)
	check(absf(float(game.get("run").x) - stop) < 3.0, "soltar para ali")
	check(float(game.get("_finger_alpha")) < 0.05, "a marca some ao soltar")
	# Mouse de verdade anda; o emulado do toque não conta duas vezes.
	before = float(game.get("target"))
	_mouse(Vector2(200, 700), true)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = Vector2(180, 700)
	motion.global_position = motion.position
	root.push_input(motion, true)
	check(absf(float(game.get("target")) - (before - 20.0 * gain / px_u)) < 0.1, "mouse também arrasta")
	motion = motion.duplicate()
	motion.device = InputEvent.DEVICE_ID_EMULATION
	motion.position = Vector2(100, 700)
	before = float(game.get("target"))
	root.push_input(motion, true)
	check(is_equal_approx(float(game.get("target")), before), "mouse emulado ignorado")
	_mouse(Vector2(180, 700), false)


## Avança `count` quadros com o dedo em `from + path(i)` (px) e conta trocas de lado e de tipo de pose.
func _pose_changes(game: Control, count: int, path: Callable) -> Dictionary:
	var stage: Node2D = game.find_child("RainStage", true, false)
	var from := Vector2(180, 700)
	_touch(from, true)
	var face := float(stage.get("_face"))
	var kind := str(stage.get("_pose")).get_slice("_", 1)
	var result := {"faces": 0, "poses": 0, "kinds": {}}
	for i in count:
		_drag(from + Vector2(float(path.call(i)), 0))
		game.call("advance", STEP)
		var now := str(stage.get("_pose")).get_slice("_", 1)
		result.kinds[now] = int(result.kinds.get(now, 0)) + 1
		if now != kind:
			result.poses += 1
			kind = now
		if float(stage.get("_face")) != face:
			result.faces += 1
			face = float(stage.get("_face"))
	_touch(from, false)
	return result


## Dedo quase parado não pode fazer o Tiro virar e trocar de pose sem parar; movimento de verdade vira na hora.
func _poses() -> void:
	var game := _game()
	if game == null:
		return
	var noise := RandomNumberGenerator.new()
	noise.seed = 5
	var shake := func(_i: int) -> float: return noise.randf_range(-2.0, 2.0)
	var run: RefCounted = game.get("run")
	var still := func() -> void:
		run.falls.clear()
		run.tower.clear()
	for place: float in [0.0, 195.0, -195.0]:
		still.call()
		game.set("target", place)
		game.call("advance", 0.6)
		var seen := _pose_changes(game, 90, shake)
		print("dedo tremendo em %d: %s" % [place, seen])
		check(int(seen.faces) <= 1 and int(seen.poses) <= 6, "dedo quase parado em %d não fica virando: %s" % [place, seen])
	# Entregando com o dedo tremendo em cima do pote.
	still.call()
	game.set("target", signf(float(run.pot.side)) * 120.0)
	game.call("advance", 0.6)
	for i in 6:
		run.tower.append({"id": 9000 + i, "kind": "bone"})
	var side := float(run.pot.side)
	var pour := _pose_changes(game, 60, func(i: int) -> float: return side * minf(i * 5.0, 45.0) + noise.randf_range(-2.0, 2.0))
	print("entregando: ", pour)
	check(pour.kinds.has("pour") and int(pour.faces) <= 2 and int(pour.poses) <= 7, "entrega sem trocar de pose à toa: %s" % [pour])
	# Zigue-zague de propósito: 4 idas e voltas, vira em todas.
	still.call()
	game.set("target", 0.0)
	game.call("advance", 0.6)
	var zigzag := _pose_changes(game, 144, func(i: int) -> float: return 40.0 * sin(TAU * i / 36.0))
	print("zigue-zague: ", zigzag)
	check(int(zigzag.faces) >= 7 and int(zigzag.faces) <= 9 and int(zigzag.kinds.get("run", 0)) > 90, "zigue-zague vira sempre: %s" % [zigzag])
	# Arrasto devagar, com o toque chegando quadro sim, quadro não: corre sem piscar.
	still.call()
	var slow := _pose_changes(game, 90, func(i: int) -> float: return floorf(i / 2.0) * 0.9)
	print("devagar: ", slow)
	check(int(slow.faces) <= 1 and int(slow.poses) <= 4 and int(slow.kinds.get("run", 0)) > 60, "arrasto devagar corre sem piscar: %s" % [slow])


func _match() -> void:
	var game := _game()
	if game == null:
		return
	# Placar dentro da tela, uma linha, X com alvo de 44.
	var screen := Rect2(Vector2.ZERO, game.size)
	for name: String in ["RainClock", "RainScore", "YardExit", "Paw_0", "Paw_2", "ClockIcon"]:
		var node := game.find_child(name, true, false) as Control
		check(node != null and screen.encloses(Rect2(node.position, node.size)) and node.position.y + node.size.y < 90.0, "placar: " + name)
	var exit := game.find_child("YardExit", true, false) as Control
	check(exit.size.x >= 44.0 and exit.size.y >= 44.0, "X com alvo de 44")
	var coins := int(state.get("coins"))
	var id := int(game.get("round_data").id)
	var mind: RefCounted = bot.call("brain", "good", 3, int(game.get("run").level))
	game.set("robot", func(run: RefCounted) -> float: return mind.call("think", run))
	var left := 80.0
	while str(game.get("state")) != "done" and left > 0.0:
		game.call("advance", 0.5)
		left -= 0.5
	game.set("robot", Callable())
	check(str(game.get("state")) == "done", "a partida chega ao fim")
	# O cartão abre no quadro seguinte ao do prêmio.
	game.call("advance", STEP)
	var result: Dictionary = game.get("result")
	check(int(result.get("score", 0)) > 0, "pontos: %s" % [result.get("score")])
	check(int(state.call("yard_record", "catch")) == int(result.get("score", -1)), "recorde salvo")
	check(int(state.get("coins")) == coins + int(result.get("coins", 0)),
			"prêmio contado uma vez: %d -> %d %s" % [coins, state.get("coins"), [result.get("coins"), result.get("level_coins"), result.get("challenge_coins")]])
	check((state.call("yard_rain_finish", id, {}) as Dictionary).is_empty(), "não fecha duas vezes")
	await frames(6)
	check(game.find_child("RainResult", true, false) != null, "tela do fim")
	check(_hidden(), "o fim continua em tela cheia")
	var again := game.find_child("RainAgain", true, false) as Control
	if again == null:
		check(false, "Jogar de novo")
		game.call("cancel")
		await frames(3)
		return
	var guard := 0
	while not again.is_visible_in_tree() and guard < 10:
		guard += 1
		await frames(10)
	await create_timer(0.8).timeout
	await _click(again)
	await frames(4)
	check(_game() == game and str(game.get("state")) == "banner", "Jogar de novo abre outra partida: " + str(game.get("state")))
	check(int(game.get("run").score) == 0 and game.find_child("RainResult", true, false) == null, "placar zerado")


## A tela abre na hora e carrega aos poucos: sair no meio (X, Esc, voltar, trocar de tela) não conta nem dá erro.
func _cancel_loading() -> void:
	state.call("dev_rain_ready", 1)
	for way: String in ["x", "esc", "voltar", "tela"]:
		for wait: int in [0, 3, 12]:
			yard.call("start", "catch")
			var game := _game()
			check(game.find_child("RainLoading", true, false) != null, "abre com a capa")
			await frames(wait)
			if str(game.get("state")) != "loading":
				game.call("cancel")
				await frames(3)
				continue
			check(game.get("run") == null or float(game.get("run").time) == 0.0, "relógio parado na carga")
			match way:
				"x":
					await _click(game.find_child("LoadingExit", true, false) as Control)
				"esc":
					var key := InputEventKey.new()
					key.keycode = KEY_ESCAPE
					key.pressed = true
					root.push_input(key, true)
				"voltar":
					game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
				"tela":
					main.call("show_screen", "pet")
			await frames(4)
			check(_game() == null and _restored(), "sair na carga (%s, %d) fecha e devolve" % [way, wait])
			check((state.get("_yard_round") as Dictionary).is_empty(), "rodada cancelada na carga")
	# Sem atalho: a carga termina sozinha, a capa some e só então vem a faixa do nível.
	yard.call("start", "catch")
	var loading := _game()
	var guard := 0
	while str(loading.get("state")) == "loading" and guard < 300:
		guard += 1
		await process_frame
	check(str(loading.get("state")) in ["ready", "banner", "play"], "a carga termina sozinha: " + str(loading.get("state")))
	await create_timer(0.4).timeout
	check(loading.find_child("RainLoading", true, false) == null, "a capa some")
	loading.call("cancel")
	await frames(3)


func _exits() -> void:
	var game := _game()
	if game == null:
		game = await _open()
	if game == null:
		return
	var record := int(state.call("yard_record", "catch"))
	var coins := int(state.get("coins"))
	game.call("advance", 11.0)
	var time := float(game.get("run").time)
	await _click(game.find_child("YardExit", true, false) as Control)
	check(game.find_child("RainConfirm", true, false) != null, "o X pergunta antes")
	game.call("advance", 1.0)
	check(is_equal_approx(float(game.get("run").time), time), "parado enquanto pergunta")
	await frames(4)
	await _click(game.find_child("ConfirmKeep", true, false) as Control)
	game.call("advance", 0.5)
	check(_game() == game and float(game.get("run").time) > time, "Continuar volta a andar")
	await _click(game.find_child("YardExit", true, false) as Control)
	await frames(4)
	await _click(game.find_child("ConfirmEnd", true, false) as Control)
	await frames(3)
	check(_game() == null and _restored(), "Parar fecha e devolve abas e HUD")
	check((state.get("_yard_round") as Dictionary).is_empty(), "rodada cancelada")
	check(int(state.call("yard_record", "catch")) == record and int(state.get("coins")) == coins, "cancelar não conta")

	await _cancel_loading()

	game = await _open()
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key, true)
	await frames(3)
	check(_game() == null and _restored(), "Esc fecha e devolve")

	game = await _open()
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(3)
	check(_game() == null and _restored(), "voltar do celular fecha e devolve")

	game = await _open()
	main.call("show_screen", "pet")
	await frames(3)
	check(_game() == null and _restored(), "trocar de tela fecha e devolve")
	check((main.get_node("Layout/Screens") as Control).visible, "as telas voltam a desenhar")
