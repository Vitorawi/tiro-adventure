extends SceneTree
## E08 pelo calendário DEV e entradas reais. Use -- --screenshots para gravar o viewport.

const FOOD := "puppy_mash"
const TRICKS := ["sit", "paw", "lie_down"]
var state: Node
var main: Node
var events: Node
var failures := 0
var screenshots := false


func _initialize() -> void:
	screenshots = "--screenshots" in OS.get_cmdline_user_args()
	create_timer(110).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("TRICK USE: " + message)


func pause(seconds: float = 0.2) -> void:
	await create_timer(seconds).timeout


func shot(id: String) -> void:
	if not screenshots:
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var folder := ProjectSettings.globalize_path("res://../build/screenshots/e08_tricks")
	DirAccess.make_dir_recursive_absolute(folder)
	check(image.save_png(folder.path_join("%dx%d_%s.png" % [image.get_width(), image.get_height(), id])) == OK, "captura " + id)


func _hide_modals() -> void:
	for member: String in ["_celebration", "_welcome", "_walk_result"]:
		var layer: Variant = main.get(member)
		if layer is CanvasLayer:
			layer.hide()
	main.set("_modal_queue", [] as Array[Callable])


## Dia do calendário -> capítulo: o Senta é do capítulo 5; Dá a pata, Deita e o show, do 10.
func _chapter(day: int) -> int:
	return 1 if day <= 1 else (5 if day < 4 else 10)


func _day(day: int, hour: int) -> void:
	state.call("dev_week_goto", day)
	state.call("dev_content_day", _chapter(day))
	state.call("dev_week_hour", hour)


func _stat(id: String) -> int:
	return state.get("progress").stat(id)


func _stock(id: String = FOOD) -> int:
	return state.get("inventory").count(id)


func _caderno() -> Array[int]:
	var scores: Array[int] = []
	for id: String in TRICKS:
		scores.append(_stat("trick:" + id))
	return scores


func _lesson(id: String) -> void:
	check(state.call("start_trick_lesson", id) == "", "abre aula " + id)
	var outcome: Dictionary
	for i in 10:
		outcome = state.call("trick_lesson_card", id, 2)
	check(outcome.get("stars") == 3, "conclui aula " + id)


func _button(id: String) -> Button:
	for button: Node in main.find_children(id, "Button", true, false):
		if button.is_visible_in_tree():
			return button
	return null


func _tap(id: String) -> void:
	var button := _button(id)
	check(button != null, "botão " + id)
	if button == null:
		return
	var position := button.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var touch := InputEventMouseButton.new()
		touch.button_index = MOUSE_BUTTON_LEFT
		touch.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		touch.pressed = pressed
		touch.position = position
		touch.global_position = position
		root.push_input(touch, true)


