extends SceneTree
## Tela da Corrida (`YardRunGame`) com toques de verdade: aula dos quatro gestos, tela cheia e devolução das abas,
## partida até o cartão do fim com prêmio uma vez só, jogar de novo e todas as saídas sem contar.

const T0 := 1791936000.0

var state: Node
var main: Node
var yard: GDScript
var bot: GDScript
var failures := 0


func _initialize() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)
	create_timer(240).timeout.connect(func() -> void:
		push_error("YARD RUN UI: tempo excedido")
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
	bot = load("res://tests/helpers/yard_run_bot.gd")
	state.set("test_time", T0)
	state.call("reset")
	state.set("test_time", T0)
	state.get("progress").seen["intro"] = true
	state.call("finish_fishing_tutorial")
	state.get("growth").phase = "puppy"
	state.call("dev_content_day", 15)
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(8)
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	await _tutorial()
	await _match()
	await _exits()
	print("YARD RUN UI: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _game() -> Control:
	var current: Variant = yard.get("current")
	return current as Control if is_instance_valid(current) else null


func _click(control: Control) -> void:
	if control == null:
		check(false, "botão ausente para clicar")
		return
	var point := control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, true)
		await frames(1)
	await frames(2)


## Um deslize de dedo no meio da tela.
func _swipe(way: Vector2) -> void:
	var from := Vector2(180, 480)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = from
	root.push_input(touch, true)
	var drag := InputEventScreenDrag.new()
	drag.position = from + way * 70.0
	drag.relative = way * 70.0
	root.push_input(drag, true)
	var up := InputEventScreenTouch.new()
	up.position = from + way * 70.0
	root.push_input(up, true)


func _hidden() -> bool:
	return bool(main.call("tabs_hidden")) and bool(main.call("hud_hidden"))


func _plays() -> int:
	return int(state.get("progress").stat("play_run"))


func _open(level: int = 0) -> Control:
	if level > 0:
		state.call("dev_run_ready", level)
	yard.call("start", "run")
	await frames(3)
	var game := _game()
	check(game != null and game.get("robot") != null, "abre a tela nova da Corrida")
	if game != null:
		game.set("manual", true)
		game.set_process(false)
		game.call("finish_load")
	return game


func _tutorial() -> void:
	var game := await _open(1)
	if game == null:
		return
	check(str(game.get("state")) == "tutorial", "a primeira vez começa pela aula")
	check(_hidden(), "sem abas e sem HUD")
	var ways := {"left": Vector2.LEFT, "right": Vector2.RIGHT, "jump": Vector2.UP, "duck": Vector2.DOWN}
	var asked := {}
	var left := 70.0
	while str(game.get("state")) == "tutorial" and left > 0.0:
		if bool(game.get("_waiting")):
			var need := str(game.get("_need"))
			var before := float(game.get("run").dist)
			if not asked.has(need):
				game.call("advance", 1.0)
				check(is_equal_approx(before, float(game.get("run").dist)), "o mundo espera o gesto " + need)
			asked[need] = true
			_swipe(ways[need])
		game.call("advance", 0.05)
		left -= 0.05
	check(asked.has("jump") and asked.has("duck") and (asked.has("left") or asked.has("right")), "a aula pede pista, pulo e abaixar: %s" % [asked.keys()])
	check(str(game.get("state")) in ["banner", "play"], "depois da aula vem a partida")
	check(bool(state.call("yard_run_tutorial_seen")), "a aula fica vista")
	check(int(game.get("run").score) == 0 and _plays() == 0, "a aula não conta")


func _play_out(game: Control) -> void:
	var mind: Object = bot.get("Brain").new(game.get("run"), "perfect", 5)
	game.set("robot", func() -> Array: return mind.call("acts"))
	var left := 70.0
	while str(game.get("state")) != "done" and left > 0.0:
		game.call("advance", 0.5)
		left -= 0.5
	game.call("advance", 0.1)
	await frames(3)


func _match() -> void:
	var game := _game()
	if game == null:
		return
	game.call("advance", 10.0) if str(game.get("state")) == "banner" else null
	# Recomeça limpo, com o robô desde a largada.
	game.call("_start_match", false)
	await _play_out(game)
	check(str(game.get("state")) == "done" and _plays() == 1, "a partida termina e conta uma vez")
	check(int((game.get("result") as Dictionary).get("paws", 0)) >= 2, "sem bater, pelo menos duas estrelas")
	game.call("advance", 1.0)
	check(_plays() == 1, "não conta de novo parado no cartão")
	game.call("_play_again")
	await frames(3)
	game.call("finish_load")
	check(str(game.get("state")) in ["banner", "play"] and (game.get("result") as Dictionary).is_empty(), "jogar de novo começa outra")
	await _play_out(game)
	check(_plays() == 2, "a segunda também conta")
	game.call("_close")
	await frames(4)
	check(_game() == null and not _hidden(), "sair devolve as abas e o alto")


func _exits() -> void:
	var before := _plays()
	var game := await _open(4)
	if game == null:
		return
	check(str(game.get("state")) == "banner", "sem aula na segunda vez")
	game.call("advance", 10.0)
	await _click(game.get("_exit"))
	check(bool(game.get("confirming")), "o X pergunta")
	var at := float(game.get("run").dist)
	game.call("advance", 1.0)
	check(is_equal_approx(at, float(game.get("run").dist)), "parado enquanto pergunta")
	await _click(game.find_child("ConfirmKeep", true, false) as Control)
	check(not bool(game.get("confirming")), "Continuar volta ao jogo")
	await _click(game.get("_exit"))
	await _click(game.find_child("ConfirmEnd", true, false) as Control)
	await frames(4)
	check(_game() == null and not _hidden(), "Parar fecha e devolve as abas")
	game = await _open()
	main.call("show_screen", "tasks")
	await frames(4)
	check(_game() == null and not _hidden(), "trocar de tela cancela")
	check(_plays() == before, "nenhuma saída conta partida")
