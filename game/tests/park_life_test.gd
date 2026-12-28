extends SceneTree
## A Praça nova por dentro: chamadas, toques, caminhos do Tiro e o quanto ela trabalha escondida.

var failures := 0
var state: Node
var main: Control


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Praça viva: " + message)


func frames(count: int) -> void:
	for i in count:
		await process_frame


func _run() -> void:
	root.size = Vector2i(360, 780)
	state = root.get_node("GameState")
	root.get_node("SaveManager").set_process(false)
	state.call("reset")
	state.call("dev_start_praca")
	var progress: RefCounted = state.get("progress")
	progress.seen["intro"] = true
	for id: String in ["park_leash", "park_training", "park_tour"]:
		progress.claimed_quests[id] = true
	progress.stats["leash_training"] = 1
	_warming()
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames(6)
	main.call("_on_world_requested", "park", "")
	main.call("show_screen", &"map")
	for i in 240:
		await process_frame
		if main.find_child("World_park", true, false) != null and main.find_child("World_park", true, false).is_visible_in_tree():
			break
	await frames(20)
	var room := main.find_child("World_park", true, false) as Control
	check(room != null, "a sala abre")
	if room == null:
		_finish()
		return
	var life: Node2D = room.get("_life")
	check(life != null, "a sala tem a parte viva")
	_opening(room)
	_paths(room)
	await _callouts(room, life)
	await _close_up(room, life)
	await _hidden(life)
	_finish()


## Os desenhos do Sítio e da Praça chegam um por vez antes da visita, a conta termina e nada fica preso na memória depois.
func _warming() -> void:
	var script: GDScript = load("res://scripts/world/world_warm.gd")
	for world: String in ["farm", "park"]:
		var warm: Node2D = script.new()
		root.add_child(warm)
		var steps := 0
		while steps < 200 and warm.call("step", world):
			steps += 1
		check(steps >= 8 and steps < 200, "%s: aquecer prepara um desenho ou efeito por vez e termina (%d)" % [world, steps])
		var effects: Dictionary = script.get("EFFECTS")[world]
		for file: String in DirAccess.get_files_at("res://assets/shaders"):
			if file.begins_with(world + "_") and file.ends_with(".gdshader"):
				check(file.get_basename() in effects, "%s é preparado antes da visita" % file)
		check(not warm.call("step", world), "%s: aquecido, não carrega de novo" % world)
		script.call("cool", world)
		check(warm.call("step", world), "%s: ao sair, os desenhos são soltos" % world)
		script.call("cool", world)
		warm.free()


## A abertura mostra a fonte, o portão e o lugar da Nina sem arrastar a tela.
func _opening(room: Control) -> void:
	var view := Rect2(Vector2(8, 130), room.size - Vector2(16, 220))
	for spot: String in ["walk_marker", "npc_nina", "friend_1", "dog_start"]:
		var at: Vector2 = (room.get("_content") as Control).position + (room.call("_point", spot) as Vector2) * float(room.get("_zoom"))
		check(view.has_point(at), "%s aparece ao abrir (%s)" % [spot, at])


## O Tiro alcança a pé tudo o que se usa na praça, sem pisar fora do chão.
func _paths(room: Control) -> void:
	var start: Vector2 = room.call("nearest_floor_point", room.call("_point", "dog_start"))
	var goals := {"portão": room.call("_point", "walk_marker")}
	for object: Dictionary in (room.get("_room") as Dictionary).objects:
		if object.has("approach"):
			goals[object.id] = Vector2(object.approach[0], object.approach[1])
	for i in ((room.get("_room") as Dictionary).dig_spots as Array).size():
		var dig: Array = room.get("_room").dig_spots[i]
		goals["montinho %d" % i] = Vector2(dig[0], dig[1])
	goals["trilha"] = Vector2(361, 1190)
	for id: String in goals:
		var near: Vector2 = room.call("nearest_floor_point", goals[id])
		check(near.distance_to(goals[id]) <= 40.0, "%s: há chão por perto (%.0f)" % [id, near.distance_to(goals[id])])
		check(near == start or not (room.call("find_path", start, near) as Array).is_empty(), id + ": há caminho")


