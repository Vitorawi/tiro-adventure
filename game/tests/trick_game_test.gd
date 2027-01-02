extends SceneTree
## Tela do jogo de truques "Passe o dedo e ele faz" (`TrickGame`) com toques de verdade: aula inteira, show, refeição e
## gorjeta, saídas (X, aba, Esc), telas de trás pausadas e devolvidas, disco onde o motor diz e sem nós órfãos.

const T0 := 1791936000.0
const STEP := 1.0 / 60.0

var state: Node
var main: Node
var api: GDScript
var failures := 0
var served: Array = []


func _initialize() -> void:
	create_timer(100).timeout.connect(func() -> void:
		push_error("TRICK GAME: tempo excedido")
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
	_clear_modals()
	api = load("res://scripts/ui/trick_lesson.gd")

	_geometry()
	_bandana()
	await _lesson()
	await _exits()
	await _show()
	await _touches()
	await _meal()
	await _hen_message()
	await _bounds()

	await frames(4)
	# Os cartões guardados da guia de comida (roda de comidas) só saem junto com a casca.
	main.queue_free()
	await frames(4)
	var orphans := Node.get_orphan_node_ids().size()
	check(orphans == 0, "sem nós órfãos (%d)" % orphans)
	print("TRICK GAME: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


## A bandana (de pescoço, um desenho por pose) aparece em todas as poses do Tiro.
func _bandana() -> void:
	var images: Dictionary = TiroFigure.art().images
	var poses := 0
	var missing: Array = []
	for pose: String in images:
		if not (images[pose] as Dictionary).has("mouth"):
			continue
		poses += 1
		var figure := TiroFigure.new(pose, "bandana", 1.0)
		var hat := figure.get_node("Hat") as Sprite2D
		if not hat.visible or hat.texture == null:
			missing.append(pose)
		figure.free()
	check(poses > 50 and missing.is_empty(), "bandana em todas as %d poses: falta %s" % [poses, str(missing)])


## Todo gesto (sozinho, no par, em dobro e no dourado) cabe dentro do anel.
func _geometry() -> void:
	var motor: GDScript = load("res://scripts/state/trick_play.gd")
	var data: Dictionary = motor.call("data")
	var run: RefCounted = motor.call("new_run", motor.call("plan", "show", 5, 1, {"tricks": ["sit", "paw"]}))
	var tricks := ["sit", "lie_down", "paw", "roll", "spin", "talk", "jump"]
	var specs: Array = []
	for a: String in tricks:
		for spec: Array in [["trick", data.disc.r], ["gold", data.disc.gold_r], ["trick", data.disc.pair_r]]:
			specs.append([spec[0], a, "", spec[1]])
		for b: String in tricks:
			if a != b:
				specs.append(["double", a, b, data.disc.r])
	var worst := -999.0
	for spec: Array in specs:
		var disc: Dictionary = run.call("_make", spec[0], spec[1], 0.0, float(spec[3]))
		var colors: Array[Color] = [Color.RED]
		if spec[2] != "":
			var joined: Dictionary = motor.call("compose", str(disc.gesture), str(motor.call("trick_def", spec[2]).gesture))
			disc.path = joined.path
			disc.mid = joined.mid
			disc.size = motor.call("fit_size", float(disc.r) * float(data.disc.draw_double), joined.path)
			colors.append(Color.BLUE)
		var view: Node2D = load("res://scripts/ui/trick_disc.gd").new()
		view.call("setup", disc, colors)
		var over := float(view.call("extent")) - float(view.call("inner_radius"))
		worst = maxf(worst, over)
		if over > 0.0:
			check(false, "a seta sai do anel: %s %s %s (%.1f u)" % [spec[0], spec[1], spec[2], over])
		view.free()
	# Os outros desenhos de cada truque também cabem.
	for a: String in tricks:
		for gesture: String in (motor.call("trick_def", a).shapes as Array).slice(1):
			var disc: Dictionary = run.call("_make", "trick", a, 0.0, float(data.disc.r), gesture)
			var view: Node2D = load("res://scripts/ui/trick_disc.gd").new()
			view.call("setup", disc, [Color.RED] as Array[Color])
			var over := float(view.call("extent")) - float(view.call("inner_radius"))
			worst = maxf(worst, over)
			check(over <= 0.0, "a seta sai do anel: %s (%.1f u)" % [gesture, over])
			view.free()
	print("folga mínima da seta até o anel: %.1f u" % -worst)


## Nenhum disco vivo passa das bordas (a largura é 360 u em qualquer aparelho; a altura muda com a tela).
func _inside(game: Control) -> void:
	var k := game.size.x / 360.0
	var extra := game.size.y / k - 780.0
	for disc: Dictionary in _live(game):
		if disc.cross:
			continue
		var reach := float(disc.r) + 3.0
		if absf(float(disc.x)) + reach > 180.0 or float(disc.y) + extra + reach > game.size.y / k:
			check(false, "disco fora da tela: x=%.1f r=%.1f nível %d" % [float(disc.x), float(disc.r), int(game.get("run").level)])


## Show de nível alto em tempo de jogo, sem tocar, em todas as telas: par, disco que passeia, dourado e galinha.
func _bounds() -> void:
	for size: Vector2i in [Vector2i(360, 780), Vector2i(390, 844), Vector2i(412, 915), Vector2i(375, 667)]:
		root.size = size
		state.call("dev_show_ready", 10)
		api.call("open_show", main, 0)
		await frames(2)
		var game := _game()
		_manual(game)
		var brain: RefCounted = (load("res://tests/helpers/trick_play_bot.gd").get("Brain") as GDScript).new("bom", 3)
		game.set("robot", func(run: Object) -> void: brain.call("act", run))
		for i in 900:
			if str(game.get("state")) == "done":
				break
			_adv(STEP * 3)
			_inside(game)
		game.call("_back")
		await frames(3)
	root.size = Vector2i(360, 780)


## Cada jogada de toque, com o dedo de verdade: os nós aparecem, somem e a frase ensina.
func _touches() -> void:
	for row: Array in [["tap", 8, "Toca aqui!"], ["cat", 1, "Pega o gatinho!"], ["rub", 2, "Escova!"], ["pops", 8, "Estoura!"],
			["cat", 4, "cross"]]:
		var kind := str(row[0])
		state.call("dev_show_ready", int(row[1]))
		api.call("open_show", main, 0)
		await frames(2)
		var game := _game()
		_manual(game)
		_adv(1.6)
		var run: RefCounted = game.get("run")
		var stage: Node = game.get("_stage")
		var disc := {}
		for i in 4000:
			var live := _live(game)
			if not live.is_empty() and live[0].kind == kind and (str(row[2]) != "cross" or live[0].cross):
				disc = live[0]
				break
			if str(game.get("state")) != "play":
				break
			_play_one()
		if disc.is_empty():
			# Sem sorte nesta semente: força a jogada no motor.
			(run.get("discs") as Array).clear()
			var made: Dictionary = run.call("_make_touch", kind)
			made.duration = 6.0
			if kind == "cat":
				run.call("_setup_cat", made, 1, str(row[2]) == "cross")
			else:
				run.call("_setup_touch", made, false)
			(run.get("discs") as Array).append(made)
			stage.call("on_event", {"type": "spawn", "disc": made.id, "kind": kind})
			disc = made
		if str(row[2]) == "cross":
			for i in 200:
				if absf(float(disc.x)) < 90.0:
					break
				_adv(STEP * 2)
		else:
			_adv(STEP * 6)
			game.call("_handle", [{"type": "teach", "kind": kind}] as Array[Dictionary])
			var label := game.find_child("LessonFeedback", true, false) as Label
			check(label != null and label.text == str(row[2]), "frase de " + kind)
		await frames(1)
		var view := stage.find_child("Disc_%d" % int(disc.id), true, false) as Node2D
		check(view != null, "o nó de %s aparece" % kind)
		var rect: Rect2 = game.call("tutorial_rect", "show")
		check(rect.has_area() and root.get_visible_rect().grow(1.0).encloses(rect), "tutorial_rect dentro da tela em " + kind)
		var inside: bool = absf(float(disc.x)) <= 180.0 and float(disc.y) <= 780.0
		check(inside, "%s dentro da tela: %.0f %.0f" % [kind, float(disc.x), float(disc.y)])
		for i in 12:
			if str(disc.state) not in ["in", "live"]:
				break
			_play_one()
			if kind == "cat":
				check(absf(float(disc.x)) <= 180.0, "gato dentro da tela")
		check(str(disc.state) == "done", "%s feito pelo toque" % kind)
		var flee := stage.find_child("CatFlee*", true, false)
		_adv(2.6)
		await frames(3)
		check(not is_instance_valid(view), "o nó de %s some" % kind)
		check(not is_instance_valid(flee), "o gatinho que correu some")
		game.call("_back")
		await frames(3)


## A primeira galinha diz o que fazer.
func _hen_message() -> void:
	state.call("dev_show_ready", 7)
	api.call("open_show", main, 0)
	await frames(2)
	var game := _game()
	_manual(game)
	_adv(1.6)
	var events: Array[Dictionary] = [{"type": "teach", "kind": "hen"}]
	game.call("_handle", events)
	var label := game.find_child("LessonFeedback", true, false) as Label
	check(label != null and label.visible and label.text == "Toque na galinha!", "a galinha nova pede o toque")
	game.call("_back")
	await frames(3)


func _clear_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])


