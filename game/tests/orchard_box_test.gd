extends SceneTree
## O pomar (`OrchardBox`) com toques de verdade: abrir pelo mapa, pegar uma e tudo, tempo, falta de espaço e sair.
## Fotos: sem --headless, -- --shots (na resolução desejada). Filme: --fixed-fps 60 ... -- --movie (30 quadros por segundo).
## Saída em build/screenshots/pomar/.

var state: Node
var events: Node
var main: Control
var room: Control
var failures := 0
var shots := false
var movie := false
var frame := 0
var folder := ""


func _initialize() -> void:
	shots = "--shots" in OS.get_cmdline_user_args()
	movie = "--movie" in OS.get_cmdline_user_args()
	folder = ProjectSettings.globalize_path("res://../build/screenshots/pomar")
	create_timer(300).timeout.connect(func() -> void:
		push_error("ORCHARD: tempo excedido")
		quit(1))
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("ORCHARD: " + message)


func have(item: String) -> int:
	return int(state.get("inventory").call("count", item))


func box() -> Control:
	return load("res://scripts/ui/play_box.gd").call("current") as Control


func find(node_name: String) -> Control:
	return main.find_child(node_name, true, false) as Control


func roll(seconds: float, label: String = "") -> void:
	if movie:
		for i in int(ceil(seconds * 30.0)):
			await process_frame
			await RenderingServer.frame_post_draw
			if i % 1 == 0:
				root.get_texture().get_image().save_jpg(folder.path_join("film/q_%05d.jpg" % frame), 0.92)
				frame += 1
			await process_frame
		return
	await create_timer(seconds).timeout
	if shots and label != "":
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), label]))


