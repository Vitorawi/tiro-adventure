extends SceneTree
## Prêmio das coisas do dia na tela de Missões: toque real, a tela se refaz entre apertar e soltar, paga uma vez.
var failures := 0
var main: Control
var page: Control
var state: Node

func _initialize() -> void:
	_run.call_deferred()
	create_timer(200).timeout.connect(func() -> void: quit(1))

func frames(n: int = 6) -> void:
	for i in n: await process_frame

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("DAILY CLAIM: " + message)

func touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * point
	event.pressed = down
	Input.parse_input_event(event)
	await frames(2)

func clear_modals() -> void:
	for node: Node in main.find_children("*", "", true, false):  # lição por cima pegaria o toque
		var script := node.get_script() as Script
		if script != null and script.resource_path.ends_with("week_tutorial.gd"):
			node.process_mode = Node.PROCESS_MODE_DISABLED
			node.set("visible", false)
	main.set("_modal_queue", [] as Array[Callable])
	for member: String in ["_celebration", "_welcome", "_growth_ceremony", "_walk_result"]:
		var modal: CanvasLayer = main.get(member)
		if modal: modal.hide()

func shown() -> Dictionary:
	return page.get("_content")

## Diárias do capítulo 18 recém-sorteadas, sem prêmio esperando.
func fixture() -> void:
	main.call("show_screen", &"pet")
	state.call("reset")
	state.get("progress").seen.intro = true
	state.call("dev_jump_to_chapter", 18)
	state.call("dev_restart_routines")
	state.call("take_prizes")
	state.call("open_chapter_box")
	(state.get("news") as Array).clear()
	state.call("_changed")
	main.call("show_screen", &"tasks")
	await frames()
	clear_modals()
	page = main.find_child("MissionPage", true, false)

func _run() -> void:
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	for child: Node in state.get_children():
		if child is Timer: child.stop()
	state.call("reset")
	state.get("progress").seen.intro = true
	Input.emulate_mouse_from_touch = true
	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames()
	for resolution: Vector2i in [Vector2i(360, 780), Vector2i(390, 844), Vector2i(412, 915)]:
		root.size = resolution
		await fixture()
		page.call("show_request", "today")
		await create_timer(0.4).timeout
		check(shown().key == "today" and shown().btn == "go", "o pedido do dia aberto oferece Ir, não Pegar: %s" % str(shown().key))
		var total := 0
		var first := true
		for id: String in state.call("routine_ids", "daily"):
			if id == "recipe_ingredient":
				continue
			var data: Dictionary = state.call("routine_data", "daily", id)
			total += int(data.rewards.get("coins", 0))
			var progress: Object = state.get("progress")
			progress.stats[data.goal.key] = progress.stat(data.goal.key) + int(state.call("routine_target", "daily", id))
			if first:
				first = false
				state.call("_changed")
				await frames()
				check((state.call("prizes_waiting") as Array).is_empty(), "com uma só feita ainda não há prêmio")
		state.call("_changed")
		await frames(8)
		clear_modals()
		page.call("show_request", "prizes")
		await create_timer(0.5).timeout
		check(bool(shown().gold) and shown().btn == "claim", "todas feitas: Pegar")
		var button := page.find_child("BalloonGo", true, false) as Control
		check(button != null and button.is_visible_in_tree() and button.size.x >= 44 and button.size.y >= 44, "alvo mínimo 44")
		if button == null:
			continue
		var point := button.get_global_rect().get_center()
		# O prêmio do dia é a soma das três; o que mais ficou pronto junto (as encomendas também fecham um pedido do
		# Feirante) vem no mesmo Pegar tudo.
		var today := 0
		for prize: Dictionary in state.call("prizes_waiting"):
			if prize.kind == "today":
				today += int(prize.rewards.get("coins", 0))
		check(today == total, "o prêmio do dia soma as três: %d de %d" % [today, total])
		total = int(state.call("prizes_total").coins)
		var coins: int = state.get("coins")
		await touch(point, true)
		state.call("_changed")
		await frames()
		check(button.is_visible_in_tree(), "a tela se refaz sem perder o botão")
		await touch(point, false)
		await frames()
		check(int(state.get("coins")) == coins + total and (state.call("prizes_waiting") as Array).is_empty(), "resgate paga o total: %d de %d" % [int(state.get("coins")) - coins, total])
		await touch(point, true)
		await touch(point, false)
		check(int(state.get("coins")) == coins + total, "toque duplo não duplica")
		print("DIÁRIAS %s: verificado" % resolution)
	print("DAILY CLAIM TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)