func _game() -> Control:
	return api.call("current") as Control


func _manual(game: Control) -> void:
	game.set("manual", true)
	game.call("finish_load")


func _adv(seconds: float) -> void:
	var game := _game()
	if game != null:
		game.call("advance", seconds)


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


func _click(node_name: String) -> void:
	var control := main.find_child(node_name, true, false) as Control
	if control == null:
		check(false, "botão ausente: " + node_name)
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


func _screen(game: Control, at: Vector2) -> Vector2:
	var k := game.size.x / 360.0
	var extra := game.size.y / k - 780.0
	return game.global_position + Vector2(at.x + 180.0, at.y + extra) * k


func _live(game: Control) -> Array:
	return (game.get("run").get("discs") as Array).filter(func(d: Dictionary) -> bool: return d.state == "in" or d.state == "live")


## Um passo de "pessoa": toca a borboleta/galinha, segura o "Fica!" ou desenha a trilha do disco com o dedo.
func _play_one() -> void:
	var game := _game()
	var live := _live(game)
	if live.is_empty():
		_adv(STEP * 4)
		return
	var run: RefCounted = game.get("run")
	var disc: Dictionary = live[0]
	for other: Dictionary in live:
		if other.requested:
			disc = other
	if disc.locked != "":
		var who: Dictionary = run.get(disc.locked)
		var at := _screen(game, Vector2(who.x, who.y))
		_touch(at, true)
		_adv(STEP)
		_touch(at, false)
		_adv(STEP * 6)
		return
	if disc.kind in ["tap", "cat", "rub", "pops"]:
		_play_touch(game, disc)
		return
	var trail: PackedVector2Array = disc.path
	var center := Vector2(disc.x, disc.y)
	var start := _screen(game, center + trail[0] * float(disc.size))
	_touch(start, true)
	_adv(STEP)
	if disc.kind == "stay":
		_adv(1.2)
		_touch(start, false)
		return
	var i := 0
	var last := start
	while i < trail.size() - 1 and disc.state in ["in", "live"] and _game() != null:
		i = mini(i + 4, trail.size() - 1)
		last = _screen(game, center + trail[i] * float(disc.size))
		_drag(last)
		_adv(STEP)
	_touch(last, false)
	_adv(STEP * 3)


