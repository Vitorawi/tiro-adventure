extends SceneTree
## O Sítio do primeiro dia pela faixa (home nova, E2): um toque no Ir chega lá, a mãozinha só aponta o Ir do próprio pedido,
## a fala de leitura segue sozinha (não há "Pular" nem "Entendi"), a de um gesto devolve a faixa ao pedido, a horta anda
## cenoura → batata → colher, o cesto passa em quem pediu antes de ir à Mochila, e na aba Missões a lição não põe texto.
## Toques de verdade na casca real.
##   --headless --path game -s res://tests/home_farm_guide_test.gd

const MAX_SAY := 44

var failures := 0
var state: Node
var db: Node
var events: Node
var main: Control
var guide: Control
var strip: Control
var route: RefCounted


func _initialize() -> void:
	_run.call_deferred()
	create_timer(200.0).timeout.connect(func() -> void:
		push_error("HOME SITIO: tempo esgotado")
		quit(1))


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("HOME SITIO: " + message)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await process_frame


## Espera `done` por até `limit` segundos.
func until(done: Callable, limit: float = 4.0) -> bool:
	var end := Time.get_ticks_msec() + limit * 1000.0
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await process_frame
	return bool(done.call())


func seen(node_name: String) -> Control:
	for found: Node in main.find_children(node_name, "Control", true, false):
		if (found as Control).is_visible_in_tree() and not found.is_queued_for_deletion():
			return found as Control
	return null


func shown(id: String, step: int = -1) -> bool:
	return guide.visible and str(guide.get("active")) == id and (step < 0 or int(guide.get("step")) == step)


func voice() -> String:
	return str((strip.get("_voice") as Dictionary).get("text", ""))


func quest() -> String:
	return str(state.progress.current_main_quest())


func tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await process_frame
	await wait(0.1)


func tap_node(control: Control) -> void:
	check(control != null, "o botão esperado está à vista")
	if control != null:
		await tap(control.get_global_rect().get_center())


## Fecha cartões e folhas e tira da faixa o que não é o pedido.
func calm() -> void:
	load("res://tests/helpers/strip_player.gd").calma(state)
	state.news.clear()
	state._changed()
	(main.get("_modal_queue") as Array).clear()
	for member: String in ["_celebration", "_welcome", "_walk_result", "_growth_ceremony"]:
		(main.get(member) as CanvasLayer).hide()
	events.sheet_close_requested.emit()
	await wait(0.5)