func _screen_touch(point: Vector2, pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = point
	touch.pressed = pressed
	root.push_input(touch, true)


## Desenha o gesto do cartão atual (ou um gesto errado) quando ele chega ao anel.
func _gesture(overlay: Node, success: bool = true) -> void:
	var track := overlay.find_child("LessonTrack", true, false)
	var index: int = track.call("current_index")
	var card: Dictionary = track.call("cards")[index]
	var guard := 0
	while float(card.arrive) - float(track.get("time")) > 0.1 and guard < 400:
		track.call("tick", 0.05)
		guard += 1
	var gesture := str(card.gesture)
	if not success:
		gesture = "down" if gesture != "down" else "up"
	var now := float(track.get("time"))
	var samples: Array = load("res://tests/helpers/gesture_samples.gd").call("strokes", gesture)
	var step := 0.0
	for points: PackedVector2Array in samples:
		track.call("draw_stroke", points, now - 0.3 + step, now - 0.05 + step)
		step += 0.15
	await process_frame
	await process_frame


func _pick_meal() -> Node:
	_hide_modals()
	var builder := load("res://scripts/ui/sheet_builder.gd")
	events.sheet_requested.emit("Tigela", builder.call("food_picker"))
	await pause(0.55)
	_tap("Give_" + FOOD)
	await pause(0.35)
	var overlay := main.get_node_or_null("MealTrick")
	check(overlay != null, "pedido abriu ao servir pela tigela")
	return overlay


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
	state.get("progress").seen["intro"] = true
	state.get("inventory").add("apple_biscuit", 12)
	state.get("inventory").add(FOOD, 12)
	_day(2, 12)
	state.call("update_week")
	check(state.call("meal_trick_offer", FOOD).is_empty(), "pedido ainda fechado")
	_lesson("sit")
	check(state.call("trick_show_error", 3) == "Continue a História", "show fechado antes do capítulo 10")
	_day(4, 12)
	state.call("update_week")
	_lesson("paw")
	_day(5, 9)
	_lesson("lie_down")
	var scores := _caderno()
	check(scores == [3, 3, 3], "três truques aprendidos")
	check(not state.call("meal_trick_offer", FOOD).is_empty(), "sempre há uma metade aberta: o pedido de truque vale de dia sem ✓")
	state.call("finish_fishing_tutorial")

	Motion.reduced = true
	main = load("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await pause(0.7)
	_day(5, 12)
	state.get("dog").needs["happiness"] = 20
	var smart := _stat("moment:smart")
	var food := _stock()
	var overlay := await _pick_meal()
	if overlay == null:
		quit(1)
		return
	var offer: Dictionary = overlay.get("_meal")
	check(offer.period == "sun" and _stock() == food, "a comidinha do dia aguarda o gesto")
	await shot("01_pedido_almoco")
	_tap("MealTrickAsk")
	await pause()
	await shot("02_gesto_tigela")
	await _gesture(overlay)
	await pause(1.0)
	var lunch: Dictionary = state.call("meal_info").done.sun
	check(lunch.get("trick") == offer.id and _stock() == food - 1, "acerto serve a comidinha do dia")
	check(_stat("trick_meal") == 1 and _stat("moment:smart") == smart + 1, "acerto dá um momento de Esperteza")
	var lunch_happiness: float = state.get("dog").needs.happiness
	check(state.call("meal_trick_offer", FOOD).is_empty(), "refeição concluída não oferece outra tentativa")
	check(state.call("feed", FOOD, offer) and _stat("trick_meal") == 1, "repetir oferta serve sem bônus")

	_day(5, 19)
	state.get("dog").needs["happiness"] = 20
	overlay = await _pick_meal()
	if overlay == null:
		quit(1)
		return
	check(overlay.get("_meal").period == "moon", "pedido na comidinha da noite")
	await shot("03_pedido_jantar")
	_tap("MealTrickAsk")
	await pause()
	await _gesture(overlay, false)
	await pause(1.0)
	check(not state.call("meal_info").done.moon.has("trick") and _stat("trick_meal") == 1, "erro serve a da noite sem bônus")
	check(lunch_happiness > float(state.get("dog").needs.happiness) + 4.0, "felicidade extra no acerto")

	_day(6, 12)
	overlay = await _pick_meal()
	if overlay == null:
		quit(1)
		return
	_tap("MealTrickSkip")
	await pause(0.45)
	check(state.call("meal_info").done.sun.on_time and _stat("trick_meal") == 1, "Só dar alimenta na hora")
	_day(6, 19)
	overlay = await _pick_meal()
	if overlay == null:
		quit(1)
		return
	_tap("MealTrickAsk")
	await pause()
	await _gesture(overlay)
	await pause(1.0)
	check(state.call("meal_info").done.moon.has("trick") and _stat("trick_meal") == 2 and _stat("moment:smart") == smart + 2, "a noite também premia acerto")

	await _show()
	check(_caderno() == scores and _stat("trick_lesson") == 3, "refeições e shows preservam níveis e acertos")
	await _wish()
	print("TRICK USE TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)


func _show() -> void:
	var coins: int = state.get("coins")
	var cookie := _stock("apple_biscuit")
	main.call("_on_world_requested", "farm", "week_show")
	await pause(1.0)
	_hide_modals()
	await shot("04_escolha_show")
	_tap("ShowLength_3")
	await pause(0.4)
	var overlay := main.get_node_or_null("TrickShow")
	check(overlay != null, "show abriu com a plateia no dia 6")
	if overlay == null:
		return
	var sequence: Array = overlay.get("_sequence")
	check(sequence == TRICKS and (overlay.get("_crowd") as Array).size() == 2, "fila inicial e público")
	check(state.call("trick_show_card", "paw", 2).has("error"), "cartão fora de ordem não avança")
	await shot("05_palco")
	for id: String in sequence:
		check(overlay.get("trick_id") == id, "próximo truque " + id)
		await _gesture(overlay)
	await pause(1.0)
	await shot("06_aplausos")
	var result: Dictionary = overlay.get("result")
	check(result.get("photo") == false and not state.get("album").has_photo("h_trick_show"), "o show não rende foto (fotos só de marcos)")
	check(_stat("trick_show") == 1 and _stat("trick_show_use:lie_down") == 1, "contadores próprios do show")
	check(state.get("coins") == coins + int(result.get("coins", 0)) and _stock("apple_biscuit") == cookie, "moedas uma vez e sem custo de aula")
	check(state.call("start_trick_show", 5).has("error"), "segundo show no mesmo dia bloqueado")
	_tap("ShowDone")
	await pause(0.45)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state.call("to_dict")))
	state.call("from_dict", saved)
	check(state.call("start_trick_show", 3).has("error"), "prêmio diário persiste ao carregar")
	_day(7, 12)
	check(state.call("start_trick_show", 2).has("error"), "comprimento fora da faixa é rejeitado")
	var four: Dictionary = state.call("start_trick_show", 4)
	check(four.get("sequence", []).size() == 4, "quatro truques no segundo dia")
	state.call("cancel_trick_show")
	var five: Dictionary = state.call("start_trick_show", 5)
	check(five.get("sequence", []).size() == 5, "cinco truques no desafio")
	var next: Dictionary
	for id: String in five.get("sequence", []):
		next = state.call("trick_show_card", id, 2)
	var pending: Dictionary = state.get("economy").pending.get("trick_show_perfect", {})
	var reserved := int(pending.get("items", {}).get("apple_biscuit", 0))
	check(_stat("trick_show") == 2 and _stat("trick_show_perfect") == 1 and _stock("apple_biscuit") + reserved == cookie + 3, "dia seguinte paga três biscoitos, inclusive com a Despensa cheia")
	check(next.get("photo") == false and _stat("trick_show_use:sit") == 3, "foto não duplica e fila pode repetir truques")
	check(state.call("trick_show_card", "sit", 2).has("error"), "conclusão repetida não paga")


func _wish() -> void:
	var wishes: Variant = state.get("wishes")
	state.get("growth").phase = "puppy"
	state.get("progress").claimed_quests["lais_bed"] = true
	# O relógio de momentos já acompanha a semana DEV.
	state.set("_dev_moment_offset", 0.0)
	state.get("dog").commit(state.call("now"))
	state.call("dev_week_meal", str(state.call("meal_period_now")))  # a Barriga é o relógio: com ✓ na metade ele não pede comida
	for need: String in ["hunger", "happiness", "hygiene", "energy"]:
		state.get("dog").needs[need] = 100
	wishes.first_done = true
	wishes.last_ids.assign(["pet", "play"])
	var period: String = state.call("moment_period")
	for attempt in 40:
		if state.call("_pick_wish", period).get("id") == "train":
			break
		state.get("growth").taste_seed += 1
	check(state.call("_wish_available", "train"), "treino concorre no sorteio com aula disponível")
	var chosen: Dictionary = state.call("_pick_wish", period)
	check(chosen.get("id") == "train", "sorteio seleciona treino")
	state.call("dev_refresh_wishes")
	check(state.call("balloon_wish") == "train", "desejo chega ao balão pela rotina")
	events.sheet_close_requested.emit()
	events.screen_requested.emit(&"pet")
	await pause(0.55)
	_hide_modals()
	_tap("WishBubble")
	await pause(0.3)
	await shot("07_desejo")
	_tap("WishGo")
	await pause(0.9)
	check(_button("LessonTrain_sit") != null, "Ir abre o caderno no tapete")
	var before := _stat("moment:smart")
	state.call("start_trick_lesson", "sit")
	state.call("cancel_trick_lesson", "sit")
	check(state.call("wish_id") == "train", "cancelar aula não cumpre o pedido")
	_lesson("sit")
	check(state.call("wish_id") == "" and _stat("wish:train") == 1 and _stat("moment:smart") == before + 1, "aula válida cumpre o desejo e dá Esperteza")