func _play_touch(game: Control, disc: Dictionary) -> void:
	var center := Vector2(disc.x, disc.y)
	match str(disc.kind):
		"rub":
			_touch(_screen(game, center), true)
			_adv(STEP)
			for i in 14:
				if str(disc.state) not in ["in", "live"]:
					break
				_drag(_screen(game, center + Vector2(45 if i % 2 == 0 else -45, 0)))
				_adv(STEP)
			_touch(_screen(game, center), false)
		"pops":
			for target: Dictionary in disc.targets:
				if not target.popped:
					center = Vector2(target.x, target.y)
					break
			_touch(_screen(game, center), true)
			_adv(STEP)
			_touch(_screen(game, center), false)
		_:
			if disc.kind == "cat" and disc.cross and absf(float(disc.x)) > 170.0:
				_adv(STEP * 6)
				return
			_touch(_screen(game, center), true)
			_adv(STEP)
			_touch(_screen(game, center), false)
	_adv(STEP * 4)


func _paused() -> bool:
	var screens := main.get_node("Layout/Screens") as Control
	return not screens.visible and screens.process_mode == Node.PROCESS_MODE_DISABLED \
			and bool(main.call("tabs_hidden")) and bool(main.call("hud_hidden"))


func _restored() -> bool:
	var screens := main.get_node("Layout/Screens") as Control
	return screens.visible and screens.process_mode == Node.PROCESS_MODE_INHERIT \
			and not bool(main.call("tabs_hidden")) and not bool(main.call("hud_hidden")) and Input.use_accumulated_input