## Confere quem já pode chamar e deixa a plaquinha terminar de entrar ou sair.
func _settle_marks(life: Node2D) -> void:
	life.call("refresh_marks")
	for mark: Node2D in life.get("_marks"):
		mark.call("advance", 1.0, 0.0, 1.0, true)


## As chamadas só aparecem quando o lugar já serve, e o toque nelas faz o mesmo que tocar no lugar.
func _callouts(room: Control, life: Node2D) -> void:
	var by_action := {}
	for callout: Node2D in life.get("_marks"):
		by_action[str(callout.get("action"))] = callout
	_settle_marks(life)
	check((by_action["place:walk"] as Node2D).visible, "Passear chama desde que a Praça abre")
	check(not (by_action["place:trail"] as Node2D).visible, "Trilha só chama depois que o caminho dela abre")
	var lock: Dictionary = root.get_node("Database").walks.walks.forest_trail.requirements
	var kept := lock.duplicate(true)
	lock.clear()
	_settle_marks(life)
	check((by_action["place:trail"] as Node2D).visible, "Trilha chama quando dá para ir")
	lock.merge(kept)
	_settle_marks(life)
	var sign: Node2D = by_action["place:walk"]
	check(life.call("callout_at", sign.position + Vector2(0, -14)) == "place:walk", "o dedo na chamada acha o portão")
	check(life.call("tap", (life.get("fountain") as Node2D).position + Vector2(0, -40)), "a fonte responde ao toque")
	check(not life.call("tap", Vector2(20, 20)), "tocar longe não faz nada")
	room.call("_on_object_tapped", "place:walk")
	await frames(12)
	check(main.find_child("LeashGo_park_loop", true, false) != null or main.find_child("WalkCard_park_loop", true, false) != null, "o portão abre os passeios")
	# Com a caixa aberta nada da Praça pode ficar por cima dela (a caixa vive em z 4 ou mais, na frente da sala).
	var over: Array[String] = []
	for item: Node in room.find_children("*", "CanvasItem", true, false):
		if (item as CanvasItem).is_visible_in_tree() and _depth(item as CanvasItem) > 4:
			over.append(str(room.get_path_to(item)))
	check(over.is_empty(), "nada da sala por cima dos menus: %s" % [over])
	for callout: Node2D in by_action.values():
		check(callout.modulate.a < 0.05 or not callout.is_visible_in_tree(), "a chamada %s some com a caixa aberta" % callout.name)
	load("res://scripts/ui/walk_box.gd").call("close_current")
	await create_timer(0.9).timeout


func _depth(item: CanvasItem) -> int:
	var total := item.z_index
	while item.z_as_relative and item.get_parent() is CanvasItem:
		item = item.get_parent() as CanvasItem
		total += item.z_index
	return total


## A fonte de perto: a câmera chega, o jogo atrás descansa com a cena aberta e tudo volta ao lugar.
func _close_up(room: Control, life: Node2D) -> void:
	var close_up: Node = life.get("close_up")
	var fountain: Node2D = life.get("fountain")
	check(not close_up.call("can_open"), "fora da Web o toque só espirra água")
	var center: Vector2 = room.call("camera_center")
	var zoom: float = room.call("camera_zoom")
	var fps := Engine.max_fps
	close_up.call("open")
	await create_timer(1.3).timeout
	check(float(room.call("camera_zoom")) > zoom * 1.5, "a câmera chega perto da fonte")
	check((room.call("camera_center") as Vector2).distance_to(fountain.position) < 90.0, "a fonte fica no meio da tela")
	close_up.call("heard", "pronta")
	check(not RenderingServer.render_loop_enabled and Engine.max_fps == 10, "com a cena aberta, o jogo atrás descansa")
	check(state.get("progress").seen.has("ui:fountain_close:1"), "a dica conta uma vez")
	close_up.call("heard", "saiu")
	check(RenderingServer.render_loop_enabled and Engine.max_fps == fps, "ao sair, o jogo volta a desenhar")
	await create_timer(0.9).timeout
	check((room.call("camera_center") as Vector2).distance_to(center) < 3.0 and absf(float(room.call("camera_zoom")) - zoom) < 0.01, "a câmera volta para onde estava")
	close_up.call("open")
	close_up.call("heard", "pronta")
	main.call("show_screen", &"pet")
	await frames(3)
	check(int(close_up.get("stage")) == 0 and RenderingServer.render_loop_enabled, "sair da Praça fecha a cena")
	main.call("show_screen", &"map")
	await frames(6)
	var park := close_up.get_parent()
	var sign_at: Vector2 = (park.call("mark_of", "fountain") as Node2D).position
	var middle: Vector2 = park.get("fountain").position
	close_up.set("_host", 2)
	room.call("_handle_tap", sign_at - Vector2(0, 18))
	check(int(close_up.get("stage")) == 1, "o balão da fonte ganha de quem passa na frente")
	close_up.call("leave")
	for spot: Vector2 in [middle - Vector2(0, 90), middle + Vector2(0, 60), middle + Vector2(-105, 0), middle + Vector2(100, 20)]:
		park.call("tap", spot) # direto na Praça: o Tiro pode estar passeando bem ali
		check(int(close_up.get("stage")) == 1, "tocar na fonte ou na luz do chão abre a cena: %s" % (spot - middle))
		close_up.call("leave")
		await create_timer(0.1).timeout
	check(not bool(park.call("tap", middle + Vector2(0, 160))), "longe da luz nada abre")
	close_up.set("_host", 0)
	await create_timer(1.2).timeout
	await _close_up_app(close_up)


