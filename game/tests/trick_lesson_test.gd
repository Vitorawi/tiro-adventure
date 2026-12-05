extends SceneTree
## E07: gestos pelo viewport e progressão pelo mesmo GameState que a aula usa.
## Sem --headless, acrescente -- --screenshots para gravar as telas visitadas.

const TRICKS := {"sit": 2, "paw": 4, "lie_down": 5}
var state: Node
var main: Node
var events: Node
var failures := 0
var screenshots := false


func _initialize() -> void:
	screenshots = "--screenshots" in OS.get_cmdline_user_args()
	create_timer(130).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("TRICK LESSON: " + message)


func pause(seconds: float = 0.18) -> void:
	await create_timer(seconds).timeout


func shot(name: String) -> void:
	if not screenshots:
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/e07_tricks")
	DirAccess.make_dir_recursive_absolute(folder)
	check(image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), name])) == OK, "captura " + name)


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


func _point(node: Control) -> Vector2:
	return node.get_global_rect().get_center()


func _press(point: Vector2, pressed: bool) -> void:
	var input := InputEventMouseButton.new()
	input.button_index = MOUSE_BUTTON_LEFT
	input.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	input.pressed = pressed
	input.position = point
	input.global_position = point
	root.push_input(input, true)


func _move(point: Vector2, previous: Vector2) -> void:
	var input := InputEventMouseMotion.new()
	input.button_mask = MOUSE_BUTTON_MASK_LEFT
	input.position = point
	input.global_position = point
	input.relative = point - previous
	root.push_input(input, true)


func _tap(point: Vector2) -> void:
	_press(point, true)
	_press(point, false)


func _button(name: String) -> Button:
	for node: Node in main.find_children(name, "Button", true, false):
		if node.is_visible_in_tree():
			return node as Button
	check(false, "botão visível: " + name)
	return null


func _inventory(id: String = "apple_biscuit") -> int:
	return state.get("inventory").count(id)


## Dia do calendário -> capítulo: o Senta é do capítulo 5; Dá a pata e Deita, do 10.
func _chapter(day: int) -> int:
	return 1 if day <= 1 else (5 if day < 4 else 10)


func _advance_day(day: int, hour: int) -> void:
	state.call("dev_week_goto", day)
	state.call("dev_content_day", _chapter(day))
	state.call("dev_week_hour", hour)
	state.call("update_week")


func _row(id: String) -> Dictionary:
	for row: Dictionary in state.call("growth_info").requirements:
		if row.id == id:
			return row
	return {}