func _open_lesson(id: String) -> Control:
	state.call("dev_lesson_ready", id)
	api.call("open", main, id)
	await frames(2)
	var game := _game()
	check(game != null and game.name == "TrickLesson", "abre a aula")
	if game != null:
		_manual(game)
	return game


func _lesson() -> void:
	var game := await _open_lesson("sit")
	check(_paused(), "tela cheia: telas de trás pausadas, sem HUD nem abas")
	_adv(0.5)
	var live := _live(game)
	check(live.size() == 1, "o primeiro disco nasce")
	var disc: Dictionary = live[0]
	var stage: Node = game.get("_stage")
	var view: Node2D = (stage.get("views") as Dictionary).get(int(disc.id))
	check(view != null and view.position.distance_to(Vector2(float(disc.x) + 180.0, float(disc.y))) < 0.5, "disco onde o motor diz")
	var trail: PackedVector2Array = view.get("trail")
	check(trail.size() == disc.path.size() and trail[0].distance_to(disc.path[0] * float(disc.size)) < 0.01
			and trail[-1].distance_to(disc.path[-1] * float(disc.size)) < 0.01, "a trilha desenhada é a do motor")
	var rect: Rect2 = game.call("tutorial_rect", "lesson_gesture_sit")
	check(rect.has_point(_screen(game, Vector2(float(disc.x), float(disc.y)))), "tutorial_rect cobre o disco")
	check(game.call("tutorial_rect", "show") == Rect2(), "tutorial_rect de outro id é vazio")
	# Pinta até a metade: a pintura acompanha no mesmo quadro.
	var center := Vector2(disc.x, disc.y)
	_touch(_screen(game, center + disc.path[0] * float(disc.size)), true)
	_adv(STEP)
	_drag(_screen(game, center + disc.path[32] * float(disc.size)))
	game.call("advance", STEP)
	check(float(disc.progress) > 0.4 and absf(float(view.get("progress")) - float(disc.progress)) < 0.001, "a pintura acompanha o dedo")
	_touch(_screen(game, center), false)
	_adv(0.5)
	var before := int(state.get("inventory").call("count", "apple_biscuit"))
	for i in 900:
		if str(game.get("state")) == "done":
			break
		_play_one()
		if str(game.get("state")) == "ending":
			_adv(2.2)
	await frames(3)
	var outcome: Dictionary = game.get("result")
	check(str(game.get("state")) == "done" and outcome.has("stars"), "a aula inteira termina com resultado")
	check(int(outcome.get("stars", 0)) >= 2, "traçando certo, pelo menos 2 estrelas")
	check(game.find_child("LessonResult", true, false) != null, "cartão do fim da aula")
	check(int(state.get("inventory").call("count", "apple_biscuit")) == before - 1, "gasta um biscoito")
	game.call("_back")
	await frames(4)
	check(_game() == null and _restored(), "fechar devolve tudo")


func _exits() -> void:
	main.get_node("Layout/Screens")
	await frames(2)
	var game := await _open_lesson("sit")
	var cookies := int(state.get("inventory").call("count", "apple_biscuit"))
	_adv(0.5)
	await _click("LessonExit")
	check(bool(game.get("confirming")), "o X pede confirmação")
	await _click("ConfirmKeep")
	check(not bool(game.get("confirming")) and _game() == game, "Continuar volta ao jogo")
	await _click("LessonExit")
	await _click("ConfirmEnd")
	await frames(3)
	check(_game() == null and _restored(), "Parar sai e devolve tudo")
	game = await _open_lesson("sit")
	main.call("show_screen", &"pet")
	await frames(3)
	check(_game() == null and _restored(), "tocar numa aba sai")
	game = await _open_lesson("sit")
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key)
	await frames(3)
	check(_game() == null and _restored(), "Esc sai")
	check(int(state.get("inventory").call("count", "apple_biscuit")) == cookies, "sair não gasta biscoito")
	check(str(state.call("start_trick_lesson", "sit")) == "", "a rodada foi cancelada no GameState")
	state.call("cancel_trick_lesson", "sit")


