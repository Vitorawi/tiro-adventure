extends SceneTree
## A lição só fala do que está DENTRO do painel de cima. Com qualquer painel, folha ou cartão aberto por cima do alvo ela cala
## (sem fala, anel nem mãozinha) e volta quando fecha. Aqui o alvo é o balão do desejo, na tela do Tiro.
##   --headless --path game -s res://tests/guide_layers_test.gd

const DIR := "res://scripts/ui/"

var failures := 0
var state: Node
var events: Node
var main: Control
var guide: Control


func _initialize() -> void:
	_run.call_deferred()
	create_timer(170.0).timeout.connect(func() -> void:
		push_error("GUIA ATRÁS: tempo esgotado")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("GUIA ATRÁS: " + message)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await process_frame


func until(done: Callable, limit: float = 8.0) -> bool:
	var end := Time.get_ticks_msec() + limit * 1000.0
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await process_frame
	return bool(done.call())


func ui(file: String) -> Script:
	return load(DIR + file + ".gd") as Script


func on_bubble() -> bool:
	return guide.visible and str(guide.get("active")) == "wish" and str(guide.get("_anchor_name")) == "WishBubble"


func quiet() -> bool:
	var hand := guide.get("_hand") as Control
	return not guide.visible and (hand == null or not hand.is_visible_in_tree()) and (main.get("_hud").next_step.get("_voice") as Dictionary).is_empty()


func layer_open(kind: String) -> bool:
	return not (guide.call("_open_layers") as Array).is_empty() if kind != "" else false


func _run() -> void:
	root.size = Vector2i(390, 844)
	var saver := root.get_node("SaveManager")
	root.remove_child(saver)
	saver.free()
	state = root.get_node("GameState")
	events = root.get_node("Events")
	state.reset()
	state.finish_week_arrival()
	state.finish_home_tour()
	state.dev_week_goto(3)
	state.growth.phase = "puppy"
	state.dev_complete_quest("week_soup")
	state.progress.seen.intro = true
	state._mark_all_seen()
	for lesson: Dictionary in root.get_node("Database").week_tutorials:
		if str(lesson.id) != "wish":
			state.week.tutorial[str(lesson.id)] = {"done": true}
	state.week.tutorial["arrival"] = {"done": true}  # o guia só existe depois da chegada
	state.week.food_lesson = true
	for need: String in ["happiness", "hygiene", "energy"]:
		state.dev_set_need(need, 100.0)
	var day: int = state._routine_day_number()
	var eaten: Dictionary = state.week.day_record(day).duplicate(true)
	eaten[state.meal_period_now()] = {"at": state.week_now(), "on_time": true, "item": "dev"}
	state.week.days[str(day)] = eaten
	state.wishes.current = {"id": "pet", "item": "", "period": state.moment_period(), "progress": state.progress.stat("pet"), "since": state.now()}
	state.dev_take_photo("h_arrival", 1)
	state.finish_album_tutorial()  # a aula do Álbum abre a carta sozinha e tem teste próprio
	Motion.reduced = true
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	guide = main.find_child("WeekTutorial", true, false)
	await wait(0.4)
	(main.get("_modal_queue") as Array).clear()
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		(main.get(member) as CanvasLayer).hide()
	main.call("show_screen", &"pet")
	check(await until(on_bubble), "com a tela livre a lição aponta o balão (%s · %s)" % [guide.get("active"), main.find_child("PetScreen", true, false).call("_wanted")])
	var panels := {
		"Caderninho": [func() -> void: ui("notebook_panel").call("open", "resources"), func() -> void: ui("notebook_panel").call("close_current")],
		"Álbum": [func() -> void: ui("album_panel").call("open"), func() -> void: ui("album_panel").call("close_current")],
		"Crescimento": [func() -> void: ui("growth_ui").call("open"), func() -> void: ui("frame_panel").call("close_current")],
		"Livro de receitas": [func() -> void: ui("recipe_book_panel").call("open"), func() -> void: ui("recipe_book_panel").call("close_current")],
		"compra": [func() -> void: events.sheet_requested.emit("Geladeira", ui("progression_ui").call("purchase", "fridge")), func() -> void: ui("purchase_card").call("current").call("close")],
		"folha": [func() -> void: events.sheet_requested.emit("Teste", Label.new()), func() -> void: events.sheet_close_requested.emit()],
		"carta": [func() -> void: ui("card_viewer").call("open", "h_arrival"), func() -> void: ui("card_viewer").get("current").call("close")],
	}
	for id: String in panels:
		(panels[id][0] as Callable).call()
		await wait(0.5)
		check(layer_open(id), "%s abriu" % id)
		check(quiet(), "%s aberto: a lição cala (ativa %s, alvo %s)" % [id, guide.get("active"), guide.get("_anchor_name")])
		(panels[id][1] as Callable).call()
		var back := await until(on_bubble)
		check(back, "%s fechado: a lição volta (camadas %s, pedido %s, cartão %s, álbum %s)" % [id, guide.call("_open_layers"), main.find_child("PetScreen", true, false).call("_wanted").kind, main.call("story_card_pending"), ui("album_tutorial").call("is_active")])
	await _inside()
	print("GUIDE LAYERS TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


## O que está dentro do painel de cima continua valendo; o do painel de baixo, não. O fogão mora no Mapa.
func _inside() -> void:
	state.dev_grant_upgrade("stove")
	main.call("show_screen", &"map")
	main.call("_on_world_requested", "house", "")
	await wait(1.0)
	var house := main.find_child("World_house", true, false)
	ui("cook_panel").call("open", house, "stove")
	await wait(0.6)
	var cook := ui("cook_panel").call("current") as Control
	check(cook != null and guide.call("_top_layer") == cook, "o fogão é o painel de cima")
	check(not bool(guide.call("_behind_layer", cook.find_child("CloseButton", true, false))), "alvo dentro do fogão vale")
	ui("cook_panel").call("close_current")
	ui("mission_talk").call("open", "lais")
	await wait(0.4)
	check(guide.call("_top_layer") == ui("mission_talk").call("current") and bool(guide.call("_behind_layer", null)), "com a conversa aberta o mapa não vale")
	ui("mission_talk").call("close_current")
	await wait(0.6)
	ui("cook_panel").call("open", house, "stove")
	await wait(0.6)
	cook = ui("cook_panel").call("current") as Control
	check(bool(guide.call("_behind_layer", null)) and bool(guide.call("_behind_layer", main.find_child("MapTab", true, false))), "mapa e abas, não")
	events.sheet_requested.emit("Ajuda", Label.new())
	await wait(0.4)
	if ui("cook_panel").call("current") != null:
		check(bool(guide.call("_behind_layer", cook.find_child("CloseButton", true, false))), "com uma folha por cima, nem o fogão")
	events.sheet_close_requested.emit()
