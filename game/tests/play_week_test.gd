extends SceneTree
## E09: calendário DEV, regras de recompensa e os gestos no Quintal.

var state: Node
var main: Node
var events: Node
var yard: Script
var failures := 0
var screenshots := false


func _initialize() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)  # a conversa da Laís tem teste próprio (path_guide_test)
	screenshots = "--screenshots" in OS.get_cmdline_user_args()
	Engine.max_fps = 60
	create_timer(145).timeout.connect(func() -> void:
		push_error("PLAY WEEK: tempo do teste excedido")
		quit(1))
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok: return
	failures += 1
	push_error("PLAY WEEK: " + label)


func pause(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(name: String) -> void:
	if not screenshots: return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/e09_play")
	DirAccess.make_dir_recursive_absolute(folder)
	check(image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name])) == OK, "captura " + name)


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer: layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


## Na história o quintal inteiro abre no capítulo 10 (e a carroça no 9); o teste escalona as variantes pelo dia do teste (era o calendário
## antigo) trocando `week_play.days` em memória, para exercitar cada uma delas.
const STAGGER := {"ball": 1, "catch": 1, "fetch": 2, "run": 4, "squeak": 5, "lake": 6, "air": 6}


func day(date: int, hour: int) -> void:
	state.call("dev_week_goto", date)
	var chapter := 3 if date < 5 else 10  # o quintal abre no capítulo 10 (a carroça, no 9)
	state.call("dev_content_day", chapter)
	var days: Dictionary = state.call("yard_rules").days
	# Este teste escalona as brincadeiras pelo dia: Corrida e Pega no ar! voltam a abrir por dia (hoje abrem por objeto).
	for gated: String in ["run", "air"]:
		(state.call("yard_rules").opens as Dictionary).erase(gated)
	(root.get_node("Database").worlds.farm.places.week_yard as Dictionary).erase("requirements")  # e o lugar abre junto
	for kind: String in STAGGER:
		days[kind] = chapter if int(STAGGER[kind]) <= date else 99
	# Com o capítulo 10 aberto todas as lições da semana chegariam juntas e cobririam a brincadeira.
	for lesson: Dictionary in root.get_node("Database").week_tutorials:
		state.week.tutorial[str(lesson.id)] = {"done": true}
	state.call("_mark_all_seen")  # sem cartões "Novo!" do capítulo 10 por cima da brincadeira
	state.call("dev_week_hour", hour)
	_hide_modals()


func stat(id: String) -> int:
	return state.get("progress").stat(id)


func row(id: String) -> Dictionary:
	for requirement: Dictionary in state.call("growth_info").requirements:
		if requirement.id == id: return requirement
	return {}


func button(id: String) -> Button:
	for node: Node in main.find_children(id, "Button", true, false):
		if node.is_visible_in_tree(): return node
	return null


func tap(id: String) -> void:
	var control := button(id)
	check(control != null, "botão " + id)
	if control == null: return
	var point := control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		event.position = point
		event.global_position = point
		root.push_input(event, true)


