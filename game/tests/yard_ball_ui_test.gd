extends SceneTree
## Tela da Bolinha "Vai buscar!" (`YardBallGame`) com toques de verdade: menu do quintal, aula inteira, partida, mira
## sem a bolinha, fim e "Jogar de novo", X com confirmação, todas as saídas devolvendo abas e HUD e a Bolinha a dois.

const T0 := 1791936000.0
const STEP := 1.0 / 60.0

var state: Node
var main: Node
var yard: GDScript
var bot: GDScript
var failures := 0
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	load("res://scripts/ui/path_guide.gd").set("enabled", false)  # a conversa da Laís tem teste próprio (path_guide_test)
	create_timer(240).timeout.connect(func() -> void:
		push_error("YARD BALL UI: tempo excedido")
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
	state = root.get_node("GameState")
	state.set_script(load("res://tests/friend_clock.gd"))
	yard = load("res://scripts/ui/yard_play.gd")
	bot = load("res://tests/helpers/yard_ball_bot.gd")
	rng.seed = 5
	_fresh()
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await frames(8)
	_clear_modals()

	_wish_icons()
	for skin: Dictionary in (load("res://scripts/state/yard_ball.gd") as GDScript).call("data").skins:
		check(ResourceLoader.exists("res://assets/sprites/ui/yard/ball/ball_%s.png" % str(skin.id)), "bolinha sem arte: " + str(skin.id))
	await _menu_and_tutorial()
	await _match_and_again()
	await _start_choice()
	await _exits()
	await _duo()
	await _score_level()

	print("YARD BALL UI: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## Todo tipo de pedido do motor tem um desenho que existe (senão a plaquinha fica só com o número).
func _wish_icons() -> void:
	var motor: GDScript = load("res://scripts/state/yard_ball.gd")
	var icons: Dictionary = load("res://scripts/ui/yard_ball_game.gd").get("WISH_ICON")
	var art: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/yard_ball_art.json")) as Dictionary).images
	for kind: String in ((motor.call("data") as Dictionary).wish.need as Dictionary):
		var name := str(icons.get(kind, ""))
		check(art.has(name) and ResourceLoader.exists("res://assets/sprites/ui/yard/ball/%s.png" % name), "pedido sem ícone: " + kind)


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


func _mouse(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = point
	event.global_position = point
	root.push_input(event, true)


func _motion(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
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


## Puxão de verdade: aperta embaixo, arrasta `drag` (u do motor = px numa tela de 360) e solta.
func _drag(drag: Vector2, release: bool = true) -> void:
	var start := Vector2(180, 640)
	_mouse(start, true)
	await frames(1)
	_motion(start + drag * 0.5)
	_motion(start + drag)
	await frames(1)
	if release:
		_mouse(start + drag, false)
		await frames(1)


func _advance(game: Control, seconds: float) -> void:
	game.call("advance", seconds)


## Avança até a bolinha estar na almofada de novo (ou acabar o tempo dado).
func _until_ready(game: Control, limit: float = 8.0) -> void:
	var left := limit
	while left > 0.0:
		var run: RefCounted = game.get("run")
		if run.call("can_throw") and str(game.get("state")) in ["play", "tutorial"]:
			return
		game.call("advance", 0.1)
		left -= 0.1


func _manual(game: Control) -> void:
	game.set("manual", true)
	game.call("skip_start")
	game.set_process(false)


func _hidden() -> bool:
	return bool(main.call("tabs_hidden")) and bool(main.call("hud_hidden"))


func _restored() -> bool:
	return not bool(main.call("tabs_hidden")) and not bool(main.call("hud_hidden"))


func _menu_and_tutorial() -> void:
	var places: GDScript = load("res://scripts/ui/places.gd")
	places.call("open", "farm", "week_yard")
	await frames(10)
	await create_timer(0.6).timeout
	var card := main.find_child("Stage_0", true, false) as Button
	check(card != null, "a Bolinha é a primeira fase do caminho do quintal")
	await _click(card)
	await frames(6)
	await _click(main.find_child("StagePlay", true, false) as Button)
	await create_timer(0.7).timeout   # o cartão cresce até virar a brincadeira
	var game := _game()
	check(game != null and game.find_child("BallStage", true, false) != null, "o cartão abre a tela nova")
	if game == null:
		return
	_manual(game)
	check(_hidden(), "sem abas e sem HUD durante a brincadeira")
	check(str(game.get("state")) == "tutorial", "primeira vez começa pela aula")
	check(bool(game.find_child("BallTutorial", true, false).visible), "balão da aula")
	_advance(game, 1.0)
	var run: RefCounted = game.get("run")
	for step: int in [0, 2]:
		_until_ready(game, 12.0)
		run = game.get("run")
		var tries := 0
		while int(run.tutorial_step) == step and tries < 5:
			tries += 1
			await _drag(game.call("_demo_drag", step == 2))
			_advance(game, 1.0)
			_until_ready(game, 8.0)
		check(int(run.tutorial_step) > step, "aula: passo %d cumprido com um puxão" % step)
	var guard := 0
	while str(game.get("state")) == "tutorial" and guard < 200:
		guard += 1
		_advance(game, 0.1)
	check(bool(state.call("yard_ball_tutorial_seen")), "a aula fica vista")
	check(str(game.get("state")) in ["banner", "play"], "depois da aula vem a partida: " + str(game.get("state")))
	check((game.find_child("GoalPlate", true, false) as Control).visible and not (game.find_child("BallScore", true, false) as Control).visible, "a fase 1 mostra só a placa do objetivo")


## A escolha antes da partida (`YardStart`): nível, desafio, as oito bolinhas, trocar, trancada, sair e jogar.
func _start_choice() -> void:
	var old := _game()
	if old != null:
		old.call("cancel")
		await frames(4)
	yard.call("start", "ball")
	await create_timer(0.7).timeout
	var game := _game()
	check(game != null and str(game.get("state")) == "ready", "a partida espera a escolha")
	if game == null:
		return
	var box := game.find_child("YardStart", true, false) as Control
	check(box != null and box.find_child("StartLevel", true, false) != null and box.find_child("ChallengeCount", true, false) != null,
			"mostra o nível e o desafio de hoje")
	if box == null:
		return
	var tiles: Dictionary = box.get("_tiles")
	check(tiles.size() == 8, "as 8 bolinhas à vista")
	var frame := root.get_visible_rect()
	for tile: Control in tiles.values():
		check(tile.size.x >= 44.0 and tile.size.y >= 44.0 and frame.encloses(tile.get_global_rect()), "quadrado tocável e na tela: " + tile.name)
	var chosen := str(state.call("ball_skin"))
	check(bool((tiles[chosen] as Control).get_meta("selected")), "a dele começa escolhida")
	await _click(tiles["galaxy"] as Control)
	check(str(state.call("ball_skin")) == chosen, "bolinha que falta não é usada")
	check((box.find_child("StartName", true, false) as Label).text == "Vire mestre no nível 10", "e a caixa diz como ganhar")
	state.get("week").play["ball_level"] = 3
	game.call("cancel")
	await frames(4)
	check(_game() == null, "sair da escolha não pergunta nada")
	yard.call("start", "ball")
	await create_timer(0.7).timeout
	game = _game()
	box = game.find_child("YardStart", true, false) as Control
	tiles = box.get("_tiles")
	check((tiles["tennis"] as Control).find_child("NewSkin", true, false) != null, "a que acabou de ganhar vem marcada")
	await _click(tiles["tennis"] as Control)
	var stage := game.find_child("BallStage", true, false)
	check(str(state.call("ball_skin")) == "tennis" and str(stage.get("skin")) == "tennis", "tocar troca a bolinha do jogo na hora")
	await _click(box.find_child("StartPlay", true, false) as Control)
	await create_timer(0.6).timeout
	check(str(game.get("state")) == "banner" and is_zero_approx(float(game.get("_lift"))), "Jogar começa a partida")
	var intro := game.find_child("PhaseIntro", true, false) as Control
	check(intro != null and (intro.find_child("IntroWorth", true, false) != null or int(game.get("run").level) == 3), "o aviso explica a fase")
	check(intro != null and intro.find_child("IntroTap", true, false) != null and is_zero_approx(float(game.get("run").time)), "e o tempo espera")
	check((state.call("ball_skins") as Array).all(func(skin: Dictionary) -> bool: return not bool(skin.new)), "e as novas ficam vistas")
	game.call("cancel")
	await frames(4)


## Fecha os cartões "Bolinha nova!" que estejam na frente do fim da partida.
func _dismiss_new_balls(game: Control) -> void:
	var guard := 0
	while game.find_child("NewBallFrame", true, false) != null and guard < 10:
		guard += 1
		var frame := game.find_child("BallResultFrame", true, false) as Control
		check(not frame.visible, "a bolinha nova aparece sozinha")
		await _click(game.find_child("NewBallLater", true, false) as Control)
		await frames(6)


## Acertos nas duas bordas: todo número fica na tela com 8 u de folga e nenhum cobre outro.
func _edge_texts(game: Control) -> void:
	var stage := game.find_child("BallStage", true, false) as Node2D
	for x: float in [-150.0, 150.0]:
		var at: Vector2 = stage.call("project", x, 3.0, 40.0)
		stage.call("popup", at, "+104", 31, Color.WHITE)
		stage.call("popup", at + Vector2(0, -30), "Trampolim! ×2", 26, Color.YELLOW)
		stage.call("popup", at + Vector2(0, -40), "+60", 34, Color.YELLOW, Vector2(180, 30))
		stage.call("combo_badge", at, "×2.5")
		var worst := 999.0
		var crossed := 0
		for step: int in 8:
			_advance(game, 0.05)
			var rects: Array = stage.call("text_rects")
			for i in rects.size():
				var r: Rect2 = rects[i]
				worst = minf(worst, minf(r.position.x, 360.0 - r.end.x))
				for j in range(i + 1, rects.size()):
					crossed += 1 if r.grow(-0.5).intersects(rects[j]) else 0
		check(worst >= 7.9 and crossed == 0, "textos em x=%d: folga %.1f, sobrepostos %d" % [int(x), worst, crossed])
		_advance(game, 1.5)


func _match_and_again() -> void:
	var game := _game()
	if game == null:
		return
	_advance(game, 10.0)
	var run: RefCounted = game.get("run")
	check(str(game.get("state")) == "play", "a faixa do nível some e o jogo anda")
	# Os 130 u de puxada cabem para baixo da bolinha, com 12 u de folga da borda.
	var unit := float(game.get("_unit"))
	var seat: Vector2 = game.call("_on_screen", game.find_child("BallStage", true, false).call("seat"))
	check(seat.y + 130.0 * unit <= game.size.y - 12.0 * unit, "puxada inteira cabe: %.0f de %.0f" % [seat.y + 130.0 * unit, game.size.y])
	_gold_target(game, run)
	_edge_texts(game)
	# Puxar para cima cancela sem gastar.
	await _drag(Vector2(0, -90))
	check(int(run.throws) == 0 and run.call("can_throw"), "puxar para cima cancela")
	await _drag(Vector2(10, 60))
	check(int(run.throws) == 1, "o soltar joga no mesmo quadro")
	_advance(game, 0.4)
	check(not run.call("can_throw"), "almofada vazia enquanto o Tiro busca")
	await _drag(Vector2(0, 60), false)
	_advance(game, STEP)
	var aim_layer: Node2D = game.find_child("BallStage", true, false).get("_aim_layer")
	check(aim_layer.modulate.a < 0.6, "mira a 45% sem a bolinha")
	_mouse(Vector2(180, 700), false)
	await frames(1)
	check(int(run.throws) == 1, "soltar sem bolinha não joga")
	# Mirar adiantado: segurando, a bolinha chega, encaixa no elástico puxado e aí o soltar joga.
	await _drag(Vector2(0, 60), false)
	_until_ready(game)
	_advance(game, 0.5)
	check(run.call("can_throw") and aim_layer.modulate.a > 0.9 and int(run.throws) == 1, "a bolinha chega e a mira acende")
	_mouse(Vector2(180, 700), false)
	await frames(1)
	check(int(run.throws) == 2, "soltar joga a que chegou")
	var wait := 0.5
	guard_loop(game, run, wait)
	check(run.done, "a partida chega ao fim")
	var left := 4.0
	while str(game.get("state")) != "done" and left > 0.0:
		_advance(game, 0.1)
		left -= 0.1
	check(str(game.get("state")) == "done" and game.find_child("BallResultFrame", true, false) != null, "cartão do fim")
	check(int(state.call("yard_record", "ball")) > 0, "recorde salvo")
	check(_hidden(), "o cartão do fim continua em tela cheia")
	check(game.find_child("ResultTrack", true, false) != null, "trilho das três estrelas no fim")
	await frames(6)
	await _dismiss_new_balls(game)
	var again := game.find_child("BallAgain", true, false) as Button
	check(again != null, "Jogar de novo")
	await _click(again)
	await frames(3)
	check(_game() == game and str(game.get("state")) == "banner", "Jogar de novo abre outra partida")
	check(int((game.get("run") as RefCounted).score) == 0 and game.find_child("BallResult", true, false) == null, "placar zerado")


## O resto da partida pelo robô (direto no motor, a tela só avança).
func guard_loop(game: Control, run: RefCounted, wait: float) -> void:
	var guard := 0
	while not run.done and guard < 4000:
		guard += 1
		wait -= STEP * 2.0
		if wait <= 0.0 and run.call("can_throw"):
			var choice: Dictionary = bot.call("choose", run, bot.get("PROFILES").good, rng)
			if not choice.is_empty():
				run.call("throw", choice.drag)
			wait = 0.4
		_advance(game, STEP * 2.0)


func _open_ball(friend: String = "") -> Control:
	yard.call("start", "ball", friend)
	await frames(3)
	var game := _game()
	check(game != null, "abre a Bolinha " + friend)
	if game != null:
		_manual(game)
	return game


## Do nível 4 em diante: placar em pontos e o pedido do Tiro na plaquinha.
func _score_level() -> void:
	state.call("dev_ball_ready", 6)
	var game := await _open_ball()
	if game == null:
		return
	if game.has_method("skip_start") and str(game.get("state")) == "ready":
		game.call("skip_start")
	_advance(game, 2.0)
	var run: RefCounted = game.get("run")
	check((game.find_child("BallScore", true, false) as Control).visible, "placar da partida")
	var plate := game.find_child("WishPlate", true, false) as Control
	check(plate != null and plate.visible and int(plate.get_meta("need")) == int(run.wish.need), "plaquinha do pedido com os lugares")
	_wish_call(game, run, plate)
	game.call("cancel")
	await frames(4)


func _exits() -> void:
	var game := _game()
	if game == null:
		return
	_advance(game, 10.0)
	var time := float(game.get("run").time)
	await _click(game.find_child("YardExit", true, false) as Control)
	check(game.find_child("BallConfirm", true, false) != null, "o X pergunta antes")
	_advance(game, 1.0)
	check(is_equal_approx(float(game.get("run").time), time), "parado enquanto pergunta")
	await frames(4)
	await _click(game.find_child("ConfirmKeep", true, false) as Control)
	_advance(game, 0.5)
	check(_game() == game and float(game.get("run").time) > time, "Continuar volta a andar")
	await _click(game.find_child("YardExit", true, false) as Control)
	await frames(4)
	await _click(game.find_child("ConfirmEnd", true, false) as Control)
	await frames(3)
	check(_game() == null and _restored(), "Parar fecha e devolve abas e HUD")
	check((state.get("_yard_round") as Dictionary).is_empty(), "rodada cancelada")

	game = await _open_ball()
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key, true)
	await frames(3)
	check(_game() == null and _restored(), "Esc fecha e devolve")

	game = await _open_ball()
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(3)
	check(_game() == null and _restored(), "voltar do celular fecha e devolve")

	game = await _open_ball()
	main.call("show_screen", "pet")
	await frames(3)
	check(_game() == null and _restored(), "trocar de tela fecha e devolve")

	# Fim de partida -> Fechar.
	game = await _open_ball()
	if game == null:
		return
	_advance(game, 2.0)
	guard_loop(game, game.get("run"), 0.3)
	_advance(game, 3.0)
	await frames(6)
	await _dismiss_new_balls(game)
	await _click(game.find_child("BallClose", true, false) as Control)
	await frames(3)
	check(_game() == null and _restored(), "Fechar no cartão do fim devolve abas e HUD")


## Pedido claro (17.2): nome, lugares cheios com o que foi acertado e a chamada dos alvos.
func _wish_call(game: Control, run: RefCounted, plate: Control) -> void:
	var real: Dictionary = run.wish
	var stage := game.find_child("BallStage", true, false) as Node2D
	var names := {"balloon": "Qualquer balão", "blocks": "Bloquinhos", "bear": "Ursinhos", "ducks": "Patinhos"}
	for kind: String in names:
		run.wish = {"kind": kind, "need": 3, "have": 0, "done": false, "points": 60}
		_advance(game, 0.2)
		check(str(plate.get_meta("title")) == names[kind] and int(plate.get_meta("have")) == 0, "placa de " + kind)
		check(int(plate.get_meta("font_px")) >= 12, "nome legível")
		check(plate.scale.x > 1.3 and float(stage.get("_call_left")) > 0.5, "o pedido entra grande e chama os alvos: " + kind)
		var big := plate.get_global_rect()
		check(big.position.x >= 0.0 and big.end.x <= game.size.x, "placa grande cabe na tela: " + kind)
		_advance(game, 1.4)
		check(is_equal_approx(plate.scale.x, 1.0) and float(stage.get("_call_left")) <= 0.0, "a placa vai para o lugar")
		check(plate.position.x >= 0.0 and plate.position.x + plate.size.x <= game.size.x, "placa cabe na tela: " + kind)
	run.wish = {"kind": "balloon", "need": 3, "have": 0, "done": false, "points": 60}
	_advance(game, 1.6)
	# Cada acerto guarda o desenho do próprio balão (a festa também conta).
	var expected: Array = []
	for id: int in [900, 901]:
		run.wish.have = int(run.wish.have) + 1
		game.call("_fill_wish", "party" if id == 901 else "balloon", id)
		expected.append(str(stage.call("hit_art", id, "balloon")))
		_advance(game, STEP)
	check(plate.get_meta("art") == expected and expected[0] != expected[1], "lugares com as cores acertadas: " + str(plate.get_meta("art")))
	run.wish = real
	_advance(game, 1.6)


## Dourado e alvos menores (18): o desenho encolhe com o pé no chão, o contorno e o "×2" aparecem e o acerto estoura.
func _gold_target(game: Control, run: RefCounted) -> void:
	var stage := game.find_child("BallStage", true, false) as Node2D
	var target: Dictionary = {}
	for o: Dictionary in run.objects:
		if str(o.kind) in ["balloon", "ducks", "bear", "train"] and str(o.state) == "idle":
			target = o
	if target.is_empty():
		check(false, "havia um alvo para dourar")
		return
	var before := target.duplicate()
	for o: Dictionary in run.objects:
		o["gold"] = false
	_advance(game, STEP)
	var node: Node2D = (stage.get("_objects") as Dictionary)[target.id].node
	var full := node.scale.x
	target["size"] = 0.88
	target["gold"] = true
	_advance(game, STEP)
	var entry: Dictionary = (stage.get("_objects") as Dictionary)[target.id]
	check(node.scale.x < full * 0.93, "o desenho encolhe junto")
	check(entry.has("gold_rim") and (entry.gold_rim[0] as Sprite2D).visible, "contorno dourado")
	check(load("res://assets/fonts/font_wood.tres").has_char(0x00D7), "a fonte da casa tem o ×")
	check(int(stage.get("GOLD_TEXT")) >= 14, "plaquinha ×2 legível")
	game.call("_handle", [{"type": "hit", "x": float(target.x), "z": float(target.z), "h": float(target.h), "id": 999,
			"points": 100, "bounces": 0, "bonus": false, "giant": false, "gold": true, "kind": str(target.kind), "object": int(target.id)}] as Array[Dictionary])
	check(str(load("res://scripts/state/yard_ball.gd").call("level_cfg", 6).text) == "Dourado vale o dobro!", "texto do nível 6")
	target["gold"] = false
	_advance(game, STEP)
	check(not (entry.gold_rim[0] as Sprite2D).visible, "sem dourado, sem contorno")
	if before.has("size"):
		target["size"] = before.size
	else:
		target["size"] = 1.0


func _duo() -> void:
	_fresh()
	var progress: RefCounted = state.get("progress")
	for chapter in range(1, 13):
		for id: String in progress.call("main_quests", chapter):
			progress.claimed_quests[id] = true
	for id: String in ["nina_meet", "nina_walk", "park_leash", "park_first_walk", "park_goal"]:
		progress.claimed_quests[id] = true
	state.get("growth").phase = "teething"
	progress.stats["leash_walk:park_loop"] = 2
	progress.stats["courage"] = 6
	progress.stats["courage_level:1"] = 1
	progress.stats["week_farewell"] = 1
	progress.stats["friend_met:pipoca"] = 1
	state.call("dev_content_day", 13)
	state.get("dog").updated_at = T0
	state.call("see_yard_ball_tutorial")
	_clear_modals()
	check(str(state.call("play_duo_error", "pipoca")) == "", "Pipoca pode brincar: " + str(state.call("play_duo_error", "pipoca")))
	var game := await _open_ball("pipoca")
	if game == null:
		return
	_advance(game, 2.0)
	var label := game.find_child("BallDuo", true, false) as Label
	check(label.visible and "Pipoca" in label.text, "placar a dois: " + label.text)
	_advance(game, 1.6)
	var plate := game.find_child("GoalPlate", true, false) as Control
	var pill: Rect2 = game.get("_duo_rect")
	check(plate.visible and not Rect2(plate.position, plate.size).intersects(pill), "a dois: placa e placar não se cobrem")
	guard_loop(game, game.get("run"), 0.3)
	_advance(game, 3.0)
	await frames(4)
	var result: Dictionary = game.get("result")
	check(str(result.get("duo", "")) == "pipoca" and int(result.get("friend_brought", 0)) > 0, "os dois trazem a bolinha")
	check(game.find_child("BallAgain", true, false) == null, "a dois não repete na mesma janela")
	game.call("cancel")
	await frames(2)
	check(_game() == null and _restored(), "fecha a Bolinha a dois")