func _show() -> void:
	state.call("dev_show_ready", 1)
	api.call("open_show", main, 0)
	await frames(2)
	var game := _game()
	check(game != null and game.name == "TrickShow" and _paused(), "abre o show em tela cheia")
	_manual(game)
	_grounded(_game().get("_stage"))
	_adv(1.6)
	check((game.call("tutorial_rect", "show") as Rect2).has_area(), "tutorial_rect do show")
	for i in 2500:
		if str(game.get("state")) == "done":
			break
		if str(game.get("state")) == "ending":
			_adv(2.3)
		else:
			_play_one()
	await frames(3)
	var outcome: Dictionary = game.get("result")
	check(outcome.has("score") and int(outcome.score) > 200, "o show termina e pontua")
	check(game.find_child("ShowResult", true, false) != null, "cartão do fim do show")
	game.call("_again")
	await frames(2)
	check(str(game.get("state")) == "banner" and int(game.get("run").get("score")) == 0, "De novo recomeça")
	game.call("_back")
	await frames(4)
	check(_game() == null and _restored(), "sair do show devolve tudo")


## Ninguém flutua: comemorando, a vovó não sai da grama, a Laís pula e volta, e o Tiro empolgado fica no tapete.
func _grounded(stage: Node) -> void:
	var crowd: Array = stage.get("_crowd")
	stage.set("_excited", true)
	stage.call("_crowd_act", "cheer", 0.9)
	var top := 0.0
	var tiro := 0.0
	for i in 150:
		stage.call("_step_crowd", 1.0 / 60.0)
		stage.call("_step_tiro", 1.0 / 60.0)
		tiro = maxf(tiro, float(stage.call("tiro_height")))
		for entry: Dictionary in crowd:
			var up: float = (entry.base as Vector2).y - (entry.sprite as Sprite2D).position.y
			if entry.who == "bloblo":
				check(is_zero_approx(up), "a vovó não sai do chão")
			else:
				top = maxf(top, up)
	var lais: Dictionary = crowd[1]
	check(top > 5.0 and float(lais.jump) < 0.0 and (lais.sprite as Sprite2D).position == lais.base, "a Laís pula e pousa no mesmo lugar")
	check(is_zero_approx(tiro), "o Tiro empolgado fica no tapete")
	stage.set("_excited", false)


func _offer(extra: Dictionary) -> Control:
	served.clear()
	var offer := {"id": "paw", "item": "apple_biscuit", "period": "sun", "day": 1}.merged(extra)
	api.call("offer_meal", main, offer, func(given: Dictionary) -> void: served.append(given))
	await frames(2)
	var game := _game()
	if game != null:
		_manual(game)
		_adv(0.5)
	return game


func _meal() -> void:
	var game := await _offer({})
	check(game != null and game.name == "MealTrick", "abre o truque da refeição")
	check(main.find_child("MealTrickSkip", true, false) != null and main.find_child("MealTrickAsk", true, false) == null, "só o botão de pular")
	check((game.call("tutorial_rect", "meal_gesture") as Rect2).has_area(), "tutorial_rect da refeição")
	_play_one()
	_adv(1.5)
	await frames(3)
	check(served.size() == 1 and str((served[0] as Dictionary).get("quality", "")) == "perfect" and str((served[0] as Dictionary).get("id", "")) == "paw",
			"gesto perfeito serve com a oferta e quality")
	check(_game() == null and _restored(), "a refeição fecha sozinha")
	await _offer({})
	await _click("MealTrickSkip")
	check(served.size() == 1 and (served[0] as Dictionary).is_empty(), "Só dar serve sem truque")
	await _offer({"order": "x", "tip": 5})
	check(_game() != null and _game().name == "CartTrick", "abre o truque da gorjeta")
	_play_one()
	_adv(1.5)
	await frames(3)
	check(served.size() == 1 and str((served[0] as Dictionary).get("order", "")) == "x" and not (served[0] as Dictionary).has("quality"),
			"gorjeta entrega a oferta, sem quality")
	await _offer({"order": "x", "tip": 5})
	main.call("show_screen", &"pet")
	await frames(3)
	check(served.size() == 1 and (served[0] as Dictionary).is_empty() and _restored(), "sair da gorjeta entrega sem truque")
	await _offer({})
	_adv(13.0)
	await frames(3)
	check(served.size() == 1 and (served[0] as Dictionary).is_empty() and _game() == null, "12 s sem nada: serve sozinho")