func touch(point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.pressed = pressed
	root.push_input(event, true)


func drag(from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = to
	event.relative = to - from
	root.push_input(event, true)


func play_ball(skill: String) -> Dictionary:
	var round: Dictionary = state.call("start_yard_round", "ball")
	return load("res://tests/helpers/yard_ball_bot.gd").play(state, int(round.id), skill)


func hide_modals_after() -> void:
	_hide_modals()


func open_mode(id: String) -> Node:
	_hide_modals()
	load("res://scripts/ui/play_box.gd").call("close_current", true)
	yard.call("open")
	await pause(0.3)
	var stage := ["YardBall", "YardCatch"].find(id)
	if stage >= 0:
		# Bolinha e Chuva são fases do caminho: a Chuva abre com uma estrela na Bolinha.
		state.week.play["path_stars"] = {"ball:1": 1}
		var path: Node = load("res://scripts/ui/play_box.gd").call("current")
		path.call("_refresh")
		path.call("play_stage", stage)
	else:
		# Corrida e Pega no ar não moram no caminho: a história começa a partida direto.
		load("res://scripts/ui/play_box.gd").call("close_current", true)
		load("res://scripts/ui/places.gd").call("run", "farm", "play:" + str({"YardRun": "run", "YardAir": "air"}[id]))
	await pause(0.7)
	var game := main.get_node_or_null("YardPlay")
	check(game != null, "menu abriu " + id)
	return game


func _run() -> void:
	if not screenshots:
		root.size = Vector2i(360, 780)
		Motion.reduced = true
	state = root.get_node("GameState")
	events = root.get_node("Events")
	yard = load("res://scripts/ui/yard_play.gd")
	var saver := root.get_node("SaveManager")
	events.state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer: child.queue_free()
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("finish_fishing_tutorial")
	state.get("growth").phase = "puppy"  # os ganchos dos brinquedos são do Dentinhos (F01): a lista mostrada é a dele
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await pause(0.7)
	day(1, 9)
	check(not state.call("yard_open", "fetch") and not state.call("yard_open", "run"), "dia 1 só bolinha de pano e Chuva de petiscos")
	check(not row("stars").is_empty() and int(row("stars").have) == 0, "estrelas do quintal pendentes")
	# A tela da Chuva (`YardRainGame`): o dedo arrasta de qualquer lugar; a partida contada é fechada pelo motor.
	var game := await open_mode("YardCatch")
	if game == null:
		quit(1)
		return
	game.call("finish_load")
	check(game.find_child("RainStage", true, false) != null, "a Chuva abre a tela nova")
	var lane := (game as Control).get_global_rect().position + (game as Control).size * Vector2(0.3, 0.85)
	touch(lane, true)
	drag(lane, lane + Vector2(120, 0))
	await pause(0.5)
	check(float(game.get("target")) > 0.5, "arrastar leva o Tiro para o lado")
	touch(lane + Vector2(120, 0), false)
	await shot("02_chuva")
	tap("YardExit")
	await pause(0.3)
	tap("ConfirmEnd")
	await pause(0.2)
	var catch_round: Dictionary = state.call("start_yard_round", "catch")
	var catch_result: Dictionary = state.call("yard_rain_finish", int(catch_round.get("id", -1)), {})
	check(catch_result.get("done", false) and stat("play_catch") == 1 and int(row("stars").have) == 1, "a Chuva termina; sem nada no pote não dá estrela")
	check(state.call("yard_rain_finish", int(catch_round.get("id", -1)), {}).is_empty(), "rodada encerrada não aceita outro fim")
	# Sair da fase volta sozinho para o caminho; Corrida e Pega no ar ficam fora dele.
	await pause(0.3)
	check(load("res://scripts/ui/play_box.gd").call("current") != null, "sair da fase volta para o caminho")
	check(str(state.call("yard_error", "run")) != "" and str(state.call("yard_error", "air")) != "", "as trancadas dizem o motivo")
	await shot("01_quintal")
	# A tela da Bolinha nova ainda não existe: a partida é jogada pelo motor e fechada pelo GameState.
	var first_round: Dictionary = state.call("start_yard_round", "ball")
	var first_result: Dictionary = state.call("yard_ball_finish", int(first_round.id), {})
	check(first_result.get("score") == 0 and stat("play") == 2 and int(row("stars").have) == 1, "uma partida sem pontos no dia 1 conta")
	hide_modals_after()

	day(2, 9)
	var rules: Dictionary = state.call("yard_rules")
	var coins: int = state.get("coins")
	var smart := stat("moment:smart")
	var play_count := stat("play")
	state.get("dog").needs.happiness = 5.0
	var happiness_before: float = state.get("dog").needs.happiness
	var paid := 0
	var best := 0
	for part in 4:
		var outcome := play_ball("good")
		paid += int(outcome.coins)
		best = maxi(best, int(outcome.score))
		check(outcome.get("done") and int(outcome.score) > 0, "partida %d fecha com pontos" % part)
		check(outcome.get("rewarded") == (part < 3), "recibo de prêmio da partida %d" % part)
		check(outcome.get("smart") == int(part < 2), "teto de Esperteza da partida %d" % part)
		check(int(outcome.coins) == int(outcome.level_coins) + int(outcome.challenge_coins) + (int(rules.record_coins) if part == 0 else 0), "recorde só paga uma vez no dia (%d)" % part)
		if part == 3:
			check(outcome.get("happiness") == 0, "quarta partida sem Felicidade")
	check(state.get("dog").needs.happiness >= happiness_before + 28.0, "três partidas dão Felicidade")
	check(state.get("coins") == coins + paid and stat("moment:smart") == smart + 2, "moedas e teto do período")
	check(stat("play") == play_count + 3 and int(row("stars").have) >= 2, "só três partidas contam como brincar, e as estrelas vão para o Para crescer")
	hide_modals_after()
	var save: Dictionary = state.call("to_dict")
	state.call("from_dict", save)
	check(state.call("yard_record") == best and state.call("yard_rewards_left", "ball") == 0, "save guarda recorde e limite")
	day(2, 15)
	check(state.call("yard_rewards_left", "ball") == 3, "renova no próximo período")
	var renewed := play_ball("good")
	check(renewed.rewarded and renewed.smart == 1 and stat("play") == play_count + 4, "primeiro prêmio e momento novos")
	hide_modals_after()

	day(3, 9)
	check(state.call("start_yard_round", "run").has("error"), "Corrida fechada no dia 3")
	state.call("dev_set_phase", "puppy")
	day(4, 9)
	var rules_run: Dictionary = state.call("yard_rules").run
	var run_seconds := float(rules_run.seconds)
	rules_run.seconds = 3.2
	game = await open_mode("YardRun")
	if game == null:
		quit(1)
		return
	var stage := game.find_child("YardStage", true, false) as Control
	var swipe_at := stage.get_global_rect().position + stage.size * Vector2(0.5, 0.6)
	touch(swipe_at, true)
	drag(swipe_at, swipe_at + Vector2(-60, 0))
	await process_frame
	touch(swipe_at + Vector2(-60, 0), false)
	await process_frame
	check(int(game.get("_lane")) == 0, "deslizar troca de faixa")
	touch(swipe_at, true)
	await process_frame
	touch(swipe_at, false)
	await process_frame
	check(bool(game.call("_airborne")), "tocar faz o Tiro pular")
	await shot("07_corrida")
	var run_deadline := Time.get_ticks_msec() + 6000
	while game.get("result").is_empty() and Time.get_ticks_msec() < run_deadline:
		await process_frame
	rules_run.seconds = run_seconds
	check(game.get("result").get("done", false) and stat("play_run") == 1, "a Corrida termina e conta (no Para crescer ela é do Aventureiro)")
	tap("YardExit")
	await process_frame
	day(5, 9)
	check(state.call("start_yard_round", "air").has("error"), "Pega no ar! fechado no dia 5")
	var loan_ended: Dictionary = state.call("start_yard_round", "ball")
	check(not loan_ended.variant.squeak, "dia 5 ainda usa a bolinha de pano antes da compra")
	state.call("cancel_yard_round", int(loan_ended.id))
	state.set("coins", 35)
	check(state.call("buy_shop_item", "cart_ball") == "", "compra a bolinha na carroça")
	var squeak: Dictionary = state.call("start_yard_round", "ball")
	check(squeak.variant.squeak and int(squeak.plan.balls) == 2, "bolinha que apita dá a segunda bolinha no dia 5")
	state.call("cancel_yard_round", int(squeak.id))
	day(6, 9)
	state.call("finish_fishing_tutorial")
	state.get("growth").phase = "puppy"
	var rules_air: Dictionary = state.call("yard_rules").air
	var air_seconds := float(rules_air.seconds)
	rules_air.seconds = 3.2
	game = await open_mode("YardAir")
	check(game != null and game.get("kind") == "air", "Pega no ar! abre no dia 6")
	if game != null:
		await pause(0.6)
		check((game.find_child("YardJump", true, false) as Control).visible, "Pula! aparece no Pega no ar!")
		await shot("09_pega_no_ar")
		var deadline_air := Time.get_ticks_msec() + 8000
		while game.get("result").is_empty() and Time.get_ticks_msec() < deadline_air:
			await process_frame
		check(game.get("result").get("done", false) and stat("play_air") == 1, "o Pega no ar! termina e conta")
		tap("YardExit")
		await process_frame
	rules_air.seconds = air_seconds
	print("PLAY WEEK: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
