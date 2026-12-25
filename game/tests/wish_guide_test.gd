extends SceneTree
## Regressão do Ir das missões e da prontidão do balão; sem save pessoal.
var failures := 0
var KIT: Script
var PLACES: Script
var PROGRESSION: Script
var state: Node
var main: Control
var shots := "--screenshots" in OS.get_cmdline_user_args()

func _initialize() -> void:
	_run.call_deferred()
	create_timer(170).timeout.connect(func() -> void: quit(1))

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("WISH_GUIDE: " + message)

func frames() -> void:
	for i: int in 12: await process_frame

func tap(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		root.push_input(event, true)
		await process_frame
	await frames()

func until(done: Callable, limit: float) -> bool:
	var end := Time.get_ticks_msec() + limit * 1000.0
	while Time.get_ticks_msec() < end:
		if done.call(): return true
		await process_frame
	return bool(done.call())

func shot(kind: String) -> void:
	if not shots: return
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/desejo")
	DirAccess.make_dir_recursive_absolute(folder)
	check(root.get_texture().get_image().save_png(folder.path_join("%s_%dx%d.png" % [kind, root.size.x, root.size.y])) == OK, "captura " + kind)

func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	KIT = load("res://scripts/ui/ui_kit.gd")
	PLACES = load("res://scripts/ui/places.gd")
	PROGRESSION = load("res://scripts/ui/progression_ui.gd")
	state = root.get_node("GameState")
	state.set_script(load("res://tests/helpers/economy_clock.gd"))
	state.set_clock(1792746000.0)
	state.reset()
	state.set_process(false)
	state.dev_week_goto(3)
	state.growth.phase = "puppy"
	state.progress.claimed_quests["lais_bed"] = true
	state.progress.seen.intro = true
	state._mark_all_seen()
	# A comidinha do período já foi: ela passa na frente do desejo no balão.
	var eaten: Dictionary = state.week.day_record(state._routine_day_number()).duplicate(true)
	eaten[state.meal_period_now()] = {"at": state.week_now(), "on_time": true, "item": "dev"}
	state.week.days[str(state._routine_day_number())] = eaten
	state.update_wishes()
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	var pet: Control = main.find_child("PetScreen", true, false)
	var bubble: Button = pet.find_child("WishBubble", true, false)
	var hand := func() -> Control: return pet.find_child("CareHand", true, false) as Control
	var pointing := func() -> bool: return hand.call() != null and str(hand.call().get("kind")) == "tap"
	var events := root.get_node("Events")
	for key: String in ["wish", "wish:meal", "wish:pet"]:
		check(PLACES.goal_target({"type": "stat", "key": key}).get("care") == "wish", "destino genérico " + key)
	for viewport: Vector2i in [Vector2i(360, 780), Vector2i(390, 844), Vector2i(412, 915)]:
		root.size = viewport
		for need: String in ["happiness", "hygiene", "energy"]:
			state.dev_set_need(need, 100.0)  # cuidado baixo passa na frente do desejo
		state.wishes.current = {"id": "pet", "item": "", "period": state.moment_period(), "progress": state.progress.stat("pet"), "since": state.now()}
		state._changed()
		main.call("show_screen", &"tasks")
		# Mesmo botão/callback usado no cartão Principal da missão real (inclusive seu override go).
		var actions: VBoxContainer = KIT.vbox()
		main.add_child(actions)
		PROGRESSION.quest_action(actions, "lais_first_wish")
		await frames()
		var go: Button = actions.find_child("QuestGo_lais_first_wish", true, false)
		check(go != null and go.text.begins_with("Ir"), "missão oferece Ir")
		await tap(go)
		actions.queue_free()
		await frames()
		check(main.get("_current_screen") == &"pet" and pet.is_visible_in_tree(), "Ir abre Home")
		check(await until(func() -> bool: return pointing.call() and bubble.is_visible_in_tree(), 6.0), "Ir faz a mãozinha apontar o balão (%s)" % [pet.call("_wanted")])
		if hand.call() == null: break
		var at: Vector2 = (hand.call().get("_from") as Callable).call()
		check(bubble.get_global_rect().has_point(at), "a mãozinha está no balão")
		await shot("mao")
		await tap(bubble)
		check(not pointing.call(), "o toque tira a mãozinha do Ir")
		check(main.find_child("WishCard", true, false) == null, "sem cartão: ele diz o que quer")
		check(str(hand.call().get("kind")) == "pat", "a mãozinha mostra o carinho")
		await shot("carinho")
		var before: int = state.progress.stat("wish")
		state.pet()
		check(await until(func() -> bool: return state.progress.stat("wish") == before + 1, 20.0), "fez o carinho: o desejo conta sozinho")
		await frames()
		check(not bubble.visible, "atender limpa o balão")
		# Comida: com ela na mão a roda abre no prato; sem ela, o balão mostra Ir.
		state.wishes.current = {"id": "meal", "item": "dog_food", "period": state.moment_period(), "progress": 0, "since": state.now()}
		state.inventory.from_dict({})
		state._changed()
		check(str(pet.call("_wanted").get("pill", "")) == "Ir" or load("res://scripts/ui/wish_ui.gd").call("go_target", state.wish_now()).is_empty(), "sem a comida, o balão leva aonde ela se consegue")
		state.inventory.add("dog_food", 1)
		state._changed()
		check(str(pet.call("_wanted").get("pill", "")) == "", "com a comida na mão não precisa ir a lugar nenhum")
		PLACES.go(PLACES.goal_target({"type": "stat", "key": "wish:meal"}))
		events.screen_requested.emit(&"tasks")
		await frames()
		check(not pointing.call(), "sair da aba limpa a mãozinha")
	print("WISH GUIDE TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)