func _run() -> void:
	if not screenshots:
		root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	events = root.get_node("Events")
	var saver := root.get_node("SaveManager")
	events.state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	state.call("reset")
	_recognizer()
	_sequence()
	state.get("progress").seen["intro"] = true
	state.get("inventory").add("apple_biscuit", 20)
	state.call("dev_week_goto", 1)
	state.call("dev_content_day", 1)
	state.call("dev_week_hour", 12)
	for id: String in TRICKS:
		check(state.call("trick_lesson_error", id) == "Continue a História", "dia de abertura de " + id)
		check(state.call("learn_trick", id) == "Aprenda na Aula do Tiro", "sem atalho pela Nina: " + id)
	# Os ganchos dos truques sao do Dentinhos (F01): com o Filhotinho pronto, a lista que o painel mostra e a dele.
	state.get("growth").phase = "puppy"
	check(_row("tricks").get("done") == false and int(_row("tricks").get("have", 0)) == 0, "Para crescer mostra os truques por aprender")

	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await pause(0.7)
	_hide_modals()
	_advance_day(2, 12)
	var notebook: Script = load("res://scripts/ui/pet_notebook.gd")
	check((notebook.call("tabs") as Array).any(func(tab: Dictionary) -> bool: return tab.id == "tricks"), "o caderninho tem a aba Truques no dia 2")
	main.call("_on_world_requested", "farm", "week_training")
	await pause(1.0)
	_hide_modals()
	var room: Node
	for view: Node in get_nodes_in_group("room_views"):
		if view.get("room_id") == "farm" and view.is_visible_in_tree():
			room = view
	check(room != null, "Sítio visível")
	if room == null:
		quit(1)
		return
	var rug := room.find_child("week_training", true, false) as Sprite2D
	check(rug != null and rug.is_visible_in_tree(), "tapete aberto no dia 2")
	if rug == null:
		quit(1)
		return
	_tap(rug.to_global(rug.get_rect().get_center()))
	await pause(0.55)
	await shot("01_caderno")
	var start := _button("LessonTrain_sit")
	if start == null:
		quit(1)
		return
	var before := _inventory()
	_tap(_point(start))
	await pause()
	var lesson := main.get_node_or_null("TrickLesson")
	if lesson == null:
		check(false, "aula abriu pelo tapete")
		quit(1)
		return
	_tap(_point(_button("LessonExit")))
	await pause(0.4)
	check(_inventory() == before and state.call("trick_lesson_error", "sit") == "", "sair não cobra, conta ou bloqueia")

	for id: String in TRICKS:
		_advance_day(int(TRICKS[id]), 12)
		_hide_modals()
		load("res://scripts/ui/trick_ui.gd").call("open_lessons")
		await _play_through(id)
		check(state.call("trick_level", id) == 1, "Aprendeu com 3 (" + id + ")")
		check(state.call("trick_lesson_error", id) == "", "sem limite por período: só o biscoito segura")
		check(state.call("perform_trick", id) != "", "a Aula é a origem dos acertos do filhote")
		if id == "sit":
			check(int(_row("tricks").get("have", 0)) >= 1, "Senta marca Para crescer")
			if screenshots:
				load("res://scripts/ui/growth_ui.gd").call("open")
				await pause(0.45)
				await shot("09_para_crescer_recem_chegado")
	check(state.get("progress").stat("trick_learned") == 3, "três aprendizados únicos")

	state.call("dev_week_hour", 19)
	_advance_day(5, 19)
	check(state.call("trick_lesson_error", "sit") == "", "a aula segue liberada (comer nunca trava)")
	var cookies := _inventory()
	state.get("inventory").remove("apple_biscuit", cookies)
	state.get("inventory").add("carrot_snack", 1)
	check(state.call("start_trick_lesson", "sit") == "Falta Biscoito ×1", "petisco não substitui biscoito")
	var dishes := load("res://scripts/state/dish_rules.gd")
	var dynamic: String = dishes.call("make_id", "biscoito", ["aveia", "maca"], 2)
	state.get("inventory").add(dynamic, 1)
	check(_complete("sit", 1).get("stars") == 1 and _inventory(dynamic) == 0, "aula de 1 estrela aceita biscoito do Inventar")
	state.get("inventory").add("apple_biscuit", cookies)
	check(_complete("paw", 2).get("stars") == 2 and _inventory() == cookies - 1, "2 estrelas e recarga independente")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	state.call("from_dict", saved)
	check(state.get("progress").stat("trick:sit") == 4, "os acertos persistem")
	state.call("dev_week_goto", 6)
	state.call("dev_content_day", 10)
	state.call("dev_week_hour", 4)
	state.get("growth").phase = "puppy"
	check(_row("tricks").get("done") == true and _row("sit_good").get("done") == false, "Para crescer lê três aprendidos e aguarda Sabe bem")
	var help := load("res://scripts/ui/task_help.gd")
	var info: Dictionary = help.call("describe", "growth_req", "sit_good")
	check(info.get("target", {}).get("place") == "week_training", "Ir leva ao tapete")

	for day in range(6, 10):
		_advance_day(day, 12)
		for id: String in TRICKS:
			var outcome := _complete(id, 3)
			check(int(outcome.get("stars", 0)) == 3, "prática de " + id)
			if day == 7:
				check(state.call("trick_level", id) == 2, "Sabe bem ao passar de 8")
	for id: String in TRICKS:
		check(state.get("progress").stat("trick:" + id) >= 15 and state.call("trick_level", id) == 3, "Craque pelo treino: " + id)
	check(_row("sit_good").get("done") == true and state.get("progress").stat("trick_learned") == 3, "Sabe bem marca Para crescer; nenhum aprendizado duplica")
	_hide_modals()
	load("res://scripts/ui/growth_ui.gd").call("open")
	await pause(0.45)
	await shot("08_para_crescer")
	_resume()
	print("TRICK LESSON TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _samples(gesture: String) -> Array:
	return load("res://tests/helpers/gesture_samples.gd").call("strokes", gesture)


func _stroke_data(strokes: Array, t0: float) -> Array:
	var out: Array = []
	var at := t0
	for points: PackedVector2Array in strokes:
		out.append({"points": points, "t0": at, "t1": at + 0.25})
		at += 0.4
	return out


## Reconhecedor: cada gesto é aceito e nenhum dos outros seis o confunde.
func _recognizer() -> void:
	var rules: Script = load("res://scripts/ui/gesture_rules.gd")
	var all: Array = rules.get_script_constant_map()["GESTURES"]
	check(all.size() == 7, "sete gestos")
	for wanted: String in all:
		check(rules.call("matches", wanted, _stroke_data(_samples(wanted), 0.0)), "reconhece " + wanted)
		for other: String in all:
			if other != wanted and not (wanted == "double_up" and other == "up"):
				check(not rules.call("matches", other, _stroke_data(_samples(wanted), 0.0)), "%s não vira %s" % [wanted, other])
	var tap := PackedVector2Array([Vector2(5, 5), Vector2(8, 6)])
	check(rules.call("classify", tap) == "", "toque curto não é gesto")
	check(not rules.call("matches", "double_up", [{"points": _samples("double_up")[0], "t0": 0.0, "t1": 0.25}]), "um deslize só não é duas vezes")
	var slow := _stroke_data(_samples("double_up"), 0.0)
	slow[1].t0 = 1.5
	slow[1].t1 = 1.75
	check(not rules.call("matches", "double_up", slow), "dois deslizes longe no tempo não valem")
	var sideways := PackedVector2Array([Vector2(0, 0), Vector2(60, 5), Vector2(120, 8)])
	check(rules.call("classify", sideways) == "", "deslize de lado não é nenhum gesto")
	# Gancho generoso: L torto, curvinha curta, J que ainda desce no fim e gancho para a esquerda valem.
	var l_shape := PackedVector2Array([Vector2(0, 0), Vector2(2, 25), Vector2(4, 50), Vector2(20, 58), Vector2(45, 62)])
	check(rules.call("classify", l_shape) == "hook", "L torto é gancho")
	var short_hook := PackedVector2Array([Vector2(0, 0), Vector2(0, 14), Vector2(3, 28), Vector2(14, 36), Vector2(30, 38)])
	check(rules.call("classify", short_hook) == "hook", "curvinha curta é gancho")
	var j_down := PackedVector2Array([Vector2(0, 0), Vector2(0, 30), Vector2(5, 55), Vector2(20, 68), Vector2(40, 74)])
	check(rules.call("classify", j_down) == "hook", "J que ainda desce no fim é gancho")
	var left_hook := PackedVector2Array([Vector2(0, 0), Vector2(0, 30), Vector2(-4, 50), Vector2(-22, 58), Vector2(-42, 58)])
	check(rules.call("classify", left_hook) == "hook", "gancho para a esquerda vale")
	var diagonal := PackedVector2Array([Vector2(0, 0), Vector2(30, 30), Vector2(60, 60), Vector2(90, 90)])
	check(rules.call("classify", diagonal) != "hook", "diagonal reta não é gancho")
	var wobbly_down := PackedVector2Array([Vector2(0, 0), Vector2(4, 30), Vector2(2, 60), Vector2(8, 90), Vector2(14, 100)])
	check(rules.call("classify", wobbly_down) == "down", "para baixo tremido continua para baixo")
	var open_circle := PackedVector2Array()
	var ang := -2.0
	while ang <= 2.6:
		open_circle.append(Vector2(cos(ang), sin(ang)) * 36.0)
		ang += 0.25
	check(rules.call("classify", open_circle) == "cw", "roda aberta e pequena vale")


## Os cartões da aula: mesma sequência no mesmo período, metade do truque da aula, o resto do que ele já sabe.
func _sequence() -> void:
	var alone: Array = state.call("trick_lesson_sequence", "sit")
	check(alone.size() == 10 and alone.all(func(id: String) -> bool: return id == "sit"), "sem nada aprendido, todos os cartões são o truque da aula")
	var progress: Object = state.get("progress")
	progress.tricks["sit"] = true
	progress.tricks["paw"] = true
	var mixed: Array = state.call("trick_lesson_sequence", "lie_down")
	check(mixed.size() == 10 and mixed.count("lie_down") == 5, "metade dos cartões é o truque da aula (%d)" % mixed.count("lie_down"))
	check(mixed.slice(0, 3).all(func(id: String) -> bool: return id == "lie_down"), "o começo é do truque da aula")
	check(mixed.all(func(id: String) -> bool: return id in ["lie_down", "sit", "paw"]), "o resto é o que já aprendeu")
	check(mixed.has("sit") and mixed.has("paw") or mixed.count("sit") + mixed.count("paw") == 5, "mistura os aprendidos")
	check(mixed == state.call("trick_lesson_sequence", "lie_down"), "a sequência é a mesma no mesmo período")
	progress.tricks.erase("sit")
	progress.tricks.erase("paw")


func _track_of(lesson: Node) -> Node:
	return lesson.find_child("LessonTrack", true, false)


## Leva o relógio do trilho até pouco antes do cartão chegar ao anel.
func _until_ring(track: Node, index: int, early: float = 0.1) -> void:
	var card: Dictionary = track.call("cards")[index]
	var guard := 0
	while float(card.arrive) - float(track.get("time")) > early and guard < 400:
		track.call("tick", 0.05)
		guard += 1


func _play_through(id: String) -> void:
	await pause(0.4)
	var start := _button("LessonTrain_" + id)
	if start == null:
		return
	# A janela do caderno rola: traz o cartão para a vista antes de tocar (como o jogador faria).
	var scroll := start.get_parent()
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll != null:
		(scroll as ScrollContainer).ensure_control_visible(start)
		await pause(0.2)
	var before := _inventory()
	_tap(_point(start))
	await pause(0.4)
	var lesson := main.get_node_or_null("TrickLesson")
	check(lesson != null, "abriu " + id)
	if lesson == null:
		return
	var track := _track_of(lesson)
	var cards: Array = track.call("cards")
	var expected: Array = state.call("trick_lesson_sequence", id)
	check(cards.size() == 10 and cards.map(func(c: Dictionary) -> String: return str(c.id)) == expected, "dez cartões da sequência do GameState: " + id)
	for i in cards.size():
		_until_ring(track, i)
		if i == 0:
			await shot("02_" + id)
		var gesture := str(cards[i].gesture)
		var strokes := _samples(gesture)
		if i == 1:
			# Gesto errado: só um deslize para o lado, qualquer outro gesto serve; o cartão vira erro e a aula segue.
			var wrong := "down" if gesture != "down" else "up"
			strokes = _samples(wrong)
		if i == 0 and gesture != "double_up":
			# O primeiro cartão passa pela entrada real (mouse/toque) em vez do atalho de teste.
			var origin: Vector2 = (track as Control).global_position + Vector2(180, 300)
			var points: PackedVector2Array = strokes[0]
			_press(origin + points[0], true)
			var last := origin + points[0]
			for k in range(1, points.size()):
				_move(origin + points[k], last)
				last = origin + points[k]
			_press(last, false)
		else:
			var now := float(track.get("time"))
			var step := 0.0
			for points: PackedVector2Array in strokes:
				track.call("draw_stroke", points, now - 0.3 + step, now - 0.05 + step)
				step += 0.15
		check(not is_instance_valid(lesson) or int(track.call("cards")[i].result) == (0 if i == 1 else 2), "cartão %d de %s: resultado %d" % [i, id, int(track.call("cards")[i].result)])
		if not is_instance_valid(lesson):
			check(false, "a aula fechou no meio: " + str(state.call("trick_lesson_error", id)))
			return
	# Um erro entre dez: 9 perfeitos = 18 pontos, ainda 3 estrelas.
	for i in 40:
		track.call("tick", 0.05)
	await pause(0.5)
	var result: Dictionary = lesson.get("result")
	check(result.get("stars", 0) == 3 and _inventory() == before - 1, "dez cartões dão 3 estrelas e cobram um biscoito: " + id)
	if id == "sit":
		await shot("07_resultado")
	var done := _button("LessonDone")
	if done != null:
		_tap(_point(done))
	await pause(0.35)


func _complete(id: String, stars: int) -> Dictionary:
	check(state.call("start_trick_lesson", id) == "", "iniciar prática " + id)
	check(state.call("trick_lesson_card", "sit" if id != "sit" else "paw", 2).has("error"), "outra aula não avança esta")
	check(state.call("trick_lesson_card", id, 3).has("error") and state.call("trick_lesson_card", id, -1).has("error"), "resultado fora de 0..2 não vale")
	var result: Dictionary
	for i in 10:
		result = state.call("trick_lesson_card", id, 2 if stars == 3 else (1 if stars == 2 else 0))
		check(result.has("stars") == (i == 9), "resultado apenas após 10 cartões")
	check(state.call("trick_lesson_card", id, 2).has("error"), "fim repetido não cobra nem conta")
	return result


## A aula do tutorial volta do cartão em que parou (mesmo período).
func _resume() -> void:
	var week: Object = state.get("week")
	week.tutorial["arrival"] = {"done": true}
	week.tutorial.erase("sit")
	check(state.call("start_trick_lesson", "sit") == "", "retomada: começa")
	for i in 4:
		state.call("trick_lesson_card", "sit", 2)
	check(week.tutorial.get("lesson", {}).get("step") == 4 and week.tutorial.get("resume") == "sit", "o tutorial guarda o cartão 4 e o resumo")
	state.call("cancel_trick_lesson", "sit")
	check(state.call("start_trick_lesson", "sit") == "" and state.call("trick_lesson_position") == 4, "volta no cartão 4")
	var last: Dictionary
	for i in 6:
		last = state.call("trick_lesson_card", "sit", 2)
	check(last.get("stars") == 3 and not week.tutorial.has("lesson"), "termina os 6 cartões que faltavam")
	week.tutorial.erase("resume")
	week.tutorial.erase("arrival")
