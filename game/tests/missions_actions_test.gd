extends SceneTree
## Regressão do pedido da história na tela de Missões: toque real, destinos por passo, bloqueio e entrega única.
var state: Node
var main: Control
var page: Control
var failures := 0
var destinations: Array[String] = []
var gains := 0
var shots := false

func _initialize() -> void:
	shots = "--shots" in OS.get_cmdline_user_args()
	_run.call_deferred()
	create_timer(200).timeout.connect(func() -> void: quit(1))

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("MISSIONS: " + message)

func frames(n: int = 6) -> void:
	for i in n: await process_frame

func node(id: String) -> Control:
	return page.find_child(id, true, false) as Control

func shown() -> Dictionary:
	return page.get("_content")

func clear_modals() -> void:
	main.set("_modal_queue", [] as Array[Callable])
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		main.get(member).hide()

func open() -> void:
	main.call("show_screen", &"tasks")
	await frames()
	clear_modals()
	page = main.find_child("MissionPage", true, false)
	await create_timer(0.4).timeout

func fresh() -> void:
	if is_instance_valid(main):
		main.queue_free()
		await frames()
	state.call("reset")
	var progress: Object = state.get("progress")
	progress.seen.intro = true
	for step: String in progress.main_quests(1):  # os passos do Ato 1 e a conversa com a vovó antes da primeira colheita
		if step == "lais_first_crops":
			break
		progress.claimed_quests[step] = true
	progress.claimed_quests["bloblo_meet"] = true
	progress.seen["talk:quest:lais_first_crops"] = true  # a fala já foi ouvida: o cartão do pedido direto
	state.call("_mark_all_seen")
	(state.get("news") as Array).clear()
	state.call("_changed")
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	await open()
	check(progress.displayed_main_quest() == "lais_first_crops" and shown().key == "quest:lais_first_crops", "fixture: primeira colheita da vovó")

func tap(control: Control) -> void:
	check(control != null and control.is_visible_in_tree(), "alvo visível")
	if control == null: return
	check(control.size.x >= 44 and control.size.y >= 40, "alvo com tamanho de dedo: %s" % str(control.size))
	var point := root.get_final_transform() * control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = point
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(2)
	await frames()

func shot(kind: String) -> void:
	if not shots: return
	await RenderingServer.frame_post_draw
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/missoes/")
	DirAccess.make_dir_recursive_absolute(folder)
	check(root.get_texture().get_image().save_png(folder + "pedido_%dx%d_%s.png" % [root.size.x, root.size.y, kind]) == OK, "salvar captura")

func go_to_plots(context: String) -> void:
	var count := destinations.size()
	await tap(node("BalloonGo"))
	check(destinations.size() == count + 1 and destinations.back() == "farm:plots", context + " direciona aos canteiros: %s" % str(destinations))
	await create_timer(1.4).timeout
	root.get_node("Events").sheet_close_requested.emit()
	await open()

func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	for child: Node in state.get_children():
		if child is Timer: child.stop()
	Motion.reduced = true
	Input.emulate_mouse_from_touch = true
	root.get_node("Events").world_requested.connect(func(world: String, place: String) -> void: destinations.append(world + ":" + place))
	# Na tela de Missões o prêmio voa pela dança (M3): quem conta a entrega é o aviso do `GameState`.
	root.get_node("Events").prizes_taken.connect(func(_paid: Dictionary) -> void: gains += 1)
	for resolution: Vector2i in [Vector2i(360, 780), Vector2i(390, 844), Vector2i(412, 915)]:
		root.size = resolution
		await fresh()
		await shot("incompleta")
		check(shown().btn == "go" and node("BalloonGo").is_visible_in_tree(), "só a ação disponível aparece na missão em andamento")
		check(node("Slot_0") != null and node("Slot_1") != null, "um selo por passo")
		var coins: int = state.get("coins")
		await go_to_plots("passo 0")
		await tap(node("Slot_1"))
		check(int(shown().now) == 1, "o selo troca o passo mostrado")
		await go_to_plots("passo 1")
		state.get("progress").stats["harvest:carrot"] = 1
		state.call("_changed")
		await frames()
		check(bool(shown().slots[0].done) and int(shown().now) == 1, "passo feito marcado; o Ir leva ao passo pendente")
		await tap(node("Slot_0"))
		check(int(shown().now) == 1, "passo feito não troca o destino")
		await shot("misto")
		state.get("progress").stats["harvest:potato"] = 1
		state.call("_changed")
		await frames(8)
		clear_modals()
		await create_timer(0.5).timeout
		await shot("completa")
		check(bool(shown().gold) and shown().btn == "claim", "completa: balão dourado com Pegar")
		check(state.get("inventory").count("stove_gift") == 0, "o prêmio espera o toque")
		var paid := gains
		var claim := node("BalloonGo")
		var at := root.get_final_transform() * claim.get_global_rect().get_center()
		await tap(claim)
		check(state.get("coins") == coins and gains == paid + 1 and state.get("progress").claimed_quests.has("lais_first_crops") and state.get("inventory").count("stove_gift") == 1, "Pegar paga uma vez (o fogãozinho da vovó, sem moeda)")
		for pressed: bool in [true, false]:
			var event := InputEventScreenTouch.new()
			event.position = at
			event.pressed = pressed
			Input.parse_input_event(event)
			await frames(2)
		check(state.call("claim_quest", "lais_first_crops") != "" and state.get("coins") == coins and state.get("inventory").count("stove_gift") == 1, "segunda entrega recusada")
		check(shown().key != "quest:lais_first_crops", "o próximo vem sozinho")
		print("MISSIONS RESOLUTION PASS: ", resolution)
	print("MISSIONS ACTIONS TEST: ", "FAIL" if failures else "PASS")
	quit(1 if failures else 0)