## No app de iPhone a cena mora fora do jogo: pedido e resposta são arquivos. Aqui o teste faz o papel do app.
func _close_up_app(close_up: Node) -> void:
	const BOX := "user://fonte/"
	DirAccess.make_dir_recursive_absolute(BOX)
	var toasts: Array[String] = []
	var note := func(text: String) -> void: toasts.append(text)
	root.get_node("Events").connect("toast_requested", note)
	close_up.set("_host", 2)
	var fps := Engine.max_fps
	close_up.call("touched")
	var asked := FileAccess.get_file_as_string(BOX + "pedido").split(" ")
	check(asked.size() == 5 and asked[1] == "abre" and asked[4] == "1100", "o app recebe o pedido inteiro: %s" % " ".join(asked))
	_app_says("1 falhou")
	await frames(3)
	check(int(close_up.get("stage")) == 1, "resposta de outro pedido não vale")
	_app_says(asked[0] + " pronta")
	await frames(3)
	check(int(close_up.get("stage")) == 2 and not RenderingServer.render_loop_enabled and Engine.max_fps == fps, "aberta no app: o jogo não desenha, mas não segura o dedo")
	_app_says(asked[0] + " saiu")
	await frames(3)
	check(int(close_up.get("stage")) == 0 and RenderingServer.render_loop_enabled and toasts.is_empty(), "Voltar no app devolve o jogo, sem aviso")
	close_up.call("touched")
	close_up.set("_waited", 60.0)
	await frames(3)
	check(int(close_up.get("stage")) == 0 and toasts.size() == 1, "sem resposta, desiste e avisa")
	check(FileAccess.get_file_as_string(BOX + "pedido").ends_with(" fecha"), "ao desistir, o app fecha a página")
	check(close_up.call("can_open"), "depois de falhar dá para tentar de novo")
	close_up.set("_host", 0)
	root.get_node("Events").disconnect("toast_requested", note)
	for file: String in ["pedido", "resposta"]:
		DirAccess.remove_absolute(BOX + file)
	DirAccess.remove_absolute(BOX)
	await create_timer(0.9).timeout


func _app_says(text: String) -> void:
	var file := FileAccess.open("user://fonte/resposta", FileAccess.WRITE)
	file.store_string(text)
	file.close()


## Fora da vista, a praça não trabalha.
func _hidden(life: Node2D) -> void:
	main.call("show_screen", &"pet")
	await frames(6)
	var before: float = life.get("wind").time
	await frames(10)
	check(life.get("wind").time == before and not life.is_processing(), "escondida, a praça para")
	main.call("show_screen", &"map")
	await frames(10)
	check(life.get("wind").time > before, "de volta à tela, ela continua")


func _finish() -> void:
	print("PARK LIFE TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures else 0)