func _run() -> void:
	root.size = Vector2i(360, 780)
	root.get_node("SaveManager").free()
	state = root.get_node("GameState")
	db = root.get_node("Database")
	events = root.get_node("Events")
	state.set_script(load("res://tests/helpers/week_story_clock.gd"))
	state.set_clock(1792411200.0)
	state.reset()
	Motion.reduced = true
	route = load("res://tests/helpers/week_story_route.gd").new(state, db, check)
	route.at(1, 9)
	_texts()
	state.finish_week_arrival()
	state.finish_home_tour()
	route.claim("welcome")
	route.ato_one()
	state.week.tutorial["arrival"] = {"done": true}
	main = (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	guide = main.find_child("WeekTutorial", true, false)
	strip = main.find_child("NextStep", true, false)
	await wait(0.4)
	main.call("show_screen", &"pet")
	await calm()
	await _to_farm()
	await _garden()
	await _stove()
	await _timed_speech()
	print("HOME FARM GUIDE TEST: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures > 0 else 0)


func _texts() -> void:
	for lesson: Dictionary in db.week_tutorials:
		if int(lesson.get("day", 0)) != 1:
			continue
		var says: Array[String] = [str(lesson.get("say", ""))]
		for row: Dictionary in lesson.get("steps", []):
			says.append(str(row.get("say", "")))
			check(str(row.target) != "@ir" or bool(row.get("mute", false)), "%s: apontar o Ir não tem fala" % lesson.id)
		for text: String in says:
			check(text.length() <= MAX_SAY, "%s: fala com %d letras (%s)" % [lesson.id, text.length(), text])


## Um toque no Ir, sem abrir a lista de mundos; a mãozinha só aponta o Ir do pedido da própria lição.
func _to_farm() -> void:
	check(quest() == "lais_farm", "o pedido é ir ao Sítio (%s)" % quest())
	check(await until(func() -> bool: return shown("go_farm"), 6.0), "parado 2 s: a mãozinha aponta o Ir")
	var button: Rect2 = strip.get("strip").call("button_rect")
	check((guide.get("_anchor_rect") as Rect2).is_equal_approx(button), "a mão está no botão da faixa")
	check(voice() == "" and not (guide.get("_hint") as Control).visible and not (guide.get("_highlight") as Control).visible, "sem fala e sem contorno")
	check(await until(func() -> bool: return (guide.get("_hand") as Control).visible, 3.0), "a mãozinha está à vista")
	for gone: String in ["TutorialSkip", "TutorialAccept", "LessonNext", "LessonSkip"]:
		check(main.find_child(gone, true, false) == null, "não existe %s" % gone)
	check((strip.call("go_rect", "lais_farm") as Rect2).has_area() and not (strip.call("go_rect", "place_stove") as Rect2).has_area(), "@ir só vale para o pedido da lição")
	strip.call("show_voice", "lais", "Uma fala qualquer.")
	check(not (strip.call("go_rect", "lais_farm") as Rect2).has_area(), "com uma fala na faixa não há Ir para apontar")
	strip.call("clear_voice")
	await until(func() -> bool: return seen("StepGo") != null)
	await tap_node(seen("StepGo"))
	check(await until(func() -> bool: return seen("World_farm") != null), "um toque no Ir chega ao Sítio")
	check(not bool(main.find_child("WorldsScreen", true, false).call("is_map_open")), "sem passar pela lista de mundos")
	check(await until(func() -> bool: return state.progress.stat("open:farm") > 0), "o passo contou")
	# A vovó se apresenta sozinha; aqui a conversa já foi (o caminho dela é do ato2_test).
	state.mark_seen(["npc_intro:bloblo"] as Array[String])
	state.talk_to("bloblo")
	await calm()


func _garden() -> void:
	var farm := seen("World_farm")
	check(quest() == "lais_first_crops", "a vovó pede a horta (%s)" % quest())
	check(await until(func() -> bool: return shown("garden", 0), 6.0), "a mão aponta um canteiro vazio")
	check(voice() == "Toque num canteiro vazio.", "a frase curta na faixa: " + voice())
	# Falou o bastante: a faixa volta ao pedido, com o Ir, e a mãozinha fica.
	guide.set("_spoken", 8.8)
	await wait(0.8)
	check(voice() == "" and shown("garden", 0) and str(strip.call("state")) == "request" and seen("StepGo") != null, "depois de 9 s o pedido e o Ir voltam (%s)" % strip.call("state"))
	await tap((guide.call("_target", "@plot") as Rect2).get_center())
	check(await until(func() -> bool: return shown("garden", 1)), "a caixa abre na cenoura (%s)" % guide.get("step"))
	var title := root.find_child("BoxTitle", true, false)
	check(await until(func() -> bool: return title != null and (title.get_node("Text") as Label).text == "Toque na cenoura."), "o título da caixa diz a fala")
	check(not (guide.get("_hint") as Control).visible, "e nada cobre a caixa")
	await tap_node(seen("Tile_carrot"))
	check(state.progress.stat("plant:carrot") == 1, "a cenoura foi plantada")
	check(await until(func() -> bool: return shown("garden", 2)), "logo em seguida, a batata (%s)" % guide.get("step"))
	await tap_node(seen("Tile_potato"))
	check(state.progress.stat("plant:potato") == 1, "a batata foi plantada")
	await wait(0.4)
	check(not shown("garden"), "sem nada pronto nem canteiro vazio, a mãozinha descansa")
	var box := seen("SeedBox")
	if box != null:
		box.call("close", true)
	# O "Ir" de quem já plantou mostra a que está crescendo, sem mandar plantar outra.
	root.get_node("Events").plot_tray_requested.emit("potato", -1)
	await wait(0.8)
	check(seen("SeedBox") == null and bool(farm.get("_hands").get("_tag").visible), "o Ir mostra a batata crescendo")
	Motion.reduced = false
	state.advance_clock(3600.0)
	check(await until(func() -> bool: return shown("garden", 3), 6.0), "pronto: colher")
	check(not (main.get("_map_badge") as Control).visible, "nada de número vermelho no Mapa antes da primeira papinha")
	# O cesto leva a colheita a quem pediu: a conta anda uma vez só, quando ele chega.
	guide.set("_spoken", 9.0)
	check(await until(func() -> bool: return str(strip.call("state")) == "request" and voice() == ""), "o pedido está na faixa")
	await wait(0.6)
	var crops: Array = state.plots.map(func(row: Dictionary) -> String: return str(row.get("crop", "")))
	var fx: Control = farm.get("_hands").get("fx")
	await tap(farm.call("world_to_screen", farm.call("plot_center", crops.find("carrot"))))
	check(state.progress.stat("harvest:carrot") == 1, "a cenoura foi colhida")
	check(int(strip.get("_air")) == 1 and bool(fx.get("promised")), "a conta do pedido espera o cesto (%s / %s)" % [strip.get("_air"), fx.get("promised")])
	check(await until(func() -> bool: return int(strip.get("_air")) == 0, 5.0), "o cesto chegou a quem pediu")
	check(await until(func() -> bool: return not bool(fx.call("basket_visible")), 5.0), "e depois foi para a Mochila")
	check(int(strip.get("_air")) == 0 and not bool(fx.get("promised")), "sem repetir")
	await tap(farm.call("world_to_screen", farm.call("plot_center", crops.find("potato"))))
	check(state.progress.stat("harvest:potato") == 1, "a batata foi colhida")
	await until(func() -> bool: return not bool(fx.call("basket_visible")) and int(strip.get("_air")) == 0, 6.0)
	Motion.reduced = true
	check(state.quest_error("lais_first_crops") == "" or state.progress.claimed_quests.has("lais_first_crops"), "a horta fechou o pedido")


## O fogão: um Ir leva à janela do presente.
func _stove() -> void:
	if not state.progress.claimed_quests.has("lais_first_crops"):
		route.claim("lais_first_crops")
	await calm()
	check(quest() == "place_stove", "o pedido é o fogão (%s)" % quest())
	await until(func() -> bool: return seen("StepGo") != null)
	await tap_node(seen("StepGo"))
	check(await until(func() -> bool: return seen("BuildUpgrade") != null, 6.0), "o mesmo Ir chega à Casa e abre a janela do fogão")
	check(await until(func() -> bool: return shown("place_stove", 1)), "a mãozinha aponta Colocar (%s/%s)" % [guide.get("active"), guide.get("step")])
	await tap_node(seen("BuildUpgrade"))
	check(state.has_upgrade("stove"), "o fogão foi colocado")


## A fala de leitura segue sozinha e conta uma vez só; o número do Mapa só depois da primeira refeição.
func _timed_speech() -> void:
	if not state.progress.claimed_quests.has("place_stove"):
		route.claim("place_stove")
	route.recipe("puppy_mash", 3, true)
	route.claim("first_kitchen")
	state.feed("puppy_mash")
	state.finish_food_lesson()
	route.claim("first_meal")
	state.note_growth_lesson()
	check(state.grow() == "", "virou Filhotinho: " + str(state.grow_error()))
	state.acknowledge_growth("puppy")
	state.progress.seen["ui:growth_list"] = true  # a lista nova, que vem logo depois da festa, tem teste próprio
	check(state.plant(0, "carrot") == "", "outra cenoura na terra")
	state.advance_clock(3600.0)
	state.week.tutorial["meal_day"] = {"done": true}
	main.call("show_screen", &"pet")
	await calm()
	check((main.get("_map_badge") as Control).visible, "depois da primeira refeição o Mapa volta a contar o que está pronto")
	check(await until(func() -> bool: return shown("missions"), 10.0), "a aba Missões é apresentada, quando ele termina de comer (%s)" % guide.get("active"))
	check(bool(guide.call("_reading")) and voice() == "Suas missões ficam aqui!", "fala de leitura, na faixa: " + voice())
	check(seen("VoiceNext") == null, "sem Entendi")
	var began := Time.get_ticks_msec()
	check(await until(func() -> bool: return bool(state.week.tutorial.get("missions", {}).get("done", false)), 6.0), "a fala segue sozinha")
	check(Time.get_ticks_msec() - began > 1800, "e deu tempo de ler (%d ms)" % (Time.get_ticks_msec() - began))
	await wait(0.3)
	check(not shown("missions") and voice() == "", "e não volta")
	# Na aba Missões a página já tem a fala e o botão: a lição fica calada, sem mão, e volta ao sair de lá.
	var rows: Array = db.week_tutorials
	rows.push_front({"id": "teste", "day": 1, "format": "hand", "npc": "lais", "text": "", "steps": [{"target": "MapTab", "say": "Um texto qualquer."}]})
	main.call("show_screen", &"tasks")
	await wait(1.5)
	check(not shown("teste") and voice() == "", "na aba Missões a lição não mostra nada")
	main.call("show_screen", &"bag")
	check(await until(func() -> bool: return shown("teste") and (guide.get("_hand") as Control).visible, 5.0), "fora dela a mãozinha volta")
	rows.pop_front()
