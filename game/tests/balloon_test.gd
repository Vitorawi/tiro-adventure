extends SceneTree
## Etapa 06: balões, tamanho de tela, toque real da sala e apresentação das etiquetas.

var failures := 0
var state: Node
var main: Control
var worlds: Control


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("BALLOON: " + message)


func enter(id: String) -> Control:
	main.call("_on_world_requested", id, "")
	main.call("show_screen", &"map")
	for i in 4: await process_frame
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		(main.get(member) as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	var room: Control = main.find_child("World_" + id, true, false)
	room.call("_animate_objects")
	return room


func _run() -> void:
	var saver: Node = root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.get("progress").seen["intro"] = true
	state.call("dev_unlock_everything")
	state.call("_mark_all_seen")
	Motion.reduced = true
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 4: await process_frame
	worlds = main.find_child("WorldsScreen", true, false)
	var farm := await enter("farm")
	# Canteiro: não tem balão; o desenho diz o estado e o toque acompanha o zoom.
	check(state.call("plant", 0, "carrot") == "", "planta pela ação do jogo")
	farm.call("_animate_objects")
	var view: Node = farm.call("plot_view", 0)
	var hands: Node = farm.call("farm_hands")
	check(view.call("layers").rail and int(view.call("layers").stage) < 4, "canteiro crescendo mostra a moldura do tempo")
	for zoom: float in [0.5, 2.0]:
		farm.call("_zoom_at", farm.size / 2, zoom)
		var screen: Vector2 = farm.call("world_to_screen", farm.call("plot_center", 0))
		check(int(hands.call("hit", screen, false)) == 0, "toque no canteiro acompanha o desenho no zoom " + str(zoom))
	state.call("water", 0)
	farm.call("_zoom_at", farm.size / 2, 0.6)
	farm.call("_on_plot_tapped", 0)
	await process_frame
	var time_tag := hands.find_child("TimeTag", false, false) as Control
	check(time_tag != null and time_tag.visible, "toque revela o tempo mesmo afastado")
	await create_timer(2.3).timeout
	check(not time_tag.visible, "tempo some depois de dois segundos")
	state.call("dev_finish_timers")
	farm.call("_animate_objects")
	check(int(view.call("layers").stage) == 4 and not view.call("layers").rail, "terminar o tempo deixa a planta pronta")
	var center: Vector2 = farm.call("plot_center", 0)
	check(farm.call("_handle_tap", center), "toque no canteiro pronto é tratado")
	check(state.call("plot_status", 0) == "empty", "toque no canteiro pronto colhe")
	# Balões do Sítio: as estações (bancada, moinho, queijaria).
	for pair: Array in [["wood", 3], ["wheat", 3], ["milk", 2]]:
		state.get("inventory").add(pair[0], pair[1])
	for recipe: String in ["plank", "flour", "cheese"]:
		check(state.call("cook", recipe) == "", "inicia lote " + recipe)
	farm.call("_animate_objects")
	var bench: Sprite2D = farm.find_child("workbench", true, false)
	var balloon: Node2D = bench.get_node("ProductionIndicator")
	check(balloon.visible and balloon.get("state") == "progress", "estação produzindo tem balão progress")
	for zoom: float in [0.5, 2.0]:
		farm.call("_zoom_at", farm.size / 2, zoom)
		var width: float = balloon.global_scale.x * 44.0
		check(is_equal_approx(width, 44.0 * float(farm.get("_zoom"))), "balão acompanha o zoom do mapa " + str(zoom))
		var rect: Rect2 = balloon.get("hit_rect")
		check(is_equal_approx(rect.size.x * bench.global_scale.x, width), "toque acompanha desenho")
	# Sobreposição é permitida: nenhum zoom nem arrasto afasta o balão da própria âncora.
	farm.call("_set_camera", Vector2(200, 200), 2.0)
	var before: Array[Vector2] = []
	for member: Node in farm.get_tree().get_nodes_in_group("world_balloons"):
		if farm.is_ancestor_of(member): before.append(member.get("draw_offset"))
	for offset: Vector2 in before:
		check(offset == Vector2.ZERO, "balão permanece na própria âncora mesmo com vizinhos")
	for spot: Vector2 in [Vector2(100, 150), Vector2(350, 260), Vector2(60, 400)]:
		farm.call("_set_camera", spot, 2.0)
		var after: Array[Vector2] = []
		for member: Node in farm.get_tree().get_nodes_in_group("world_balloons"):
			if farm.is_ancestor_of(member): after.append(member.get("draw_offset"))
		check(after == before, "mexer a câmera não muda a posição dos balões")
	state.call("dev_finish_timers")
	farm.call("_animate_objects")
	check(balloon.get("state") == "ready", "terminar timer deixa balão pronto")
	# Orçamento de atenção: vários prontos, mas só um balão pula por sala; os outros ficam verdes e parados.
	var ready_balloons: Array[Node] = []
	for member: Node in farm.get_tree().get_nodes_in_group("world_balloons"):
		if farm.is_ancestor_of(member) and member.is_visible_in_tree() and member.get("state") == "ready": ready_balloons.append(member)
	check(ready_balloons.size() >= 3, "várias estações prontas ao mesmo tempo (%d)" % ready_balloons.size())
	var bouncing := ready_balloons.filter(func(node: Node) -> bool: return node.get("bounces"))
	check(bouncing.size() == 1, "só um balão pronto pula por sala")
	check(bouncing.size() == 1 and ready_balloons.all(func(node: Node) -> bool: return bouncing[0].get("ready_since") <= node.get("ready_since")), "pula o pronto há mais tempo")
	center = bench.position + (balloon.get("hit_rect") as Rect2).get_center() * bench.scale
	check(farm.call("_handle_tap", center), "toque no centro do balão é tratado")
	check(state.call("station", "workbench").ready_count(state.call("now")) == 0, "toque no balão pronto pega o lote")
	# As duas primeiras entradas apresentam todos os nomes; a terceira respeita o zoom.
	state.get("progress").seen.erase("ui:labels:farm")
	farm.call("present_labels")
	check(int(state.get("progress").seen["ui:labels:farm"]) == 1, "primeira entrada registrada")
	farm.call("present_labels")
	farm.call("present_labels")
	check(int(state.get("progress").seen["ui:labels:farm"]) == 2, "visitas limitadas a dois")
	farm.set("_label_intro_until", 0.0)
	farm.call("_place_labels")
	for tag: Label in farm.get("_labels"):
		check(not tag.visible, "sem nomes permanentes mesmo nas primeiras visitas")
	var overview: Label
	for tag: Label in farm.get("_labels"):
		if tag.get_meta("overview_label", false): overview = tag
	check(overview == null or not overview.visible, "nome do conjunto (se houver) também fica oculto")
	farm.call("_zoom_at", farm.size / 2, 1.2)
	farm.call("_place_labels")
	check(overview == null or not overview.visible, "aproximar não escreve nomes")
	var spark: Node2D = load("res://scripts/ui/world_balloon.gd").new()
	spark.set("state", "spark")
	farm.add_child(spark)
	check((spark.get("hit_rect") as Rect2).size.x >= 44, "brilho novo preserva alvo de toque")
	spark.queue_free()
	check(farm.find_child("plot_0", true, false) != null, "zoom próximo preserva objetos")
	var house := await enter("house")
	state.get("inventory").add("carrot", 2)
	check(state.call("cook", "carrot_snack") == "", "inicia lote no fogão")
	state.call("dev_finish_timers")
	house.set("_label_intro_until", 0.0)
	house.call("_zoom_at", house.size / 2, 0.6)
	house.call("_animate_objects")
	var kitchen := false
	for tag: Label in house.get("_labels"):
		if tag.get_meta("tap_data").get("action", "") == "place:stove":
			kitchen = not tag.visible
	check(kitchen, "cozinha pronta continua sem nome fixo; balão dá o estado")
	var stove: Sprite2D = house.find_child("stove", true, false)
	var production: Node2D = stove.get_node("ProductionIndicator")
	center = stove.position + (production.get("hit_rect") as Rect2).get_center() * stove.scale
	house.call("_handle_tap", center)
	check(state.call("station", "stove").ready_count(state.call("now")) == 0, "toque no balão da estação pega o lote")
	var nature := await enter("nature")
	check(state.call("start_next_gathering", "trees", "lane", "wood") == "", "inicia coleta de madeira")
	nature.call("_animate_objects")
	var route: Node2D
	for marker: Node2D in nature.get("_route_markers"):
		if marker.get("site") == "trees": route = marker
	check(route != null and route.get("state") == "progress" and route.get("texture") != null, "Natureza mostra produto e progresso")
	state.call("dev_finish_timers")
	nature.call("_animate_objects")
	center = route.position + (route.get("hit_rect") as Rect2).get_center()
	nature.call("_handle_tap", center)
	check(state.call("gathering_ready_count", "trees") == 0, "balão da Natureza pega a coleta")
	var park := await enter("park")
	check(state.call("start_walk", "park_loop") == "", "começa passeio")
	park.call("_animate_objects")
	var walk: Node2D = park.get("_walk_marker")
	check(walk.visible and walk.get("state") == "progress", "passeio usa balão progress")
	state.call("dev_finish_timers")
	park.call("_animate_objects")
	check(walk.get("state") == "ready", "passeio pronto usa balão ready")
	park.call("_handle_tap", walk.position + (walk.get("hit_rect") as Rect2).get_center())
	check(not state.call("walking"), "toque no balão recebe a volta do passeio")
	# Visitas atravessam serialização com os outros marcadores de interface.
	var snapshot: Dictionary = state.call("to_dict")
	state.call("from_dict", snapshot)
	check(int(state.get("progress").seen["ui:labels:farm"]) == 2, "contador de visitas preservado no save")
	main.queue_free()
	await process_frame
	Motion.reduced = false
	print("BALLOON TEST: ", "PASS" if failures == 0 else "FAIL")
	quit(1 if failures else 0)
