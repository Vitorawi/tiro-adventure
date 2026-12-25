extends SceneTree
## Aula do primeiro desejo (passo lais_first_wish): balão → cartão → carinho → balão pronto → Pegar.
## Com "-- --screenshots" grava build/screenshots/desejo/aula_<passo>_<largura>x<altura>.png.
var failures := 0
var state: Node
var main: Control
var guide: Node
var shots := "--screenshots" in OS.get_cmdline_user_args()

func _initialize() -> void:
	_run.call_deferred()
	create_timer(120).timeout.connect(func() -> void: quit(1))

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("WISH LESSON: " + message)

func frames(n: int = 12) -> void:
	for i: int in n: await process_frame

func wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func shot(kind: String) -> void:
	if not shots: return
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/desejo")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_texture().get_image().save_png(folder.path_join("aula_%s_%dx%d.png" % [kind, root.size.x, root.size.y]))

func showing(step: int) -> bool:
	return guide.visible and str(guide.get("active")) == "wish" and int(guide.get("step")) == step

func tap_at(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		root.push_input(event, true)
		await process_frame
	await frames()

func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.set_script(load("res://tests/helpers/economy_clock.gd"))
	state.set_clock(1792746000.0)
	state.reset()
	state.set_process(false)
	state.finish_week_arrival()
	state.finish_home_tour()
	state.dev_week_goto(3)
	state.growth.phase = "puppy"
	state.dev_complete_quest("week_soup")
	state.progress.seen.intro = true
	state._mark_all_seen()
	for seen: String in ["arrival", "missions", "food", "clock", "morning", "weak"]:
		state.week.tutorial[seen] = {"done": true}
	state.week.food_lesson = true
	for need: String in ["happiness", "hygiene", "energy"]:
		state.dev_set_need(need, 100.0)  # cuidado baixo passa na frente do desejo
	# A comidinha do período já foi: ela passa na frente do desejo no balão.
	var eaten: Dictionary = state.week.day_record(state._routine_day_number()).duplicate(true)
	eaten[state.meal_period_now()] = {"at": state.week_now(), "on_time": true, "item": "dev"}
	state.week.days[str(state._routine_day_number())] = eaten
	state.update_wishes()
	state.wishes.current = {"id": "pet", "item": "", "period": state.moment_period(), "progress": state.progress.stat("pet"), "since": state.now()}
	check(str(state.progress.current_main_quest()) == "lais_first_wish", "o passo da vez é o primeiro desejo (%s)" % state.progress.current_main_quest())
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	main.call("show_screen", &"pet")
	state._changed()
	guide = main.find_child("WeekTutorial", true, false)
	var pet: Control = main.find_child("PetScreen", true, false)
	for _i in 40:
		await wait(0.2)
		if showing(0): break
	check(showing(0), "1: a mão aponta o balão do desejo (%s/%s, pedido %s)" % [guide.get("active"), guide.get("step"), pet.call("_wanted")])
	await shot("1_balao")
	# Toque no balão: ele diz o que quer, sem cartão, e a mãozinha ensina o carinho nele.
	(main.find_child("WishBubble", true, false) as Button).pressed.emit()
	await wait(0.6)
	check(showing(1), "2: a mão faz o carinho no Tiro (%s/%s)" % [guide.get("active"), guide.get("step")])
	check((pet.find_child("MoodLabel", true, false) as Label).text == "Quero carinho!" and pet.find_child("MoodBubble", true, false).visible, "ele diz o que quer")
	check(main.find_child("WishCard", true, false) == null, "sem cartão")
	await wait(1.0)
	check((guide.get("_hand") as Control).visible, "a mãozinha está à vista")
	await shot("2_carinho")
	# Carinho de verdade: quando ele termina de curtir (de barriga para cima dura vários segundos), o desejo conta sozinho.
	state.pet("head")
	state._changed()
	check(state.wish_error() == "", "o carinho deixa o desejo pronto: " + str(state.wish_error()))
	for _i in 50:
		await wait(0.5)
		if state.progress.stat("wish") >= 1: break
	await shot("3_atendido")
	check(state.progress.stat("wish") == 1, "o desejo foi atendido sozinho, uma vez")
	await wait(1.0)
	check(state.progress.stat("wish") == 1, "e não conta de novo")
	check(not (guide.visible and str(guide.get("active")) == "wish"), "a aula termina")
	print("WISH LESSON TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)
