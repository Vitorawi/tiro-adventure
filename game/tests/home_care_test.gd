extends SceneTree
## Home nova, parte 2: fileira de cuidados (toque e arrasto reais), um pedido por vez no balão, noite e quadro.
## Sem SaveManager nem save pessoal.

var failures := 0
var state: Node
var main: Control
var pet: Control
var tray: Control


func _initialize() -> void:
	_run.call_deferred()
	create_timer(70.0).timeout.connect(func() -> void:
		push_error("HOME CARE: tempo excedido")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("HOME CARE: " + message)


func frames(count: int = 4) -> void:
	for i in count:
		await process_frame


func node(node_name: String) -> Control:
	return main.find_child(node_name, true, false) as Control


func shown(node_name: String) -> bool:
	var control := node(node_name)
	return control != null and control.is_visible_in_tree()


func center(node_name: String) -> Vector2:
	return node(node_name).get_global_rect().get_center()


## Dedo de verdade: o evento entra pela janela, como o mouse emulado do celular.
func finger(kind: String, point: Vector2) -> void:
	if kind == "move":
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
	else:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = kind == "press"
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if kind == "press" else 0
		button.position = point
		button.global_position = point
		root.push_input(button, true)
	await process_frame


func tap(point: Vector2) -> void:
	await finger("press", point)
	await finger("release", point)
	await frames()


func drag(points: Array) -> void:
	await finger("press", points[0])
	for i in range(1, points.size()):
		await finger("move", points[i])
		await create_timer(0.02).timeout
	await finger("release", points[-1])
	await frames()


func stat(id: String) -> int:
	return int(state.get("progress").stat(id))


## Tira da frente cartões, guia e a fala (que fica 3,5 s no lugar do balão).
func quiet() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony", "_quest_reward"]:
		var modal: Variant = main.get(member)
		if modal is CanvasLayer:
			(modal as CanvasLayer).hide()
	main.set("_modal_queue", [] as Array[Callable])
	var guide := node("WeekTutorial")
	if guide != null:
		guide.set_process(false)
		guide.hide()
	node("MoodBubble").hide()
	pet.call("_sync_ask")
	await frames(2)


func asked() -> Array[String]:
	node("MoodBubble").hide()
	pet.call("_sync_ask")
	var result: Array[String] = []
	for id: String in ["GrowBubble", "GiveGift", "MealBubble", "NeedBubble", "WishBubble", "CollectWalk"]:
		if shown(id):
			result.append(id)
	return result


func needs(value: float, extra: Dictionary = {}) -> void:
	for id: String in ["hunger", "happiness", "energy", "hygiene"]:
		state.call("dev_set_need", id, float(extra.get(id, value)))


func close_layers() -> void:
	root.get_node("Events").sheet_close_requested.emit()
	for child: Node in main.get_children():
		if str(child.name).begins_with("Popover"):
			child.queue_free()
	load("res://scripts/ui/frame_panel.gd").call("close_current")
	await frames()


func _run() -> void:
	root.size = Vector2i(360, 780)
	var saver := root.get_node("SaveManager")
	saver.get_parent().remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	state.call("reset")
	state.call("dev_belly_clock", false)
	state.get("progress").seen.intro = true
	state.get("inventory").call("from_dict", {"dog_food": 8})
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await frames(8)
	pet = main.find_child("PetScreen", true, false)
	tray = pet.find_child("CareTray", true, false)
	await _row()
	await _cares()
	await _night()
	await _requests()
	await _photo()
	await _locked()
	print("HOME CARE: %d falhas" % failures)
	quit(1 if failures else 0)


func _row() -> void:
	needs(60.0, {"hunger": 20.0})
	await frames()
	var ids: Array[String] = ["FoodButton", "Care_sponge", "Care_ball", "SleepButton"]
	var left := 9999.0
	var right := 0.0
	for id: String in ids:
		check(shown(id), "botão à vista: " + id)
		var rect := node(id).get_global_rect()
		check(rect.size.x >= 44.0 and rect.size.y >= 44.0, "alvo >= 44: " + id)
		left = minf(left, rect.position.x)
		right = maxf(right, rect.end.x)
	check(absf((left + right) / 2.0 - 180.0) <= 2.0, "fileira centrada (%.0f a %.0f)" % [left, right])
	check(is_equal_approx(node("FoodButton").get("level"), 20.0), "nível da comida")
	check(not shown("BrushTile"), "sem escovinha, sem botão")
	state.get("inventory").call("add", "basic_brush", 1)
	state.call("_changed")
	await create_timer(0.7).timeout
	check(shown("BrushTile"), "escovinha entra na fileira")
	for id: String in ids + ["BrushTile"]:
		var rect := node(id).get_global_rect()
		check(rect.position.x >= 0.0 and rect.end.x <= 360.0, "cinco cabem: " + id + str(rect))


func _cares() -> void:
	var dog: Control = pet.find_child("DogSprite", true, false)
	var body: Vector2 = (pet.call("dog_rect") as Rect2).get_center()
	check(dog.visible, "Tiro na tela")
	# Toque na Comida abre; arrastar o prato até a cabeça alimenta.
	await tap(center("FoodButton"))
	check(shown("FoodMenu"), "toque abre a comida")
	await create_timer(0.8).timeout
	var head: Rect2 = pet.call("head_rect")  # com a faixa aberta o quarto sobe
	var before := stat("feed")
	await drag([center("Care_dog_food"), center("Care_dog_food") + Vector2(0, -60), head.get_center() + Vector2(0, 40.0), head.get_center() + Vector2(0, 40.0)])
	await create_timer(0.4).timeout
	check(stat("feed") == before + 1, "arrastar a comida até a cabeça alimenta")
	tray.call("close_food_menu")
	await create_timer(0.4).timeout
	# Esponja: soltar no canto não faz nada; esfregar dá banho.
	needs(30.0)
	await create_timer(0.4).timeout
	before = stat("bathe")
	await drag([center("Care_sponge"), center("Care_sponge") + Vector2(0, -90), Vector2(20, 220)])
	await create_timer(0.4).timeout
	check(stat("bathe") == before and pet.find_child("Ghost", true, false) == null, "soltar fora devolve a esponja")
	var scrub: Array = [center("Care_sponge")]
	for i in 14:
		scrub.append(body + Vector2(-70 if i % 2 == 0 else 70, 40.0))
	await drag(scrub)
	check(stat("bathe") == before + 1, "esfregar dá banho")
	check(node("Care_sponge").get("level") > 40.0, "o medidor do banho enche")
	before = stat("bathe")
	await tap(center("Care_sponge"))
	var plain := main.find_child("BathPlain", true, false) as Button
	if plain != null and plain.is_visible_in_tree():
		plain.pressed.emit()
	await frames()
	check(stat("bathe") == before + 1, "toque na esponja dá banho")
	tray.call("close_food_menu")
	# Bolinha: toque e arremesso.
	needs(60.0)
	await create_timer(0.3).timeout
	before = stat("play")
	await tap(center("Care_ball"))
	plain = main.find_child("PlayBall", true, false) as Button
	if plain != null and plain.is_visible_in_tree():
		plain.pressed.emit()
	await frames()
	check(stat("play") == before + 1, "toque na bolinha brinca")
	tray.call("close_food_menu")
	before = stat("play")
	var from := center("Care_ball")
	await drag([from, from + Vector2(0, -40), from + Vector2(0, -130), from + Vector2(0, -230)])
	check(stat("play") == before + 1, "jogar a bolinha para cima brinca")
	# Escova: toque só explica; arrastar nas costas escova.
	needs(60.0)
	await create_timer(0.3).timeout
	before = stat("brush")
	await tap(center("BrushTile"))
	check(stat("brush") == before, "toque na escova não escova")
	var back: Vector2 = (pet.call("back_rect") as Rect2).get_center()
	var strokes: Array = [center("BrushTile")]
	for i in 14:
		strokes.append(back + Vector2(-60 if i % 2 == 0 else 60, 40.0))
	await drag(strokes)
	check(stat("brush") == before + 1, "passar a escova nas costas escova")


func _night() -> void:
	needs(60.0, {"energy": 20.0})
	await create_timer(0.6).timeout
	await tap(center("SleepButton"))
	check(state.get("dog").sleeping, "toque na lua faz dormir")
	await create_timer(1.8).timeout
	check(shown("WakeButton") and shown("Night") and asked().is_empty(), "noite: Acordar, véu azul e nenhum pedido " + str(asked()))
	await tap(center("WakeButton"))
	check(not state.get("dog").sleeping, "Acordar acorda")
	await create_timer(1.8).timeout
	check(not shown("WakeButton") and not shown("Night"), "de manhã o Acordar e o véu somem")
	check(shown("FoodButton") and node("FoodButton").get_global_rect().end.y <= 780.0, "os botões voltam")


func _requests() -> void:
	# Menos animação: tudo troca na hora, o que deixa a ordem fácil de conferir.
	Motion.reduced = true
	state.call("reset")
	state.call("dev_start_teething")
	state.call("dev_belly_clock", false)
	await close_layers()
	main.call("show_screen", &"pet")
	await frames(8)
	needs(90.0)
	await quiet()
	check(asked() == ["GrowBubble"], "1º crescer: " + str(asked()))
	await quiet()
	await tap(center("GrowBubble"))
	check(main.find_child("GrowthScreen", true, false) != null, "Crescer abre o Para crescer")
	await close_layers()
	var growth: Object = state.get("growth")
	(growth.get("delivered") as Dictionary).get("teething", {}).erase("chew_ring")
	(growth.get("done") as Dictionary).get("teething", {}).erase("key")
	(state.get("inventory") as Object).call("add", "chew_ring", 1)
	needs(90.0, {"hunger": 10.0, "hygiene": 10.0})
	await frames(8)
	check(asked() == ["GiveGift"], "2º o presente: " + str(asked()))
	await quiet()
	await tap(center("GiveGift"))
	await create_timer(0.3).timeout
	check((state.call("deliverable_gifts") as Array).is_empty(), "Dar entrega o presente")
	await close_layers()
	main.call("show_screen", &"pet")
	await frames(8)
	needs(90.0, {"hunger": 10.0, "hygiene": 5.0})
	await frames(8)
	if bool(state.call("growth_info").ready):
		state.call("dev_set_phase", "teething")
		await frames(8)
	check(asked() == ["MealBubble"], "3º a comida: " + str(asked()))
	check(node("FoodButton").get("hot") and not node("Care_sponge").get("hot"), "só a Comida pulsa")
	await quiet()
	await tap(center("MealBubble"))
	check(shown("FoodMenu"), "o balão abre a comida")
	tray.call("close_food_menu")
	needs(90.0, {"hygiene": 10.0, "happiness": 20.0})
	await frames(8)
	check(asked() == ["NeedBubble"] and node("Care_sponge").get("hot"), "depois a necessidade mais baixa: " + str(asked()))
	var before := stat("bathe")
	await quiet()
	await tap(center("NeedBubble"))
	var plain := main.find_child("BathPlain", true, false) as Button
	if plain != null and plain.is_visible_in_tree():
		plain.pressed.emit()
	await frames(8)
	check(stat("bathe") == before + 1, "o balão do banho dá banho")
	tray.call("close_food_menu")
	needs(95.0)
	await frames(8)
	if str(state.call("balloon_wish")) == "":
		state.call("dev_refresh_wishes")
		await frames(8)
	if str(state.call("balloon_wish")) != "" and str(state.call("asking_need")) == "":
		check(asked() == ["WishBubble"], "4º o desejo: " + str(asked()))
		await quiet()
		await tap(center("WishBubble"))
		check(shown("WishCard"), "o desejo abre o cartão")
		await tap(Vector2(345, 200))  # toque fora fecha o cartão
		await close_layers()
	else:
		check(false, "sem desejo para conferir (%s / %s)" % [state.call("balloon_wish"), state.call("asking_need")])
	state.get("wishes").current = {}
	var walk: Object = state.get("walk_state")
	walk.set("current", {"id": "park_loop", "ready_at": 9999999999.0, "seed": 42})
	state.call("_changed")
	await frames(8)
	check(asked().is_empty() and not shown("CareRow"), "passeando: sem pedido nem botões " + str(asked()))
	walk.set("current", {})
	var asked_world: Array[String] = []
	root.get_node("Events").world_requested.connect(func(world: String, _place: String) -> void: asked_world.append(world))
	(state.get("inventory") as Object).call("add", "stick", 500)  # sacola cheia: os achados esperam
	walk.set("pending_return", {"id": "park_loop", "left": {"stick": 2}, "result_shown": true})
	state.call("_changed")
	await frames(8)
	if bool(state.call("walk_ready")):
		check(asked() == ["CollectWalk"], "5º os achados: " + str(asked()))
		await quiet()
		await tap(center("CollectWalk"))
		check(not asked_world.is_empty(), "sem espaço, o balão leva aos passeios")
	else:
		check(false, "não consegui montar os achados do passeio")


func _photo() -> void:
	state.call("reset")
	state.get("progress").seen.intro = true
	await close_layers()
	main.call("show_screen", &"pet")
	await frames(8)
	check(not shown("AlbumButton"), "sem Álbum, sem quadro")
	state.call("dev_take_photo", "h_arrival", 1)
	await frames(8)
	check(shown("AlbumButton") and str(node("AlbumButton").get_meta("photo", "")) == "h_arrival", "foto aberta no quadro")
	state.call("dev_take_photo", "f_bath", 2)
	check(str(state.call("feature_photo", "h_arrival")) == "", "pôr na parede")
	check(str(state.call("feature_photo", "f_bath")) == "" and state.call("featured_photos") == ["f_bath"], "a nova troca direto")
	await frames(8)
	check(str(node("AlbumButton").get_meta("photo", "")) == "f_bath", "o quadro mostra a escolhida")
	state.call("reset")
	state.get("progress").seen.intro = true
	state.call("dev_seal_photo", "h_arrival")
	await frames(8)
	check(shown("AlbumButton") and str(node("AlbumButton").get_meta("photo", "x")) == "", "carta fechada mostra o verso")
	await close_layers()
	main.call("show_screen", &"pet")
	await frames(8)
	await quiet()
	await tap(center("ManualButton"))
	check(main.find_child("PetNotebook", true, false) != null, "o livro da estante abre o caderninho")
	load("res://scripts/ui/notebook_panel.gd").call("close_current")
	await frames(8)
	await quiet()
	await tap(center("AlbumButton"))
	check(main.find_child("AlbumScreen", true, false) != null, "o quadro abre o Álbum")
	load("res://scripts/ui/album_panel.gd").call("close_current")
	await frames(8)


## Nada é pedido sem o botão liberado pela história.
func _locked() -> void:
	state.call("reset")
	state.call("dev_start_week") if state.has_method("dev_start_week") else null
	state.get("progress").seen.intro = true
	state.get("progress").stats["arrival_box"] = 1
	needs(5.0)
	await frames(8)
	var food_open: bool = state.get("progress").feature_unlocked("care_food")
	var bath_open: bool = state.get("progress").feature_unlocked("care_bath")
	check(not bath_open, "começo da história: o banho ainda está fechado")
	check(not shown("Care_sponge") and not shown("SleepButton"), "botões fechados não aparecem")
	check(shown("FoodButton"), "o passeio pela casa mostra a Comida")
	if not food_open:
		check(asked().is_empty(), "nada é pedido sem o botão: " + str(asked()))
