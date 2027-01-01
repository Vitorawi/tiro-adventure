extends SceneTree
## A missão do almanaque é um guia: o Ir abre o livro, a vovó mostra cada parte (uma fala por toque) e só no fim
## a missão fica pronta. Fechar no meio não conta. `-- --shots` grava em build/screenshots/almanaque_guia/.

var state: Node
var main: Control
var failures := 0
var shots := "--shots" in OS.get_cmdline_user_args()


func _initialize() -> void:
	_run.call_deferred()
	create_timer(150).timeout.connect(func() -> void:
		push_error("GUIA DO ALMANAQUE: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("GUIA DO ALMANAQUE: " + message)


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	if not shots:
		root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	main.set("_modal_queue", [] as Array[Callable])
	state.call("give_rod", "bamboo_rod")
	state.call("finish_fishing_tutorial")
	state.get("progress").claimed_quests["week_fish"] = true
	# Quem chega aqui já pescou: a folha da tilápia tem o que mostrar.
	(load("res://tests/helpers/almanac_setup.gd") as GDScript).call("know", state, "fish_tilapia", 2, 24.0)
	var guide: GDScript = load("res://scripts/ui/almanac_guide.gd")
	var book: GDScript = load("res://scripts/ui/fish_almanac.gd")
	check(bool(guide.call("due")), "a missão do almanaque está aberta")
	var goal: Dictionary = root.get_node("Database").get("quests").almanac_open.goals[0]
	check((load("res://scripts/ui/places.gd") as GDScript).call("goal_target", goal).place == "almanac", "o Ir abre o livro direto")
	# Fechar no meio não conta.
	(load("res://scripts/ui/places.gd") as GDScript).call("run", "farm", "almanac")
	await create_timer(0.8).timeout
	check(_talk() != null and _talk().get("index") == 0, "a vovó começa a mostrar")
	book.call("close")
	await create_timer(0.5).timeout
	check(state.get("progress").stat("almanac_open") == 0, "fechar no meio não completa")
	# De novo, até o fim.
	(load("res://scripts/ui/places.gd") as GDScript).call("run", "farm", "almanac")
	await create_timer(0.8).timeout
	var said := 0
	while _talk() != null and bool(_talk().call("running")) and said < 20:
		await create_timer(1.3).timeout
		if shots:
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../build/screenshots/almanaque_guia"))
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../build/screenshots/almanaque_guia/%d_%d.png" % [root.size.x, said]))
		said += 1
		_tap(Vector2(180, 500))
		await create_timer(0.4).timeout
	check(said == 7, "sete falas, uma por toque: %d" % said)
	check(state.get("progress").stat("almanac_open") == 1, "no fim a missão fica pronta")
	check(book.call("current") != null, "o livro continua aberto para mexer")
	book.call("close")
	await create_timer(0.5).timeout
	(load("res://scripts/ui/places.gd") as GDScript).call("run", "farm", "almanac")
	await create_timer(0.5).timeout
	check(_talk() == null, "depois disso o livro abre sem conversa")
	print("ALMANAC GUIDE TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _talk() -> Node:
	var node := root.find_child("AlmanacTalk", true, false)
	return node if node != null and not node.is_queued_for_deletion() else null


func _tap(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)