func tap_at(point: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.position = point
		event.global_position = point
		root.push_input(event, true)
		if movie and pressed:
			await roll(0.1)
		await process_frame


func tap(node_name: String) -> void:
	var node := find(node_name)
	check(node != null and node.is_visible_in_tree(), "à vista: " + node_name)
	if node != null:
		await tap_at(node.get_global_rect().get_center())


func tap_orchard() -> void:
	var sprite := room.find_child("orchard", true, false) as Sprite2D
	await tap_at(room.call("world_to_screen", sprite.transform * sprite.get_rect().get_center()))


func _hand_near(point: Vector2, limit: float) -> bool:
	for hand: Node in get_nodes_in_group(&"guide_hands"):
		if (hand as Control).is_visible_in_tree() and (hand as Control).global_position.distance_to(point) < limit:
			return true
	return false


func left(item: String, seconds: float) -> void:
	state.get("week").orchard_ready[item] = float(state.call("now")) + seconds


func _run() -> void:
	if not shots and not movie:
		root.size = Vector2i(360, 780)
	DirAccess.make_dir_recursive_absolute(folder.path_join("film"))
	state = root.get_node("GameState")
	events = root.get_node("Events")
	var saver := root.get_node("SaveManager")
	events.state_changed.disconnect(Callable(saver, "_schedule_save"))
	for child: Node in saver.get_children():
		if child is Timer:
			child.queue_free()
	state.call("reset")
	state.call("dev_content_day", 7)
	state.get("growth").phase = "puppy"
	for id: String in ["farm", "fridge", "silo"]:
		state.call("_grant_upgrade", id)
	state.get("progress").seen["intro"] = true
	state.get("progress").seen["npc_intro:bloblo"] = true
	state.call("_mark_all_seen")
	state.set("coins", 315)
	var lessons: Dictionary = state.get("week").tutorial
	lessons["arrival"] = {"done": true}
	for lesson: Dictionary in root.get_node("Database").get("week_tutorials"):
		if lesson.id != "orchard":
			lessons[str(lesson.id)] = {"done": true}
	Motion.reduced = false
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	events.world_requested.emit("farm", "")
	await create_timer(2.5).timeout
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			(layer as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	room = main.find_child("World_farm", true, false)
	check(state.call("has_upgrade", "orchard"), "o capítulo 7 dá o pomar")
	var sprite := room.find_child("orchard", true, false) as Sprite2D
	room.call("_tween_camera", sprite.position + Vector2(0, -20), 0.9, 0.0)
	await roll(0.8 if movie else 3.5, "0_mapa")
	if not movie:
		check(_hand_near(room.call("world_to_screen", sprite.position), 130.0), "a mãozinha da lição aponta o pomar no mapa")

	# Abrir pelo mapa: o alto e as abas seguem à vista, nada fica por cima das frutas.
	await tap_orchard()
	await roll(0.9, "1_prontas")
	if not movie:
		await roll(2.6, "1b_licao")
		check(_hand_near(find("Pick_apple").get_global_rect().get_center(), 60.0), "na caixa, a mãozinha aponta o Pegar")
	check(box() != null and box().get("kind") == "orchard", "tocar no pomar abre a caixa")
	if box() == null:
		quit(1)
		return
	var wood := find("OrchardBox").get_global_rect()
	var hud := find("NextStep")
	var tabs := find("TabBarArt")
	check(tabs.is_visible_in_tree() and wood.end.y < tabs.global_position.y, "as abas ficam à vista (%s, %s)" % [wood, tabs.global_position.y])
	check(hud == null or not hud.is_visible_in_tree() or hud.get_global_rect().end.y <= wood.position.y + 1.0, "a faixa do pedido fica à vista (%s, %s)" % [hud.get_global_rect() if hud else Rect2(), wood])
	check(wood.position.x >= 4.0 and wood.end.x <= root.get_visible_rect().size.x - 4.0, "a caixa cabe na largura")
	for id: String in ["Pick_apple", "Pick_banana", "PickAll", "CloseBox"]:
		check(find(id).is_visible_in_tree() and minf(find(id).size.x, find(id).size.y) >= 44.0, "botão de dedo: " + id)
	check(not find("Pick_apple").get_global_rect().intersects(find("PickAll").get_global_rect()), "os botões não se encostam")
	check(box().find_child("Pick_orange", true, false) == null and (box().get("_trees") as Array).size() == 2, "só maçã e banana")

	# Uma por vez.
	await tap("Pick_apple")
	check(have("apple") == 2 and int(state.get("progress").call("stat", "orchard:apple")) == 1, "pegou as duas maçãs, uma colheita")
	await roll(0.35, "2_voando")
	await roll(0.9, "3_cresce")
	check(not find("Pick_apple").visible and find("Time_apple").visible and not find("PickAll").visible, "a macieira mostra o tempo")
	check(str(box().get("_trees")[0].get("_shown")) == "2h 00", "duas horas redondas (%s)" % box().get("_trees")[0].get("_shown"))
	await tap_at(find("Tree_apple").global_position + Vector2(0, -60))
	check(have("apple") == 2, "tocar antes da hora não dá fruta")
	await roll(0.5)
	# O tempo passa.
	left("apple", 45.0 * 60.0)
	left("banana", 80.0 * 60.0)
	await roll(0.7, "4_tempos")
	check(str(box().get("_trees")[1].get("_shown")) == "1h 20", "tempo da banana")
	left("apple", 0.0)
	left("banana", 0.0)
	await roll(0.9, "5_maduras")
	check(find("PickAll").visible, "as duas maduras: Pegar tudo volta")
	await tap("PickAll")
	check(have("apple") == 4 and have("banana") == 2, "pegou tudo (%d, %d)" % [have("apple"), have("banana")])
	await roll(1.5, "6_tudo")

	# Fechar no X, abrir de novo, fechar tocando fora, na aba e no Ir de outro lugar.
	await tap("CloseBox")
	await roll(0.5, "7_fechou")
	check(box() == null and find("OrchardBox") == null, "o X fecha")
	check(find("WorldBar").visible, "a barra do mundo volta")
	if movie:
		print("QUADROS ", frame)
		quit(0)
		return
	await tap_orchard()
	await roll(0.6)
	check(box() != null, "abre de novo")
	await tap_at(Vector2(180, find("OrchardBox").get_global_rect().end.y + 50.0))
	await roll(0.5)
	check(box() == null, "tocar fora fecha")
	await tap_orchard()
	await roll(0.6)
	await tap_at((main.get("_tabs") as Dictionary)[&"pet"].get_global_rect().get_center())
	await roll(0.5)
	check(box() == null and main.get("_current_screen") == &"pet", "a aba atende com a caixa aberta")
	load("res://scripts/ui/places.gd").call("go", {"world": "farm", "place": "orchard"})
	await roll(2.2)
	check(box() != null and box().get("kind") == "orchard", "o Ir de uma missão abre a caixa")

	# Sem espaço: entra o que cabe, o resto espera na árvore.
	left("apple", 0.0)
	left("banana", 3000.0)
	var place := str(root.get_node("Database").call("item_storage", "apple")) if root.get_node("Database").has_method("item_storage") else "fridge"
	var used := 0
	while str(state.call("storage_error", {"apple": 2})) == "" and used < 400:
		state.get("inventory").call("add", "apple", 1)
		used += 1
	var before := have("apple")
	await roll(0.2)
	await tap("Pick_apple")
	check(have("apple") == before + 1 and state.call("orchard_amount", "apple") == 1, "sem espaço para duas (%s): pega uma e a outra fica" % place)
	await roll(1.2, "8_resto")
	check(find("Pick_apple").visible and box().get("_trees")[0].call("amount") == 1, "sobrou uma fruta na árvore, ainda dá para pegar")
	await tap("Pick_apple")
	check(have("apple") == before + 1, "cheio: nada some")
	await roll(0.8, "9_cheio")
	var said := main.find_children("*", "Label", true, false).any(func(label: Node) -> bool:
		return (label as Label).is_visible_in_tree() and (label as Label).text.contains("sem espaço"))
	check(said, "o aviso diz que não cabe")
	check(find("Pick_apple").is_visible_in_tree(), "a caixa segue aberta")
	events.world_requested.emit("house", "")
	await roll(2.0)
	check(box() == null, "viajar fecha")
	print("TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)
